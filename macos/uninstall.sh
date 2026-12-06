#!/bin/bash
# ============================================================================
#  terminal-setup - uninstaller for macOS
#    bash uninstall.sh                      asks before changing anything
#    bash uninstall.sh --remove-programs    also removes what was installed
#    bash uninstall.sh --yes                no questions
# ============================================================================

. "$(cd "$(dirname "$0")" && pwd)/lib.sh"

remove_programs=0; TS_YES=0
while [ $# -gt 0 ]; do
    case "$1" in
        -y|--yes) TS_YES=1 ;;
        --remove-programs) remove_programs=1 ;;
        --detailed) TS_DETAILED=1 ;;
        *) ts_err "Unknown option: $1"; exit 1 ;;
    esac
    shift
done

zshrc="${ZDOTDIR:-$HOME}/.zshrc"
# Files that may have our block: the ones we recorded plus the usual ones
files=""
for key in zshrc bash_login bashrc; do
    f="$(ts_state_get "file_$key")"; [ -n "$f" ] && files="$files
$f"
done
for f in "$zshrc" "$HOME/.bash_profile" "$HOME/.bash_login" "$HOME/.profile" "$HOME/.bashrc"; do
    case "$files" in *"$f"*) ;; *) files="$files
$f" ;; esac
done

found=0
[ -f "$TS_STATE" ] && found=1
old_ifs="$IFS"; IFS='
'
for f in $files; do ts_has_block "$f" && found=1; done
IFS="$old_ifs"

printf '\n  %sterminal-setup%s %s· uninstall%s\n\n' "$C_BOLD" "$C_RESET" "$C_DIM" "$C_RESET"
if [ "$found" = "0" ]; then
    ts_note "terminal-setup is not installed. Nothing to do."; echo; exit 0
fi

# Programs that terminal-setup installed (Homebrew itself always stays)
programs=""
[ -n "$(ts_state_get installed_starship)" ]        && programs="$programs, Starship"
[ -n "$(ts_state_get installed_font)" ]            && programs="$programs, $TS_FONT_NAME"
[ -n "$(ts_state_get installed_autosuggestions)" ] && programs="$programs, zsh-autosuggestions"
programs="${programs#, }"

ts_note "Your terminal will go back to how it was before terminal-setup."
echo
if [ -n "$programs" ] && [ "$remove_programs" = "0" ] && [ "$TS_YES" = "0" ]; then
    ts_yes_no "  Also remove what was installed? ($programs)" n && remove_programs=1
fi
if ! ts_yes_no "  Continue?" y; then
    echo; ts_note "Nothing was changed."; echo; exit 0
fi
echo

ts_start_log uninstall
backup_dir="$TS_HOME/backups/before-uninstall-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$backup_dir"

# Themes whose colors you changed are saved before cleaning up
kept=""
for id in $TS_THEME_IDS; do
    if ts_theme_edited "$id"; then
        mkdir -p "$backup_dir/themes"
        cp "$TS_HOME/themes/$id.toml" "$backup_dir/themes/$id.toml" && kept="$kept, $id"
    fi
done
kept="${kept#, }"

# --- Shells ------------------------------------------------------------------------
ts_task "Restoring zsh and bash"
old_ifs="$IFS"; IFS='
'
for f in $files; do
    [ -f "$f" ] && ts_has_block "$f" || continue
    ts_backup_file "$f" "$backup_dir"
    result="$(ts_remove_block "$f")"
    created=""
    for key in zshrc bash_login bashrc; do
        [ "$(ts_state_get "file_$key")" = "$f" ] && [ -n "$(ts_state_get "created_$key")" ] && created=1
    done
    if [ "$result" = "empty" ] && [ -n "$created" ]; then
        rm -f "$f"; ts_log "Removed $f (terminal-setup created it)"
    else
        ts_log "Removed block from $f"
    fi
done
IFS="$old_ifs"
ts_task_end

# --- Terminal.app ---------------------------------------------------------------------
t_profile="$(ts_state_get terminal_profile)"
t_set_profile="$(ts_state_get terminal_set_profile)"
if [ -n "$t_profile$t_set_profile" ]; then
    ts_task "Restoring Terminal"
    if [ -n "$t_profile" ]; then
        current="$(ts_terminal_app "font name of settings set \"$t_profile\"")"
        # Only if it still has our font: if you changed it later, yours is kept
        if [ "$current" = "$TS_FONT_PS" ]; then
            ts_terminal_app "set font name of settings set \"$t_profile\" to \"$(ts_state_get terminal_font)\"" >/dev/null || ts_task_warn "font"
            size="$(ts_state_get terminal_font_size)"
            [ -n "$size" ] && ts_terminal_app "set font size of settings set \"$t_profile\" to $size" >/dev/null
        fi
    fi
    if [ -n "$t_set_profile" ]; then
        current="$(ts_terminal_app 'name of default settings')"
        if [ "$current" = "$t_set_profile" ]; then
            ts_terminal_app "set default settings to settings set \"$(ts_state_get terminal_default)\"" >/dev/null || ts_task_warn "profile"
            ts_terminal_app "set startup settings to settings set \"$(ts_state_get terminal_startup)\"" >/dev/null || ts_task_warn "profile"
        fi
    fi
    ts_task_end
fi

# --- Programs -----------------------------------------------------------------------
if [ "$remove_programs" = "1" ] && [ -n "$programs" ]; then
    ts_task "Removing programs"
    if ts_find_brew; then
        [ -n "$(ts_state_get installed_starship)" ]        && { ts_run brew uninstall starship || ts_task_warn starship; }
        [ -n "$(ts_state_get installed_font)" ]            && { ts_run brew uninstall --cask "$TS_FONT_CASK" || ts_task_warn font; }
        [ -n "$(ts_state_get installed_autosuggestions)" ] && { ts_run brew uninstall zsh-autosuggestions || ts_task_warn autosuggestions; }
    else
        ts_task_warn "brew not found"
    fi
    ts_task_end
fi
homebrew_ours="$(ts_state_get installed_homebrew)"

# --- terminal-setup's own files (backups and logs stay) ----------------------------------
for item in "$TS_HOME"/* "$TS_HOME"/.[!.]*; do
    [ -e "$item" ] || continue
    case "$(basename "$item")" in backups|logs) ;; *) rm -rf "$item" ;; esac
done

echo
ts_note "Done. Open a new terminal window to see your old terminal." "$C_GREEN"
[ -n "$kept" ] && ts_note "Your colors ($kept) were saved in: $backup_dir/themes" "$C_DIM"
[ -n "$homebrew_ours" ] && ts_note "Homebrew stays installed: other programs may use it." "$C_DIM"
if [ "$remove_programs" = "0" ] && [ -n "$programs" ]; then
    ts_note "These programs stay installed: $programs" "$C_DIM"
fi
ts_note "Backups: $TS_HOME/backups" "$C_DIM"
echo
