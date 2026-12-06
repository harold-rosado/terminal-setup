#!/bin/bash
# ============================================================================
#  terminal-setup - installer for macOS
#    bash install.sh                       asks before changing anything
#    bash install.sh --dry-run             shows what it would do
#    bash install.sh --theme colorful --yes   no questions
#    bash install.sh --detailed            shows all technical details
#    bash install.sh --skip-packages       does not install programs
# ============================================================================

TS_SRC="$(cd "$(dirname "$0")" && pwd)"
TS_ROOT="$(cd "$TS_SRC/.." && pwd)"
. "$TS_SRC/lib.sh"

theme=""; dry_run=0; skip_packages=0; TS_YES=0
while [ $# -gt 0 ]; do
    case "$1" in
        --theme) theme="$2"; shift ;;
        --theme=*) theme="${1#--theme=}" ;;
        -y|--yes) TS_YES=1 ;;
        --dry-run) dry_run=1 ;;
        --skip-packages) skip_packages=1 ;;
        --detailed) TS_DETAILED=1 ;;
        *) ts_err "Unknown option: $1"; exit 1 ;;
    esac
    shift
done

if [ "$(uname -s)" != "Darwin" ] && [ -z "$TERMINAL_SETUP_TEST" ]; then
    ts_err "This installer is for macOS. On Windows, use install.cmd."
    exit 1
fi
case "$theme" in ""|minimal|colorful) ;; *)
    ts_err "Unknown theme '$theme'. Options: minimal, colorful"; exit 1 ;;
esac

printf '\n  %sterminal-setup%s %s· your terminal, ready for coding%s\n' "$C_BOLD" "$C_RESET" "$C_DIM" "$C_RESET"

# --- Theme -----------------------------------------------------------------------
if [ -z "$theme" ]; then
    if [ "$TS_YES" = "1" ]; then
        theme="$(ts_active_theme)"
    else
        ts_choose_theme 'Choose a theme (you can change it later with "terminal-setup theme")' "$(ts_active_theme)"
        theme="$TS_CHOICE"
    fi
fi

# --- What is missing ---------------------------------------------------------------
need_brew=0; need_starship=0; need_font=0; need_suggest=0
ts_find_brew || need_brew=1
command -v starship >/dev/null 2>&1 || { [ -n "$HOMEBREW_PREFIX" ] && [ -x "$HOMEBREW_PREFIX/bin/starship" ]; } || need_starship=1
ts_font_installed || need_font=1
ts_autosuggest_file >/dev/null || need_suggest=1
[ "$skip_packages" = "1" ] && { need_brew=0; need_starship=0; need_font=0; need_suggest=0; }
# Homebrew is only needed if something has to be installed
[ "$need_starship$need_font$need_suggest" = "000" ] && need_brew=0

in_terminal_app=0
[ "$TERM_PROGRAM" = "Apple_Terminal" ] && in_terminal_app=1

missing=""
[ "$need_brew" = "1" ]     && missing="$missing, Homebrew"
[ "$need_starship" = "1" ] && missing="$missing, Starship"
[ "$need_font" = "1" ]     && missing="$missing, $TS_FONT_NAME"
[ "$need_suggest" = "1" ]  && missing="$missing, zsh-autosuggestions"
missing="${missing#, }"

theme_name="Minimal"; [ "$theme" = "colorful" ] && theme_name="Colorful"
targets="zsh and bash"; [ "$in_terminal_app" = "1" ] && targets="zsh, bash and Terminal"
echo
[ -n "$missing" ] && ts_note "Will install: $missing"
ts_note "Will set up:  $targets ($theme_name theme)"
[ "$need_brew" = "1" ] && ts_note "Homebrew installs programs on macOS. It will ask for your Mac password." "$C_DIM"
echo

if [ "$dry_run" = "1" ]; then
    ts_note "Preview only: nothing was changed." "$C_GREEN"
    echo; exit 0
fi

question="Apply changes?"; [ -n "$missing" ] && question="Install now?"
if ! ts_yes_no "  $question" y; then
    echo; ts_note "Nothing was changed."; echo; exit 0
fi
echo

ts_start_log install
backup_dir="$TS_HOME/backups/$(date +%Y%m%d-%H%M%S)"
mkdir -p "$backup_dir"
ts_log "Theme: $theme - backup dir: $backup_dir"
ts_state_set version "$TS_VERSION"

# --- Files of terminal-setup -------------------------------------------------------
ts_task "Copying files"
for f in lib.sh init.sh theme.sh uninstall.sh; do
    cp "$TS_SRC/$f" "$TS_HOME/$f" || ts_task_fail "could not copy $f"
done
ts_install_themes "$TS_ROOT/themes"
printf '%s' "$theme" > "$TS_HOME/active-theme"
ts_task_end

