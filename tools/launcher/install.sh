#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
if (( $# > 1 )); then
    echo "Choose only one installer action" >&2
    exit 2
fi
case "${1:-}" in
    ""|--check|--uninstall) ;;
    *) echo "Usage: $0 [--check|--uninstall]" >&2; exit 2 ;;
esac
[[ $(uname -s) == Darwin ]] || { echo "Requires macOS" >&2; exit 1; }
dest="$HOME/Applications/TenDesks.app"
if [[ ${1:-} != --check && -L "$HOME/Applications" ]]; then
    echo "Refusing to modify a linked Applications directory" >&2
    exit 1
fi
if [[ ${1:-} != --check && ( -e "$dest" || -L "$dest" ) ]]; then
    if [[ -L "$dest" || $(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$dest/Contents/Info.plist") != local.dotfiles.TenDesks ]]; then
        echo "Refusing to replace an unfamiliar app at $dest" >&2
        exit 1
    fi
fi
if [[ ${1:-} == --uninstall ]]; then
    rm -rf -- "$dest"
    exit
fi
if [[ ${1:-} == --check ]]; then
    work=$(mktemp -d)
else
    mkdir -p "$HOME/Applications"
    work=$(mktemp -d "$HOME/Applications/.TenDesks-update.XXXXXXXX")
fi
app="$work/TenDesks.app"
previous="$work/previous.app"

cleanup() {
    trap '' HUP INT TERM
    if [[ -d "$previous" ]]; then
        if [[ ! -e "$dest" && ! -L "$dest" ]] && mv "$previous" "$dest"; then
            echo "Restored $dest" >&2
        else
            echo "Previous app retained at $previous" >&2
        fi
    fi
    # Never recursively remove the directory that could hold the only backup.
    rm -rf -- "$app"
    rmdir "$work" 2>/dev/null || true
}
trap cleanup EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM
mkdir -p "$app/Contents/MacOS"
cp Info.plist "$app/Contents/"
plutil -lint "$app/Contents/Info.plist"
xcrun swiftc -parse-as-library -swift-version 5 -O -target "$(uname -m)-apple-macosx13.0" \
    Core.swift Yabai.swift Mac.swift Question.swift Claude.swift main.swift -o "$app/Contents/MacOS/TenDesks"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
if [[ ${1:-} != --check ]]; then
    if [[ -e "$dest" ]]; then mv "$dest" "$previous"; fi
    mv "$app" "$dest"
    codesign --verify --strict "$dest"
    rm -rf -- "$previous"
    echo "Installed $dest"
fi
