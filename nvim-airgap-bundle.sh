#!/bin/bash
#
# Neovim Airgapped Bundle Creator
# Creates a complete, portable Neovim bundle for airgapped environments
#
# Features:
#   - Multi-architecture Neovim binaries (x86_64 + arm64)
#   - Pre-cached Neovim releases for remote-nvim.nvim
#   - All plugins, Mason tools, and Treesitter parsers
#   - Generated installer script
#   - System dependencies documentation
#
# Usage:
#   ./nvim-airgap-bundle.sh [output-directory]
#

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
MAGENTA='\033[0;35m'
NC='\033[0m'

# Configuration
NVIM_VERSION="stable"
NVIM_ARCH="x86_64"  # Target architecture (x86_64 only for Ubuntu)

# XDG directories
XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"

# Paths
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
NVIM_CONFIG="$SCRIPT_DIR/.config/nvim"
NVIM_DATA="$XDG_DATA_HOME/nvim"
NVIM_CACHE="$XDG_CACHE_HOME/nvim"

# Bundle output
TIMESTAMP=$(date +%Y%m%d-%H%M%S)
BUNDLE_NAME="nvim-airgap-bundle-$TIMESTAMP"
BUNDLE_DIR="${1:-$HOME/$BUNDLE_NAME}"
ARCHIVE_NAME="$BUNDLE_NAME.tar.gz"

print_header() {
    echo -e "${BLUE}╔══════════════════════════════════════════════════════════════════╗${NC}"
    echo -e "${BLUE}║           Neovim Airgapped Bundle Creator                        ║${NC}"
    echo -e "${BLUE}╚══════════════════════════════════════════════════════════════════╝${NC}"
    echo
}

print_step() {
    echo -e "${CYAN}[$1]${NC} $2"
}

print_substep() {
    echo -e "     ${MAGENTA}→${NC} $1"
}

print_success() {
    echo -e "     ${GREEN}✓${NC} $1"
}

print_warning() {
    echo -e "     ${YELLOW}⚠${NC} $1"
}

print_error() {
    echo -e "     ${RED}✗${NC} $1"
}

