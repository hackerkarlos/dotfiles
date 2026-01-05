# Dotfiles

Personal dotfiles for Arch Linux with Hyprland (Omarchy), managed with GNU Stow.

## Quick Start

```bash
# Clone and install
git clone https://github.com/karlos/dotfiles.git ~/.dotfiles
cd ~/.dotfiles
sudo pacman -S --needed - < packages/system.pkglist
yay -S --needed - < packages/omarchy-base.pkglist
stow -t ~ .
mise trust && mise install

# Common commands
omarchy-theme-select      # Switch themes
tmux-sessionizer          # Fuzzy find projects (or Ctrl+a f in tmux)
lazygit                   # Git TUI
lazydocker                # Docker TUI
btop                      # System monitor
```

## Overview

This repository contains configurations for a modern Linux development environment featuring:

- **Hyprland**: Wayland compositor with Omarchy base configuration
- **Waybar**: Customizable status bar with system monitoring
- **Neovim**: Text editor configuration (Kickstart-based with Omarchy extensions)
- **WezTerm**: GPU-accelerated terminal emulator with transparency
- **Tmux**: Terminal multiplexer with session persistence
- **Zsh**: Shell with Powerlevel10k theme and modern tools
- **Mise**: Runtime version manager (Node, Python, Go, Bun)

## System Information

- **OS**: Arch Linux
- **WM**: Hyprland (via Omarchy)
- **Display Manager**: SDDM
- **Status Bar**: Waybar
- **Theme**: Tokyo Night (Omarchy themes available: catppuccin, everforest, gruvbox, nord, rose-pine, and more)
- **Terminal**: Ghostty / WezTerm
- **Shell**: Zsh with Powerlevel10k
- **File Manager**: Nautilus
- **Editor**: Neovim (Kickstart + Omarchy configs)

## Prerequisites

### Full System Installation

This dotfiles repository includes complete package lists for an Omarchy-based Arch Linux system.

#### 1. Install System Packages

```bash
# Install base system and development tools
sudo pacman -S --needed - < packages/system.pkglist

# Install Omarchy core packages (requires yay AUR helper)
yay -S --needed - < packages/omarchy-base.pkglist
```

#### 2. Install Omarchy

If you don't have Omarchy installed yet:

```bash
# Follow the official Omarchy installation guide
# https://omarchy.com/docs/installation
```

#### 3. Install Tmux Plugin Manager

```bash
git clone https://github.com/tmux-plugins/tpm ~/.tmux/plugins/tpm
```

#### 4. Install Mise (Runtime Version Manager)

```bash
# Mise should be installed from the package list above
# Verify installation
mise --version

# Install configured runtimes
mise install
```

### Minimal Installation (Just Configs)

If you already have a working system and just want the configs:

```bash
# Core tools
sudo pacman -S stow git tmux zsh neovim fzf zoxide eza bat ripgrep fd

# Hyprland essentials
sudo pacman -S hyprland waybar hypridle hyprlock mako

# Terminal
yay -S ghostty  # or use wezterm
```

## Installation

### Quick Setup

```bash
# Clone the repository
git clone https://github.com/karlos/dotfiles.git ~/.dotfiles
cd ~/.dotfiles

# Install packages first (before stowing configs)
sudo pacman -S --needed - < packages/system.pkglist
yay -S --needed - < packages/omarchy-base.pkglist

# Symlink all configurations using stow
# Note: packages/ directory is not stowed (it's just reference)
stow -t ~ .
```

### Selective Stowing

If you want to selectively install configurations:

```bash
# Stow entire config directory (includes hypr, waybar, nvim, mise, etc.)
stow -t ~ .config

# Stow tmux config
stow -t ~ tmux

# Stow scripts
stow -t ~ .local

# Stow shell configs (places .zshrc and .wezterm.lua in ~/)
stow -t ~ .zshrc .wezterm.lua
```

