# Omarchy Dotfiles Bootstrap + Neovim vim.pack Migration — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make this dotfiles repo deploy onto any Omarchy machine with one idempotent `./bootstrap.sh`, and migrate the Neovim config from lazy.nvim to the built-in `vim.pack` manager.

**Architecture:** A single home-mirror GNU Stow tree deployed with `stow --no-folding`, fronted by `bootstrap.sh` (packages → backup-then-stow → per-machine monitors → 1Password-backed secrets → tmux/mise/nvim provisioning), with `--dry-run`/`--check` modes. Neovim is rebased onto upstream kickstart's `vim.pack` `init.lua` with the user's deltas re-applied and 9 custom plugin files converted, plugins pinned to exact versions.

**Tech Stack:** Bash, GNU Stow, pacman/yay, mise, tmux/TPM, 1Password CLI (`op`), Neovim 0.12.2 `vim.pack`, kickstart.nvim.

**Spec:** `docs/superpowers/specs/2026-06-16-dotfiles-omarchy-bootstrap-design.md`

**Branch:** `omarchy-bootstrap` (already created).

**Testing note (read first):** This is a shell + dotfiles project with no test framework, and the user opted out of CI/shellcheck. "Tests" here are concrete verification commands with expected output (syntax checks via `bash -n`, `stow -n` dry-runs, symlink/`readlink` assertions, and `--dry-run`/`--check` runs). Each task ends with a verification step and a commit. Run destructive verifications (real stow, real bootstrap) only where the step says so — they mutate `$HOME` on the current machine, which is acceptable because every change is reversible (symlinks into the repo + timestamped backups).

---

## Phase 1 — Repo structure (Part A)

### Task 1: Preserve airgap tooling on its own branch

**Files:**
- Branch: create `airgapped` from `master`
- Delete (on `omarchy-bootstrap`): `nvim-airgap-bundle.sh`

- [ ] **Step 1: Create the airgapped branch from master (snapshots current airgap script)**

Run:
```bash
git branch airgapped master
git branch --list airgapped
```
Expected: `airgapped` listed. (We branch from `master` so the airgap bundle script + its README sections stay intact there; `master` still has `nvim-airgap-bundle.sh`.)

- [ ] **Step 2: Remove the airgap bundle script from the working branch**

Run:
```bash
git rm nvim-airgap-bundle.sh
```
Expected: `rm 'nvim-airgap-bundle.sh'`. (`setup-online.sh` is removed later in Task 12 once its logic lives in `bootstrap.sh`.)

- [ ] **Step 3: Commit**

```bash
git commit -m "chore: move airgap bundle to airgapped branch"
```

---

### Task 2: Restructure to a single home-mirror stow tree

**Files:**
- Move: `tmux/.tmux.conf` → `.tmux.conf`; remove empty `tmux/`
- Delete: `.config/hypr/hyprlock.conf.bak.1764698167`, `.zshrc`, `.wezterm.lua`
- Modify: `.stow-local-ignore`

- [ ] **Step 1: Move the tmux config to the repo root (fixes the `~/tmux` fold bug)**

Run:
```bash
git mv tmux/.tmux.conf .tmux.conf
rmdir tmux 2>/dev/null || true
```
Expected: `.tmux.conf` now at repo root; `tmux/` gone.

- [ ] **Step 2: Delete tracked cruft and dead/removed configs**

Run:
```bash
git rm .config/hypr/hyprlock.conf.bak.1764698167 .zshrc .wezterm.lua
```
Expected: three files removed. (`.zshrc` is macOS carry-over; `.wezterm.lua` removal was confirmed by the user. Both remain retrievable in git history.)

- [ ] **Step 3: Update `.stow-local-ignore` so repo-only files never get stowed**

Replace the entire contents of `.stow-local-ignore` with:
```
# GNU Stow ignore patterns
# These files/directories will not be stowed

# Documentation
README\.md
docs

# Bootstrap / scripts (repo-only, run directly)
bootstrap\.sh

# Package lists (reference only)
packages

# Git files
\.git
\.gitignore
\.gitmodules

# Editor files
\.vscode
\.idea
.*~$
\.swp$
\.swo$
^\.stow-local-ignore$
```

- [ ] **Step 4: Verify the stow tree links only the intended top-level entries**

Run:
```bash
stow -n -v --no-folding -t "$HOME" . 2>&1 | sort -u
```
Expected: simulated `LINK:` lines only under `.config/...`, `.local/...`, and `.tmux.conf`. **No** line creating `~/bootstrap.sh`, `~/docs`, `~/tmux`, `~/README.md`, or `~/packages`. (There may be pre-existing conflict warnings for files Omarchy seeded — those are handled by `bootstrap.sh` later, not here. You are only checking *what would be linked*.)

- [ ] **Step 5: Commit**

```bash
git add -A
git commit -m "refactor: single home-mirror stow tree; drop cruft, zshrc, wezterm"
```

---

### Task 3: Per-machine monitors via example + gitignore

**Files:**
- Rename: `.config/hypr/monitors.conf` → `.config/hypr/monitors.conf.example`
- Modify: `.gitignore`

- [ ] **Step 1: Turn the tracked monitors config into a generic example**

Run:
```bash
git mv .config/hypr/monitors.conf .config/hypr/monitors.conf.example
```

Then replace the contents of `.config/hypr/monitors.conf.example` with a generic, commented template:
```
# Per-machine monitor config. Copy is auto-created by bootstrap.sh as
# ~/.config/hypr/monitors.conf (gitignored) — edit THAT file per machine.
# List outputs/resolutions:  hyprctl monitors
# Format: monitor = [port], resolution, position, scale

# Default: auto-detect single display at native resolution, scale 1.
monitor = , preferred, auto, 1

# --- Examples (uncomment + adapt per machine) ---
# Retina/2x panel (e.g. 13" 2.8K, 27" 5K):
# env = GDK_SCALE,2
# monitor = , 2880x1920@120, auto, 2

# 27"/32" 4K with fractional scale:
# env = GDK_SCALE,1.75
# monitor = , preferred, auto, 1.666667

# External display example:
# monitor = DP-1, 3840x2160@60, 0x0, 1.5
```

