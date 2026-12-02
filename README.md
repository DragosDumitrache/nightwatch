# Nightwatch dotfiles

macOS dotfiles kept as a bare git repo: the git data lives in `~/.cfg`
and the files are checked out directly into `~`.

## New machine

```sh
curl -fsSL https://raw.githubusercontent.com/DragosDumitrache/nightwatch/main/.dotfiles/install.sh | bash
```

Or, where downloading scripts is blocked, clone it and run the installer from
the clone (needs git, from `xcode-select --install`):

```sh
git clone --bare https://github.com/DragosDumitrache/nightwatch.git ~/.cfg
git --git-dir=$HOME/.cfg show main:.dotfiles/install.sh | bash
```

This installs the Xcode command line tools and Homebrew, checks the dotfiles
out into `~` (any files they would overwrite are moved to
`~/.dotfiles-backup/<timestamp>/`), installs the Brewfile, asks about each
optional package, clones the Emacs config
([emacs.d](https://github.com/DragosDumitrache/emacs.d), private, so it asks
to log in to GitHub) into `~/.config/emacs`, installs the asdf runtimes, makes
fish the login shell, installs the fish plugins and applies the macOS defaults.

It is safe to re-run at any time: `~/.dotfiles/install.sh`, or
`~/.dotfiles/install.sh --dry-run` to see what it would do.

## Machine with an older checkout

Run the same `curl` command. It pulls instead of cloning, and keeps the
machine's `fish_variables` (which older revisions tracked). If the pull is
blocked by local changes, it stops: commit or stash them with
`git --git-dir=$HOME/.cfg --work-tree=$HOME stash`, then run it again.

Afterwards, fill in `~/.config/local.fish` (created from
[`local.fish.example`](.config/local.fish.example)): secrets and
machine-specific environment go there, never in the repo.

## Day to day

`dot` is git for this repo, e.g. `dot status`, `dot add -u`, `dot commit`,
`dot push`. Untracked files are hidden, so add new ones explicitly.

| What | Where |
| --- | --- |
| Packages | [`.dotfiles/Brewfile`](.dotfiles/Brewfile), optional extras in [`Brewfile.optional`](.dotfiles/Brewfile.optional) |
| Language runtimes (asdf) | [`.tool-versions`](.tool-versions) |
| macOS settings | [`.dotfiles/macos-defaults.sh`](.dotfiles/macos-defaults.sh) |
| fish | [`.config/fish`](.config/fish): environment in `conf.d/env.fish`, plugins in `fish_plugins` (managed by fisher) |
| Prompt | [`.config/starship.toml`](.config/starship.toml) |
| Terminal | [`.wezterm.lua`](.wezterm.lua) |
| git | [`.gitconfig`](.gitconfig); identity and signing key in the untracked `~/.gitconfig.local` |

## Light and dark mode

WezTerm, fish, starship and delta all follow the macOS appearance
(Catppuccin Latte when light, Mocha when dark). `theme` toggles the whole
Mac between the two; `theme light` and `theme dark` set it directly.
