-- nvim-treesitter is already added in init.lua; autotag only needs itself.
vim.pack.add { { src = 'https://github.com/windwp/nvim-ts-autotag', version = '88c1453db4ba7dd24131086fe51fdf74e587d275' } }
require('nvim-ts-autotag').setup {
  opts = {
    enable_close = true,
    enable_rename = true,
    enable_close_on_slash = false,
  },
  per_filetype = {
    ['html'] = { enable_close = false },
  },
}
