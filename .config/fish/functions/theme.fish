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
end
