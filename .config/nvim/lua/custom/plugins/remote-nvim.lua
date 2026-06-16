-- Remote development (VS Code Remote style). nui is the only new dependency;
-- plenary + telescope are already added in init.lua.
vim.pack.add {
  { src = 'https://github.com/MunifTanjim/nui.nvim', version = '0.4.0' },
  { src = 'https://github.com/amitds1997/remote-nvim.nvim', version = 'v0.3.12' },
}

local data_dir = vim.fn.stdpath 'data'
local is_offline = vim.g.is_airgapped == true
  or vim.fn.filereadable(data_dir .. '/.airgapped') == 1
  or vim.env.NVIM_AIRGAPPED == '1'

require('remote-nvim').setup {
  offline_mode = {
    enabled = is_offline,
    no_github = is_offline,
    cache_dir = vim.fn.stdpath 'cache' .. '/remote-nvim.nvim/version_cache',
  },
  ssh_config = { ssh_config_file_paths = { '$HOME/.ssh/config' } },
  neovim_install_behavior = is_offline and 'prompt' or 'auto',
  progress_view = { type = 'popup' },
}

vim.keymap.set('n', '<leader>rs', '<cmd>RemoteStart<CR>', { desc = '[R]emote [S]tart' })
vim.keymap.set('n', '<leader>ri', '<cmd>RemoteInfo<CR>', { desc = '[R]emote [I]nfo' })
vim.keymap.set('n', '<leader>rl', '<cmd>RemoteLog<CR>', { desc = '[R]emote [L]og' })
vim.keymap.set('n', '<leader>rx', '<cmd>RemoteStop<CR>', { desc = '[R]emote E[x]it/Stop' })