# Check prerequisites
check_prerequisites() {
    print_step "1/8" "Checking prerequisites..."

    local missing=()

    if [[ ! -d "$NVIM_CONFIG" ]]; then
        print_error "Neovim config not found at $NVIM_CONFIG"
        exit 1
    fi
    print_success "Found Neovim config"

    if [[ ! -d "$NVIM_DATA/lazy" ]]; then
        print_error "lazy.nvim plugins not found. Run setup-online.sh first."
        exit 1
    fi
    print_success "Found lazy.nvim plugins ($(ls -1 "$NVIM_DATA/lazy" | wc -l) plugins)"

    if [[ ! -d "$NVIM_DATA/mason" ]]; then
        print_warning "Mason tools not found (optional)"
    else
        print_success "Found Mason tools ($(ls -1 "$NVIM_DATA/mason/packages" 2>/dev/null | wc -l) packages)"
    fi

    for cmd in curl tar sha256sum; do
        if ! command -v $cmd &> /dev/null; then
            missing+=($cmd)
        fi
    done

    if [[ ${#missing[@]} -gt 0 ]]; then
        print_error "Missing required commands: ${missing[*]}"
        exit 1
    fi
    print_success "All required commands available"
}

# Create bundle directory structure
create_bundle_structure() {
    print_step "2/8" "Creating bundle directory structure..."

    rm -rf "$BUNDLE_DIR"
    mkdir -p "$BUNDLE_DIR"/{config,data,cache,neovim-releases,docs}
    mkdir -p "$BUNDLE_DIR/cache/remote-nvim.nvim/version_cache"

    print_success "Created $BUNDLE_DIR"
}

# Download Neovim binary (stable x86_64 Linux only)
download_neovim_binaries() {
    print_step "3/8" "Downloading Neovim binary (stable x86_64)..."

    local base_url="https://github.com/neovim/neovim/releases/download"
    local filename="nvim-linux-${NVIM_ARCH}.tar.gz"
    local url="$base_url/$NVIM_VERSION/$filename"
    local dest="$BUNDLE_DIR/neovim-releases/$NVIM_VERSION-$filename"

    print_substep "Downloading $NVIM_VERSION $NVIM_ARCH..."

    if curl -fSL --progress-bar "$url" -o "$dest" 2>/dev/null; then
        print_success "Neovim $NVIM_VERSION: $(du -h "$dest" | cut -f1)"
    else
        print_error "Failed to download Neovim binary"
        exit 1
    fi
}

# Cache Neovim for remote-nvim.nvim (stable x86_64 only)
download_remote_nvim_cache() {
    print_step "4/8" "Caching Neovim for remote-nvim.nvim..."

    local cache_dir="$BUNDLE_DIR/cache/remote-nvim.nvim/version_cache"
    local base_url="https://github.com/neovim/neovim/releases/download"
    local filename="nvim-linux-${NVIM_ARCH}.tar.gz"
    local dest_dir="$cache_dir/$NVIM_VERSION"

    mkdir -p "$dest_dir"

    print_substep "Caching $NVIM_VERSION $NVIM_ARCH for remote machines..."

    local url="$base_url/$NVIM_VERSION/$filename"
    if curl -fSL --progress-bar "$url" -o "$dest_dir/$filename" 2>/dev/null; then
        print_success "Cached: $NVIM_VERSION/$NVIM_ARCH"
    else
        print_warning "Failed to cache remote-nvim release (remote development may require manual setup)"
    fi
}

# Copy Neovim configuration
copy_config() {
    print_step "5/8" "Copying Neovim configuration..."

    cp -r "$NVIM_CONFIG" "$BUNDLE_DIR/config/nvim"
    print_success "Config copied"
}

# Copy plugins and data
copy_plugins_and_data() {
    print_step "6/8" "Copying plugins and data..."

    # Copy lazy.nvim plugins
    if [[ -d "$NVIM_DATA/lazy" ]]; then
        print_substep "Copying lazy.nvim plugins..."
        cp -r "$NVIM_DATA/lazy" "$BUNDLE_DIR/data/"
        local plugin_count=$(ls -1 "$BUNDLE_DIR/data/lazy" | wc -l)
        local plugin_size=$(du -sh "$BUNDLE_DIR/data/lazy" | cut -f1)
        print_success "$plugin_count plugins ($plugin_size)"
    fi

    # Copy Mason tools
    if [[ -d "$NVIM_DATA/mason" ]]; then
        print_substep "Copying Mason tools..."
        cp -r "$NVIM_DATA/mason" "$BUNDLE_DIR/data/"
        local mason_count=$(ls -1 "$BUNDLE_DIR/data/mason/packages" 2>/dev/null | wc -l)
        local mason_size=$(du -sh "$BUNDLE_DIR/data/mason" | cut -f1)
        print_success "$mason_count packages ($mason_size)"
    fi

    # Copy site data
    if [[ -d "$NVIM_DATA/site" ]]; then
        print_substep "Copying site data..."
        cp -r "$NVIM_DATA/site" "$BUNDLE_DIR/data/"
        print_success "Site data copied"
    fi

    # Report Treesitter parsers (they're inside the plugin)
    if [[ -d "$BUNDLE_DIR/data/lazy/nvim-treesitter/parser" ]]; then
        local parser_count=$(ls -1 "$BUNDLE_DIR/data/lazy/nvim-treesitter/parser" 2>/dev/null | wc -l)
        print_success "$parser_count Treesitter parsers included"
    fi
}

# Generate installer script
generate_installer() {
    print_step "7/8" "Generating installer script..."

    cat > "$BUNDLE_DIR/install.sh" << 'INSTALLER_SCRIPT'
#!/bin/bash
#
# Neovim Airgapped Installer
# Installs Neovim and configuration on an airgapped machine
#

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

# Paths
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"

NVIM_CONFIG="$XDG_CONFIG_HOME/nvim"
NVIM_DATA="$XDG_DATA_HOME/nvim"
NVIM_CACHE="$XDG_CACHE_HOME/nvim"

# Options
INSTALL_NVIM=false
NVIM_INSTALL_DIR="$HOME/.local/nvim"

print_header() {
    echo -e "${BLUE}╔══════════════════════════════════════════════════════════════════╗${NC}"
    echo -e "${BLUE}║              Neovim Airgapped Installer                          ║${NC}"
    echo -e "${BLUE}╚══════════════════════════════════════════════════════════════════╝${NC}"
    echo
}

print_step() {
    echo -e "${CYAN}[$1]${NC} $2"
}

print_success() {
    echo -e "     ${GREEN}✓${NC} $1"
}

print_warning() {
    echo -e "     ${YELLOW}⚠${NC} $1"
}

print_error() {
    echo -e "     ${RED}✗${NC} $1"
}

usage() {
    echo "Usage: $0 [options]"
    echo
    echo "Options:"
    echo "  --install-nvim       Install Neovim binary to ~/.local/nvim"
    echo "  --nvim-dir DIR       Install Neovim to custom directory"
    echo "  --help               Show this help message"
    echo
    echo "Examples:"
    echo "  $0                   # Install config only (Neovim must be installed)"
    echo "  $0 --install-nvim    # Install Neovim and config"
    echo
}

parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --install-nvim)
                INSTALL_NVIM=true
                shift
                ;;
            --nvim-dir)
                NVIM_INSTALL_DIR="$2"
                INSTALL_NVIM=true
                shift 2
                ;;
            --help)
                usage
                exit 0
                ;;
            *)
                echo "Unknown option: $1"
                usage
                exit 1
                ;;
        esac
    done
}

