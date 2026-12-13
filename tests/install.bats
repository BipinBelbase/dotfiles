#!/usr/bin/env bats
# install.sh picks the right installer for the operating system.

setup() {
  load helpers/common
  setup_sandbox
}

run_entry() {
  run env -i HOME="$HOME" CALLS="$CALLS" PATH="$STUB_BIN:$BASE_PATH" "$REPO_ROOT/install.sh" "$@"
}

@test "macOS is sent to install_mac.sh with its arguments" {
  command -v zsh >/dev/null || skip "zsh is required to run the Mac installer"
  stub_uname Darwin arm64
  run_entry --help
  assert_status 0
  assert_output_contains "Usage: ./install_mac.sh"
}

@test "Linux is sent to install_linux.sh with its arguments" {
  stub_uname Linux x86_64
  run_entry --help
  assert_status 0
  assert_output_contains "Usage: install_linux.sh"
}

@test "any other system is refused without running an installer" {
  stub_uname FreeBSD amd64
  before="$(home_snapshot)"
  run_entry --help
  assert_status 1
  assert_output_contains "Unsupported operating system: FreeBSD"
  [ "$(home_snapshot)" = "$before" ]
}

@test "install_fedora.sh forwards to the Linux installer" {
  run env -i HOME="$HOME" PATH="$BASE_PATH" "$REPO_ROOT/install_fedora.sh" --help
  assert_status 0
  assert_output_contains "Usage: install_linux.sh"
}
