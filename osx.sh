#!/bin/bash
# macOS (Apple Silicon) setup. Mirrors the dev/terminal parts of arch.sh +
# arch_devtools.sh + symlink_arch.sh. Idempotent; safe to re-run.

set -e

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

backup_existing_target() {
    local target="$1"
    local backup="${target}.backup.$(date +%Y%m%d%H%M%S)"
    echo "Warning: backing up existing $target to $backup"
    mv "$target" "$backup"
}

# link <source> <target>: symlink, backing up anything that isn't already ours
link() {
    local source="$1" target="$2"
    if [ -L "$target" ] && [ "$(readlink "$target")" = "$source" ]; then
        return
    fi
    if [ -e "$target" ] || [ -L "$target" ]; then
        backup_existing_target "$target"
    fi
    mkdir -p "$(dirname "$target")"
    ln -s "$source" "$target"
}

echo "Installing homebrew"
if ! command -v brew >/dev/null 2>&1 && [ ! -x /opt/homebrew/bin/brew ]; then
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
fi
eval "$(/opt/homebrew/bin/brew shellenv)"

echo "Symlinking dotfiles (early, so ~/.profile exists for the rest of the run)"
link "$DOTFILES/gitconfig" "$HOME/.gitconfig"
link "$DOTFILES/gitignore" "$HOME/.gitignore"
link "$DOTFILES/profile_osx" "$HOME/.profile"
link "$DOTFILES/tern-project" "$HOME/.tern-project"
link "$DOTFILES/tmux.conf" "$HOME/.tmux.conf"
link "$DOTFILES/editorconfig" "$HOME/.editorconfig"
link "$DOTFILES/security/npmrc.conf" "$HOME/.npmrc"
link "$DOTFILES/security/bunfig.toml" "$HOME/.bunfig.toml"
link "$DOTFILES/security/yarnrc.yml" "$HOME/.yarnrc.yml"
link "$DOTFILES/security/pnpm.yaml" "$HOME/.config/pnpm/config.yaml"
link "$DOTFILES/security/renovate.json" "$HOME/.config/renovate/config.json"
[ -f "$HOME/.gitconfig-user" ] || cp "$DOTFILES/gitconfig-user" "$HOME/.gitconfig-user"

link "$DOTFILES/nvim" "$HOME/.config/nvim"
link "$DOTFILES/config/kitty" "$HOME/.config/kitty"

mkdir -p "$HOME/.local/bin"
link "$DOTFILES/bin/less" "$HOME/.local/bin/less"

# zsh is the macOS login shell; load the macOS profile (profile_osx) from it
if ! grep -qs 'source ~/.profile' "$HOME/.zshrc"; then
    echo '[ -f ~/.profile ] && source ~/.profile' >> "$HOME/.zshrc"
fi

echo "Installing terminal/editor dev tools"
brew install \
    tmux neovim jq openssl cmake ripgrep fd go the_silver_searcher \
    editorconfig fzf ccat nmap bash bash-completion@2 \
    lld llvm mingw-w64 \
    gnupg git-lfs btop mpv

echo "Installing fonts and apps"
brew install --cask font-ubuntu-mono-nerd-font kitty

echo "Installing nvm and node"
export NVM_DIR="$HOME/.nvm"
if [ ! -s "$NVM_DIR/nvm.sh" ]; then
    curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.3/install.sh | NODE_VERSION=--lts PROFILE=/dev/null bash
fi
# shellcheck disable=SC1091
. "$NVM_DIR/nvm.sh"
nvm install --lts
nvm alias default 'lts/*'

echo "Installing rust, rust-analyzer, and game-dev Rust targets"
if ! command -v rustup >/dev/null 2>&1 && [ ! -x "$HOME/.cargo/bin/rustup" ]; then
    curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --default-toolchain stable
fi
# shellcheck disable=SC1091
. "$HOME/.cargo/env"
rustup component add rust-analyzer
rustup toolchain install nightly
rustup component add rustc-codegen-cranelift-preview --toolchain nightly || true
rustup component add rust-analyzer --toolchain nightly
rustup target add wasm32-unknown-unknown
rustup target add x86_64-pc-windows-gnu
rustup target add aarch64-unknown-linux-gnu
cargo install cross --git https://github.com/cross-rs/cross
cargo install wasm-server-runner wasm-bindgen-cli

echo "Installing samply"
command -v samply >/dev/null 2>&1 || RUSTFLAGS="-Awarnings" cargo install -q --locked samply

echo "Installing go and gopls"
export GOPATH="${GOPATH:-$HOME/go}"
export PATH="$GOPATH/bin:$PATH"
go install golang.org/x/tools/gopls@latest

echo "Installing tree-sitter-cli for neovim treesitter"
cargo install tree-sitter-cli

echo "Installing git-completion"
curl -fsSL https://raw.githubusercontent.com/git/git/master/contrib/completion/git-completion.bash -o "$HOME/.git-completion.bash"

echo "Installing tmux plugin manager and tmuxifier"
[ -d "$HOME/.tmux/plugins/tpm" ] || git clone https://github.com/tmux-plugins/tpm "$HOME/.tmux/plugins/tpm"
[ -d "$HOME/.tmux/plugins/tmuxifier" ] || git clone https://github.com/jimeh/tmuxifier "$HOME/.tmux/plugins/tmuxifier"
mkdir -p "$HOME/.tmux"
link "$DOTFILES/tmux/layouts" "$HOME/.tmux/layouts"
"$HOME/.tmux/plugins/tpm/bin/install_plugins" || true

echo "Disabling scrollbar in Terminal.app"
defaults write com.apple.Terminal AppleShowScrollBars -string WhenScrolling

echo "##########################################"
echo "#             Setup completed            #"
echo "##########################################"
echo ""
echo "1) source ~/.profile"
echo "2) vi ~/.gitconfig-user"
echo "3) Open nvim and let plugins install"