- [ ] **Step 2: Gitignore the real (per-machine) monitors file**

Add these lines to `.gitignore` (under the "Personal/local configs" section):
```
# Per-machine Hyprland display config (seeded from monitors.conf.example)
/.config/hypr/monitors.conf
```

- [ ] **Step 3: Verify hyprland.conf still sources the right path**

Run:
```bash
grep -n 'monitors.conf' .config/hypr/hyprland.conf
```
Expected: `source = ~/.config/hypr/monitors.conf` (unchanged — it points at the real per-machine file, which bootstrap will create).

- [ ] **Step 4: Commit**

```bash
git add -A
git commit -m "feat: per-machine monitors.conf (example tracked, real gitignored)"
```

---

### Task 4: 1Password-backed secrets scaffolding

**Files:**
- Create: `.config/secrets.env.tmpl`
- Create: `.config/secrets.env.example`
- Modify: `.gitignore`

- [ ] **Step 1: Create the 1Password template (committed — contains only `op://` references)**

Create `.config/secrets.env.tmpl`:
```bash
# 1Password secret template. Materialized by bootstrap.sh via:
#   op inject -i ~/.config/secrets.env.tmpl -o ~/.config/secrets.env
# Replace the op:// references below with your real item paths
# (Vault/Item/field). NO real secrets go in this file — it is committed.
export OPENROUTER_API_KEY="op://Private/OpenRouter/credential"
export VERCEL_TOKEN="op://Private/Vercel/credential"
export TELEGRAM_BOT_TOKEN="op://Private/Telegram Bot/credential"
```

- [ ] **Step 2: Create the plaintext fallback example (committed — placeholders only)**

Create `.config/secrets.env.example`:
```bash
# Offline fallback. If 1Password CLI (op) is unavailable, bootstrap.sh copies
# this to ~/.config/secrets.env for you to fill in by hand. Never commit the
# filled-in copy (it is gitignored).
export OPENROUTER_API_KEY=""
export VERCEL_TOKEN=""
export TELEGRAM_BOT_TOKEN=""
```

- [ ] **Step 3: Gitignore the materialized real-secrets file**

Add to `.gitignore`:
```
# Materialized real secrets (from op inject or the example fallback)
/.config/secrets.env
```

- [ ] **Step 4: Verify the template is valid `op` syntax and tracked files contain no real secrets**

Run:
```bash
grep -RInE 'sk-or-v1|vcp_|[0-9]{8,}:[A-Za-z0-9_-]{30,}' .config/secrets.env.tmpl .config/secrets.env.example || echo "CLEAN: no real secrets in tracked files"
```
Expected: `CLEAN: no real secrets in tracked files`.

- [ ] **Step 5: Commit**

```bash
git add -A
git commit -m "feat: 1Password secrets template + plaintext fallback example"
```

---

## Phase 2 — Neovim lazy.nvim → vim.pack (Part B)

> Reference: current upstream kickstart `init.lua` is already `vim.pack`-based. The user's plugin section is ~stock kickstart, so we rebase on upstream and re-apply specific deltas, then convert the 9 custom files. Neovim is 0.12.2 (vim.pack present).

### Task 5: Fetch upstream kickstart references

**Files:**
- Create (scratch, not committed): `/tmp/kickstart-ref/`

- [ ] **Step 1: Clone the upstream reference at a known commit**

Run:
```bash
rm -rf /tmp/kickstart-ref
git clone --depth 1 https://github.com/nvim-lua/kickstart.nvim /tmp/kickstart-ref
( cd /tmp/kickstart-ref && git rev-parse HEAD )
```
Expected: clone succeeds; record the HEAD SHA in the commit message of Task 11 for provenance.

- [ ] **Step 2: Confirm it is vim.pack-based (sanity check the reference)**

Run:
```bash
grep -n 'vim.pack.add' /tmp/kickstart-ref/init.lua | head
grep -n "require 'custom.plugins'" /tmp/kickstart-ref/init.lua
```
Expected: multiple `vim.pack.add` hits and a commented `-- require 'custom.plugins'` line near the end. If `vim.pack.add` is absent, STOP — upstream may have changed; re-evaluate the plan before continuing.

---

### Task 6: Rebase `init.lua` onto upstream vim.pack, re-applying user deltas

**Files:**
- Modify: `.config/nvim/init.lua` (replace with upstream + deltas)
- Reference: `/tmp/kickstart-ref/init.lua`

- [ ] **Step 1: Replace init.lua with the upstream vim.pack version**

Run:
```bash
cp /tmp/kickstart-ref/init.lua .config/nvim/init.lua
```

- [ ] **Step 2: Re-apply the user's option deltas**

In `.config/nvim/init.lua`, apply exactly these changes to the options block (everything else stays as upstream):

| Setting | Change to |
|---|---|
| `vim.g.have_nerd_font` | `= true` |
| `vim.o.relativenumber` | add/uncomment `vim.o.relativenumber = true` |
| `vim.o.tabstop` | add `vim.o.tabstop = 4` |
| `vim.o.shiftwidth` | add `vim.o.shiftwidth = 4` |
| `vim.o.splitbelow` | `= false` |
| `vim.o.list` | `= false` |
| `vim.opt.listchars` | `= { trail = '·', nbsp = '␣' }` (drop the `tab` entry) |

Also add, immediately after the `vim.g.maplocalleader` lines, the airgapped flag the custom remote-nvim plugin reads:
```lua
-- Airgapped mode flag (read by custom/plugins/remote-nvim.lua). Online machines
-- have no marker file, so this is false; the airgap workflow lives on the
-- `airgapped` branch.
vim.g.is_airgapped = vim.fn.filereadable(vim.fn.stdpath 'data' .. '/.airgapped') == 1
  or vim.env.NVIM_AIRGAPPED == '1'
```

