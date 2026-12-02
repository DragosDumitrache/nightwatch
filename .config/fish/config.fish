# Environment and PATH live in conf.d/env.fish; abbreviations in conf.d/*_abbreviations.fish.

if test -e ~/.config/local.fish
    source ~/.config/local.fish
end

status is-interactive; or return

type -q starship; and starship init fish | source
type -q zoxide; and zoxide init fish | source

set -l openclaw_completions ~/.openclaw/completions/openclaw.fish
test -e $openclaw_completions; and source $openclaw_completions
