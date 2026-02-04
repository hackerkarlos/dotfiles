-- remote-nvim.nvim: Remote development like VS Code Remote
-- Runs a headless Neovim on remote machines with full config/LSP support
--
-- In airgapped mode, this plugin uses pre-cached Neovim releases
-- instead of downloading from GitHub

return {
  'amitds1997/remote-nvim.nvim',
  version = '*',
  dependencies = {
    'nvim-lua/plenary.nvim',
    'MunifTanjim/nui.nvim',
    'nvim-telescope/telescope.nvim',
  },
  config = function()
    -- Detect airgapped mode via marker file or environment variable
    local data_dir = vim.fn.stdpath('data')
    local is_offline = vim.fn.filereadable(data_dir .. '/.airgapped') == 1
      or vim.env.NVIM_AIRGAPPED == '1'

    require('remote-nvim').setup({
      -- Offline mode configuration
      offline_mode = {
        -- Enable offline mode when airgapped
        enabled = is_offline,
        -- Don't try to reach GitHub API
        no_github = is_offline,
        -- Use pre-cached Neovim releases for remote machines
        cache_dir = vim.fn.stdpath('cache') .. '/remote-nvim.nvim/version_cache',
      },
      -- SSH configuration
      ssh_config = {
        -- Use system SSH config
        ssh_config_file_paths = { '$HOME/.ssh/config' },
      },
      -- Remote Neovim configuration
      neovim_install_behavior = is_offline and 'prompt' or 'auto',
      -- Progress view configuration
      progress_view = {
        type = 'popup',
      },
    })

    -- Keymaps for remote development
    vim.keymap.set('n', '<leader>rs', '<cmd>RemoteStart<CR>', { desc = '[R]emote [S]tart' })
    vim.keymap.set('n', '<leader>ri', '<cmd>RemoteInfo<CR>', { desc = '[R]emote [I]nfo' })
    vim.keymap.set('n', '<leader>rl', '<cmd>RemoteLog<CR>', { desc = '[R]emote [L]og' })
    vim.keymap.set('n', '<leader>rx', '<cmd>RemoteStop<CR>', { desc = '[R]emote E[x]it/Stop' })
  end,
}
