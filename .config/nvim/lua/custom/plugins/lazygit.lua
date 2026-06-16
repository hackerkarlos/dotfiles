-- plenary is already added by telescope in init.lua; lazygit only needs itself.
vim.pack.add { { src = 'https://github.com/kdheepak/lazygit.nvim' } }
vim.keymap.set('n', '<leader>lg', '<cmd>LazyGit<cr>', { desc = 'Open lazy git' })
