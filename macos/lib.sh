# ============================================================================
#  terminal-setup - shared functions for the macOS scripts
#  Written for the bash that ships with macOS (3.2): no bash 4 features.
# ============================================================================

TS_VERSION="0.3.0"
TS_BEGIN="# >>> terminal-setup >>>"
TS_END="# <<< terminal-setup <<<"
TS_FONT_NAME="JetBrainsMono Nerd Font"
TS_FONT_PS="JetBrainsMonoNFM-Regular"        # font name Terminal.app uses
TS_FONT_CASK="font-jetbrains-mono-nerd-font"
TS_HOME="$HOME/.terminal-setup"
TS_STATE="$TS_HOME/state"
TS_DETAILED="${TS_DETAILED:-0}"
TS_LOG="/dev/null"

# --- Output ------------------------------------------------------------------
if [ -t 1 ]; then
    C_RESET=$'\033[0m'; C_DIM=$'\033[90m'; C_GREEN=$'\033[32m'; C_YELLOW=$'\033[33m'
    C_RED=$'\033[31m'; C_CYAN=$'\033[36m'; C_BOLD=$'\033[1m'
else
    C_RESET=""; C_DIM=""; C_GREEN=""; C_YELLOW=""; C_RED=""; C_CYAN=""; C_BOLD=""
fi

ts_start_log() {   # $1 = name (install / uninstall)
    mkdir -p "$TS_HOME/logs"
    TS_LOG="$TS_HOME/logs/$1-$(date +%Y%m%d-%H%M%S).log"
    : > "$TS_LOG"
    ts_log "terminal-setup $TS_VERSION - $1 - $(date)"
    ts_log "macOS $(sw_vers -productVersion 2>/dev/null) - $(uname -m) - shell $SHELL"
}
ts_log()   { printf '%s\n' "$*" >> "$TS_LOG"; }
ts_title() { printf '\n  %s%s%s\n\n' "$C_BOLD" "$1" "$C_RESET"; }
ts_note()  { printf '  %s%s%s\n' "${2:-}" "$1" "$C_RESET"; }
ts_err()   { printf '  %s%s%s\n' "$C_RED" "$1" "$C_RESET" >&2; ts_log "ERROR: $1"; }

TS_TASK_STATUS="ok"
ts_task() {        # $1 = label: prints "  Label ..." and waits for ts_task_end
    TS_TASK_STATUS="ok"
    ts_log ""; ts_log "== $1"
    printf '  %-34s' "$1"
}
ts_task_warn() { TS_TASK_STATUS="warn"; ts_log "WARN: $1"; }
ts_task_fail() { TS_TASK_STATUS="fail"; ts_log "FAIL: $1"; }
ts_task_end() {    # $1 = optional status override: ok / skip / warn / fail
    local s="${1:-$TS_TASK_STATUS}"
    case "$s" in
        ok)   printf '%sdone%s\n' "$C_GREEN" "$C_RESET" ;;
        skip) printf '%salready done%s\n' "$C_DIM" "$C_RESET" ;;
        warn) printf '%swith warnings%s\n' "$C_YELLOW" "$C_RESET" ;;
        fail) printf '%sfailed%s\n' "$C_RED" "$C_RESET" ;;
    esac
}

# Runs a command; its output goes to the log (or to the screen with --detailed)
ts_run() {
    ts_log "> $*"
    if [ "$TS_DETAILED" = "1" ]; then
        "$@" 2>&1 | tee -a "$TS_LOG"
        return "${PIPESTATUS[0]}"
    fi
    "$@" >> "$TS_LOG" 2>&1
}

# Y/N question. $1 = question, $2 = default (y/n). Returns 0 for yes.
# With TS_YES=1 it answers yes without asking.
ts_yes_no() {
    local answer hint="y/N"
    [ "$2" = "y" ] && hint="Y/n"
    if [ "${TS_YES:-0}" = "1" ]; then return 0; fi
    while true; do
        printf '%s [%s] ' "$1" "$hint"
        if ! IFS= read -r answer; then answer="$2"; echo; fi
        answer="${answer%$'\r'}"
        answer="${answer:-$2}"
        case "$answer" in
            [yY]|[yY][eE][sS]) return 0 ;;
            [nN]|[nN][oO])     return 1 ;;
        esac
        printf '     %sPlease type Y (yes) or N (no).%s\n' "$C_DIM" "$C_RESET"
    done
}

