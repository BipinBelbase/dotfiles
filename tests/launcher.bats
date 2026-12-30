#!/usr/bin/env bats

@test "launcher core type-checks without imports from the AppKit target" {
  command -v swiftc >/dev/null || skip "Swift unavailable"
  swiftc -swift-version 5 -typecheck "$BATS_TEST_DIRNAME/../tools/launcher/Core.swift"
}

@test "launcher core and fake desktop actions" {
  command -v swiftc >/dev/null || skip "Swift unavailable"
  cd "$BATS_TEST_DIRNAME/.." || return 1
  swiftc -swift-version 5 tools/launcher/Core.swift tools/launcher/Yabai.swift tools/launcher/Claude.swift tests/LauncherTests.swift -o "$BATS_TEST_TMPDIR/check"
  "$BATS_TEST_TMPDIR/check" stow/yabai/.config/yabai/yabairc
}

@test "build and verify the launcher without installing" {
  [ "$(uname -s)" = Darwin ] || skip "AppKit requires macOS"
  cd "$BATS_TEST_DIRNAME/.." || return 1
  HOME="$BATS_TEST_TMPDIR" tools/launcher/install.sh --check
  [ ! -e "$BATS_TEST_TMPDIR/Applications/TenDesks.app" ]
}

@test "installer round trip in an isolated home preserves unrelated apps" {
  [ "$(uname -s)" = Darwin ] || skip "AppKit requires macOS"
  cd "$BATS_TEST_DIRNAME/.." || return 1
  export HOME="$BATS_TEST_TMPDIR"
  local app="$HOME/Applications/TenDesks.app"
  tools/launcher/install.sh
  [ -x "$app/Contents/MacOS/TenDesks" ]
  codesign --verify --strict "$app"
  tools/launcher/install.sh --uninstall
  [ ! -e "$app" ]
  mkdir -p "$app"
  touch "$app/sentinel"
  run tools/launcher/install.sh --uninstall
  [ "$status" -ne 0 ]
  [ -f "$app/sentinel" ]
}

@test "installer rejects conflicting actions before touching an app" {
  cd "$BATS_TEST_DIRNAME/.." || return 1
  export HOME="$BATS_TEST_TMPDIR"
  mkdir -p "$HOME/Applications/TenDesks.app"
  run tools/launcher/install.sh --uninstall --check
  [ "$status" -eq 2 ]
  [ -d "$HOME/Applications/TenDesks.app" ]
}

@test "installer refuses linked installation paths" {
  cd "$BATS_TEST_DIRNAME/.." || return 1
  export HOME="$BATS_TEST_TMPDIR"
  mkdir -p "$HOME/bin" "$HOME/elsewhere"
  printf '#!/bin/sh\necho Darwin\n' > "$HOME/bin/uname"
  chmod +x "$HOME/bin/uname"
  export PATH="$HOME/bin:$PATH"
  ln -s "$HOME/elsewhere" "$HOME/Applications"
  run tools/launcher/install.sh --uninstall
  [ "$status" -eq 1 ]
  [[ "$output" == *"linked Applications"* ]]
  unlink "$HOME/Applications"
  mkdir "$HOME/Applications"
  ln -s "$HOME/elsewhere" "$HOME/Applications/TenDesks.app"
  run tools/launcher/install.sh --uninstall
  [ "$status" -eq 1 ]
  [ -L "$HOME/Applications/TenDesks.app" ]
}

# Exercise the real installer control flow with fake Apple tools and a private HOME.
prepare_update() {
  export HOME="$BATS_TEST_TMPDIR/update home"
  export PATH="$HOME/bin:$PATH"
  dest="$HOME/Applications/TenDesks.app"
  mkdir -p "$HOME/bin" "$dest"
  touch "$dest/original"
  cp "$BATS_TEST_DIRNAME/../tools/launcher/Info.plist" "$HOME/"
  sed 's|/usr/libexec/PlistBuddy|PlistBuddy|g' \
    "$BATS_TEST_DIRNAME/../tools/launcher/install.sh" > "$HOME/install.sh"
  printf '#!/bin/sh\necho Darwin\n' > "$HOME/bin/uname"
  printf '#!/bin/sh\necho local.dotfiles.TenDesks\n' > "$HOME/bin/PlistBuddy"
  printf '#!/bin/sh\nexit 0\n' > "$HOME/bin/plutil"
  cp "$HOME/bin/plutil" "$HOME/bin/xcrun"
  cat > "$HOME/bin/codesign" <<'SCRIPT'
#!/bin/bash
if [[ $FAULT == verify && $3 == "$HOME/Applications/TenDesks.app" ]]; then exit 1; fi
SCRIPT
  cat > "$HOME/bin/mv" <<'SCRIPT'
#!/bin/bash
case "$1" in
  */.TenDesks-update.*/TenDesks.app)
    if [[ $FAULT == promote || $FAULT == restore ]]; then exit 1; fi ;;
  */previous.app)
    if [[ $FAULT == restore ]]; then exit 1; fi ;;
  */Applications/TenDesks.app)
    if [[ $FAULT == interrupt ]]; then
      /bin/mv "$@" || exit 1
      kill -TERM "$PPID"
      exit 0
    fi ;;
esac
exec /bin/mv "$@"
SCRIPT
  chmod +x "$HOME/bin/"*
}

@test "a promotion failure or TERM after saving the old app restores it" {
  prepare_update
  for fault in promote interrupt; do
    run env FAULT="$fault" /bin/bash "$HOME/install.sh"
    [ "$status" -ne 0 ]
    [[ "$output" == *"Restored $dest"* ]]
    [ -f "$dest/original" ]
  done
}

@test "failed rollback reports and preserves the recoverable original" {
  prepare_update
  run env FAULT=restore /bin/bash "$HOME/install.sh"
  [ "$status" -ne 0 ]
  [ ! -e "$dest" ]
  local backup
  for backup in "$HOME"/Applications/.TenDesks-update.*/previous.app; do
    [ -f "$backup/original" ]
    [[ "$output" == *"Previous app retained at $backup"* ]]
  done
}

@test "the original survives failed verification of the installed replacement" {
  prepare_update
  run env FAULT=verify /bin/bash "$HOME/install.sh"
  [ "$status" -ne 0 ]
  [ -f "$dest/Contents/Info.plist" ]
  local backup
  for backup in "$HOME"/Applications/.TenDesks-update.*/previous.app; do
    [ -f "$backup/original" ]
  done
}

@test "a verified update removes its staging directory" {
  prepare_update
  run env FAULT=none /bin/bash "$HOME/install.sh"
  [ "$status" -eq 0 ]
  [ -f "$dest/Contents/Info.plist" ]
  ! compgen -G "$HOME/Applications/.TenDesks-update.*"
}