**Note**: The `packages/` directory contains reference package lists and is NOT stowed. These files are used during initial installation only.

**Conflicts**: If you get conflicts with existing files, use `stow --adopt .` to adopt existing configs into your dotfiles repo, then stow will create the symlinks.

### Post-Installation

1. **Mise runtimes**: Trust and install development runtimes
   ```bash
   mise trust
   mise install
   ```
2. **Tmux plugins**: Launch tmux and press `Ctrl+a` + `I` to install plugins
3. **Powerlevel10k**: Run `p10k configure` to set up your prompt
4. **Neovim**: Launch nvim and let Lazy.nvim install plugins automatically
5. **Docker**: Add your user to the docker group: `sudo usermod -aG docker $USER`
6. **Omarchy theme**: Switch themes with `omarchy-theme-select` (currently using Tokyo Night)

## Structure

```
.
├── packages/
│   ├── omarchy-base.pkglist  # Omarchy core packages (142 packages)
│   └── system.pkglist        # Base system & development packages
├── .config/
│   ├── hypr/                 # Hyprland configuration
│   │   ├── hyprland.conf     # Main config with Omarchy sources
│   │   ├── monitors.conf     # Monitor setup
│   │   ├── input.conf        # Input devices & keyboard layout
│   │   ├── bindings.conf     # Custom keybindings
│   │   ├── envs.conf         # Environment variables
│   │   ├── looknfeel.conf    # Visual settings
│   │   └── autostart.conf    # Autostart applications
│   ├── waybar/               # Status bar configuration
│   │   ├── config.jsonc      # Waybar modules & layout
│   │   └── style.css         # Waybar styling
│   ├── nvim/                 # Neovim configuration (Kickstart-based)
│   │   ├── init.lua          # Main config entry
│   │   └── lua/              # Lua modules
│   ├── mise/                 # Runtime version manager config
│   │   └── config.toml       # Node, Python, Go, Bun versions
│   └── tmux-sessionizer/     # Tmux session manager config
├── tmux/
│   └── .tmux.conf            # Tmux configuration
├── .local/bin/
│   └── tmux-sessionizer      # Project session switcher script
├── .zshrc                    # Zsh configuration
├── .wezterm.lua              # WezTerm terminal config
└── README.md                 # This file
```

## Configuration Highlights

### Hyprland

- Based on **Omarchy** defaults with custom overrides
- Modular configuration split across multiple files
- Custom monitor, input, and keybinding configurations

### Waybar

- **Modules**: Workspaces, clock, CPU, battery, network, Bluetooth, audio
- **Keyboard layout**: Programmers Dvorak / DK switching support
- **Integration**: Omarchy menu and system commands

### Tmux

- **Prefix**: `Ctrl+a` (instead of default `Ctrl+b`)
- **Vi mode**: Enabled for copy mode
- **Plugins**:
  - TPM (Tmux Plugin Manager)
  - tmux-sensible: Sensible defaults
  - tmux-resurrect: Save/restore sessions
  - tmux-continuum: Auto-save every 15 minutes
- **Custom keybinds**:
  - `Ctrl+a f`: Launch tmux-sessionizer (fuzzy project finder)
  - `Ctrl+a D`: Open TODO.md in current directory or personal todo
  - `h/j/k/l`: Vim-like pane navigation

### Tmux-Sessionizer

Fast project switching using fzf:

- Searches configured paths for git repositories
- Creates or switches to tmux sessions per project
- Shows existing tmux sessions in the fuzzy finder
- Configurable via `~/.config/tmux-sessionizer/tmux-sessionizer.conf`

### WezTerm

- **Font**: MesloLGS Nerd Font Mono (size 20)
- **Transparency**: 90% opacity with 10px blur (macOS)
- **Custom color scheme**: Dark blue theme with cyan/purple accents
- **Minimal UI**: No tab bar, resize-only decorations

### Zsh