# --- State (key=value lines in ~/.terminal-setup/state) ------------------------
ts_state_get() {   # $1 = key -> prints the value (empty if missing)
    [ -f "$TS_STATE" ] || return 0
    awk -v k="$1" 'index($0, k "=") == 1 { v = substr($0, length(k) + 2) } END { if (v != "") print v }' "$TS_STATE"
}
ts_state_set() {   # $1 = key, $2 = value (only the first value is kept, like
                   # the Windows version: it records what was there BEFORE us)
    mkdir -p "$TS_HOME"; touch "$TS_STATE"
    if grep -q "^$1=" "$TS_STATE" 2>/dev/null; then return 0; fi
    printf '%s=%s\n' "$1" "$2" >> "$TS_STATE"
}
ts_state_put() {   # $1 = key, $2 = value (always replaces)
    mkdir -p "$TS_HOME"; touch "$TS_STATE"
    local tmp="$TS_STATE.tmp"
    grep -v "^$1=" "$TS_STATE" > "$tmp" 2>/dev/null
    printf '%s=%s\n' "$1" "$2" >> "$tmp"
    mv "$tmp" "$TS_STATE"
}

# --- Backups -------------------------------------------------------------------
# Copies a file into the backup folder (once per run) and notes where it came from
ts_backup_file() {   # $1 = file, $2 = backup dir
    [ -f "$1" ] || return 0
    local name; name="$(basename "$1")"
    mkdir -p "$2"
    [ -f "$2/$name" ] && return 0
    cp -p "$1" "$2/$name"
    printf '%s\t%s\n' "$name" "$1" >> "$2/manifest.tsv"
    ts_log "Backup: $1 -> $2/$name"
}

# --- Marked blocks in shell startup files -----------------------------------------
ts_has_block() { [ -f "$1" ] && grep -qF "$TS_BEGIN" "$1"; }

ts_add_block() {     # $1 = file, $2 = body line(s)
    if ts_has_block "$1"; then ts_remove_block "$1" >/dev/null; fi
    {
        if [ -s "$1" ]; then
            # Make sure the file ends with a newline, then leave one empty line
            [ -n "$(tail -c 1 "$1")" ] && echo
            echo
        fi
        echo "$TS_BEGIN"
        printf '%s\n' "$2"
        echo "$TS_END"
    } >> "$1"
}

# Removes the block (and the empty line added before it). Prints "empty" if
# nothing but blank lines is left in the file.
ts_remove_block() {  # $1 = file
    [ -f "$1" ] || return 0
    local tmp="$1.ts-tmp"
    awk -v b="$TS_BEGIN" -v e="$TS_END" '
        $0 == b { inblock = 1; if (held) { held = 0 }; next }
        inblock { if ($0 == e) inblock = 0; next }
        { if (held) print ""; held = 0
          if ($0 == "") { held = 1 } else { print } }
        END { if (held) print "" }
    ' "$1" > "$tmp" && cat "$tmp" > "$1" && rm -f "$tmp"
    if ! grep -q '[^[:space:]]' "$1"; then echo "empty"; fi
}

# --- Homebrew ------------------------------------------------------------------
ts_find_brew() {     # puts brew on PATH for this script if it is installed
    if command -v brew >/dev/null 2>&1; then return 0; fi
    local b
    for b in /opt/homebrew/bin/brew /usr/local/bin/brew; do
        if [ -x "$b" ]; then eval "$("$b" shellenv)"; return 0; fi
    done
    return 1
}

ts_font_installed() {
    local f
    for f in "$HOME/Library/Fonts"/JetBrainsMonoNerdFont* /Library/Fonts/JetBrainsMonoNerdFont*; do
        [ -f "$f" ] && return 0
    done
    return 1
}

