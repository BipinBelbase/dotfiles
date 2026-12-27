#!/bin/bash
# Build a private, disposable launcher bundle. No installation or hotkey changes.
set -euo pipefail
cd "$(dirname "$0")"
case "${1:-}" in
  ""|--check|--check-ai) ;;
  *) echo "Usage: $0 [--check|--check-ai]" >&2; exit 2 ;;
esac

build=$(mktemp -d "${TMPDIR:-/tmp}/dotfiles-launcher.XXXXXX")
app="$build/Launcher.app"
mkdir -p "$app/Contents/MacOS"
cp Info.plist "$app/Contents/"
plutil -lint "$app/Contents/Info.plist"
xcrun swiftc -module-cache-path "$build/cache" main.swift catalog.swift -o "$app/Contents/MacOS/Launcher"
if [[ -n "${1:-}" ]]; then
  "$app/Contents/MacOS/Launcher" "$1"
else
  printf 'To reopen this preview, run: open "%s"\n' "$app"
  open "$app"
fi
