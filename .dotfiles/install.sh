#!/usr/bin/env bash
#
# Sets up a Mac from the nightwatch dotfiles. Safe to re-run: every step
# checks whether it is already done.
#
#   curl -fsSL https://raw.githubusercontent.com/DragosDumitrache/nightwatch/main/.dotfiles/install.sh | bash
#   git clone --bare https://github.com/DragosDumitrache/nightwatch.git ~/.cfg && git --git-dir=$HOME/.cfg show main:.dotfiles/install.sh | bash
#   ~/.dotfiles/install.sh [--dry-run]
#
# The dotfiles live in a bare repo at ~/.cfg with ~ as its work tree; use the
# `dot` fish function (git for that repo) to manage them.

set -euo pipefail

readonly REPO_HTTPS=https://github.com/DragosDumitrache/nightwatch.git
readonly REPO_SSH=git@github.com:DragosDumitrache/nightwatch.git
readonly GIT_DIR="$HOME/.cfg"
readonly EMACS_REPO=DragosDumitrache/emacs.d
readonly BREW_PREFIX=/opt/homebrew

DRY_RUN=false
[[ "${1:-}" == "--dry-run" ]] && DRY_RUN=true

step() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
info() { printf '    %s\n' "$*"; }

run() {
    if $DRY_RUN; then
        info "would run: $*"
    else
        "$@"
    fi
}

dot() { git --git-dir="$GIT_DIR" --work-tree="$HOME" "$@"; }

# Steps that can fail without blocking the rest (a blocked app, a runtime that
# won't build) go through `attempt`; they are listed again at the end.
FAILED=()
attempt() {
    local label=$1
    shift
    if ! "$@"; then
        FAILED+=("$label")
        info "!! $label failed; continuing"
    fi
}

install_command_line_tools() {
    step "Xcode command line tools"
    if xcode-select -p >/dev/null 2>&1; then
        info "already installed"
        return
    fi
    run xcode-select --install
    $DRY_RUN && return
    info "finish the installer dialog; waiting..."
    until xcode-select -p >/dev/null 2>&1; do sleep 5; done
}

install_homebrew() {
    step "Homebrew"
    if [[ -x "$BREW_PREFIX/bin/brew" ]]; then
        info "already installed"
    else
        run /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    fi
    if [[ -x "$BREW_PREFIX/bin/brew" ]]; then
        eval "$("$BREW_PREFIX/bin/brew" shellenv)"
    fi
}

# Moves files in ~ that the checkout would overwrite into a timestamped backup.
backup_conflicting_files() {
    local backup
    backup="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
    dot ls-tree -r --name-only HEAD | while IFS= read -r file; do
        if [[ -e "$HOME/$file" || -L "$HOME/$file" ]]; then
            info "backing up ~/$file"
            mkdir -p "$backup/$(dirname "$file")"
            mv "$HOME/$file" "$backup/$file"
        fi
    done
}

# Pulls into an existing checkout. Older revisions tracked fish_variables,
# which holds this machine's universal variables (including secrets); the
# pull would delete it, so it is set aside and put back afterwards.
update_dotfiles() {
    info "repo exists, pulling"
    $DRY_RUN && { info "would run: dot pull --ff-only"; return; }

    local vars=.config/fish/fish_variables saved=""
    if dot ls-files --error-unmatch "$vars" >/dev/null 2>&1; then
        saved=$(mktemp)
        cp -p "$HOME/$vars" "$saved"
        dot checkout -- "$vars"
    fi

    local pulled=true
    dot pull --ff-only || pulled=false
    if [[ -n "$saved" ]]; then
        cp -p "$saved" "$HOME/$vars"
        rm -f "$saved"
    fi

    if ! $pulled; then
        info "pull failed: commit or stash your local changes (dot status), then re-run"
        exit 1
    fi
}

