#!/bin/bash
# terminal-setup - installer. On a Mac, open Terminal and run:  bash install.sh
here="$(cd "$(dirname "$0")" && pwd)"
case "$(uname -s)" in
    Darwin) exec bash "$here/macos/install.sh" "$@" ;;
    MINGW*|MSYS*|CYGWIN*) echo "On Windows, double-click install.cmd instead."; exit 1 ;;
    *) echo "This system is not supported yet (macOS and Windows only)."; exit 1 ;;
esac
