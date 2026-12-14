--- Language System Wiring
---
--- Consumes the per-language toolchain table defined in
--- lua/plugins/lang-system.lua and wires Mason, treesitter, LSP, conform
--- (formatters), and nvim-lint (linters). Also provides :LanguageInstall and
--- the install-on-first-encounter prompt.

local M = {
  languages = {},
}

function M.setup(opts)
  M.languages = (opts and opts.languages) or {}
  -- explicit init so AutoFormatToggle's first press actually toggles
  if vim.g.autoformat_enabled == nil then
    vim.g.autoformat_enabled = true
  end
  M.setup_trigger()
end

---- Tool resolution -------------------------------------------------------------

--- Mason package name for a tool. The table only stores ownership booleans
--- (`mason = { kind = false }` = managed outside Mason); LSP names resolve
--- through mason-lspconfig's registry-derived mapping, and formatter/linter
--- names equal their Mason package names for every table entry.
---@param kind string "lsp" | "formatter" | "linter"
---@param name string lspconfig server or executable name
---@param lang table Language definition
---@return string|boolean Mason package name, or false when managed outside Mason
function M.mason_pkg(kind, name, lang)
  if (lang.mason or {})[kind] == false then
    return false
  end
  if kind == "lsp" then
    local ok, mappings = pcall(require, "mason-lspconfig.mappings")
    if ok then
      local ok_map, map = pcall(mappings.get_mason_map)
      if ok_map then
        return map.lspconfig_to_package[name] or name
      end
    end
  end
  return name
end

local function mason_install(pkg_name)
  local registry = require("mason-registry")
  local ok, pkg = pcall(registry.get_package, pkg_name)
  if not ok then
    vim.notify(("Mason has no package '%s'"):format(pkg_name), vim.log.levels.WARN)
    return false
  end
  if not pkg:is_installed() and not pkg:is_installing() then
    pkg:install()
    return true
  end
  return false
end

local function is_treesitter_installed(parser_name)
  local ok, _ = pcall(vim.treesitter.language.inspect, parser_name)
  return ok
end

--- Parsers declared by a language (empty for parser-less entries).
---@param lang table
---@return string[]
function M.get_parsers(lang)
  if not lang.treesitter then
    return {}
  end
  if type(lang.treesitter) == "table" then
    return lang.treesitter
  end
  return { lang.treesitter }
end

--- LSP servers declared by a language (single name or list).
---@param lang table
---@return string[]
function M.get_lsps(lang)
  if not lang.lsp then
    return {}
  end
  if type(lang.lsp) == "table" then
    return lang.lsp
  end
  return { lang.lsp }
end

--- Binary an LSP server would launch, from its resolved config
--- (pcall: the config may be undefined).
---@param server string
---@return string?
local function lsp_binary(server)
  local ok, cfg = pcall(function()
    return vim.lsp.config[server]
  end)
  local cmd = ok and type(cfg) == "table" and cfg.cmd
  if type(cmd) == "table" and type(cmd[1]) == "string" then
    return cmd[1]
  end
  return nil
end

--- Functional availability of a tool binary — works identically for Mason,
--- brew, nix, and cargo installs. Formatters go through conform (which knows
--- the real command); everything else by executable lookup.
---@param kind string "formatter" | "linter"
---@param name string
---@return boolean
local function tool_available(kind, name)
  if kind == "formatter" then
    local ok, conform = pcall(require, "conform")
    if ok then
      local ok_info, info = pcall(conform.get_formatter_info, name)
      if ok_info and type(info) == "table" then
        return info.available == true
      end
    end
  end
  return vim.fn.executable(name) == 1
end

