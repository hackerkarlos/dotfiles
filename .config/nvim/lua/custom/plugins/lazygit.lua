-- plenary is already added by telescope in init.lua; lazygit only needs itself.
vim.pack.add { { src = 'https://github.com/kdheepak/lazygit.nvim', version = 'a04ad0dbc725134edbee3a5eea29290976695357' } }
vim.keymap.set('n', '<leader>lg', '<cmd>LazyGit<cr>', { desc = 'Open lazy git' })
