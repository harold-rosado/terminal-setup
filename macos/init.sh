# ============================================================================
#  terminal-setup - managed init for zsh and bash on macOS
#  Loaded by your ~/.zshrc (and ~/.bash_profile). Do not edit it: it is
#  replaced when you reinstall. Type "terminal-setup" to see the options.
# ============================================================================

# Only for interactive shells, and only once
case $- in *i*) ;; *) return 0 ;; esac
[ -n "$__TS_LOADED" ] && return 0
__TS_LOADED=1
__ts_home="$HOME/.terminal-setup"

# Homebrew's folder (Apple silicon: /opt/homebrew, Intel: /usr/local)
__ts_brew_prefix="${HOMEBREW_PREFIX:-}"
if [ -z "$__ts_brew_prefix" ]; then
    if [ -x /opt/homebrew/bin/brew ]; then __ts_brew_prefix=/opt/homebrew
    elif [ -x /usr/local/bin/brew ]; then __ts_brew_prefix=/usr/local; fi
fi

# --- Active theme --------------------------------------------------------------
__ts_apply_theme() {
    local theme="minimal" config
    [ -f "$__ts_home/active-theme" ] && theme="$(tr -d '[:space:]' < "$__ts_home/active-theme")"
    config="$__ts_home/themes/$theme.toml"
    [ -f "$config" ] || config="$__ts_home/themes/minimal.toml"
    export STARSHIP_CONFIG="$config"
}
__ts_apply_theme

# --- Colors in file listings (ls) ---------------------------------------------------
# Folders in bold blue. Skipped if you already set your own colors.
[ -z "$CLICOLOR" ] && export CLICOLOR=1
[ -z "$LSCOLORS" ] && export LSCOLORS="Exfxcxdxbxegedabagacad"

# --- Suggestions and history ---------------------------------------------------------
if [ -n "$ZSH_VERSION" ]; then
    # Gray suggestions from your history: press → to accept
    if [ -n "$__ts_brew_prefix" ] && [ -f "$__ts_brew_prefix/share/zsh-autosuggestions/zsh-autosuggestions.zsh" ]; then
        . "$__ts_brew_prefix/share/zsh-autosuggestions/zsh-autosuggestions.zsh"
    fi
    # Tab opens a menu you can move through with the arrow keys
    if ! (( $+functions[compdef] )); then
        autoload -Uz compinit && compinit -i
    fi
    zstyle ':completion:*' menu select
    # ↑ / ↓ search the history for commands that start with what you typed
    autoload -Uz up-line-or-beginning-search down-line-or-beginning-search
    zle -N up-line-or-beginning-search
    zle -N down-line-or-beginning-search
    bindkey '^[[A' up-line-or-beginning-search
    bindkey '^[OA' up-line-or-beginning-search
    bindkey '^[[B' down-line-or-beginning-search
    bindkey '^[OB' down-line-or-beginning-search
elif [ -n "$BASH_VERSION" ]; then
    bind '"\e[A": history-search-backward' 2>/dev/null
    bind '"\e[B": history-search-forward' 2>/dev/null
fi

# --- Prompt with Starship ------------------------------------------------------------
__ts_starship="$(command -v starship 2>/dev/null)"
if [ -z "$__ts_starship" ] && [ -n "$__ts_brew_prefix" ] && [ -x "$__ts_brew_prefix/bin/starship" ]; then
    __ts_starship="$__ts_brew_prefix/bin/starship"
fi
if [ -n "$__ts_starship" ]; then
    if [ -n "$ZSH_VERSION" ]; then
        eval "$("$__ts_starship" init zsh)"
    elif [ -n "$BASH_VERSION" ]; then
        eval "$("$__ts_starship" init bash)"
    fi
fi
unset __ts_starship

# --- "terminal-setup" command --------------------------------------------------------
terminal-setup() {
    case "$1" in
        theme)
            bash "$__ts_home/theme.sh" && __ts_apply_theme ;;
        config|colors)
            echo
            printf '  \033[37mChange the colors at the top or turn on extras (Node.js, Python, time...)\033[0m\n'
            printf '  \033[37mat the end. Save the file and you will see it on the next command. File:\033[0m\n'
            printf '  \033[36m%s\033[0m\n' "$STARSHIP_CONFIG"
            echo
            if command -v code >/dev/null 2>&1; then code "$STARSHIP_CONFIG"; else open -t "$STARSHIP_CONFIG"; fi
            ;;
        uninstall)
            bash "$__ts_home/uninstall.sh" ;;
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