- **Theme**: Powerlevel10k with instant prompt
- **Tools**:
  - `zoxide`: Smarter cd replacement (aliased to `cd`)
  - `eza`: Modern ls replacement with icons
- **History**: 1000 commands with deduplication
- **Keybinds**: Arrow key history search

### Mise (Development Runtimes)

Configured in `.config/mise/config.toml`:

- **Node.js**: LTS version (24.11.1)
- **Python**: Latest (3.14.0)
- **Go**: Latest (1.25.4)
- **Bun**: Latest (1.3.2)

All runtimes auto-update to latest stable versions. Use `mise use` to pin specific versions per project.

### Notable Installed Tools

#### Development
- **lazygit**: Terminal UI for git
- **lazydocker**: Terminal UI for Docker
- **github-cli**: GitHub CLI tool
- **docker**: Container runtime with Docker Compose

#### System Monitoring
- **btop**: Resource monitor
- **dust**: Better du alternative
- **inxi**: System information tool
- **fastfetch**: System fetch tool

#### File Management
- **bat**: Better cat with syntax highlighting
- **fd**: Better find alternative
- **ripgrep**: Better grep for code search
- **tree-sitter-cli**: Parser generator for language support

#### Productivity
- **obsidian**: Note-taking app
- **typora**: Markdown editor
- **signal-desktop**: Secure messaging
- **1password**: Password manager

#### Media & Graphics
- **obs-studio**: Screen recording and streaming
- **gpu-screen-recorder**: GPU-accelerated screen recording
- **kdenlive**: Video editor
- **mpv**: Video player
- **imv**: Image viewer
- **pinta**: Image editor
- **satty**: Screenshot annotation tool

#### Omarchy-Specific Tools
- **omarchy-walker**: Application launcher
- **omarchy-nvim**: Neovim configuration
- **omarchy-chromium**: Browser integration
- **omarchy-menu**: System menu

## Usage

### Tmux Workflow

```bash
# Start tmux
tmux

# Quick project switching (Ctrl+a f)
# - Uses fzf to find projects
# - Creates session if it doesn't exist
# - Switches to existing session

# Session persistence
# Sessions auto-save every 15 minutes
# Restore last session: Ctrl+a Ctrl+r (via tmux-resurrect)
```

### Mise Development Tools

```bash
# Check installed versions
mise list

# Install specific version for current project
mise use node@20
mise use python@3.12

# Update all runtimes to latest
mise upgrade

# Install additional tools
mise use -g terraform@latest
mise use -g kubectl@latest
```

### Omarchy Features

```bash
# Switch theme (16 themes available)
omarchy-theme-select

# Launch application menu
omarchy-walker
# or press: Super + Space

# Update Omarchy
omarchy-update

# System menu (power, settings, etc.)
omarchy-menu
```

#### Available Themes
- Tokyo Night (current)
- Catppuccin / Catppuccin Latte
- Everforest
- Gruvbox
- Nord
- Rose Pine
- Kanagawa
- Osaka Jade
- Matte Black
- Ristretto
- Ethereal
- Hackerman
- Flexoki Light

### Updating

```bash
# Update system packages
yay -Syu

# Update Omarchy
omarchy-update

# Pull latest dotfiles
cd ~/.dotfiles
git pull

# Re-stow if needed (usually not required)
stow -R -t ~ .

# Update mise runtimes
mise upgrade
```

### Making Changes

1. Edit files in `~/.dotfiles/`
2. Changes are reflected immediately (configs are symlinked)
3. Commit and push changes to sync across machines

```bash
cd ~/.dotfiles
git add .
git commit -m "Update configuration"
git push
```

### Keeping Package Lists Up to Date

When you install new packages, update the package lists:

```bash
# Export current packages
pacman -Qqe > packages/current-packages.txt
yay -Qqe > packages/current-all-packages.txt

# Manually edit the appropriate .pkglist file
# Then commit the changes
```

## Customization

### Hyprland

