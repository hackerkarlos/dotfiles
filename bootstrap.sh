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