# Turns a fresh `git clone --bare` (made here or by hand) into a checkout of ~.
check_out_dotfiles() {
    dot config core.bare false
    dot config status.showUntrackedFiles no
    dot config remote.origin.fetch '+refs/heads/*:refs/remotes/origin/*'
    backup_conflicting_files
    dot checkout
    dot fetch --quiet origin
    dot branch --set-upstream-to=origin/main main
    dot remote set-url origin "$REPO_SSH"
}

install_dotfiles() {
    step "Dotfiles"
    if [[ ! -d "$GIT_DIR" ]]; then
        $DRY_RUN && { info "would clone $REPO_HTTPS into $GIT_DIR and check out into ~"; return; }
        git clone --bare "$REPO_HTTPS" "$GIT_DIR"
    fi
    if [[ "$(dot config --bool core.bare)" == true ]]; then
        $DRY_RUN && { info "would check out the bare clone in $GIT_DIR into ~"; return; }
        check_out_dotfiles
    else
        update_dotfiles
    fi
}

install_packages() {
    step "Homebrew packages"
    local brewfile="$HOME/.dotfiles/Brewfile"
    # Homebrew only loads third-party taps once they are trusted.
    local taps
    taps=$(sed -n 's/^tap "\(.*\)"/\1/p' "$brewfile")
    # shellcheck disable=SC2086 # one argument per tap
    [[ -n "$taps" ]] && run brew trust --tap $taps
    attempt "Homebrew packages" run brew bundle --file "$brewfile"
}