install_neovim() {
    print_step "1/5" "Installing Neovim binary..."

    local os=$(uname -s | tr '[:upper:]' '[:lower:]')
    local arch=$(uname -m)

    # Verify Linux x86_64
    if [[ "$os" != "linux" ]]; then
        print_error "This bundle only supports Linux (detected: $os)"
        exit 1
    fi

    if [[ "$arch" != "x86_64" ]]; then
        print_error "This bundle only supports x86_64 (detected: $arch)"
        exit 1
    fi

    local nvim_archive=$(ls "$SCRIPT_DIR/neovim-releases/"*"nvim-linux-x86_64.tar.gz" 2>/dev/null | head -1)

    if [[ -z "$nvim_archive" || ! -f "$nvim_archive" ]]; then
        print_error "No Neovim binary found"
        exit 1
    fi

    # Extract and install
    local tmp_dir=$(mktemp -d)
    tar xzf "$nvim_archive" -C "$tmp_dir"

    # Find extracted directory
    local extracted_dir=$(ls -d "$tmp_dir"/*/ | head -1)

    # Install to destination
    rm -rf "$NVIM_INSTALL_DIR"
    mkdir -p "$(dirname "$NVIM_INSTALL_DIR")"
    mv "$extracted_dir" "$NVIM_INSTALL_DIR"

    rm -rf "$tmp_dir"

    print_success "Installed to $NVIM_INSTALL_DIR"

    # Check PATH
    if [[ ":$PATH:" != *":$NVIM_INSTALL_DIR/bin:"* ]]; then
        print_warning "Add to your shell profile:"
        echo -e "         ${YELLOW}export PATH=\"$NVIM_INSTALL_DIR/bin:\$PATH\"${NC}"
    fi
}

backup_existing() {
    print_step "2/5" "Checking for existing installation..."

    local needs_backup=false
    local backup_dir="$HOME/nvim-backup-$(date +%Y%m%d-%H%M%S)"

    if [[ -e "$NVIM_CONFIG" && ! -L "$NVIM_CONFIG" ]]; then
        needs_backup=true
        print_warning "Existing config found at $NVIM_CONFIG"
    fi

    if [[ -d "$NVIM_DATA" ]]; then
        needs_backup=true
        print_warning "Existing data found at $NVIM_DATA"
    fi

    if $needs_backup; then
        read -p "     Backup existing installation? [Y/n] " -n 1 -r
        echo
        if [[ ! $REPLY =~ ^[Nn]$ ]]; then
            mkdir -p "$backup_dir"
            [[ -e "$NVIM_CONFIG" ]] && mv "$NVIM_CONFIG" "$backup_dir/config-nvim"
            [[ -d "$NVIM_DATA" ]] && mv "$NVIM_DATA" "$backup_dir/data-nvim"
            [[ -d "$NVIM_CACHE" ]] && mv "$NVIM_CACHE" "$backup_dir/cache-nvim"
            print_success "Backup created: $backup_dir"
        else
            print_warning "Proceeding without backup (existing files will be overwritten)"
        fi
    else
        print_success "No existing installation found"
    fi
}

install_config() {
    print_step "3/5" "Installing Neovim configuration..."

    mkdir -p "$XDG_CONFIG_HOME"
    rm -rf "$NVIM_CONFIG"
    cp -r "$SCRIPT_DIR/config/nvim" "$NVIM_CONFIG"

    print_success "Config installed to $NVIM_CONFIG"
}

install_data() {
    print_step "4/5" "Installing plugins and tools..."

    mkdir -p "$NVIM_DATA"

    # Install lazy.nvim plugins
    if [[ -d "$SCRIPT_DIR/data/lazy" ]]; then
        cp -r "$SCRIPT_DIR/data/lazy" "$NVIM_DATA/"
        local plugin_count=$(ls -1 "$NVIM_DATA/lazy" | wc -l)
        print_success "$plugin_count plugins installed"
    fi

    # Install Mason tools
    if [[ -d "$SCRIPT_DIR/data/mason" ]]; then
        cp -r "$SCRIPT_DIR/data/mason" "$NVIM_DATA/"

        # Fix hardcoded paths in Mason wrapper scripts
        # Mason generates scripts with absolute paths from the original machine
        if [[ -d "$NVIM_DATA/mason/bin" ]]; then
            for wrapper in "$NVIM_DATA/mason/bin"/*; do
                if [[ -f "$wrapper" ]]; then
                    # Replace any hardcoded data paths with the new location
                    sed -i "s|/home/[^/]*/\.local/share/nvim|$NVIM_DATA|g" "$wrapper" 2>/dev/null || true
                    sed -i "s|/root/\.local/share/nvim|$NVIM_DATA|g" "$wrapper" 2>/dev/null || true
                fi
            done
            print_success "Mason wrapper paths fixed"
        fi

        local mason_count=$(ls -1 "$NVIM_DATA/mason/packages" 2>/dev/null | wc -l)
        print_success "$mason_count Mason packages installed"
    fi

    # Install site data
    if [[ -d "$SCRIPT_DIR/data/site" ]]; then
        cp -r "$SCRIPT_DIR/data/site" "$NVIM_DATA/"
        print_success "Site data installed"
    fi

    # Create airgapped marker file
    touch "$NVIM_DATA/.airgapped"
    print_success "Airgapped marker created"
}

install_cache() {
    print_step "5/5" "Installing remote-nvim cache..."

    if [[ -d "$SCRIPT_DIR/cache/remote-nvim.nvim" ]]; then
        mkdir -p "$NVIM_CACHE"
        cp -r "$SCRIPT_DIR/cache/remote-nvim.nvim" "$NVIM_CACHE/"
        local version_count=$(ls -1 "$NVIM_CACHE/remote-nvim.nvim/version_cache" 2>/dev/null | wc -l)
        print_success "$version_count Neovim versions cached for remote development"
    else
        print_warning "No remote-nvim cache found"
    fi
}

print_summary() {
    echo
    echo -e "${BLUE}═══════════════════════════════════════════════════════════════════${NC}"
    echo -e "${GREEN}                    Installation Complete!${NC}"
    echo -e "${BLUE}═══════════════════════════════════════════════════════════════════${NC}"
    echo

    if $INSTALL_NVIM; then
        echo -e "  Neovim:      ${GREEN}$NVIM_INSTALL_DIR${NC}"
    fi
    echo -e "  Config:      ${GREEN}$NVIM_CONFIG${NC}"
    echo -e "  Data:        ${GREEN}$NVIM_DATA${NC}"
    echo -e "  Airgapped:   ${GREEN}Yes (.airgapped marker created)${NC}"

    echo
    echo -e "Run ${YELLOW}nvim${NC} to start!"
    echo
    echo -e "For remote development with remote-nvim.nvim:"
    echo -e "  ${YELLOW}<leader>rs${NC} - Start remote session"
    echo
}

main() {
    parse_args "$@"
    print_header

    if $INSTALL_NVIM; then
        install_neovim
    else
        print_step "1/5" "Skipping Neovim binary installation (use --install-nvim to install)"
        if ! command -v nvim &> /dev/null; then
            print_warning "Neovim not found in PATH"
        fi
    fi

    backup_existing
    install_config
    install_data
    install_cache
    print_summary
}

main "$@"
INSTALLER_SCRIPT

    chmod +x "$BUNDLE_DIR/install.sh"
    print_success "Installer script created"
}

