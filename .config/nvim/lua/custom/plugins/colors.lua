function ColorMyPencils(color)
  color = color or 'rose-pine'
  vim.cmd.colorscheme(color)
end

return {
  {
    'folke/tokyonight.nvim',
    priority = 1000,
    config = function()
      require('tokyonight').setup {
        style = 'storm',
        transparent = true,
        terminal_colors = true,
        styles = {
          comments = { italic = false },
          keywords = { italic = false },
        },
        on_highlights = function(hl, c)
          -- fix semantic tokens
          hl['@lsp.type.parameter'] = { fg = c.orange }
          hl['@lsp.type.variable'] = { fg = c.fg }
        end,
      }
      vim.cmd.colorscheme 'tokyonight'
    end,
  },
}
