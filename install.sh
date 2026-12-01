#!/usr/bin/env bash

set -ou pipefail
set -e

export GITHUB_HANDLE="juanrgon"

# destination for my personal scripts
export PERSONAL_SCRIPTS_DIR="$HOME/bin/$GITHUB_HANDLE"

# destination for user-local executables
export LOCAL_BIN="$HOME/.local/bin"

# destination for my shortcuts
export SHORTCUTS_BIN="$HOME/shortcut/bin"

# directory of this script. NOTE: cd and pwd are used to get the absolute path, not the relative path.
THIS_DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )

export HOMEBREW_NO_AUTO_UPDATE=1
export HOMEBREW_NO_INSTALL_UPGRADE=1
export HOMEBREW_QUIET=1

main() {
    if [[ "${1:-}" == "--debug" ]]; then
        log "Debug mode enabled"
        set -x
    fi

    # Check for the flag to skip package installs
    for arg in "$@"; do
        if [[ "$arg" == "--skip-packages" ]]; then
            SKIP_PACKAGES=1
            log "Skipping package installation"
            break
        fi
    done

    if [[ -z "${SKIP_PACKAGES:-}" ]]; then
        log "💡 To skip package installation, run this script with the --skip-packages flag"
    fi

    ####################################################################
    # Install OS packages needed to start fish and install other packages
    ####################################################################
    if [[ -z "${SKIP_PACKAGES:-}" ]]; then
        log "Installing Essential OS packages..."
        install_packages \
            fish \
            rsync \
            git \
            curl
    else
        log "Essential OS packages installation skipped"
    fi

    ###########################################
    # Install homebrew if not already installed
    #
    # NOTE: macOS only
    ###########################################
    install_homebrew

    ##############
    # Sync dotfiles
    ##############
    log "Syncing dotfiles..."
    move_aside_foreign_nvim_config

    # Keep a copy of any file we replace, so existing configs aren't lost.
    # --checksum skips files whose content already matches, so reruns don't make new backups.
    rsync --recursive --checksum --backup --suffix=.pre-dotfiles $THIS_DIR/dotfiles/ $HOME/  # WARNING: Never --delete here, or you'll delete your home directory

    ################################################
    # Copy personal scripts to $PERSONAL_SCRIPTS_DIR
    ################################################
    log "Importing personal scripts..."
    mkdir -p "$PERSONAL_SCRIPTS_DIR"                                        # Create personal scripts dir
    rsync --delete --recursive $THIS_DIR/scripts/* $PERSONAL_SCRIPTS_DIR    # Copy scripts to my personal scripts dir

    # Make personal scripts files executable
    chmod +x $PERSONAL_SCRIPTS_DIR/*;

    # Add user-local executables, personal scripts, and shortcuts bin directories to $PATH
    mkdir -p "$LOCAL_BIN"
    export PATH="$SHORTCUTS_BIN:$PERSONAL_SCRIPTS_DIR:$LOCAL_BIN:$PATH"

    ####################
    # Install agentsmd
    ####################
    log "Installing agentsmd..."
    curl -fsSL https://raw.githubusercontent.com/juanrgon/agentsmd/main/install.sh | bash

    #################################################################################
    # Add shortcuts
    #
    # They're like aliases, but they generate bash scripts, so they're shell agnostic
    #################################################################################
    log "Adding shortcuts..."
    shortcut d           docker
    shortcut dc          docker compose
    shortcut dcb         docker compose build
    shortcut dcdn        docker compose down
    shortcut dcr         docker compose run --rm
    shortcut dcup        docker compose up
    shortcut g           git
    shortcut ga          git add
    shortcut gapa        git add --patch
    shortcut gclean      git clean --force -d
    shortcut gcne        git commit --no-edit
    shortcut gd          git diff
    shortcut gdn         'git pull origin $(git_branch_name)'
    shortcut gdca        git diff --cached
    shortcut gf          git fetch --prune
    shortcut glg         git log --stat
    shortcut grbi        git rebase --interactive
    shortcut grh         git reset HEAD
    shortcut gs          git status
    shortcut gup         'git push origin $(git_branch_name)'

    ##################
    # Setup git config
    ##################
    install_git_config $HOME/.config/git/$GITHUB_HANDLE.gitconfig

    ########################
    # Install extra packages
    ########################
    if [[ -z "${SKIP_PACKAGES:-}" ]]; then
        log "Installing Extra OS packages..."
        install_packages \
            tldr \
            ripgrep \
            fzf \
            hub \
            vim \
            neovim \
            git \
            htop \
            rsync \
            tree \
            fd \
            httpie \
            less

        install_openssl
        install_rust
        install_onepassword_cli
        install_awscli
        install_jq
        install_go
    else
        log "Extra OS packages installation skipped"
    fi


    ###############################
    # Setup rust and cargo packages
    ###############################
    export PATH="$HOME/.cargo/bin:$PATH"
    if [[ -z "${SKIP_PACKAGES:-}" ]]; then
        log "Installing rust packages..."
        install_cargo_binstall

        # Use binstall for pre-compiled binaries (much faster than cargo install)
        if command -v cargo-binstall &> /dev/null; then
            cargo binstall --no-confirm \
                bat \
                eza \
                git-delta \
                tokei || log "Warning: Failed to install some rust packages"
        else
            cargo install --locked \
                bat \
                eza \
                git-delta \
                tokei || log "Warning: Failed to install rust packages"
        fi
    else
        log "Rust packages installation skipped"
    fi

    ##########################
    # Add git-delta git config
    ##########################
    install_git_config $HOME/.config/git/delta.gitconfig

    ###################################################################
    # Create shortcuts for rust alternatives to standard POSIX commands
    ###################################################################
    log "Adding rust cli alternative shortcuts..."

    # Ubuntu renames these binaries. Runs after package installs so the binaries exist.
    if os_is_apt; then
        if command -v fdfind &> /dev/null; then
            log "Fixing fd for ubuntu..."
            shortcut fd fdfind
        fi

        if command -v batcat &> /dev/null && ! command -v bat &> /dev/null; then
            log "Fixing bat for ubuntu..."
            shortcut bat batcat
        fi
    fi
    if command -v eza &> /dev/null; then
        shortcut l      eza
        shortcut ll     eza --long --icons --group-directories-first --all
        shortcut lt     eza --tree
    fi

    #####################################
    # Install macos fonts for development
    #####################################
    if [[ -z "${SKIP_PACKAGES:-}" ]]; then
        macos_install_fonts
    else
        log "MacOS fonts installation skipped"
    fi

    ##############
    # Setup gh cli
    ##############
    if [[ -z "${SKIP_PACKAGES:-}" ]]; then
        setup_gh
    else
        log "gh cli installation skipped"
    fi

    ##################
    # Install starship
    ##################
    if [[ -z "${SKIP_PACKAGES:-}" ]]; then
        install_starship
        install_holiday_emoji
        install_dotfiles_status
        install_git_segment
    else
        log "starship installation skipped"
    fi

    ######################
    # Install fish plugins
    ######################
    if [[ -z "${SKIP_PACKAGES:-}" ]]; then
        install_fish_plugins
    else
        log "Fish plugins installation skipped"
    fi

    ##############
    # Install node
    ##############
    if [[ -z "${SKIP_PACKAGES:-}" ]]; then
        install_node
    else
        log "Node installation skipped"
    fi

    ############
    # Install uv
    ############
    if [[ -z "${SKIP_PACKAGES:-}" ]]; then
        install_uv
    else
        log "uv installation skipped"
    fi

    ###############
    # Install pyenv
    ###############
    if [ -d $HOME/.pyenv ]; then
        log "pyenv already installed"
    else
        log "Installing pyenv..."
        curl https://pyenv.run | bash
    fi

    ############################
    # Add git-hooks to this repo
    ############################
    # Ask git for the hooks dir, since .git is a file in a worktree
    if HOOKS_DIR=$(git -C "$THIS_DIR" rev-parse --path-format=absolute --git-path hooks 2> /dev/null); then
        chmod +x $THIS_DIR/git-hooks/*
        rm -rf "$HOOKS_DIR"/*
        mkdir -p "$HOOKS_DIR"
        cp $THIS_DIR/git-hooks/* "$HOOKS_DIR"/
    else
        log "Not a git checkout, skipping git hooks"
    fi

    #######################
    # Change MacOS settings
    #######################
    set_macos_settings
}

install_packages() {
    if [[ "${SKIP_PACKAGES:-}" == "1" ]]; then
        log "Skipping package installation"
        return
    fi

    PKGS=""
    for pkg in "$@"
    do
        PKGS="$PKGS $(package_name $pkg)"
    done

    if os_is_macos; then
        # Make sure we have brew installed
        install_homebrew
    elif os_is_apt; then
        as_root apt-get update
        PKGS="$PKGS build-essential"
    elif os_is_pacman; then
        PKGS="$PKGS base-devel"
    else
        log "FAILED TO INSTALL PACKAGES"
        log "OS not supported 😔: $OSTYPE"
        exit 1
    fi

    log installing $PKGS

    if os_is_macos; then
        brew install --quiet --formula $PKGS
    elif os_is_apt; then
        as_root apt-get install -y $PKGS
    elif os_is_pacman; then
        # Arch doesn't support partial upgrades, so sync and upgrade before installing
        as_root pacman -Syu --needed --noconfirm $PKGS
    fi
}

# Return the proper package name for the current OS.
# An empty result means the package isn't needed on this OS.
package_name() {
    case $1 in
        fd)
            if os_is_apt; then
                echo "fd-find"
            else
                echo "fd"
            fi
            ;;
        cargo)
            if os_is_macos; then
                echo "rust"
            else
                echo "cargo"
            fi
            ;;
        gh)
            if os_is_pacman; then
                echo "github-cli"
            else
                echo "gh"
            fi
            ;;
        go)
            if os_is_apt; then
                echo "golang-go"
            else
                echo "go"
            fi
            ;;
        tldr)
            # Keep any existing client: a preinstalled "tldr" package conflicts with tealdeer
            if command -v tldr >/dev/null; then
                return 0
            fi

            # tealdeer provides the tldr command on Linux
            if os_is_linux; then
                echo "tealdeer"
            else
                echo "tldr"
            fi
            ;;
        libssl-dev)
            # Arch's openssl package already includes the headers
            if os_is_apt; then
                echo "libssl-dev"
            fi
            ;;
        *)
            echo $1
            ;;
    esac
}

# Run a command as root, using sudo only when we aren't root already
as_root() {
    if user_is_root; then
        "$@"
    else
        sudo "$@"
    fi
}

os_is_linux() {
    if [[ "$OSTYPE" == "linux-gnu"* ]]; then
        return 0
    else
        return 1
    fi
}
export -f os_is_linux

os_is_macos() {
    if [[ "$OSTYPE" == "darwin"* ]]; then
        return 0
    else
        return 1
    fi
}
export -f os_is_macos

# Debian, Ubuntu, and other distros that use apt
os_is_apt() {
    os_is_linux && command -v apt-get &> /dev/null
}
export -f os_is_apt

# Arch and other distros that use pacman
os_is_pacman() {
    os_is_linux && command -v pacman &> /dev/null
}
export -f os_is_pacman

user_is_root() {
    if (( $EUID == 0 )); then
        return 0
    else
        return 1
    fi
}
export -f user_is_root

log() {
    echo "🏠 [dotfiles]: $*"
}
export -f log

error() {
    log "$* 😔"
}
export -f error

install_git_config() {
    GIT_CONFIG="$1"
    if git config --global --get-all include.path | grep "$GIT_CONFIG" > /dev/null; then
        log "$GIT_CONFIG already installed"
    else
        log "Setting up git config..."
        git config --global --add include.path $GIT_CONFIG
    fi
}
export -f install_git_config

# Copying my nvim config on top of a different one would mix the two and break nvim,
# so move any nvim config that isn't mine out of the way first.
function move_aside_foreign_nvim_config() {
    local nvim_dir="$HOME/.config/nvim"

    if [[ ! -d "$nvim_dir" ]] || [[ -f "$nvim_dir/lua/config/lazy.lua" ]]; then
        return
    fi

    local backup_dir="$nvim_dir.pre-dotfiles-$(date +%Y%m%d%H%M%S)"
    log "Moving existing nvim config to $backup_dir"
    mv "$nvim_dir" "$backup_dir"
}

function set_macos_settings() {
    if ! os_is_macos; then
        return
    fi

    log "Changing MacOS settings..."

    # Map Caps Lock to Escape for the current login session
    hidutil property --set '{"UserKeyMapping":[{"HIDKeyboardModifierMappingSrc":0x700000039,"HIDKeyboardModifierMappingDst":0x700000029}]}'

    # Allow key repeat to work in all apps
    defaults write -g ApplePressAndHoldEnabled -bool false

    # Use fast key repeat with a short delay
    defaults write NSGlobalDomain KeyRepeat -int 2
    defaults write NSGlobalDomain InitialKeyRepeat -int 15

    # Change the default photo save location to ~/Downloads
    defaults write com.apple.screencapture location -string "${HOME}/Downloads"

    # Disable the screenshot thumbnail
    defaults write com.apple.screencapture show-thumbnail -bool false

    # Faster dock hiding and unhiding
    defaults write com.apple.dock autohide-delay -float 0; defaults write com.apple.dock autohide-time-modifier -int 0;killall Dock

    # Make hidden apps visible in the dock
    defaults write com.apple.Dock showhidden -bool TRUE && killall Dock

    # Change the default finder folder to ~/Downloads
    defaults write com.apple.finder NewWindowTarget -string "PfLo"
}

function macos_install_fonts() {
    log "Installing fonts..."

    if ! os_is_macos; then
        return
    fi

    # Use --force to overwrite existing fonts, ignore errors for already installed
    brew install --cask --force \
        font-monaspace \
        font-monaspace-nerd-font \
        font-fira-code-nerd-font \
        font-hasklug-nerd-font \
        2>/dev/null || log "Some fonts may already be installed"
}

function install_onepassword_cli() {
    if os_is_macos; then
        brew install --cask 1password/tap/1password-cli
        shortcut opaws 'op plugin run -- aws'
    else
        log "Skipping 1Password CLI: install it from https://developer.1password.com/docs/cli/get-started/"
    fi
}

function setup_gh() {
    log "Setting up gh cli..."
    if ! command -v gh &> /dev/null; then
        install_packages gh
    fi

    # Login to gh if not already logged in. Only prompt when someone is at the keyboard.
    if [[ -t 0 ]] && ! gh auth status &> /dev/null; then
        log "Logging into gh cli..."
        gh auth login
    fi
}

function install_starship() {
    if command -v starship &> /dev/null; then
        log "starship already installed"
        return
    fi

    log "Installing starship..."
    if os_is_macos; then
        brew install starship
    elif os_is_linux; then
        curl -sS https://starship.rs/install.sh | sh -s -- -y
    fi
}

function install_fish_plugins() {
    if ! command -v fish &> /dev/null; then
        log "Fish not installed, skipping fish plugins"
        return
    fi

    # Install fisher if not already installed
    if ! fish -c "type -q fisher" &> /dev/null; then
        log "Installing fisher..."
        fish -c "curl -sL https://raw.githubusercontent.com/jorgebucaran/fisher/main/functions/fisher.fish | source && fisher install jorgebucaran/fisher"
    else
        log "fisher already installed"
    fi

    # Install abbreviation-tips (like alias-tips for zsh)
    if ! fish -c "fisher list | grep -q gazorby/fish-abbreviation-tips" &> /dev/null; then
        log "Installing fish-abbreviation-tips..."
        fish -c "fisher install gazorby/fish-abbreviation-tips"
    else
        log "fish-abbreviation-tips already installed"
    fi
}

function install_holiday_emoji() {
    if ! command -v go &> /dev/null; then
        log "Go not installed, skipping holiday-emoji"
        return
    fi

    if [[ ! -d "$THIS_DIR/tools/holiday-emoji" ]]; then
        log "holiday-emoji source not found, skipping"
        return
    fi

    log "Building holiday-emoji..."
    (
        cd "$THIS_DIR/tools/holiday-emoji" && \
        go build -o "$PERSONAL_SCRIPTS_DIR/holiday-emoji" .
    ) || log "Warning: Failed to build holiday-emoji, skipping"
}

function install_dotfiles_status() {
    if ! command -v go &> /dev/null; then
        log "Go not installed, skipping dotfiles-status"
        return
    fi

    if [[ ! -d "$THIS_DIR/tools/dotfiles-status" ]]; then
        log "dotfiles-status source not found, skipping"
        return
    fi

    log "Building dotfiles-status..."
    (
        cd "$THIS_DIR/tools/dotfiles-status" && \
        go build -o "$PERSONAL_SCRIPTS_DIR/dotfiles-status" .
    ) || log "Warning: Failed to build dotfiles-status, skipping"
}

function install_git_segment() {
    if ! command -v go &> /dev/null; then
        log "Go not installed, skipping git-segment"
        return
    fi

    if [[ ! -d "$THIS_DIR/tools/git-segment" ]]; then
        log "git-segment source not found, skipping"
        return
    fi

    log "Building git-segment..."
    (
        cd "$THIS_DIR/tools/git-segment" && \
        go build -o "$PERSONAL_SCRIPTS_DIR/git-segment" .
    ) || log "Warning: Failed to build git-segment, skipping"
}

function install_awscli() {
    if os_is_macos; then
        brew install awscli
    elif os_is_pacman; then
        install_packages aws-cli-v2
    else
        log "Skipping AWS CLI: install it from https://aws.amazon.com/cli/"
    fi
}

function install_jq() {
    install_packages jq
}

# Go builds the prompt helpers in tools/, so install it when it's missing
function install_go() {
    if command -v go &> /dev/null; then
        return
    fi

    log "Installing go..."
    install_packages go
}

function install_node() {
    # Skip if node is already installed
    if command -v node &> /dev/null; then
        log "node already installed"
        return
    fi

    log "Installing node..."

    # TODO: Support other OSes
    if ! os_is_macos; then
        install_packages nodejs
        return
    fi

    curl -L https://bit.ly/n-install | bash -s -- -y
}

# uv manages Python versions, virtualenvs, and Python CLI tools: https://docs.astral.sh/uv/
function install_uv() {
    if command -v uv &> /dev/null; then
        log "uv already installed"
        return
    fi

    log "Installing uv..."
    # The installer puts uv in ~/.local/bin, which the shell configs already add to the PATH.
    # UV_NO_MODIFY_PATH stops it from editing those configs (the next sync would undo it anyway).
    curl -LsSf https://astral.sh/uv/install.sh | env UV_NO_MODIFY_PATH=1 sh || log "Warning: Failed to install uv"
}

function install_openssl() {
    if os_is_linux; then
        log "Installing openssl..."
        install_packages \
            openssl \
            libssl-dev
    fi
}

function install_rust() {
    if command -v rustup &> /dev/null; then
        return
    fi

    curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
    log "rustup already installed"
}

function install_cargo_binstall() {
    if command -v cargo-binstall &> /dev/null; then
        log "cargo-binstall already installed"
        return
    fi

    log "Installing cargo-binstall..."
    curl -L --proto '=https' --tlsv1.2 -sSf https://raw.githubusercontent.com/cargo-bins/cargo-binstall/main/install-from-binstall-release.sh | bash || {
        log "Warning: Failed to install cargo-binstall, will fall back to cargo install"
    }
}

function install_ruby() {
    if command -v rbenv &> /dev/null; then
        return
    fi

    log "Installing rbenv..."

    if os_is_linux; then
        install_packages \
            rbenv
    elif os_is_macos; then
        brew install rbenv ruby-build
    fi
}

# Homebrew is only used on macOS. Linux installs packages with its own package manager.
function install_homebrew() {
    if ! os_is_macos; then
        return
    fi

    if ! command -v brew &> /dev/null; then
        log "Installing Homebrew..."
        echo | /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
        export PATH="/opt/homebrew/sbin:/opt/homebrew/bin:$PATH"
    fi
}

main $*
