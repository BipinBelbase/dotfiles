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
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
app="$work/TenDesks.app"
mkdir -p "$app/Contents/MacOS"
cp Info.plist "$app/Contents/"
plutil -lint "$app/Contents/Info.plist"
xcrun swiftc -parse-as-library -swift-version 5 -O -target "$(uname -m)-apple-macosx13.0" \
    Core.swift Yabai.swift Mac.swift Question.swift main.swift -o "$app/Contents/MacOS/TenDesks"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
if [[ ${1:-} != --check ]]; then
    mkdir -p "$HOME/Applications"
    if [[ -e "$dest" ]]; then mv "$dest" "$work/previous.app"; fi
    if ! mv "$app" "$dest"; then
        if [[ -d "$work/previous.app" ]]; then mv "$work/previous.app" "$dest"; fi
        exit 1
    fi
    echo "Installed $dest"
fi
