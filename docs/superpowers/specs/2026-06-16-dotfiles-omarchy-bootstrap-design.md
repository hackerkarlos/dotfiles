# Design: Omarchy Dotfiles — One-Command Bootstrap + Neovim vim.pack Migration

**Date:** 2026-06-16
**Status:** Approved (pending final spec review)
**Repo:** `~/dotfiles` (GNU Stow managed)

## Goal

Make this dotfiles repo deploy cleanly and repeatably onto other Omarchy
(Arch Linux + Hyprland) machines with a single command, and modernize the
Neovim config to the new kickstart plugin manager (`vim.pack`). The online
flow is the focus; the airgapped tooling moves to its own branch.

Success = on a fresh Omarchy machine, `./bootstrap.sh` produces a working
nvim / tmux / hyprland / waybar / mise setup with no stow conflicts, no
manual fix-ups, and is safe to re-run.

## Current state (findings from inspection)

- **Inconsistent stow layout.** Most of the repo is a flat `$HOME` mirror
  (`.config/`, `.zshrc`, `.wezterm.lua`), but `tmux/` is a classic stow
  *package* (`tmux/.tmux.conf`). The README's `stow -t ~ .` folds `tmux/`
  into a stray `~/tmux -> dotfiles/tmux` symlink (confirmed present on the
  current machine, alongside the correct `~/.tmux.conf` from a separate
  `stow tmux`).
- **Omarchy seeds conflicting files.** `~/.config/hypr` is a real directory;
  the repo's files are symlinked *inside* it. Omarchy ships its own starter
  files there on a fresh install, so a naive `stow` will conflict. Omarchy's
  model: read-only defaults live in `~/.local/share/omarchy/default/`, and
  `~/.config/hypr/*` are user override files sourced *after* them.
- **`.zshrc` is dead config.** Current login shell is **bash**; zsh and
  Powerlevel10k are **not installed**; `/opt/homebrew` (referenced by the
  `.zshrc`) does not exist. The file is macOS carry-over that never ran on
  Omarchy. Omarchy's default bash already provides eza/zoxide/mise.
- **Two mechanisms manage nvim.** `setup-online.sh` symlinks nvim with
  absolute `ln -s` (not stow) and bootstraps lazy.nvim.
- **Secrets in `~/.bashrc`.** Plaintext `TELEGRAM_BOT_TOKEN`,
  `OPENROUTER_API_KEY`, `VERCEL_TOKEN`. `~/.bashrc` is **not** tracked
  (good) and must never become tracked as-is.
- **Minor cruft.** `.config/hypr/hyprlock.conf.bak.1764698167` is committed;
  README says clone to `~/.dotfiles` but repo is `~/dotfiles`;
  `lazy-lock.json` is git-tracked yet also listed in `.gitignore`.
- **Neovim 0.12.2** is installed → `vim.pack` is available natively.

## Decisions (from brainstorming)

| Decision | Choice |
|---|---|
| Setup experience | One-command idempotent `bootstrap.sh` |
| Stow layout | Home-mirror (single package), `stow --no-folding -t ~ .` |
| Omarchy conflicts | Backup-then-stow (move real conflicts to timestamped backup) |
| Per-machine config | `monitors.conf` gitignored + tracked `.example`, seeded if absent |
| Shell | Embrace bash (Omarchy default); no zsh/p10k, no `chsh` |
| Secrets | 1Password `op` primary (`secrets.env.tmpl` w/ `op://` refs → `op inject`); plaintext `.example` fallback; output gitignored, sourced from `~/.bashrc` |
| Airgap | Move to a separate `airgapped` branch; remove from master |
| nvim plugins | Migrate lazy.nvim → `vim.pack`; **pin plugins to exact tags/commits** for reproducibility |
| `setup-online.sh` | Folded into `bootstrap.sh` (single entry point) |
| bootstrap modes | `--dry-run` (preview) and `--check` (health-check), plus default full run |
| Delivery | One coordinated design doc; Part A + Part B, two phases |

---

## PART A — Dotfiles structure + one-command bootstrap

