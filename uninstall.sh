#!/bin/bash
# terminal-setup - uninstaller. On a Mac you can also type: terminal-setup uninstall
here="$(cd "$(dirname "$0")" && pwd)"
case "$(uname -s)" in
    Darwin)
        if [ -f "$HOME/.terminal-setup/uninstall.sh" ]; then
            exec bash "$HOME/.terminal-setup/uninstall.sh" "$@"
        fi
        exec bash "$here/macos/uninstall.sh" "$@" ;;
    MINGW*|MSYS*|CYGWIN*) echo "On Windows, double-click uninstall.cmd instead."; exit 1 ;;
    *) echo "This system is not supported yet (macOS and Windows only)."; exit 1 ;;
esac
