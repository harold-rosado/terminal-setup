# ============================================================================
#  terminal-setup - managed Git Bash init
#  Loaded by your ~/.bashrc. Do not edit it: it is replaced when you reinstall.
#  Type "terminal-setup" in the terminal to see the options.
# ============================================================================

# Load only once (~/.bash_profile and ~/.bashrc may both include it)
[ -n "$__TS_LOADED" ] && return 0
__TS_LOADED=1
__ts_home="$HOME/.terminal-setup"

# Points Starship to the active theme. starship.exe is a Windows program,
# so it gets a Windows-style path (C:/Users/...).
__ts_apply_theme() {
    local theme="minimal" config
    [ -f "$__ts_home/active-theme" ] && theme="$(tr -d '[:space:]' < "$__ts_home/active-theme")"
    config="$__ts_home/themes/$theme.toml"
    [ -f "$config" ] || config="$__ts_home/themes/minimal.toml"
    if command -v cygpath >/dev/null 2>&1; then config="$(cygpath -m "$config")"; fi
    export STARSHIP_CONFIG="$config"
}
__ts_apply_theme

# --- Prompt with Starship ------------------------------------------------------
if command -v starship >/dev/null 2>&1; then
    eval "$(starship init bash)"
fi

# --- "terminal-setup" command ----------------------------------------------------
__ts_yes_no() {   # $1 = question, $2 = default (y/n)
    local answer hint="y/N"; [ "$2" = "y" ] && hint="Y/n"
    while true; do
        read -r -p "$1 [$hint] " answer
        answer="${answer%$'\r'}"
        answer="${answer:-$2}"
        case "$answer" in
            [yY]|[yY][eE][sS]) return 0 ;;
            [nN]|[nN][oO])     return 1 ;;
        esac
        printf '     \033[90mPlease type Y (yes) or N (no).\033[0m\n'
    done
}

__ts_theme() {
    local current choice default=1 live orig backup
    current="$(tr -d '[:space:]' < "$__ts_home/active-theme" 2>/dev/null)"
    [ "$current" = "colorful" ] && default=2
    echo
    echo "  Choose a theme"
    echo
    printf '     1) Minimal    \033[38;2;148;163;184muser \033[38;2;125;211;252mapi \033[38;2;196;181;253mmain \033[38;2;253;230;138m@a1b2c3d \033[38;2;52;211;153m➜\033[0m\n'
    printf '     2) Colorful   \033[38;2;241;245;249;48;2;71;85;105m user \033[0m \033[38;2;15;23;42;48;2;125;211;252m api \033[0m \033[38;2;15;23;42;48;2;196;181;253m main \033[0m \033[38;2;15;23;42;48;2;253;230;138m @a1b2c3d \033[0m \033[38;2;52;211;153m❯\033[0m\n'
    echo
    while true; do
        read -r -p "     Theme [$default]: " choice
        choice="${choice%$'\r'}"
        choice="${choice:-$default}"
        case "$choice" in
            1|minimal)  choice="minimal";  break ;;
            2|colorful) choice="colorful"; break ;;
        esac
    done

    live="$__ts_home/themes/$choice.toml"
    orig="$__ts_home/themes/originals/$choice.toml"
    if [ -f "$live" ] && [ -f "$orig" ] && ! cmp -s "$live" "$orig"; then
        echo
        if __ts_yes_no "  This theme has your custom colors. Go back to the original colors?" n; then
            backup="$__ts_home/backups/theme-$(date +%Y%m%d-%H%M%S)"
            mkdir -p "$backup" && cp "$live" "$backup/$choice.toml" && cp "$orig" "$live"
            printf '  \033[90mYour colors were saved in: %s\033[0m\n' "$backup/$choice.toml"
        fi
    fi

    printf '%s' "$choice" > "$__ts_home/active-theme"
    __ts_apply_theme
    echo
    printf '  \033[32mDone: %s theme. You will see it on the next command.\033[0m\n' "$choice"
    printf '  \033[90mTo change its colors: terminal-setup config\033[0m\n'
    echo
}

__ts_config() {
    local file="$STARSHIP_CONFIG"
    echo
    printf '  \033[37mChange the colors at the top or turn on extras (Node.js, Python, time...)\033[0m\n'
    printf '  \033[37mat the end. Save the file and you will see it on the next command. File:\033[0m\n'
    printf '  \033[36m%s\033[0m\n' "$file"
    echo
    if command -v code >/dev/null 2>&1; then
        code "$file"
    else
        notepad.exe "$(cygpath -w "$file")" &
    fi
}

__ts_uninstall() {
    # The uninstaller is a PowerShell script: it opens in its own window
    powershell.exe -NoProfile -Command "Start-Process -FilePath '$(cygpath -w "$__ts_home/uninstall.cmd")'"
    echo
    echo "  The uninstaller opened in a new window."
    echo
}

terminal-setup() {
    case "$1" in
        theme)     __ts_theme ;;
        config|colors) __ts_config ;;
        uninstall) __ts_uninstall ;;
        *)
            echo
            printf '  \033[36mterminal-setup\033[0m\n'
            echo "    terminal-setup theme       switch theme"
            echo "    terminal-setup config      change colors and extras of the current theme"
            echo "    terminal-setup uninstall   put the terminal back the way it was"
            echo
            ;;
    esac
}
