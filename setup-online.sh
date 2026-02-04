#!/bin/bash
#
# Neovim Online Setup Script
# Sets up Neovim with all plugins, LSP servers, and tools on an online machine
#
# Usage:
#   git clone <your-dotfiles-repo>
#   cd dotfiles
#   ./setup-online.sh
#

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

# XDG directories
XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"

# Paths
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
NVIM_CONFIG_SRC="$SCRIPT_DIR/.config/nvim"
NVIM_CONFIG_DEST="$XDG_CONFIG_HOME/nvim"
NVIM_DATA="$XDG_DATA_HOME/nvim"

# Neovim version to install (stable)
NVIM_VERSION="stable"

print_header() {
    echo -e "${BLUE}╔════════════════════════════════════════════════════════════╗${NC}"
    echo -e "${BLUE}║              Neovim Online Setup Script                    ║${NC}"
    echo -e "${BLUE}╚════════════════════════════════════════════════════════════╝${NC}"
    echo
}

print_step() {
    echo -e "${CYAN}[Step $1]${NC} $2"
}

print_success() {
    echo -e "         ${GREEN}✓${NC} $1"
}

print_warning() {
    echo -e "         ${YELLOW}⚠${NC} $1"
}

print_error() {
    echo -e "         ${RED}✗${NC} $1"
}

# Check if we're in the dotfiles directory with nvim config
check_dotfiles() {
    print_step "1/6" "Checking dotfiles location..."

    if [[ ! -d "$NVIM_CONFIG_SRC" ]]; then
        print_error "Neovim config not found at $NVIM_CONFIG_SRC"
        echo -e "         Make sure you're running this from your dotfiles directory"
        exit 1
    fi

    print_success "Found Neovim config at $NVIM_CONFIG_SRC"
}

# Check and install Neovim
install_neovim() {
    print_step "2/6" "Checking Neovim installation..."

    local install_nvim=false
    local current_version=""

    if command -v nvim &> /dev/null; then
        current_version=$(nvim --version | head -n1 | cut -d' ' -f2)
        print_success "Neovim $current_version is installed"

        # Check if version is at least 0.9.0
        local major=$(echo "$current_version" | cut -d'.' -f1 | tr -d 'v')
        local minor=$(echo "$current_version" | cut -d'.' -f2)

        if [[ "$major" -lt 1 && "$minor" -lt 9 ]]; then
            print_warning "Neovim version is older than 0.9.0, recommend upgrading"
            read -p "         Install latest Neovim? [y/N] " -n 1 -r
            echo
            [[ $REPLY =~ ^[Yy]$ ]] && install_nvim=true
        fi
    else
        print_warning "Neovim not found"
        install_nvim=true
    fi

    if $install_nvim; then
        echo -e "         ${YELLOW}Installing Neovim...${NC}"

        local arch=$(uname -m)
        local os=$(uname -s | tr '[:upper:]' '[:lower:]')
        local nvim_url=""
        local nvim_file=""

        case "$os" in
            linux)
                case "$arch" in
                    x86_64)
                        nvim_url="https://github.com/neovim/neovim/releases/download/${NVIM_VERSION}/nvim-linux-x86_64.tar.gz"
                        nvim_file="nvim-linux-x86_64"
                        ;;
                    aarch64|arm64)
                        nvim_url="https://github.com/neovim/neovim/releases/download/${NVIM_VERSION}/nvim-linux-arm64.tar.gz"
                        nvim_file="nvim-linux-arm64"
                        ;;
                    *)
                        print_error "Unsupported architecture: $arch"
                        exit 1
                        ;;
                esac
                ;;
            darwin)
                nvim_url="https://github.com/neovim/neovim/releases/download/${NVIM_VERSION}/nvim-macos-universal.tar.gz"
                nvim_file="nvim-macos-universal"
                ;;
            *)
                print_error "Unsupported OS: $os"
                exit 1
                ;;
        esac

        local tmp_dir=$(mktemp -d)
        cd "$tmp_dir"

        local nvim_tarball="$(basename $nvim_url)"
        local checksum_url="${nvim_url}.sha256sum"

        echo -e "         Downloading from: $nvim_url"
        curl -fSL "$nvim_url" -o "$nvim_tarball"

        # Download and verify SHA256 checksum
        echo -e "         ${YELLOW}Verifying SHA256 checksum...${NC}"
        if curl -fsSL "$checksum_url" -o "$nvim_tarball.sha256sum" 2>/dev/null; then
            # Verify the checksum
            if sha256sum -c "$nvim_tarball.sha256sum" > /dev/null 2>&1; then
                print_success "Checksum verified"
            else
                print_error "Checksum verification FAILED! The download may be corrupted or tampered with."
                print_error "Expected: $(cat "$nvim_tarball.sha256sum")"
                print_error "Got:      $(sha256sum "$nvim_tarball")"
                cd - > /dev/null
                rm -rf "$tmp_dir"
                exit 1
            fi
        else
            print_warning "Could not download checksum file - skipping verification"
            print_warning "For security, consider manually verifying the download"
        fi

        tar xzf "$nvim_tarball"

        # Install to ~/.local
        mkdir -p "$HOME/.local"
        rm -rf "$HOME/.local/nvim"
        mv "$nvim_file" "$HOME/.local/nvim"

        # Add to PATH if not already there
        if [[ ":$PATH:" != *":$HOME/.local/nvim/bin:"* ]]; then
            print_warning "Add to your shell profile: export PATH=\"\$HOME/.local/nvim/bin:\$PATH\""
            export PATH="$HOME/.local/nvim/bin:$PATH"
        fi

        cd - > /dev/null
        rm -rf "$tmp_dir"

        print_success "Neovim installed to ~/.local/nvim"
    fi
}

