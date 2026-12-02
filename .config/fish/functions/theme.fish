function theme -d "Switch macOS between light and dark mode" -a mode
    # WezTerm, fish, starship and delta all follow the system appearance.
    switch "$mode"
        case '' toggle
            set mode 'not dark mode'
        case light
            set mode false
        case dark
            set mode true
        case '*'
            echo "usage: theme [toggle|light|dark]" >&2
            return 1
    end
    osascript -e "tell application \"System Events\" to tell appearance preferences to set dark mode to $mode"
    or return
    # Tell every open fish shell (see conf.d/theme_sync.fish).
    set -U __theme_appearance (__theme_macos_appearance)
end