# Generate documentation
generate_docs() {
    print_step "8/8" "Generating documentation..."

    # MANIFEST.txt
    cat > "$BUNDLE_DIR/MANIFEST.txt" << EOF
Neovim Airgapped Bundle
========================
Created: $(date)
Host: $(hostname)
Architecture: $(uname -m)
OS: $(uname -s) $(uname -r)

Contents:
---------
config/nvim/         - Neovim configuration
data/lazy/           - lazy.nvim plugins
data/mason/          - Mason LSP servers and tools
data/site/           - Site data
cache/remote-nvim.nvim/ - Cached Neovim releases for remote development
neovim-releases/     - Neovim binaries for installation
docs/                - Documentation

Installation:
-------------
1. Extract: tar -xzf $ARCHIVE_NAME
2. Run: ./install.sh --install-nvim

For config-only installation (Neovim already installed):
  ./install.sh

EOF
    print_success "MANIFEST.txt created"

    # System dependencies documentation
    cat > "$BUNDLE_DIR/docs/SYSTEM_DEPENDENCIES.md" << 'EOF'
# System Dependencies for Airgapped Neovim

This document lists system packages that may be required for full functionality.

## Required

These packages are required for basic Neovim operation:

- **glibc** (or musl on Alpine) - C standard library
- **libstdc++** - C++ standard library
- **git** - For lazy.nvim plugin management (local operations only)

## Recommended

These packages enhance functionality:

### For Treesitter (syntax highlighting)
- **gcc** or **clang** - C compiler (only needed if compiling new parsers)
- **nodejs** - Some parsers require node

### For Mason LSP servers
- **python3** - For Python-based tools (pyright, black, etc.)
- **npm** / **nodejs** - For JavaScript-based tools
- **go** - For Go-based tools (gopls)
- **cargo** / **rust** - For Rust-based tools

### For Clipboard
- **xclip** or **xsel** (X11)
- **wl-copy** / **wl-paste** (Wayland)

### For Telescope
- **ripgrep** (`rg`) - Fast searching
- **fd** - Fast file finding

## Installation Commands

### Debian/Ubuntu
```bash
sudo apt install git python3 nodejs npm ripgrep fd-find xclip
```

### Fedora/RHEL
```bash
sudo dnf install git python3 nodejs npm ripgrep fd-find xclip
```

### Arch Linux
```bash
sudo pacman -S git python nodejs npm ripgrep fd xclip
```

### Alpine Linux
```bash
apk add git python3 nodejs npm ripgrep fd xclip
```

## Notes

- Mason tools are pre-compiled binaries that should work on most Linux distributions
- If a Mason tool doesn't work, you may need to install its runtime (e.g., Python for pyright)
- Treesitter parsers are pre-compiled; no compiler needed unless you add new languages
EOF
    print_success "SYSTEM_DEPENDENCIES.md created"

    # Create checksums
    print_substep "Generating checksums..."
    cd "$BUNDLE_DIR"
    find . -type f ! -name "SHA256SUMS" -exec sha256sum {} \; > SHA256SUMS
    cd - > /dev/null
    print_success "SHA256SUMS created"
}

