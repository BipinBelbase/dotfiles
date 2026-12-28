#!/usr/bin/env bats

@test "launcher core and fake desktop actions" {
  command -v swiftc >/dev/null || skip "Swift unavailable"
  cd "$BATS_TEST_DIRNAME/.." || return 1
  swiftc -swift-version 5 tools/launcher/Core.swift tests/LauncherTests.swift -o "$BATS_TEST_TMPDIR/check"
  "$BATS_TEST_TMPDIR/check" stow/yabai/.config/yabai/yabairc
}

@test "build and verify the launcher without installing" {
  [ "$(uname -s)" = Darwin ] || skip "AppKit requires macOS"
  cd "$BATS_TEST_DIRNAME/.." || return 1
  HOME="$BATS_TEST_TMPDIR" tools/launcher/install.sh --check
  [ ! -e "$BATS_TEST_TMPDIR/Applications/TenDesks.app" ]
}
