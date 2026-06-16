-- Add indentation guides even on blank lines

-- Enable `lukas-reineke/indent-blankline.nvim`
-- See `:help ibl`
vim.pack.add { { src = 'https://github.com/lukas-reineke/indent-blankline.nvim', version = 'v3.9.1' } }
require('ibl').setup {}
