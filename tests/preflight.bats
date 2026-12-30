#!/usr/bin/env bats

setup() {
  load helpers/common
  setup_sandbox
  repo="$HOME/dotfiles"
  mkdir "$repo"
  cp -R "$REPO_ROOT/packages" "$repo/"
  cp "$REPO_ROOT/install.sh" "$REPO_ROOT/install_mac.sh" "$repo/"
  sed 's|/etc/os-release|"$repo_root/os-release"|g' "$REPO_ROOT/install_linux.sh" > "$repo/install_linux.sh"
  chmod +x "$repo/install_linux.sh"
  cp -R "$REPO_ROOT/stow" "$repo/stow"
  for tool in sudo brew dnf pacman apt-cache apt-get git curl clear; do stub "$tool" 'exit 9'; done
  map="$repo/packages/links.txt"
  echo ID=fedora > "$repo/os-release"
}

preview() {
  run env -i HOME="$HOME" USER=test CALLS="$CALLS" PATH="$STUB_BIN:$BASE_PATH" "$repo/install.sh" --dry-run
}

@test "Fedora and Arch previews skip metadata queries" {
  [ "$(uname -s)" = Linux ] && [ "$(id -u)" != 0 ] || skip "normal Linux account"
  for distro in fedora arch; do
    echo "ID=$distro" > "$repo/os-release"
    before=$(home_snapshot)
    preview
    assert_status 0
    assert_output_contains 'Would link'
    [ "$before" = "$(home_snapshot)" ]
  done
  cat "$CALLS"
  [ ! -s "$CALLS" ]
}

reject_corruption() {
  local edit before
  for edit in '1s/^mac/bad/' '1p' '1s|.zshrc|../outside|' '1s|stow/|none/|' '1d' 's/^both|/mac|/'; do
    sed "$edit" "$REPO_ROOT/packages/links.txt" > "$map"
    before=$(home_snapshot)
    run env -i HOME="$HOME" USER=test CALLS="$CALLS" PATH="$STUB_BIN:$BASE_PATH" "$repo/install.sh"
    assert_status 1
    assert_output_contains "Invalid link inventory"
    assert_status 1
    [ ! -s "$CALLS" ]
    [ "$before" = "$(home_snapshot)" ]
    [ ! -e "$SANDBOX/outside" ]
  done
}

@test "Mac rejects corrupt inventory before setup" {
  command -v zsh || skip "needs zsh"
  stub_uname Darwin arm64
  reject_corruption
}

@test "Linux rejects corrupt inventory before setup" {
  [ "$(uname -s)" = Linux ] && [ "$(id -u)" != 0 ] || skip "normal Linux account"
  reject_corruption
}

@test "valid Mac module preview works and missing source blocks both adapters" {
  command -v zsh || skip "needs zsh"
  stub_uname Darwin arm64
  run env -i HOME="$HOME" PATH="$STUB_BIN:$BASE_PATH" CALLS="$CALLS" "$repo/install.sh" --module=nvim --dry-run
  assert_status 0
  assert_output_contains '.config/nvim'
  mv "$repo/stow/ideavim/.ideavimrc" "$repo/held"
  : > "$CALLS"
  for kernel in Darwin Linux; do
    stub_uname "$kernel" arm64
    before=$(home_snapshot)
    run env -i HOME="$HOME" PATH="$STUB_BIN:$BASE_PATH" CALLS="$CALLS" "$repo/install.sh"
    assert_status 1
    assert_output_contains "Invalid link inventory"
    [ ! -s "$CALLS" ]
    [ "$before" = "$(home_snapshot)" ]
  done
}
