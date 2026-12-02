# Keeps every open fish shell's colours in step with the macOS appearance.
# fish only learns the terminal's light/dark state at startup (WezTerm does
# not send change notifications), so:
#   - `theme` sets the universal __theme_appearance, which reaches all shells;
#   - a shell re-checks macOS when its terminal regains focus, covering changes
#     made in System Settings or Control Center.

status is-interactive; or return

function __theme_macos_appearance -d "light or dark, from the macOS setting"
    if defaults read -g AppleInterfaceStyle &>/dev/null
        echo dark
    else
        echo light
    end
end

function __theme_apply -a appearance
    test "$appearance" = "$__theme_applied"; and return
    set -g __theme_applied $appearance
    fish_config theme choose dracula --color-theme=$appearance
end

function __theme_on_change --on-variable __theme_appearance
    __theme_apply $__theme_appearance
end

function __theme_on_focus --on-event fish_focus_in
    __theme_apply (__theme_macos_appearance)
end

__theme_apply (__theme_macos_appearance)