# --- Programs ----------------------------------------------------------------------
if [ "$need_brew" = "1" ]; then
    ts_note "Installing Homebrew (follow its instructions and type your password)" "$C_CYAN"
    echo
    ts_log "> Homebrew official installer"
    if /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"; then
        echo
        ts_task "Setting up Homebrew"
        if ts_find_brew; then
            ts_state_set installed_homebrew 1
            # The line Homebrew asks you to add, so it is found in new terminals
            brew_bin="$(command -v brew)"
            if ! grep -qs "brew shellenv" "$HOME/.zprofile"; then
                ts_backup_file "$HOME/.zprofile" "$backup_dir"
                printf '\neval "$(%s shellenv)"\n' "$brew_bin" >> "$HOME/.zprofile"
            fi
            ts_task_end
        else
            ts_task_fail "brew not found after install"; ts_task_end
        fi
    else
        ts_err "Homebrew was not installed. Programs will be skipped."
    fi
fi

brew_install() {   # $1 = label, $2 = state key, rest = brew arguments
    local label="$1" key="$2"; shift 2
    ts_task "$label"
    if ! command -v brew >/dev/null 2>&1; then ts_task_end fail; return 1; fi
    if ts_run brew install "$@"; then
        ts_state_set "$key" 1
        ts_task_end
    else
        ts_task_end fail
        ts_note "See the details in: $TS_LOG" "$C_DIM"
    fi
}
[ "$need_starship" = "1" ] && brew_install "Installing Starship" installed_starship starship
[ "$need_font" = "1" ]     && brew_install "Installing the font" installed_font --cask "$TS_FONT_CASK"
[ "$need_suggest" = "1" ]  && brew_install "Installing suggestions" installed_autosuggestions zsh-autosuggestions

# --- Shells --------------------------------------------------------------------------
block='[ -f "$HOME/.terminal-setup/init.sh" ] && . "$HOME/.terminal-setup/init.sh"'

setup_shell_file() {   # $1 = state key, $2 = file
    if [ ! -f "$2" ]; then
        ts_state_set "created_$1" 1
        touch "$2"
    else
        ts_backup_file "$2" "$backup_dir"
    fi
    ts_state_put "file_$1" "$2"
    ts_add_block "$2" "$block"
}

ts_task "Setting up zsh"
zshrc="${ZDOTDIR:-$HOME}/.zshrc"
setup_shell_file zshrc "$zshrc"
ts_task_end

ts_task "Setting up bash"
# bash on macOS reads the first of these files that exists
bash_login=""
for f in "$HOME/.bash_profile" "$HOME/.bash_login" "$HOME/.profile"; do
    [ -f "$f" ] && { bash_login="$f"; break; }
done
[ -z "$bash_login" ] && bash_login="$HOME/.bash_profile"
setup_shell_file bash_login "$bash_login"
[ -f "$HOME/.bashrc" ] && setup_shell_file bashrc "$HOME/.bashrc"
ts_task_end

# --- Terminal.app ---------------------------------------------------------------------
if [ "$in_terminal_app" = "1" ]; then
    ts_task "Setting up Terminal"
    profile="$(ts_terminal_app 'name of default settings')"
    ts_log "Terminal profile: $profile"
    if [ -z "$profile" ]; then
        ts_task_warn "could not read Terminal settings"
    else
        # The "Basic" profile is white; the themes are made for a dark background
        if [ "$profile" = "Basic" ]; then
            startup="$(ts_terminal_app 'name of startup settings')"
            if ts_terminal_app 'set default settings to settings set "Pro"' >/dev/null \
               && ts_terminal_app 'set startup settings to settings set "Pro"' >/dev/null; then
                ts_state_set terminal_default "$profile"
                ts_state_set terminal_startup "${startup:-$profile}"
                ts_state_put terminal_set_profile "Pro"
                profile="Pro"
            else
                ts_task_warn "could not switch to the Pro profile"
            fi
        fi
        if ts_font_installed || [ -n "$(ts_state_get installed_font)" ]; then
            old_font="$(ts_terminal_app "font name of settings set \"$profile\"")"
            old_size="$(ts_terminal_app "font size of settings set \"$profile\"")"
            if [ "$old_font" != "$TS_FONT_PS" ]; then
                if ts_terminal_app "set font name of settings set \"$profile\" to \"$TS_FONT_PS\"" >/dev/null; then
                    ts_state_set terminal_profile "$profile"
                    ts_state_set terminal_font "$old_font"
                    ts_state_set terminal_font_size "$old_size"
                else
                    ts_task_warn "could not set the font"
                fi
            fi
        fi
    fi
    ts_task_end
fi

# --- Done ------------------------------------------------------------------------------
echo
ts_note "Ready. Open a new terminal window to see it." "$C_GREEN"
if [ "$in_terminal_app" = "0" ]; then
    ts_note "In iTerm2, VS Code or other apps, choose \"$TS_FONT_NAME\" as the font." "$C_DIM"
fi
echo
ts_note "  terminal-setup theme       switch theme" "$C_DIM"
ts_note "  terminal-setup config      change colors and extras" "$C_DIM"
ts_note "  terminal-setup uninstall   put everything back" "$C_DIM"
echo
