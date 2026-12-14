--- :checkhealth lang-system
---
--- Audits the language table (lua/plugins/lang-system.lua) against installed
--- reality: missing parsers/LSPs/formatters/linters, and Mason-managed tools
--- that also exist on the system PATH (brew, nix, cargo). Since Mason's bin
--- dir is *appended* to PATH (core/options.lua), the system copy wins — which
--- is deterministic, but worth surfacing so the two owners can't drift
--- silently (the dead `taplo` brew entry class of bug).

local function sorted_names(languages)
  local names = vim.tbl_keys(languages)
  table.sort(names)
  return names
end

local M = {}

--- exepath of `bin` with Mason's bin dir removed from PATH (nil if absent)
local function exepath_outside_mason(bin)
  local mason_bin = vim.fn.stdpath("data") .. "/mason/bin"
  local filtered = {}
  for _, p in ipairs(vim.split(vim.env.PATH, ":", { plain = true })) do
    if p ~= mason_bin then
      filtered[#filtered + 1] = p
    end
  end
  local orig = vim.env.PATH
  vim.env.PATH = table.concat(filtered, ":")
  local found = vim.fn.exepath(bin)
  vim.env.PATH = orig
  return found ~= "" and found or nil
end

function M.check()
  local health = vim.health or require("health")
  local lang_system = require("lang-system")

  health.start("Language tooling (lang-system)")

  local any_missing = false
  for _, name in ipairs(sorted_names(lang_system.languages)) do
    local missing = lang_system.missing_tools(name)
    if #missing == 0 then
      health.ok(("%s: all declared tools available"):format(name))
    else
      any_missing = true
      health.warn(("%s: missing %s"):format(name, table.concat(missing, ", ")))
    end
  end
  if any_missing then
    health.info("Install with :LanguageInstall [name]; opening a file of that language also prompts.")
  end

  -- Mason-managed tools that also exist outside Mason (system copy wins:
  -- Mason's bin dir is appended to PATH)
  local registry_ok, registry = pcall(require, "mason-registry")
  if registry_ok then
    for _, name in ipairs(sorted_names(lang_system.languages)) do
      local lang = lang_system.languages[name]
      local checks = {
        { kind = "formatter", tool = lang.formatter },
        { kind = "linter", tool = lang.linter },
      }
      for _, server in ipairs(lang_system.get_lsps(lang)) do
        checks[#checks + 1] = { kind = "lsp", tool = server }
      end
      for _, check in ipairs(checks) do
        if check.tool and lang[check.kind .. "_enable"] ~= false then
          local pkg_name = lang_system.mason_pkg(check.kind, check.tool, lang)
          if pkg_name ~= false then
            local ok_pkg, pkg = pcall(registry.get_package, pkg_name)
            if ok_pkg and pkg:is_installed() then
              local bin = check.tool
              local outside = exepath_outside_mason(bin)
              if outside then
                health.info(
                  ("%s: '%s' installed via Mason AND system (%s) — the system copy is used"):format(
                    name,
                    pkg_name,
                    outside
                  )
                )
              end
            end
          end
        end
      end
    end
  end
end

return M