ts_autosuggest_file() {   # prints the path of zsh-autosuggestions, if installed
    local p
    for p in "${HOMEBREW_PREFIX:-}" /opt/homebrew /usr/local; do
        [ -n "$p" ] && [ -f "$p/share/zsh-autosuggestions/zsh-autosuggestions.zsh" ] && {
            echo "$p/share/zsh-autosuggestions/zsh-autosuggestions.zsh"; return 0; }
    done
    return 1
}

# --- Terminal.app (only when the script runs inside it) -------------------------
ts_terminal_app() {  # $1 = AppleScript expression about Terminal
    osascript -e "tell application \"Terminal\" to $1" 2>>"$TS_LOG"
}

# --- Themes --------------------------------------------------------------------
TS_THEME_IDS="minimal colorful"

ts_theme_preview() {   # $1 = theme id
    case "$1" in
        minimal)  printf '\033[38;2;148;163;184muser \033[38;2;125;211;252mapi \033[38;2;196;181;253mmain \033[38;2;253;230;138m@a1b2c3d \033[38;2;52;211;153m➜\033[0m' ;;
        colorful) printf '\033[38;2;241;245;249;48;2;71;85;105m user \033[0m \033[38;2;15;23;42;48;2;125;211;252m api \033[0m \033[38;2;15;23;42;48;2;196;181;253m main \033[0m \033[38;2;15;23;42;48;2;253;230;138m @a1b2c3d \033[0m \033[38;2;52;211;153m❯\033[0m' ;;
    esac
}

ts_active_theme() {
    local t=""
    [ -f "$TS_HOME/active-theme" ] && t="$(tr -d '[:space:]' < "$TS_HOME/active-theme")"
    case "$t" in minimal|colorful) echo "$t" ;; *) echo "minimal" ;; esac
}

# Shows the menu and sets TS_CHOICE. $1 = header, $2 = current theme (default)
ts_choose_theme() {
    local default=1 answer
    [ "$2" = "colorful" ] && default=2
    printf '\n  %s\n\n' "$1"
    printf '     1) Minimal    '; ts_theme_preview minimal; echo
    printf '     2) Colorful   '; ts_theme_preview colorful; echo
    echo
    while true; do
        printf '     Theme [%s]: ' "$default"
        if ! IFS= read -r answer; then answer=""; echo; fi
        answer="${answer%$'\r'}"
        answer="${answer:-$default}"
        case "$answer" in
            1|minimal)  TS_CHOICE="minimal";  return 0 ;;
            2|colorful) TS_CHOICE="colorful"; return 0 ;;
        esac
    done
}

# Copies the theme files. The originals are always updated; your live copy is
# replaced only if you never edited it, so your colors survive a reinstall.
ts_install_themes() {   # $1 = source themes dir
    local id src live orig
    mkdir -p "$TS_HOME/themes/originals"
    for id in $TS_THEME_IDS; do
        src="$1/$id.toml"; live="$TS_HOME/themes/$id.toml"; orig="$TS_HOME/themes/originals/$id.toml"
        if [ ! -f "$live" ] || { [ -f "$orig" ] && cmp -s "$live" "$orig"; }; then
            cp "$src" "$live"
        fi
        cp "$src" "$orig"
    done
}

ts_theme_edited() {   # $1 = theme id
    local live="$TS_HOME/themes/$1.toml" orig="$TS_HOME/themes/originals/$1.toml"
    [ -f "$live" ] && [ -f "$orig" ] && ! cmp -s "$live" "$orig"
}

ts_reset_theme() {    # $1 = theme id; prints where the edited copy was saved
    local backup="$TS_HOME/backups/theme-$(date +%Y%m%d-%H%M%S)"
    mkdir -p "$backup"
    cp "$TS_HOME/themes/$1.toml" "$backup/$1.toml"
    cp "$TS_HOME/themes/originals/$1.toml" "$TS_HOME/themes/$1.toml"
    echo "$backup/$1.toml"
}
