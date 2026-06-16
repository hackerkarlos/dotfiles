-- Tokyonight is owned here (removed from init.lua).
vim.pack.add { { src = 'https://github.com/folke/tokyonight.nvim', version = 'v4.14.1' } }

require('tokyonight').setup {
  style = 'storm',
  transparent = true,
  terminal_colors = true,
  styles = {
    comments = { italic = false },
    keywords = { italic = false },
  },
  on_highlights = function(hl, c)
    hl['@lsp.type.parameter'] = { fg = c.orange }
    hl['@lsp.type.variable'] = { fg = c.fg }
  end,
}
vim.cmd.colorscheme 'tokyonight'
