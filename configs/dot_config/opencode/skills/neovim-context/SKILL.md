---
name: neovim-context
description: Neovim configuration details including plugin management and language tools
---

## Config Location

`~/dotfiles/configs/dot_config/nvim/` (chezmoi source; deployed to `~/.config/nvim/` by `just dot apply`)

## Gaining Context

**ALWAYS read this README when working with this config:**

1. `~/dotfiles/configs/dot_config/nvim/README.md` - Overview of plugins, UI, navigation, and language tooling

## Structure

```
init.lua               # Entry point
lua/
├── core/              # options, keymaps, autocmds, filetypes
├── colorscheme/       # palette (chezmoi-templated)
├── helpers/           # shared utilities
├── lang-system/       # Language tool management
│   ├── init.lua       # Entry point; :LanguageInstall; Mason, treesitter, LSP, conform, lint wiring
│   ├── health.lua     # :checkhealth lang-system audit
│   ├── lsp_actions.lua
│   └── plugin/init.lua
└── plugins/           # lazy.nvim plugin specs
    ├── lang-system.lua  # Language definitions (declarative table)
    ├── theme.lua, markdown/, snacks/, ui/, ux/
```

## Plugin Management

- Uses `lazy.nvim` for plugin management
- Aims for blazing fast boot times via lazy loading

## Language System

Declarative language configuration that centralizes:

- Treesitter
- LSP
- Formatter
- Linter
- DAP

### Key Commands

| Command                    | Description                                                         |
| -------------------------- | ------------------------------------------------------------------- |
| `:LanguageInstall [name]`  | Install a language's Mason packages + parsers (bare opens a picker) |
| `:AutoFormatToggle`        | Toggle format-on-save                                               |
| `:checkhealth lang-system` | Audit declared tools vs installed reality                           |

Opening a file whose tools aren't installed prompts once per session:
"X is missing: ... — install now? / Not now".

### Adding Languages

Languages are defined in `lua/plugins/lang-system.lua` with schema:

```lua
lang_name = {
  filetypes = { "ft" },
  treesitter = "parser",          -- or list
  lsp = "server",                 -- lspconfig name, or list; enabled unconditionally
  formatter = "tool",             -- conform formatter
  linter = "tool",                -- nvim-lint linter
  mason = { lsp = false, formatter = false }, -- ownership booleans: false = external (brew/nix/cargo)
  config = { ... },               -- extra vim.lsp.config
  formatter_args / linter_args,   -- extra CLI arguments
  lsp_enable / formatter_enable / linter_enable = false, -- defined but not wired
}
```

## Editor Alias

The alias `e` opens neovim.