- [ ] **Step 3: Enable the same kickstart modules + custom plugins the user had**

Near the end of `init.lua`, change the commented module block to match the user's prior selection (enable indent_line, lint, autopairs, neo-tree, gitsigns, and custom.plugins; leave debug commented):
```lua
-- require 'kickstart.plugins.debug'
require 'kickstart.plugins.indent_line'
require 'kickstart.plugins.lint'
require 'kickstart.plugins.autopairs'
require 'kickstart.plugins.neo-tree'
require 'kickstart.plugins.gitsigns'
require 'custom.plugins'
```
Note: this is `require 'custom.plugins'` (vim.pack style), NOT the old lazy `{ import = 'custom.plugins' }`.

- [ ] **Step 4: Remove upstream's tokyonight block (the colorscheme is owned by custom/colors.lua)**

In `.config/nvim/init.lua`, delete the entire tokyonight plugin block (the `vim.pack.add { ... tokyonight ... }` + its `require('tokyonight').setup` + `vim.cmd.colorscheme 'tokyonight-night'`). Tokyonight is added and configured exclusively in `custom/plugins/colors.lua` (Task 7) to preserve the user's storm/transparent theme. Leave a one-line comment in its place:
```lua
-- Colorscheme (tokyonight) is configured in lua/custom/plugins/colors.lua
```

- [ ] **Step 5: Syntax-check the new init.lua**

Run:
```bash
nvim --headless -c "luafile .config/nvim/init.lua" -c "qa" 2>&1 | head -20 || true
nvim --headless +"lua print('lua ok')" +qa 2>&1 | tail -3
```
Expected: no Lua syntax errors printed (plugin-not-found runtime errors are fine at this stage; we only care that the file parses). If you see `unexpected symbol`/`'=' expected`, fix the edited lines.

- [ ] **Step 6: Commit**

```bash
git add .config/nvim/init.lua
git commit -m "feat(nvim): rebase init.lua on upstream vim.pack + user deltas"
```

---

### Task 7: Convert the 9 custom plugin files to vim.pack

**Files:**
- Modify: `.config/nvim/lua/custom/plugins/{init,colors,harpoon,lazygit,luaSnip,snippets,webicons,auto-tags,remote-nvim}.lua`

> Conversion rules (apply to every file):
> - lazy spec table → `vim.pack.add { { src = 'https://github.com/OWNER/REPO' } }` then call `require('mod').setup(...)` inline.
> - lazy `keys = {...}` / `cmd = {...}` (lazy-loading) → register the keymaps directly with `vim.keymap.set` (vim.pack has no lazy-loading; the plugin is always loaded).
> - lazy `build = '...'` → a `PackChanged` autocmd that runs the build command.
> - **Dedup:** do NOT re-add a plugin already added by `init.lua`. Specifically `nvim-lua/plenary.nvim` (added by telescope) and `L3MON4D3/LuaSnip` (added by the blink.cmp block) are already present — reference them, don't re-add.
> - **Pinning** is applied in Task 8; for now use plain `src` entries.

- [ ] **Step 1: `init.lua` — aggregator that requires the sibling modules**

Replace `.config/nvim/lua/custom/plugins/init.lua` with:
```lua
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
```

- [ ] **Step 2: `colors.lua` — tokyonight (storm, transparent)**

Replace `.config/nvim/lua/custom/plugins/colors.lua` with:
```lua
-- Tokyonight is owned here (removed from init.lua).
vim.pack.add { { src = 'https://github.com/folke/tokyonight.nvim' } }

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
```

- [ ] **Step 3: `webicons.lua`**

Replace `.config/nvim/lua/custom/plugins/webicons.lua` with:
```lua
vim.pack.add { { src = 'https://github.com/nvim-tree/nvim-web-devicons' } }
require('nvim-web-devicons').setup {}
```

- [ ] **Step 4: `snippets.lua` — friendly-snippets (no setup needed)**

Replace `.config/nvim/lua/custom/plugins/snippets.lua` with:
```lua
-- Snippet collection consumed by LuaSnip's from_vscode loader (see luaSnip.lua).
vim.pack.add { { src = 'https://github.com/rafamadriz/friendly-snippets' } }
```

