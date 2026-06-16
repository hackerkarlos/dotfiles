-- Aggregator for custom plugins. Each module adds its plugin via vim.pack and
-- configures it inline. Order matters only where one depends on another.
require 'custom.plugins.webicons'
require 'custom.plugins.colors'
require 'custom.plugins.snippets'
require 'custom.plugins.luaSnip'
require 'custom.plugins.harpoon'
require 'custom.plugins.lazygit'
require 'custom.plugins.auto-tags'
require 'custom.plugins.remote-nvim'
