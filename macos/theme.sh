#!/bin/bash
# ============================================================================
#  terminal-setup - switch theme (run by "terminal-setup theme")
#    bash theme.sh                  shows the menu
#    bash theme.sh --theme colorful switches without asking
# ============================================================================

. "$(cd "$(dirname "$0")" && pwd)/lib.sh"

choice=""
while [ $# -gt 0 ]; do
    case "$1" in
        --theme) choice="$2"; shift ;;
        --theme=*) choice="${1#--theme=}" ;;
    esac
    shift
done

if [ -n "$choice" ]; then
    case "$choice" in minimal|colorful) ;; *)
        ts_err "There is no '$choice' theme. Options: minimal, colorful"; exit 1 ;;
    esac
else
    ts_choose_theme "Choose a theme" "$(ts_active_theme)"
    choice="$TS_CHOICE"
fi

if ts_theme_edited "$choice"; then
    echo
    if ts_yes_no "  This theme has your custom colors. Go back to the original colors?" n; then
        saved="$(ts_reset_theme "$choice")"
        ts_note "Your colors were saved in: $saved" "$C_DIM"
    fi
fi

printf '%s' "$choice" > "$TS_HOME/active-theme"
echo
ts_note "Done: $choice theme. You will see it on the next command." "$C_GREEN"
ts_note "To change its colors: terminal-setup config" "$C_DIM"
echo
