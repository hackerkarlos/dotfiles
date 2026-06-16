-- LuaSnip is already added (with its jsregexp build) by init.lua's blink.cmp
-- block. Here we only load the VSCode-format snippets from friendly-snippets.
require('luasnip.loaders.from_vscode').lazy_load()