# Create compressed archive
create_archive() {
    echo
    print_step "Final" "Creating compressed archive..."

    local bundle_size=$(du -sh "$BUNDLE_DIR" | cut -f1)
    echo -e "     Bundle size: ${YELLOW}$bundle_size${NC}"

    local archive_path="$(dirname "$BUNDLE_DIR")/$ARCHIVE_NAME"

    tar -czf "$archive_path" -C "$(dirname "$BUNDLE_DIR")" "$(basename "$BUNDLE_DIR")"

    local archive_size=$(du -sh "$archive_path" | cut -f1)
    print_success "Archive created: $archive_path ($archive_size)"

    # Generate archive checksum
    sha256sum "$archive_path" > "$archive_path.sha256"
    print_success "Checksum: $archive_path.sha256"
}

# Print summary
print_summary() {
    echo
    echo -e "${BLUE}═══════════════════════════════════════════════════════════════════${NC}"
    echo -e "${GREEN}                       Bundle Complete!${NC}"
    echo -e "${BLUE}═══════════════════════════════════════════════════════════════════${NC}"
    echo
    echo -e "  Bundle directory: ${YELLOW}$BUNDLE_DIR${NC}"
    echo -e "  Archive:          ${YELLOW}$(dirname "$BUNDLE_DIR")/$ARCHIVE_NAME${NC}"
    echo
    echo -e "To install on airgapped machine:"
    echo -e "  1. Transfer ${YELLOW}$ARCHIVE_NAME${NC} to target machine"
    echo -e "  2. ${YELLOW}tar -xzf $ARCHIVE_NAME${NC}"
    echo -e "  3. ${YELLOW}cd $(basename "$BUNDLE_DIR") && ./install.sh --install-nvim${NC}"
    echo
}

# Main
main() {
    print_header
    check_prerequisites
    create_bundle_structure
    download_neovim_binaries
    download_remote_nvim_cache
    copy_config
    copy_plugins_and_data
    generate_installer
    generate_docs
    create_archive
    print_summary
}

main "$@"