### A1. Repo layout — home-mirror, one stow package

- Move `tmux/.tmux.conf` → `.tmux.conf` (repo root). Delete the now-empty
  `tmux/` directory. This eliminates the stray `~/tmux` symlink.
- Delete tracked cruft: `.config/hypr/hyprlock.conf.bak.1764698167`.
  Also remove the stray `~/tmux` symlink on the current machine.
- Remove `.zshrc` from master. Preserve retrievability via git history;
  optionally a `legacy-zsh` branch.
- Remove `.wezterm.lua`.
- Add `docs` **and `bootstrap.sh`** to `.stow-local-ignore` so they are never
  stowed into `~` (they are repo-only, like `README.md` and `packages`).
  Without this, `stow --no-folding -t ~ .` creates a stray `~/bootstrap.sh`
  symlink — the same bug class as `~/tmux`. Confirm `setup-online.sh` and
  `nvim-airgap-bundle.sh` are *removed* from master (not merely unignored).
- Validate the layout with `stow -n -v --no-folding -t ~ .` (dry run) and grep
  the simulated output: nothing should land directly in `~` except
  `.tmux.conf`; everything else must be inside `.config/` or `.local/`.
- Result: the whole repo is one consistent `$HOME`-mirroring tree stowable
  with a single command.

### A2. `bootstrap.sh` — idempotent entry point

A single script at repo root, safe to re-run. Structured as small functions
with clear logging. Steps:

1. **Preflight:** confirm Arch/Omarchy (`pacman` present, `~/.local/share/omarchy`
   exists); resolve `SCRIPT_DIR` so it works regardless of clone location.
2. **Packages:** `sudo pacman -S --needed - < packages/system.pkglist` and
   `yay -S --needed - < packages/omarchy-base.pkglist` (skip gracefully if a
   list is missing; warn if `yay` absent).
3. **Backup-then-stow** (A3).
4. **Per-machine monitors** (A4).
5. **Secrets scaffold** (A5).
6. **Post-install:** tmux TPM + plugins; `mise trust && mise install`;
   Neovim headless provisioning (B5).
7. **Summary:** report what was linked, backups created, and any manual
   follow-ups (e.g., "edit ~/.config/hypr/monitors.conf for this display",
   "populate ~/.config/secrets.env").

Idempotency rules: never overwrite a correct existing symlink; only back up
*real* conflicting files; guard every append with a marker check.

**Modes (flags):**
- `--dry-run` — print every action (packages to install, files to back up,
  symlinks to create, secrets to materialize) **without** changing anything.
  Wraps `stow -n -v` and skips all mutating steps. For previewing on a fresh
  box before committing.
- `--check` — health-check an already-provisioned machine: verify expected
  symlinks resolve into the repo, required tools are present (nvim, tmux,
  mise, stow, op), `monitors.conf`/`secrets.env` exist, and no stray
  top-level symlinks remain. Read-only; exits non-zero on problems.
- default (no flag) — full bootstrap as described above.

### A3. Omarchy coexistence — backup-then-stow with `--no-folding`

- Before stowing, detect target paths that are real files/dirs (not already
  the correct symlink) and would collide. Move each into
  `~/.dotfiles-backup-<timestamp>/` preserving relative structure.
- Also clear **stale/foreign symlinks** from prior setup methods that would
  conflict with `--no-folding`: the absolute `~/.config/nvim ->
  /home/.../dotfiles/.config/nvim` link created by the old `setup-online.sh`,
  and the stray `~/tmux`. Remove these (they point into the repo, so no data
  loss) so stow can recreate proper relative links. Fresh machines won't have
  them; already-provisioned machines need this for an idempotent re-run.
- Run `stow --no-folding -t ~ .` so stow always creates per-file symlinks
  inside existing dirs (`~/.config/hypr`, `~/.config/waybar`) instead of
  trying to replace whole directories. Matches Omarchy's `source =` layering.
- Re-runs use `stow -R --no-folding -t ~ .` (restow) which is a no-op when
  links are already correct.

### A4. Per-machine `monitors.conf`

