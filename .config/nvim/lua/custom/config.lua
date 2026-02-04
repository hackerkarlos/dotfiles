-- Custom Configuration for Airgapped Neovim
-- Edit this file to easily add new LSP servers, Treesitter parsers, and Mason tools
--
-- After editing this file:
--   ONLINE:    Run ./setup-online.sh to install new items
--   AIRGAPPED: Items must be pre-installed before bundling

local M = {}

--------------------------------------------------------------------------------
-- LSP SERVERS
-- Add language servers here. They will be auto-installed via Mason.
-- See available servers: https://github.com/mason-org/mason-lspconfig.nvim#available-lsp-servers
--------------------------------------------------------------------------------
M.lsp_servers = {
  -- Lua
  'lua_ls',

  -- Python
  'pyright',

  -- JavaScript/TypeScript
  'ts_ls',

  -- Go
  'gopls',

  -- Rust (uncomment to enable)
  -- 'rust_analyzer',

  -- C/C++ (uncomment to enable)
  -- 'clangd',

  -- JSON
  'jsonls',

  -- YAML
  -- 'yamlls',

  -- Docker
  -- 'dockerls',

  -- Bash
  -- 'bashls',

  -- HTML/CSS
  -- 'html',
  -- 'cssls',

  -- Ansible
  'ansiblels',

  -- PostgreSQL
  'postgres_lsp',
}

--------------------------------------------------------------------------------
-- MASON TOOLS (formatters, linters, etc.)
-- Add additional tools here that aren't LSP servers.
-- See available tools: https://mason-registry.dev/registry/list
--------------------------------------------------------------------------------
M.mason_tools = {
  -- Lua
  'stylua',

  -- Python
  'black',
  'isort',
  'pylint',

  -- JavaScript/TypeScript
  'prettierd',
  -- 'eslint_d',

  -- Rust
  'rustfmt',

  -- Shell
  'shfmt',

  -- YAML/JSON
  'yamllint',
  'jsonlint',

  -- Ansible
  'ansible-lint',

  -- Nginx
  'nginx-config-formatter',
}

--------------------------------------------------------------------------------
-- TREESITTER PARSERS
-- Add language parsers for syntax highlighting and code analysis.
-- See available parsers: :TSInstallInfo
--------------------------------------------------------------------------------
M.treesitter_parsers = {
  -- Core
  'bash',
  'c',
  'lua',
  'luadoc',
  'vim',
  'vimdoc',
  'query',
  'regex',

  -- Markup
  'markdown',
  'markdown_inline',
  'html',
  'xml',
  'json',
  'jsonc',
  'yaml',
  'toml',

  -- Web
  'javascript',
  'typescript',
  'tsx',
  'jsdoc',
  'css',

  -- Systems
  'python',
  'go',
  'rust',

  -- Git
  'diff',
  'gitignore',

  -- Config
  'dockerfile',
  'ssh_config',
  'tmux',
}

--------------------------------------------------------------------------------
-- ADDITIONAL PLUGINS
-- Add plugin specs here for extra functionality.
-- These will be loaded by lazy.nvim.
--------------------------------------------------------------------------------
M.extra_plugins = {
  -- Example: Add a new plugin
  -- {
  --   'username/plugin-name',
  --   config = function()
  --     require('plugin-name').setup({})
  --   end,
  -- },
}

return M
