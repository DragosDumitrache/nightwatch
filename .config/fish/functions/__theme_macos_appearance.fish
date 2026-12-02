function __theme_macos_appearance -d "light or dark, from the macOS setting"
    if defaults read -g AppleInterfaceStyle &>/dev/null
        echo dark
    else
        echo light
    end
end