- Rename tracked `.config/hypr/monitors.conf` → `.config/hypr/monitors.conf.example`
  with generic, commented content.
- Add `/.config/hypr/monitors.conf` to `.gitignore`.
- Bootstrap copies `.example` → `monitors.conf` only if the real file is
  absent, so each machine keeps its own display config and nothing is
  clobbered across machines.
- `hyprland.conf` already sources `~/.config/hypr/monitors.conf`; unchanged.

### A5. Shell = bash + secrets hygiene

- No zsh/p10k install, no `chsh`. Omarchy's default bash already provides
  eza/zoxide/mise via `~/.local/share/omarchy/default/bash/`.
- `~/.bashrc` stays **machine-local and untracked**.
- **Secrets via 1Password (`op`) as primary** — leverages the already-installed
  `1password-cli`, so secrets sync across machines:
  - Track `.config/secrets.env.tmpl` containing only `op://vault/item/field`
    *references* (no real values — safe to commit), e.g.
    `export OPENROUTER_API_KEY="op://Private/OpenRouter/credential"`.
  - Bootstrap (primary): if `op` is present and signed in, run
    `op inject -i ~/.config/secrets.env.tmpl -o ~/.config/secrets.env`
    to materialize real values into the gitignored output.
  - Bootstrap (fallback, offline / no `op`): copy the tracked plaintext
    placeholder `.config/secrets.env.example` → `~/.config/secrets.env` for
    the user to fill in by hand.
  - Gitignore `/.config/secrets.env` (the materialized real-secret file).
  - Bootstrap: ensure `~/.bashrc` sources it, appending an idempotent,
    marker-guarded block:
    ```bash
    # >>> dotfiles secrets >>>
    [ -f "$HOME/.config/secrets.env" ] && source "$HOME/.config/secrets.env"
    # <<< dotfiles secrets <<<
    ```
- Bootstrap warns (does not auto-edit) if it detects raw tokens inline in
  `~/.bashrc`, pointing the user to move them into 1Password / `secrets.env`.
- **Out of scope / user action:** rotating the three currently-exposed tokens
  and storing them in 1Password. Called out in README and bootstrap summary.

### A6. Airgap → `airgapped` branch

- Create branch `airgapped` containing `nvim-airgap-bundle.sh` and the
  airgap README sections.
- Remove `nvim-airgap-bundle.sh` and airgap docs from master.

### A7. README rewrite

- Correct clone path and quick-start to the single `./bootstrap.sh`.
- Document the new layout, the monitors-per-machine workflow, the secrets
  pattern, and a one-line pointer to the `airgapped` branch.

---

## PART B — Neovim: lazy.nvim → vim.pack

Target pattern (from current upstream kickstart.nvim): a `gh(repo)` helper,
`vim.pack.add { ... }` followed by inline `require('x').setup{}`, modular
files still loaded via `require 'kickstart.plugins.X'` / `require 'custom.plugins'`,
version pinning via the `version` field, build steps via a `PackChanged`
autocmd. No lazy-loading layer. (We pin exact versions rather than ranges —
see B4.)

### B1. Rewrite `init.lua` plugin management

- Remove the lazy.nvim bootstrap block (`init.lua:229-242`) and replace the
  `require('lazy').setup({ ... })` call (from ~`:255`) with `vim.pack.add` +
  inline setup, following upstream kickstart's current `init.lua`.
- All non-plugin content (options, keymaps, autocmds, LSP/blink config) is
  preserved; only the plugin-management mechanism changes.

### B2. Convert modular plugin files

- Refresh the 6 stock `lua/kickstart/plugins/*.lua`
  (`autopairs`, `debug`, `gitsigns`, `indent_line`, `lint`, `neo-tree`) from
  upstream's vim.pack versions.
- Convert the 9 `lua/custom/plugins/*.lua` (`harpoon`, `lazygit`, `luaSnip`,
  `snippets`, `colors`, `auto-tags`, `webicons`, `remote-nvim`, `init`) from
  lazy spec tables to `vim.pack.add` + setup. `custom/plugins/init.lua`
  becomes the aggregator that requires the sibling modules (instead of
  returning a lazy import table).

