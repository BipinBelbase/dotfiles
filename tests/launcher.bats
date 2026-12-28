#!/usr/bin/env bats

@test "launcher core and fake desktop actions" {
  command -v swiftc >/dev/null || skip "Swift unavailable"
  cd "$BATS_TEST_DIRNAME/.." || return 1
  swiftc -swift-version 5 tools/launcher/Core.swift tests/LauncherTests.swift -o "$BATS_TEST_TMPDIR/check"
  "$BATS_TEST_TMPDIR/check" stow/yabai/.config/yabai/yabairc
}