Edit the override configs in `.config/hypr/`:
- `monitors.conf`: Display configuration
- `input.conf`: Keyboard layout, mouse settings
- `bindings.conf`: Custom keybindings
- `looknfeel.conf`: Appearance tweaks

### Keyboard Layout

Waybar shows current keyboard layout with toggle support:
- **Programmers Dvorak**: Primary layout
- **DK (Danish)**: Secondary layout
- Toggle with: Click on keyboard indicator in Waybar or use `hyprctl switchxkblayout`

Configure in `.config/hypr/input.conf`.

### Tmux-Sessionizer

Create `~/.config/tmux-sessionizer/tmux-sessionizer.conf`:

```bash
# Override default search paths
TS_SEARCH_PATHS=(~/)

# Add extra paths (with optional depth suffix)
TS_EXTRA_SEARCH_PATHS=(~/projects:3 ~/work:2)

# Set max search depth
TS_MAX_DEPTH=2
```

### Adding Custom Scripts

Place custom scripts in `.local/bin/` and they'll be automatically added to your PATH.

## Hardware Support

### Nvidia GPU
- Drivers: `nvidia-dkms`, `nvidia-utils`, `lib32-nvidia-utils`
- Open source option: `nvidia-open-dkms` (also installed)
- Wayland support configured via environment variables in Hyprland

### T2 MacBook Support
Package list includes T2 MacBook packages (commented out):
- `apple-bcm-firmware`: Broadcom WiFi firmware
- `apple-t2-audio-config`: Audio configuration
- `linux-t2`: T2-compatible kernel
- `t2fanrd`: Fan control daemon
- `tiny-dfr`: Touch Bar support

Uncomment these in `packages/system.pkglist` if using a T2 MacBook.

## Troubleshooting

### Tmux plugins not installing
```bash
# Make sure TPM is installed
git clone https://github.com/tmux-plugins/tpm ~/.tmux/plugins/tpm

# In tmux, press: Ctrl+a I (capital I)
```

### Mise runtimes not working
```bash
# Trust the config file first
mise trust

# Ensure mise is activated in your shell
echo 'eval "$(mise activate zsh)"' >> ~/.zshrc

# Reinstall runtimes
mise install
```

### Hyprland not starting
```bash
# Check logs
journalctl -xe

# Verify Omarchy installation
ls ~/.local/share/omarchy/

# Reset to default config
mv ~/.config/hypr ~/.config/hypr.backup
```

### Docker permission denied
```bash
# Add user to docker group
sudo usermod -aG docker $USER

# Logout and login again, or run:
newgrp docker
```

### 1Password CLI not working
```bash
# Sign in to 1Password
op signin

# Verify
op whoami
```

## Key Bindings Reference

### Tmux
- **Prefix**: `Ctrl+a`
- `Prefix + f`: Fuzzy find project (tmux-sessionizer)
- `Prefix + D`: Open TODO.md
- `Prefix + h/j/k/l`: Navigate panes (vim-style)
- `Prefix + -`: Switch to last window
- `Prefix + r`: Reload config
- `Prefix + I`: Install plugins (TPM)

### Hyprland (Omarchy defaults)
- **Super + Space**: Application launcher (Walker)
- **Super + Alt + Space**: Omarchy menu
- **Super + Q**: Close window
- **Super + T**: Terminal
- **Super + E**: File manager
- **Super + 1-9**: Switch workspace
- **Super + Shift + 1-9**: Move window to workspace

Customize in `.config/hypr/bindings.conf`.

## Resources

- [Omarchy Documentation](https://omarchy.com/docs)
- [Hyprland Wiki](https://wiki.hyprland.org/)
- [Mise Documentation](https://mise.jdx.dev/)
- [Tmux Documentation](https://github.com/tmux/tmux/wiki)
- [Neovim Kickstart](https://github.com/nvim-lua/kickstart.nvim)

## License

MIT