### B3. Treesitter / Mason

- Treesitter: `nvim-treesitter` on `version = 'main'` with
  `require('nvim-treesitter').install(parsers)` (kickstart's new approach).
- Mason + mason-tool-installer: unchanged setup, driven by `vim.pack.add`.

### B4. Lockfile / pinning (decision: pin exact)

- Delete `.config/nvim/lazy-lock.json`; remove its `.gitignore` line
  (resolving the contradiction).
- **Pin for reproducibility.** `lazy-lock.json` pinned *exact commits*, so
  every machine got byte-identical plugins; `vim.pack`'s `vim.version.range`
  alone *floats* within the range. To keep the "identical setup across
  machines" guarantee, **pin each plugin to an exact tag or commit** via the
  `version` field (e.g. `version = 'v2.3.0'`, or a commit SHA for plugins
  without stable tags). Treesitter stays on `version = 'main'` (its required
  channel) — note this one parser set is the deliberate exception to exact
  pinning.
- Document the update workflow: bump the pinned `version`, run
  `:lua vim.pack.update()`, commit the change. This becomes the repo's
  lockfile-equivalent (versions live in the Lua source, tracked in git).

### B5. Bootstrap nvim step (replaces `setup-online.sh`)

- Fold the nvim provisioning into `bootstrap.sh`: a headless run that
  triggers `vim.pack` install on startup, then treesitter install and Mason
  tool install, then quits. No lazy.nvim clone, no `Lazy! sync`.
- Delete `setup-online.sh` from master (logic now lives in `bootstrap.sh`).

---

## Verification / success criteria

1. **Clean deploy:** on a throwaway home dir or VM, `./bootstrap.sh`
   completes with no stow conflicts; `~/.config/hypr`, `~/.config/waybar`,
   `~/.config/nvim`, `~/.tmux.conf`, `~/.local/bin/tmux-sessionizer` resolve
   to repo files; **no stray top-level symlinks** (`~/tmux`, `~/bootstrap.sh`);
   `~/.config/hypr/monitors.conf` seeded from the example.
2. **Neovim:** `nvim --headless` cold start installs all plugins, Mason
   tools, and treesitter parsers with zero errors; opening representative
   filetypes attaches LSP + treesitter.
3. **tmux:** launches with TPM plugins installed.
4. **mise:** `mise install` provisions node/python/go/bun.
5. **Secrets:** with `op` signed in, `~/.config/secrets.env` is materialized
   from `secrets.env.tmpl`; without `op`, the plaintext `.example` fallback is
   placed. Either way it's sourced by `~/.bashrc` and nothing secret is tracked
   by git (only the `.tmpl` with `op://` refs and the placeholder `.example`).
6. **Idempotent:** a second `./bootstrap.sh` run makes no destructive changes
   and reports "already configured".
7. **Modes:** `./bootstrap.sh --dry-run` prints planned actions and changes
   nothing (verifiable via `git status` + symlink check); `./bootstrap.sh
   --check` exits 0 on a fully provisioned machine and non-zero when a symlink
   or required tool is missing.
8. **nvim reproducibility:** plugin `version` fields are exact tags/commits
   (except treesitter `main`); two clean installs yield identical plugin
   revisions.

## Out of scope

- Airgapped/offline provisioning (lives on `airgapped` branch).
- zsh / Powerlevel10k.
- macOS support.
- Migrating the user's existing inline `~/.bashrc` secrets automatically
  (bootstrap warns; user moves + rotates them).

## Risks & notes

- **vim.pack has no lazy-loading.** Any `event`/`ft`/`cmd` triggers in custom
  specs are dropped; those plugins load eagerly. Acceptable for a
  kickstart-sized config; monitor startup time.
- **Omarchy `hyprland.conf` drift.** The tracked `hyprland.conf` pins the
  current Omarchy `source =` list; if Omarchy changes its default sourcing,
  the tracked copy may need a refresh. Low frequency, easy to spot.
- **Exposed tokens.** Treat the three tokens in `~/.bashrc` as compromised;
  rotate regardless of this work.
