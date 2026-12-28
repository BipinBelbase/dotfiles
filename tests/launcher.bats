#!/usr/bin/env bats

@test "launcher core and fake desktop actions" {
  command -v swiftc >/dev/null || skip "Swift unavailable"
  cd "$BATS_TEST_DIRNAME/.." || return 1
  swiftc -swift-version 5 tools/launcher/Core.swift tools/launcher/Yabai.swift tests/LauncherTests.swift -o "$BATS_TEST_TMPDIR/check"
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