# Symlink Neovim config
setup_config_symlink() {
    print_step "3/6" "Setting up Neovim configuration symlink..."

    # Check if destination exists
    if [[ -e "$NVIM_CONFIG_DEST" ]]; then
        if [[ -L "$NVIM_CONFIG_DEST" ]]; then
            local current_target=$(readlink "$NVIM_CONFIG_DEST")
            if [[ "$current_target" == "$NVIM_CONFIG_SRC" ]]; then
                print_success "Symlink already correct"
                return
            fi
            print_warning "Existing symlink points to: $current_target"
        else
            print_warning "Existing config directory found at $NVIM_CONFIG_DEST"
        fi

        read -p "         Backup existing and create new symlink? [y/N] " -n 1 -r
        echo
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            local backup_name="nvim.backup.$(date +%Y%m%d-%H%M%S)"
            mv "$NVIM_CONFIG_DEST" "$XDG_CONFIG_HOME/$backup_name"
            print_success "Backup created: $XDG_CONFIG_HOME/$backup_name"
        else
            print_error "Aborted. Please manually handle existing config."
            exit 1
        fi
    fi

    mkdir -p "$XDG_CONFIG_HOME"
    ln -s "$NVIM_CONFIG_SRC" "$NVIM_CONFIG_DEST"
    print_success "Symlinked $NVIM_CONFIG_DEST -> $NVIM_CONFIG_SRC"
}

# Install lazy.nvim plugins
install_plugins() {
    print_step "4/6" "Installing lazy.nvim plugins..."

    # First, ensure lazy.nvim is bootstrapped
    local lazypath="$NVIM_DATA/lazy/lazy.nvim"
    if [[ ! -d "$lazypath" ]]; then
        echo -e "         ${YELLOW}Bootstrapping lazy.nvim...${NC}"
        git clone --filter=blob:none --branch=stable \
            https://github.com/folke/lazy.nvim.git "$lazypath"
        print_success "lazy.nvim cloned"
    fi

    echo -e "         ${YELLOW}Running :Lazy sync (this may take a while)...${NC}"
    nvim --headless "+Lazy! sync" +qa 2>&1 | while read -r line; do
        [[ -n "$line" ]] && echo -e "         $line"
    done

    local plugin_count=$(ls -1 "$NVIM_DATA/lazy" 2>/dev/null | wc -l)
    print_success "$plugin_count plugins installed"
}

# Install Mason tools
install_mason_tools() {
    print_step "5/6" "Installing Mason LSP servers and tools..."

    # Wait for Mason to be ready and install tools
    echo -e "         ${YELLOW}Running Mason tool installation...${NC}"

    # Use MasonToolsInstallSync if available (from mason-tool-installer)
    # Otherwise fall back to MasonInstall for individual packages
    nvim --headless -c "lua require('mason')" \
        -c "MasonToolsInstall" \
        -c "sleep 30" \
        -c "qa!" 2>&1 | while read -r line; do
        [[ -n "$line" ]] && echo -e "         $line"
    done

    if [[ -d "$NVIM_DATA/mason/packages" ]]; then
        local mason_count=$(ls -1 "$NVIM_DATA/mason/packages" 2>/dev/null | wc -l)
        print_success "$mason_count Mason packages installed"
    else
        print_warning "Mason packages directory not found"
    fi
}

# Install Treesitter parsers
install_treesitter() {
    print_step "6/6" "Installing Treesitter parsers..."

    echo -e "         ${YELLOW}Running :TSUpdateSync (this may take a while)...${NC}"
    nvim --headless "+TSUpdateSync" +qa 2>&1 | while read -r line; do
        [[ -n "$line" ]] && echo -e "         $line"
    done

    local parser_dir="$NVIM_DATA/lazy/nvim-treesitter/parser"
    if [[ -d "$parser_dir" ]]; then
        local parser_count=$(ls -1 "$parser_dir" 2>/dev/null | wc -l)
        print_success "$parser_count Treesitter parsers installed"
    else
        print_warning "Treesitter parser directory not found"
    fi
}

# Verify installation
verify_installation() {
    echo
    echo -e "${BLUE}═══════════════════════════════════════════════════════════════${NC}"
    echo -e "${GREEN}                    Installation Summary${NC}"
    echo -e "${BLUE}═══════════════════════════════════════════════════════════════${NC}"
    echo

    # Neovim version
    local nvim_ver=$(nvim --version | head -n1)
    echo -e "  Neovim:     ${GREEN}$nvim_ver${NC}"

    # Config location
    echo -e "  Config:     ${GREEN}$NVIM_CONFIG_DEST${NC}"

    # Plugin count
    local plugins=$(ls -1 "$NVIM_DATA/lazy" 2>/dev/null | wc -l)
    echo -e "  Plugins:    ${GREEN}$plugins${NC}"

    # Mason tools
    local mason=$(ls -1 "$NVIM_DATA/mason/packages" 2>/dev/null | wc -l)
    echo -e "  Mason:      ${GREEN}$mason packages${NC}"

    # Treesitter parsers
    local parsers=$(ls -1 "$NVIM_DATA/lazy/nvim-treesitter/parser" 2>/dev/null | wc -l)
    echo -e "  Parsers:    ${GREEN}$parsers${NC}"

    echo
    echo -e "${GREEN}Setup complete!${NC}"
    echo
    echo -e "Next steps:"
    echo -e "  1. Run ${YELLOW}nvim${NC} to verify everything works"
    echo -e "  2. Run ${YELLOW}./nvim-airgap-bundle.sh${NC} to create an airgapped bundle"
    echo
}

# Main
main() {
    print_header
    check_dotfiles
    install_neovim
    setup_config_symlink
    install_plugins
    install_mason_tools
    install_treesitter
    verify_installation
}

main "$@"