--- Declared tools of a language that are not currently usable. Parser names
--- are prefixed with "treesitter:".
---@param name string Language key in M.languages
---@return string[]
function M.missing_tools(name)
  local lang = M.languages[name]
  if not lang then
    return {}
  end

  local missing = {}

  for _, parser in ipairs(M.get_parsers(lang)) do
    if not is_treesitter_installed(parser) then
      missing[#missing + 1] = "treesitter:" .. parser
    end
  end

  if lang.lsp and lang.lsp_enable ~= false then
    for _, server in ipairs(M.get_lsps(lang)) do
      local bin = lsp_binary(server)
      if bin and vim.fn.executable(bin) == 0 then
        missing[#missing + 1] = server
      end
    end
  end

  if lang.formatter and lang.formatter_enable ~= false and not tool_available("formatter", lang.formatter) then
    missing[#missing + 1] = lang.formatter
  end
  if lang.linter and lang.linter_enable ~= false and vim.fn.executable(lang.linter) == 0 then
    missing[#missing + 1] = lang.linter
  end

  return missing
end

--- Mason-install a language's tools (skipping non-Mason and disabled ones)
--- and treesitter-install its parsers.
--- @param name string Language key in M.languages
function M.install(name)
  local lang = M.languages[name]
  if not lang then
    vim.notify("Unknown language: " .. name, vim.log.levels.ERROR)
    return
  end

  local installed = {}

  for _, kind in ipairs({ "lsp", "formatter", "linter" }) do
    local tools = kind == "lsp" and M.get_lsps(lang) or { lang[kind] }
    for _, tool in ipairs(tools) do
      if tool and lang[kind .. "_enable"] ~= false then
        local pkg = M.mason_pkg(kind, tool, lang)
        if pkg ~= false and mason_install(pkg) then
          installed[#installed + 1] = pkg
        end
      end
    end
  end

  for _, parser in ipairs(M.get_parsers(lang)) do
    if not is_treesitter_installed(parser) then
      require("nvim-treesitter").install({ parser })
      installed[#installed + 1] = "treesitter:" .. parser
    end
  end

  local message
  if #installed > 0 then
    message = string.format("Language '%s' installed: %s", name, table.concat(installed, ", "))
  else
    message = string.format("Language '%s' - all tools already installed", name)
  end
  vim.notify(message, vim.log.levels.INFO)
end

---- Setup functions (called from the plugin specs) -----------------------------

function M.setup_mason()
  require("mason").setup({
    ui = {
      border = "rounded",
    },
  })
end

function M.setup_treesitter()
  -- textobjects configuration (nvim-treesitter-textobjects main branch API)
  require("nvim-treesitter-textobjects").setup({
    move = {
      set_jumps = true, -- jump list entries for function motions
    },
  })

  local ts_move = require("nvim-treesitter-textobjects.move")
  local map = require("helpers.keys").map
  map({ "n", "x", "o" }, "]m", function()
    ts_move.goto_next_start("@function.outer", "textobjects")
  end, "Next function start")
  map({ "n", "x", "o" }, "]M", function()
    ts_move.goto_next_end("@function.outer", "textobjects")
  end, "Next function end")
  map({ "n", "x", "o" }, "[m", function()
    ts_move.goto_previous_start("@function.outer", "textobjects")
  end, "Previous function start")
  map({ "n", "x", "o" }, "[M", function()
    ts_move.goto_previous_end("@function.outer", "textobjects")
  end, "Previous function end")

  -- Start treesitter highlighting + indentation per buffer (main branch API).
  -- Highlighting and indentexpr are core/plugin features that must be
  -- enabled per filetype; no parser/query installed -> pcall fails silently.
  vim.api.nvim_create_autocmd("FileType", {
    group = vim.api.nvim_create_augroup("TreesitterStart", { clear = true }),
    callback = function(args)
      pcall(vim.treesitter.start, args.buf)
      -- treesitter indentation is experimental; python ships a better ftplugin
      if args.match ~= "python" then
        vim.bo[args.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
      end
    end,
  })
end

function M.setup_lspconfig()
  local globals = require("helpers.globals")

  vim.diagnostic.config({
    virtual_text = false,
    signs = {
      text = {
        [vim.diagnostic.severity.ERROR] = globals.lsp_icons.error,
        [vim.diagnostic.severity.WARN] = globals.lsp_icons.warn,
        [vim.diagnostic.severity.INFO] = globals.lsp_icons.info,
        [vim.diagnostic.severity.HINT] = globals.lsp_icons.hint,
      },
    },
    update_in_insert = true,
    underline = true,
    severity_sort = true,
    float = {
      focusable = true,
      style = "minimal",
      border = "rounded",
      source = "always",
      header = "",
      prefix = "",
      max_width = 80, -- keep diagnostic popups narrow; long lines wrap
    },
  })

  -- filetype -> external formatter: conform owns formatting there, so the
  -- LSP's own formatting provider is turned off at attach (precomputed once
  -- instead of scanning all languages per attach)
  M._ft_formatter = {}
  for _, lang in pairs(M.languages) do
    if lang.formatter and lang.formatter_enable ~= false and lang.filetypes then
      for _, ft in ipairs(lang.filetypes) do
        M._ft_formatter[ft] = M._ft_formatter[ft] or lang.formatter
      end
    end
  end

  local on_attach = function(client, bufnr)
    local lsp_map = require("helpers.keys").lsp_map

    if M._ft_formatter[vim.bo[bufnr].filetype] then
      client.server_capabilities.documentFormattingProvider = false
      client.server_capabilities.documentRangeFormattingProvider = false
    end

    lsp_map("J", vim.diagnostic.open_float, bufnr, "LSP Diagnostics")
    lsp_map("K", vim.lsp.buf.hover, bufnr, "LSP Hover")
    -- all other LSP actions live in the H action picker (lang-system/lsp_actions.lua)

    lsp_map("<leader>ff", "<cmd>Format<cr>", bufnr, "Format")
  end

  local capabilities = vim.lsp.protocol.make_client_capabilities()
  local ok_blink, blink = pcall(require, "blink.cmp")
  if ok_blink then
    capabilities = blink.get_lsp_capabilities(capabilities)
  end

  for _, lang in pairs(M.languages) do
    if lang.lsp and lang.lsp_enable ~= false then
      for _, server in ipairs(M.get_lsps(lang)) do
        local config = vim.tbl_deep_extend("force", {
          on_attach = on_attach,
          capabilities = capabilities,
        }, lang.config or {})
        vim.lsp.config(server, config)
        -- Explicit enable for every declared server: binaries installed outside
        -- Mason (brew, nix, cargo) attach identically; missing binaries are
        -- skipped gracefully and surfaced by :checkhealth vim.lsp and
        -- :checkhealth lang-system (and the install-on-encounter prompt).
        vim.lsp.enable(server)
      end
    end
  end
end

function M.setup_conform()
  local conform = require("conform")

  -- formatters_by_ft: filetype -> formatter names, derived from language defs.
  local formatters_by_ft = {}
  local formatter_opts = {} -- per-tool conform formatter config (extra args)

  for _, lang in pairs(M.languages) do
    if lang.formatter and lang.formatter_enable ~= false then
      for _, ft in ipairs(lang.filetypes or {}) do
        local list = formatters_by_ft[ft] or {}
        if not vim.tbl_contains(list, lang.formatter) then
          table.insert(list, lang.formatter)
        end
        formatters_by_ft[ft] = list
      end
      if lang.formatter_args then
        -- first definition wins; single consumer today (nufmt)
        if formatter_opts[lang.formatter] == nil then
          formatter_opts[lang.formatter] = { append_args = lang.formatter_args }
        end
      end
    end
  end

  conform.setup({
    formatters_by_ft = formatters_by_ft,
    formatters = formatter_opts,
    -- respects vim.g.autoformat_enabled (toggled via :AutoFormatToggle / <leader>uf)
    format_on_save = function(bufnr)
      if vim.g.autoformat_enabled == false then
        return
      end
      -- 3s: LSP-fallback formatters (jdtls) can exceed 1s on first request
      return { timeout_ms = 3000, lsp_format = "fallback" }
    end,
  })

  vim.api.nvim_create_user_command("Format", function()
    conform.format({ lsp_format = "fallback", async = false, timeout_ms = 3000 })
  end, { desc = "Format buffer (conform with LSP fallback)", bar = true })
end

function M.setup_nvimlint()
  local lint = require("lint")

  -- nvim-lint's stock rumdl definition parses stderr, but rumdl emits its
  -- JSON diagnostics on stdout (checked against nvim-lint master 2026-11).
  if lint.linters.rumdl then
    lint.linters.rumdl.stream = "stdout"
  end

  local linters_by_ft = {}
  -- linter_args extend the stock args; snapshot the pristine list so repeated
  -- setup (:Lazy reload) doesn't double-append. Single consumer today: sqruff.
  local args_base = {}
  for _, lang in pairs(M.languages) do
    if lang.linter and lang.linter_enable ~= false then
      for _, ft in ipairs(lang.filetypes or {}) do
        local list = linters_by_ft[ft] or {}
        if not vim.tbl_contains(list, lang.linter) then
          table.insert(list, lang.linter)
        end
        linters_by_ft[ft] = list
      end
      if lang.linter_args and lint.linters[lang.linter] then
        local name = lang.linter
        args_base[name] = args_base[name] or vim.deepcopy(lint.linters[name].args or {})
        lint.linters[name].args = vim.list_extend(vim.deepcopy(args_base[name]), lang.linter_args)
      end
    end
  end
  lint.linters_by_ft = linters_by_ft

  lint.try_lint()

  vim.api.nvim_create_autocmd({ "BufWritePost", "InsertLeave", "BufEnter" }, {
    group = vim.api.nvim_create_augroup("nvim-lint", { clear = true }),
    callback = function()
      lint.try_lint()
    end,
  })
end

---- Install-on-first-encounter --------------------------------------------------

local dismissed = {} -- language name -> true (prompted this session)

local function find_lang_for_ft(ft)
  for name, lang in pairs(M.languages) do
    if lang.filetypes and vim.tbl_contains(lang.filetypes, ft) then
      return name
    end
  end
end

--- Re-run FileType handlers for the buffer once installs complete (Mason and
--- treesitter installs are async); gives up after ~30s and refires anyway.
function M.refire_when_installed(name, bufnr, attempts)
  attempts = attempts or 60
  vim.defer_fn(function()
    if not vim.api.nvim_buf_is_valid(bufnr) then
      return
    end
    if attempts <= 0 or #M.missing_tools(name) == 0 then
      vim.api.nvim_exec_autocmds("FileType", { buffer = bufnr })
      return
    end
    M.refire_when_installed(name, bufnr, attempts - 1)
  end, 500)
end

function M.setup_trigger()
  vim.api.nvim_create_autocmd("FileType", {
    group = vim.api.nvim_create_augroup("LangInstallTrigger", { clear = true }),
    desc = "Prompt to install missing language tools on first encounter",
    callback = function(args)
      -- never prompt in headless/scripted sessions or non-file buffers
      if #vim.api.nvim_list_uis() == 0 or vim.bo[args.buf].buftype ~= "" then
        return
      end
      local name = find_lang_for_ft(args.match)
      if not name or dismissed[name] then
        return
      end
      local missing = M.missing_tools(name)
      if #missing == 0 then
        return
      end
      dismissed[name] = true -- one prompt per language per session
      vim.ui.select({ "Install now", "Not now" }, {
        prompt = ("%s is missing: %s"):format(name, table.concat(missing, ", ")),
        format_item = function(item)
          return item
        end,
      }, function(choice)
        if choice == "Install now" then
          M.install(name)
          M.refire_when_installed(name, args.buf)
        end
      end)
    end,
  })
end

---- Commands -------------------------------------------------------------------

vim.api.nvim_create_user_command("AutoFormatToggle", function()
  vim.g.autoformat_enabled = not vim.g.autoformat_enabled
  vim.notify(
    string.format("Auto-formatting %s", vim.g.autoformat_enabled and "enabled" or "disabled"),
    vim.log.levels.INFO
  )
end, { desc = "Toggle auto-formatting on save" })

vim.api.nvim_create_user_command("LanguageInstall", function(opts)
  local name = opts.args
  if name == "" then
    local names = vim.tbl_keys(M.languages)
    table.sort(names)
    vim.ui.select(names, {
      prompt = "Install language:",
    }, function(choice)
      if choice then
        M.install(choice)
      end
    end)
  else
    M.install(name)
  end
end, {
  nargs = "?",
  complete = function()
    local names = vim.tbl_keys(M.languages)
    table.sort(names)
    return names
  end,
  desc = "Install a language's Mason packages and treesitter parsers",
})

return M