# Asks about each entry of Brewfile.optional and installs the chosen ones.
install_optional_packages() {
    step "Optional Homebrew packages"
    local chosen entry kind full name answer
    chosen=$(mktemp)
    while IFS= read -r entry; do
        [[ "$entry" =~ ^(brew|cask)\ \"([^\"]+)\" ]] || continue
        kind=${BASH_REMATCH[1]/brew/formula}
        full=${BASH_REMATCH[2]}
        name=${full##*/}
        brew list "--$kind" "$name" >/dev/null 2>&1 && continue
        if $DRY_RUN; then
            info "would ask: install $name?"
            continue
        fi
        read -r -p "    install ${name}? [y/N] " answer </dev/tty
        [[ "$answer" =~ ^[Yy] ]] || continue
        echo "$entry" >>"$chosen"
        # Entries from third-party taps (owner/tap/name) need that tap trusted.
        if [[ "$full" == */*/* ]]; then
            run brew trust --tap "${full%/*}"
        fi
    done <"$HOME/.dotfiles/Brewfile.optional"
    if [[ -s "$chosen" ]]; then
        attempt "optional Homebrew packages" run brew bundle --file "$chosen"
    else
        info "nothing to install"
    fi
    rm -f "$chosen"
}

# The Emacs config is its own private repo, so it needs a GitHub login.
install_emacs_config() {
    step "Emacs config"
    local dir="$HOME/.config/emacs"
    if [[ -d "$dir/.git" ]]; then
        info "already cloned"
        return
    fi
    if ! gh auth status >/dev/null 2>&1; then
        if $DRY_RUN; then
            info "would ask to log in to GitHub"
            return
        fi
        local answer
        read -r -p "    log in to GitHub now to clone $EMACS_REPO? [Y/n] " answer </dev/tty
        if [[ "$answer" =~ ^[Nn] ]]; then
            info "skipped: run 'gh auth login' and re-run to clone it"
            return
        fi
        gh auth login </dev/tty
    fi
    if [[ -e "$dir" ]]; then
        run mv "$dir" "$dir.backup-$(date +%Y%m%d-%H%M%S)"
    fi
    attempt "Emacs config" run gh repo clone "$EMACS_REPO" "$dir"
}

install_runtimes() {
    step "asdf runtimes"
    local plugin installed
    installed=$(asdf plugin list 2>/dev/null || true)
    while read -r plugin _; do
        [[ -z "$plugin" || "$plugin" == \#* ]] && continue
        grep -qx "$plugin" <<<"$installed" || run asdf plugin add "$plugin"
    done <"$HOME/.tool-versions"
    cd "$HOME"  # asdf install reads ./.tool-versions
    attempt "asdf runtimes" run asdf install
    # pnpm and yarn come from Node's corepack rather than their own installs.
    attempt "corepack (pnpm, yarn)" run asdf exec corepack enable
    run asdf reshim
    mkdir -p "$HOME/.config/fish/completions"
    $DRY_RUN || asdf completion fish >"$HOME/.config/fish/completions/asdf.fish"
}

set_login_shell() {
    step "fish as login shell"
    local fish="$BREW_PREFIX/bin/fish"
    if [[ ! -x "$fish" ]]; then
        info "fish is not installed, skipping"
        return
    fi
    if ! grep -qx "$fish" /etc/shells; then
        if $DRY_RUN; then
            info "would add $fish to /etc/shells"
        else
            echo "$fish" | sudo -A tee -a /etc/shells >/dev/null
        fi
    fi
    if [[ "$(dscl . -read "$HOME" UserShell | awk '{print $2}')" == "$fish" ]]; then
        info "already the login shell"
    else
        run sudo -A chsh -s "$fish" "$USER"
    fi
}

install_fish_plugins() {
    step "fish plugins"
    local fish="$BREW_PREFIX/bin/fish"
    [[ -x "$fish" ]] || { info "fish is not installed, skipping"; return; }
    attempt "fish plugins" run "$fish" -c '
        if not functions -q fisher
            curl -fsSL https://raw.githubusercontent.com/jorgebucaran/fisher/main/functions/fisher.fish | source
        end
        fisher update'
}

create_local_config() {
    step "Local, untracked config"
    local local_fish="$HOME/.config/local.fish"
    if [[ -e "$local_fish" ]]; then
        info "$local_fish exists"
    else
        run cp "$HOME/.config/local.fish.example" "$local_fish"
        run chmod 600 "$local_fish"
        info "fill in secrets and machine-specific values in $local_fish"
    fi
}

apply_macos_defaults() {
    step "macOS defaults"
    attempt "macOS defaults" run bash "$HOME/.dotfiles/macos-defaults.sh"
}

# Homebrew resets sudo's cached credentials on every run, so a single
# `sudo -v` up front would not last. Instead the password is asked once and
# served to sudo through SUDO_ASKPASS (which Homebrew honours) from a private
# temporary directory that is removed when the installer exits.
ask_sudo_password_once() {
    local dir password attempt error
    dir=$(mktemp -d)
    # Expand $dir now: it is local and gone by the time the trap runs.
    # shellcheck disable=SC2064
    trap "rm -rf '$dir'" EXIT
    printf '#!/bin/sh\ncat "%s/password"\n' "$dir" >"$dir/askpass"
    chmod 700 "$dir/askpass"
    export SUDO_ASKPASS="$dir/askpass"

    for attempt in 1 2 3; do
        read -r -s -p "Password (for sudo): " password </dev/tty
        echo >/dev/tty
        (umask 077 && printf '%s\n' "$password" >"$dir/password")
        sudo -k
        if error=$(sudo -A -v 2>&1); then
            return
        fi
        info "sudo refused (attempt $attempt of 3): ${error:-no message}"
    done
    exit 1
}

main() {
    $DRY_RUN && info "dry run: nothing will be changed"
    if ! $DRY_RUN; then
        ask_sudo_password_once
    fi

    install_command_line_tools
    install_homebrew
    install_dotfiles
    install_packages
    install_optional_packages
    install_emacs_config
    install_runtimes
    set_login_shell
    install_fish_plugins
    create_local_config
    apply_macos_defaults

    if ((${#FAILED[@]})); then
        step "Done, except for:"
        printf '    - %s\n' "${FAILED[@]}"
        info "fix those (details are in the output above) and re-run; finished steps are skipped"
        exit 1
    fi
    step "Done. Open a new terminal (WezTerm) to start using fish."
}

# Called last so that, when piped from curl, bash has read the whole script
# before any step runs and nothing can consume it from stdin.
main "$@"
