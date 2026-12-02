# Portable environment. Machine-specific values and secrets belong in
# ~/.config/local.fish (untracked), see local.fish.example.

if test -x /opt/homebrew/bin/brew
    /opt/homebrew/bin/brew shellenv fish | source
end

for dir in ~/.local/bin ~/bin ~/go/bin ~/.orbstack/bin ~/.foundry/bin \
        ~/google-cloud-sdk/bin /opt/homebrew/opt/openssl@3/bin \
        /nix/var/nix/profiles/default/bin
    test -d $dir; and fish_add_path --global $dir
end

# asdf-managed runtimes (see ~/.tool-versions) take precedence over Homebrew's.
fish_add_path --global --move ~/.asdf/shims

set -gx EDITOR emacs
set -gx KUBE_EDITOR emacs
set -gx USE_GKE_GCLOUD_AUTH_PLUGIN True
set -gx GITHUB_USER_NAME DragosDumitrache

set -g fish_greeting
set -g FZF_COMPLETE 0

# Keep zoxide's jump list to real projects (colon-separated globs).
set -gx _ZO_EXCLUDE_DIRS "$HOME:$HOME/Library/*:/tmp:/tmp/*:/private/*"