- [ ] **Step 5: `luaSnip.lua` — load friendly-snippets (LuaSnip itself comes from init.lua's blink block)**

Replace `.config/nvim/lua/custom/plugins/luaSnip.lua` with:
```lua
-- LuaSnip is already added (with its jsregexp build) by init.lua's blink.cmp
-- block. Here we only load the VSCode-format snippets from friendly-snippets.
require('luasnip.loaders.from_vscode').lazy_load()
```
Note: if a `grep -n LuaSnip .config/nvim/init.lua` shows LuaSnip is **not** added by the blink block in the current upstream, then add it here instead:
`vim.pack.add { { src = 'https://github.com/L3MON4D3/LuaSnip', version = vim.version.range '2.*' } }` plus a PackChanged build (see Task 8 pattern). Verify before assuming.

- [ ] **Step 6: `harpoon.lua` — setup + keymaps (was lazy `keys`)**

Replace `.config/nvim/lua/custom/plugins/harpoon.lua` with:
```lua
vim.pack.add { { src = 'https://github.com/ThePrimeagen/harpoon', version = 'harpoon2' } }

local harpoon = require 'harpoon'
harpoon:setup { settings = { save_on_toggle = true } }

vim.keymap.set('n', '<leader>H', function() harpoon:list():add() end, { desc = 'Harpoon File' })
vim.keymap.set('n', '<leader>h', function() harpoon.ui:toggle_quick_menu(harpoon:list()) end, { desc = 'Harpoon Quick Menu' })
for i = 1, 5 do
  vim.keymap.set('n', '<leader>' .. i, function() harpoon:list():select(i) end, { desc = 'Harpoon to File ' .. i })
end
```
Note: the old `menu.width = nvim_win_get_width(0) - 4` opt is dropped — it read window width at config time, which is fragile under eager loading; harpoon's default menu width is used.

- [ ] **Step 7: `lazygit.lua` — add + keymap (was lazy `cmd`/`keys`)**

Replace `.config/nvim/lua/custom/plugins/lazygit.lua` with:
```lua
-- plenary is already added by telescope in init.lua; lazygit only needs itself.
vim.pack.add { { src = 'https://github.com/kdheepak/lazygit.nvim' } }
vim.keymap.set('n', '<leader>lg', '<cmd>LazyGit<cr>', { desc = 'Open lazy git' })
```

- [ ] **Step 8: `auto-tags.lua` — nvim-ts-autotag**

Replace `.config/nvim/lua/custom/plugins/auto-tags.lua` with:
```lua
-- nvim-treesitter is already added in init.lua; autotag only needs itself.
vim.pack.add { { src = 'https://github.com/windwp/nvim-ts-autotag' } }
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
```

- [ ] **Step 9: `remote-nvim.lua` — add + setup + keymaps**

Replace `.config/nvim/lua/custom/plugins/remote-nvim.lua` with:
```lua
-- Remote development (VS Code Remote style). nui is the only new dependency;
-- plenary + telescope are already added in init.lua.
vim.pack.add {
  { src = 'https://github.com/MunifTanjim/nui.nvim' },
  { src = 'https://github.com/amitds1997/remote-nvim.nvim' },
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
```

- [ ] **Step 10: Refresh the 6 stock kickstart plugin modules from upstream**

Run:
```bash
for f in autopairs debug gitsigns indent_line lint neo-tree; do
  cp "/tmp/kickstart-ref/lua/kickstart/plugins/$f.lua" ".config/nvim/lua/kickstart/plugins/$f.lua"
done
git diff --stat .config/nvim/lua/kickstart/plugins/
```
Expected: the 6 files updated to their vim.pack versions. (These were never user-customized.)

- [ ] **Step 11: Commit**

```bash
git add .config/nvim/lua/custom/plugins .config/nvim/lua/kickstart/plugins
git commit -m "feat(nvim): convert custom + kickstart plugins to vim.pack"
```

---

### Task 8: Pin every plugin to an exact version; drop the lazy lockfile

**Files:**
- Modify: every file containing `vim.pack.add` (`.config/nvim/init.lua` + `.config/nvim/lua/**`)
- Delete: `.config/nvim/lazy-lock.json`
- Modify: `.gitignore`

> Goal (spec B4): identical plugin revisions on every machine. `vim.version.range` floats — we pin exact tags/commits. Exception: `nvim-treesitter` stays on `version = 'main'` (its required channel).

- [ ] **Step 1: List every plugin `src` to pin**

Run:
```bash
grep -RhoE "src = 'https://github.com/[^']+'" .config/nvim | sort -u
```
Expected: the full set of plugin URLs (telescope, blink.cmp, lspconfig, mason, which-key, todo-comments, mini, tokyonight, harpoon, lazygit, friendly-snippets, nvim-web-devicons, nvim-ts-autotag, remote-nvim, nui, plenary, LuaSnip, nvim-treesitter, …).

- [ ] **Step 2: Resolve the latest stable tag (or pinned commit) for each plugin**

For each URL from Step 1, run:
```bash
git ls-remote --tags --refs --sort=-v:refname <URL> | head -1
```
- If a semver tag is returned, pin it: `version = 'vX.Y.Z'`.
- If no tags exist (returns nothing), pin the current branch commit:
  ```bash
  git ls-remote <URL> HEAD          # or the relevant branch, e.g. harpoon2
  ```
  and use `version = '<full-sha>'`.
- **Exceptions:** `nvim-treesitter` keeps `version = 'main'`. `harpoon` tracks the `harpoon2` branch — pin the current `harpoon2` commit SHA: `git ls-remote https://github.com/ThePrimeagen/harpoon harpoon2`.

Record each resolved version inline as you edit. Example edit shape:
```lua
vim.pack.add { { src = 'https://github.com/folke/tokyonight.nvim', version = 'v4.12.0' } }
```

- [ ] **Step 3: Apply the pins**

Edit each `vim.pack.add` entry across `init.lua` and `lua/**` to include the resolved `version` field from Step 2. Keep `nvim-treesitter` on `'main'`. For LuaSnip (in init.lua's blink block), replace `vim.version.range '2.*'` with the exact `v2.x` tag resolved in Step 2.

- [ ] **Step 4: Delete the lazy lockfile and its contradictory gitignore line**

Run:
```bash
git rm --cached .config/nvim/lazy-lock.json 2>/dev/null || true
rm -f .config/nvim/lazy-lock.json
```
Then remove this line from `.gitignore`:
```
.config/nvim/lazy-lock.json
```

**Note (discovered during verification):** Neovim's `vim.pack` itself writes a
generated `nvim-pack-lock.json` into the config dir on launch (machine-local
state recording resolved revs). We do **not** track it — it regenerates every
launch (churn) and the exact pins in the Lua source are the source of truth.
Gitignore it instead: add `/.config/nvim/nvim-pack-lock.json` to `.gitignore`.
On a properly stowed machine it lands in the real `~/.config/nvim` dir, outside
the repo; it only leaks into the repo while `~/.config/nvim` is still a whole-dir
symlink (pre-bootstrap state).

- [ ] **Step 5: Verify no floating ranges remain (except treesitter)**

Run:
```bash
grep -RnE "vim.version.range" .config/nvim || echo "OK: no floating ranges"
grep -RnE "version = 'main'" .config/nvim
```
Expected: `OK: no floating ranges` (or only intended ones), and exactly the `nvim-treesitter` `'main'` line.

- [ ] **Step 6: Commit**

```bash
git add -A
git commit -m "feat(nvim): pin plugins to exact versions; remove lazy-lock.json"
```

---

### Task 9: Full Neovim install verification (destructive on this machine)

**Files:** none (runtime verification)

- [ ] **Step 1: Remove the old lazy.nvim data + the stale absolute config symlink, then point nvim at the repo config**

Run:
```bash
# back up current nvim state
mv ~/.local/share/nvim ~/.local/share/nvim.pre-vimpack.$(date +%s) 2>/dev/null || true
mv ~/.local/state/nvim ~/.local/state/nvim.pre-vimpack.$(date +%s) 2>/dev/null || true
# the old absolute symlink from setup-online.sh
[ -L ~/.config/nvim ] && rm ~/.config/nvim
# stow the repo config (relative symlink)
stow -R --no-folding -t "$HOME" .
readlink ~/.config/nvim/init.lua
```
Expected: `~/.config/nvim/init.lua` resolves into the repo (a relative `../../dotfiles/.config/nvim/init.lua`-style link).

- [ ] **Step 2: Cold-start headless to install plugins via vim.pack**

Run:
```bash
nvim --headless +qa 2>&1 | tail -30
```
Expected: vim.pack downloads all pinned plugins; process exits. Re-run once more — second run should be near-instant with no downloads.

- [ ] **Step 3: Install treesitter parsers and Mason tools headless**

Run:
```bash
nvim --headless +"lua require('nvim-treesitter').install({'lua','bash','python','javascript','typescript','json','markdown'}):wait(300000)" +qa 2>&1 | tail -20
nvim --headless +"MasonToolsInstall" +"sleep 60" +qa 2>&1 | tail -20
```
Expected: parsers compile; Mason installs the `ensure_installed` tools. (Adjust the parser list to match what your filetypes need; this is the provisioning the bootstrap will run.)

- [ ] **Step 4: Verify a real edit session attaches LSP + treesitter + theme**

Run:
```bash
nvim --headless +"e .config/nvim/init.lua" +"lua vim.defer_fn(function() print('ts='..tostring(vim.treesitter.highlighter.active[vim.api.nvim_get_current_buf()] ~= nil)); print('scheme='..(vim.g.colors_name or 'none')); vim.cmd('qa') end, 2000)" 2>&1 | tail -5
```
Expected: prints `scheme=tokyonight` (theme applied from custom/colors.lua) and no Lua errors. Open `nvim` interactively once to confirm harpoon/lazygit keymaps and no startup errors (`:messages`, `:checkhealth`).

- [ ] **Step 5: No commit** (runtime-only). If Step 4 surfaced config bugs, fix the relevant Task 6/7/8 file and re-commit there.

---

## Phase 3 — bootstrap.sh (Part A)

### Task 10: Write `bootstrap.sh`

**Files:**
- Create: `bootstrap.sh` (repo root, executable)

- [ ] **Step 1: Create `bootstrap.sh` with the complete content below**

```bash
#!/usr/bin/env bash
# bootstrap.sh — idempotent Omarchy dotfiles bootstrap.
# Usage: ./bootstrap.sh [--dry-run | --check | -h]
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TIMESTAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP_DIR="$HOME/.dotfiles-backup-$TIMESTAMP"
DRY_RUN=false
MODE="run"   # run | check

# ---- logging ----
c_blue=$'\033[0;34m'; c_green=$'\033[0;32m'; c_yellow=$'\033[1;33m'
c_red=$'\033[0;31m'; c_nc=$'\033[0m'
log()  { printf '%s==>%s %s\n' "$c_blue" "$c_nc" "$*"; }
ok()   { printf '  %s✓%s %s\n' "$c_green" "$c_nc" "$*"; }
warn() { printf '  %s⚠%s %s\n' "$c_yellow" "$c_nc" "$*"; }
err()  { printf '  %s✗%s %s\n' "$c_red" "$c_nc" "$*" >&2; }
# run CMD... — echoes in dry-run, executes otherwise
run()  { if $DRY_RUN; then printf '  [dry-run] %s\n' "$*"; else "$@"; fi; }

usage() {
  cat <<EOF
bootstrap.sh — deploy these dotfiles on an Omarchy machine.

  (no args)    full bootstrap (packages, stow, monitors, secrets, tmux, mise, nvim)
  --dry-run    print every action without changing anything
  --check      health-check an existing install (read-only); non-zero on problems
  -h, --help   this help
EOF
}

# ---- args ----
parse_args() {
  while [ $# -gt 0 ]; do
    case "$1" in
      --dry-run) DRY_RUN=true ;;
      --check)   MODE="check" ;;
      -h|--help) usage; exit 0 ;;
      *) err "unknown arg: $1"; usage; exit 2 ;;
    esac
    shift
  done
}

# ---- preflight ----
preflight() {
  log "Preflight"
  command -v pacman >/dev/null || { err "pacman not found — this is not an Arch/Omarchy system"; exit 1; }
  command -v stow   >/dev/null || { err "stow not found — install it: sudo pacman -S stow"; exit 1; }
  [ -d "$HOME/.local/share/omarchy" ] || warn "~/.local/share/omarchy not found — continuing, but this looks non-Omarchy"
  ok "running from $SCRIPT_DIR"
}

# ---- packages ----
install_packages() {
  log "Packages"
  local sys="$SCRIPT_DIR/packages/system.pkglist"
  local omo="$SCRIPT_DIR/packages/omarchy-base.pkglist"
  if [ -f "$sys" ]; then run sudo pacman -S --needed --noconfirm - < "$sys" || warn "pacman step had issues"; else warn "missing $sys"; fi
  if [ -f "$omo" ]; then
    if command -v yay >/dev/null; then run yay -S --needed --noconfirm - < "$omo" || warn "yay step had issues"
    else warn "yay not installed — skipping AUR packages ($omo)"; fi
  else warn "missing $omo"; fi
}

# ---- stow ----
clean_stale_symlinks() {
  # absolute ~/.config/nvim link from the old setup-online.sh
  if [ -L "$HOME/.config/nvim" ]; then
    case "$(readlink "$HOME/.config/nvim")" in
      "$SCRIPT_DIR"/*) log "Removing stale absolute ~/.config/nvim symlink"; run rm "$HOME/.config/nvim" ;;
    esac
  fi
  # stray ~/tmux from old `stow .`
  if [ -L "$HOME/tmux" ]; then log "Removing stray ~/tmux symlink"; run rm "$HOME/tmux"; fi
  # dangling ~/.wezterm.lua after wezterm removal
  if [ -L "$HOME/.wezterm.lua" ] && [ ! -e "$HOME/.wezterm.lua" ]; then log "Removing dangling ~/.wezterm.lua"; run rm "$HOME/.wezterm.lua"; fi
}

backup_conflicts() {
  log "Backing up conflicting real files (if any) to $BACKUP_DIR"
  local rel target found=false
  while IFS= read -r rel; do
    rel="${rel#./}"
    target="$HOME/$rel"
    if [ -e "$target" ] && [ ! -L "$target" ]; then
      found=true
      warn "conflict: $target"
      run mkdir -p "$(dirname "$BACKUP_DIR/$rel")"
      run mv "$target" "$BACKUP_DIR/$rel"
    fi
  done < <(cd "$SCRIPT_DIR" && {
    find .config .local -type f
    # root-level dotfiles stow will link; skip the dot-prefixed meta that
    # .stow-local-ignore excludes (non-dotfiles like README/packages don't match).
    for rf in .[!.]*; do
      case "$rf" in .git|.gitignore|.gitmodules|.stow-local-ignore|.vscode|.idea) continue ;; esac
      [ -f "$rf" ] && printf '%s\n' "$rf"
    done
  })
  $found || ok "no conflicting real files"
}

stow_dotfiles() {
  log "Stowing dotfiles"
  # Run from the repo dir so stow treats the home-mirror tree as the package
  # (the form the README documents); a subshell keeps the cwd change local.
  if $DRY_RUN; then
    # In dry-run, conflicting files were only *simulated* as backed-up/removed,
    # so stow -n still reports them as conflicts. Tolerate its non-zero exit
    # (|| true) so the dry-run finishes instead of aborting under `set -e`.
    ( cd "$SCRIPT_DIR" && stow -n -v -R --no-folding -t "$HOME" . ) || true
    warn "(dry-run) any stow conflicts above are expected — a real run backs up/removes them first"
  else
    ( cd "$SCRIPT_DIR" && stow -R --no-folding -t "$HOME" . )
  fi
  ok "stow complete"
}

# ---- per-machine monitors ----
seed_monitors() {
  log "Per-machine monitors.conf"
  local ex="$HOME/.config/hypr/monitors.conf.example" real="$HOME/.config/hypr/monitors.conf"
  if [ -e "$real" ]; then ok "monitors.conf already exists (left untouched)"; return; fi
  if [ -e "$ex" ]; then run cp -L "$ex" "$real"; warn "seeded monitors.conf from example — edit it for this display"; else warn "no monitors.conf.example found"; fi
}

# ---- secrets ----
setup_secrets() {
  log "Secrets"
  local tmpl="$HOME/.config/secrets.env.tmpl" example="$HOME/.config/secrets.env.example" out="$HOME/.config/secrets.env"
  if [ ! -e "$out" ]; then
    if command -v op >/dev/null 2>&1 && op whoami >/dev/null 2>&1 && [ -e "$tmpl" ]; then
      run op inject -i "$tmpl" -o "$out"; ok "materialized secrets.env via 1Password"
    elif [ -e "$example" ]; then
      run cp -L "$example" "$out"; warn "no 1Password session — copied placeholder secrets.env; fill it in"
    else warn "no secrets template/example found"; fi
    # only chmod if the file was actually created (avoids set -e abort when neither op nor example exists)
    [ -e "$out" ] && run chmod 600 "$out"
  else ok "secrets.env already exists (left untouched)"; fi
  ensure_bashrc_sources_secrets
  if grep -qE '(OPENROUTER_API_KEY|VERCEL_TOKEN|TELEGRAM_BOT_TOKEN)=' "$HOME/.bashrc" 2>/dev/null \
     && ! grep -qF 'secrets.env' "$HOME/.bashrc" 2>/dev/null; then
    warn "raw tokens look present in ~/.bashrc — move them into 1Password/secrets.env and ROTATE them"
  fi
}

ensure_bashrc_sources_secrets() {
  local marker="# >>> dotfiles secrets >>>"
  grep -qF "$marker" "$HOME/.bashrc" 2>/dev/null && { ok "~/.bashrc already sources secrets"; return; }
  if $DRY_RUN; then printf '  [dry-run] append secrets source block to ~/.bashrc\n'; return; fi
  cat >> "$HOME/.bashrc" <<'EOF'

# >>> dotfiles secrets >>>
[ -f "$HOME/.config/secrets.env" ] && source "$HOME/.config/secrets.env"
# <<< dotfiles secrets <<<
EOF
  ok "added secrets source block to ~/.bashrc"
}

# ---- post-install ----
setup_tmux() {
  log "tmux (TPM + plugins)"
  local tpm="$HOME/.tmux/plugins/tpm"
  if [ ! -d "$tpm" ]; then run git clone https://github.com/tmux-plugins/tpm "$tpm"; else ok "TPM present"; fi
  if [ -x "$tpm/bin/install_plugins" ]; then run "$tpm/bin/install_plugins"; fi
}

setup_mise() {
  log "mise runtimes"
  command -v mise >/dev/null || { warn "mise not installed — skipping"; return; }
  run mise trust "$HOME/.config/mise/config.toml"
  run mise install
}

provision_nvim() {
  log "Neovim (vim.pack + treesitter + Mason)"
  command -v nvim >/dev/null || { warn "nvim not installed — skipping"; return; }
  run nvim --headless +qa
  run nvim --headless +"lua pcall(function() require('nvim-treesitter').install({'lua','bash','python','javascript','typescript','json','markdown'}):wait(300000) end)" +qa
  run nvim --headless +"silent! MasonToolsInstall" +"sleep 60" +qa
  ok "nvim provisioned"
}

# ---- check mode ----
do_check() {
  log "Health check"
  local fail=0
  _link() { if [ -L "$1" ] && [ -e "$1" ]; then ok "link ok: $1"; else err "missing/broken link: $1"; fail=1; fi; }
  _cmd()  { if command -v "$1" >/dev/null; then ok "tool: $1"; else err "missing tool: $1"; fail=1; fi; }
  _nolink(){ if [ -L "$1" ]; then err "stray symlink present: $1"; fail=1; else ok "no stray: $1"; fi; }
  _link "$HOME/.config/nvim/init.lua"
  _link "$HOME/.config/hypr/hyprland.conf"
  _link "$HOME/.config/waybar/config.jsonc"
  _link "$HOME/.tmux.conf"
  _link "$HOME/.local/bin/tmux-sessionizer"
  [ -e "$HOME/.config/hypr/monitors.conf" ] && ok "monitors.conf present" || { err "monitors.conf missing"; fail=1; }
  [ -e "$HOME/.config/secrets.env" ] && ok "secrets.env present" || warn "secrets.env missing (run without --check)"
  grep -qF '# >>> dotfiles secrets >>>' "$HOME/.bashrc" 2>/dev/null && ok "~/.bashrc sources secrets" || warn "~/.bashrc not sourcing secrets.env"
  _cmd nvim; _cmd tmux; _cmd mise; _cmd stow
  command -v op >/dev/null && ok "tool: op" || warn "op (1Password CLI) not installed — secrets fall back to plaintext"
  _nolink "$HOME/tmux"; _nolink "$HOME/bootstrap.sh"
  [ "$fail" -eq 0 ] && { log "Health check passed"; exit 0; } || { err "Health check found problems"; exit 1; }
}

# ---- summary ----
summary() {
  log "Done"
  echo "  • Backups (if any): $BACKUP_DIR"
  echo "  • Edit display:     ~/.config/hypr/monitors.conf"
  echo "  • Secrets:          ~/.config/secrets.env  (store real values in 1Password; rotate any leaked tokens)"
  echo "  • New shell:        open a new terminal so ~/.bashrc re-sources"
}

main() {
  parse_args "$@"
  if [ "$MODE" = "check" ]; then do_check; fi
  preflight
  install_packages
  clean_stale_symlinks
  backup_conflicts
  stow_dotfiles
  seed_monitors
  setup_secrets
  setup_tmux
  setup_mise
  provision_nvim
  summary
}

main "$@"
```

- [ ] **Step 2: Make it executable and syntax-check**

Run:
```bash
chmod +x bootstrap.sh
bash -n bootstrap.sh && echo "SYNTAX OK"
```
Expected: `SYNTAX OK`.

- [ ] **Step 3: Commit**

```bash
git add bootstrap.sh
git commit -m "feat: idempotent bootstrap.sh (--dry-run/--check)"
```

---

### Task 11: Verify bootstrap modes

**Files:** none (runtime verification)

- [ ] **Step 1: Dry-run changes nothing**

Run:
```bash
git stash list >/tmp/pre 2>&1; SNAP=$(git rev-parse HEAD)
./bootstrap.sh --dry-run 2>&1 | tee /tmp/dryrun.log | tail -40
git status --porcelain   # working tree unchanged
```
Expected: the log shows `[dry-run]` lines for package/stow/secrets/etc.; `git status` shows no new changes from the dry-run itself.

- [ ] **Step 2: Real run is idempotent**

Run:
```bash
./bootstrap.sh 2>&1 | tail -40
./bootstrap.sh 2>&1 | tail -40   # second run
```
Expected: second run reports "already exists/present" for monitors, secrets, TPM, nvim (no re-downloads), and creates no new `~/.dotfiles-backup-*` with files in it.

- [ ] **Step 3: Check mode passes and catches a stray**

Run:
```bash
./bootstrap.sh --check; echo "exit=$?"
ln -s /tmp ~/tmux; ./bootstrap.sh --check; echo "exit=$?"; rm ~/tmux
```
Expected: first `exit=0`; second run prints `stray symlink present: ~/tmux` and `exit=1`.

- [ ] **Step 4: No commit** (runtime-only). Fix `bootstrap.sh` (Task 10) and re-commit there if anything fails.

---

### Task 12: Remove the now-redundant `setup-online.sh`

**Files:**
- Delete: `setup-online.sh`

- [ ] **Step 1: Confirm its logic is fully covered by bootstrap.sh, then remove**

Run:
```bash
git rm setup-online.sh
```
Expected: removed. (Neovim install/symlink/plugin-sync now live in `bootstrap.sh` `provision_nvim` + `stow_dotfiles`.)

- [ ] **Step 2: Commit**

```bash
git commit -m "chore: remove setup-online.sh (folded into bootstrap.sh)"
```

---

## Phase 4 — Docs + final verification

### Task 13: Rewrite the README for the new flow

**Files:**
- Modify: `README.md`

- [ ] **Step 1: Replace the Quick Start + Installation sections**

Replace the top of `README.md` (the title through the end of the "Installation" section) with:
```markdown
# Dotfiles

Personal dotfiles for Omarchy (Arch Linux + Hyprland), managed with GNU Stow
and a single idempotent bootstrap script.

## Quick Start (new Omarchy machine)

```bash
git clone https://github.com/hackerkarlos/dotfiles.git ~/dotfiles
cd ~/dotfiles
./bootstrap.sh            # packages, stow, monitors, secrets, tmux, mise, nvim
```

`bootstrap.sh` is safe to re-run. Useful modes:

```bash
./bootstrap.sh --dry-run   # preview every action, change nothing
./bootstrap.sh --check     # health-check an existing install
```

After it finishes:
- Edit `~/.config/hypr/monitors.conf` for this machine's display (seeded from the example).
- Secrets: store real values in 1Password; bootstrap materializes `~/.config/secrets.env`
  via `op inject`. Without 1Password it copies a placeholder to fill in by hand.
  **Rotate any tokens that were ever committed or pasted in plaintext.**
- Open a new terminal so `~/.bashrc` re-sources.

## What gets configured

Hyprland + Waybar (layered over Omarchy defaults), Neovim (kickstart + `vim.pack`,
pinned plugins), tmux (+ TPM), mise runtimes, and bash (Omarchy default shell).

## Layout

Home-mirror Stow tree: the repo mirrors `$HOME`. `bootstrap.sh` runs
`stow --no-folding -t ~ .`, backing up any real files Omarchy seeded into
`~/.dotfiles-backup-<timestamp>/` first. Repo-only paths (`README.md`, `docs/`,
`packages/`, `bootstrap.sh`) are excluded via `.stow-local-ignore`.

Per-machine files are gitignored and seeded from a tracked `*.example`/`*.tmpl`:
`~/.config/hypr/monitors.conf` and `~/.config/secrets.env`.

## Airgapped / offline

Offline Neovim provisioning lives on the **`airgapped`** branch
(`git checkout airgapped`).
```

- [ ] **Step 2: Delete the stale airgap + zsh + `~/.dotfiles` sections from the rest of README**

Run:
```bash
grep -nE 'airgap|\.dotfiles|zsh|p10k|Powerlevel|wezterm|setup-online' README.md
```
Then remove or correct each remaining stale reference (old clone path `~/.dotfiles`, zsh/Powerlevel10k instructions, `nvim-airgap-bundle.sh`/`setup-online.sh` mentions). Keep the still-accurate sections (keybindings, mise, Omarchy themes, troubleshooting) but ensure they don't reference removed files.

- [ ] **Step 3: Verify no dangling references remain**

Run:
```bash
grep -nE 'setup-online\.sh|nvim-airgap-bundle\.sh|~/\.dotfiles|lazy-lock|lazy\.nvim' README.md || echo "README CLEAN"
```
Expected: `README CLEAN`.

- [ ] **Step 4: Commit**

```bash
git add README.md
git commit -m "docs: rewrite README for bootstrap.sh + vim.pack flow"
```

---

### Task 14: End-to-end verification against the spec

**Files:** none (acceptance)

- [ ] **Step 1: Stow tree is clean (spec verification #1)**

Run:
```bash
stow -n -v --no-folding -t "$HOME" . 2>&1 | grep -E 'bootstrap.sh|/tmux$|/docs|README|packages' && echo "BAD: stray target" || echo "OK: no stray top-level targets"
readlink ~/.tmux.conf; readlink ~/.config/nvim/init.lua
[ -L ~/tmux ] && echo "BAD: ~/tmux exists" || echo "OK: no ~/tmux"
```
Expected: `OK: no stray top-level targets`, both `readlink`s resolve into the repo, `OK: no ~/tmux`.

- [ ] **Step 2: Full check mode green (spec verification #2–#6)**

Run:
```bash
./bootstrap.sh --check; echo "exit=$?"
```
Expected: all links/tools OK, `exit=0`.

- [ ] **Step 3: nvim reproducibility (spec verification #8)**

Run:
```bash
grep -RnE "vim.version.range|version = '\\*'" .config/nvim || echo "OK: all plugins pinned exactly (except treesitter main)"
```
Expected: `OK: all plugins pinned exactly...` (treesitter `main` is the only allowed exception).

- [ ] **Step 4: Secrets hygiene (spec verification #5)**

Run:
```bash
git ls-files | grep secrets        # only .tmpl and .example tracked
git grep -nE 'sk-or-v1|vcp_|[0-9]{8,}:[A-Za-z0-9_-]{30,}' -- . ':!docs/**' && echo "BAD: secret in repo" || echo "OK: no secrets tracked"
```
Expected: only `.config/secrets.env.tmpl` and `.config/secrets.env.example` listed; `OK: no secrets tracked`.

- [ ] **Step 5: Final branch state**

Run:
```bash
git log --oneline master..omarchy-bootstrap
git status
```
Expected: a clean tree and the full task commit series. Ready to merge `omarchy-bootstrap` → `master` (see superpowers:finishing-a-development-branch).

---

## Self-review notes (coverage map)

- Spec A1 (layout) → Tasks 2, 8 (lockfile/gitignore), 10 (stow-ignore enforced in `bootstrap.sh`).
- Spec A2 (bootstrap + modes) → Tasks 10, 11.
- Spec A3 (backup-then-stow, stale symlinks, `--no-folding`) → Task 10 (`clean_stale_symlinks`, `backup_conflicts`, `stow_dotfiles`).
- Spec A4 (per-machine monitors) → Tasks 3, 10 (`seed_monitors`).
- Spec A5 (bash + 1Password secrets) → Tasks 4, 10 (`setup_secrets`, `ensure_bashrc_sources_secrets`).
- Spec A6 (airgap branch) → Task 1.
- Spec A7 (README) → Task 13.
- Spec B1 (init.lua) → Task 6. B2 (modular files) → Task 7. B3 (treesitter/Mason) → Tasks 6/9/10. B4 (pin exact, drop lockfile) → Task 8. B5 (bootstrap nvim step, retire setup-online) → Tasks 10 (`provision_nvim`), 12.
- Verification criteria #1–#8 → Tasks 9, 11, 14.
