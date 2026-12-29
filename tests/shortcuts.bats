#!/usr/bin/env bats

@test "shortcut catalog and current config bindings agree in both directions" {
  load helpers/common
  run python3 "$REPO_ROOT/tests/shortcut_catalog.py" "$REPO_ROOT"
  assert_status 0
}

@test "missing configured shortcut or stale catalog entry fails the inventory check" {
  load helpers/common
  setup_sandbox
  cp -R "$REPO_ROOT/stow" "$SANDBOX/stow"
  sed '/^P x |/d' "$SANDBOX/stow/tmux/shortcuts.txt" > "$SANDBOX/changed"
  mv "$SANDBOX/changed" "$SANDBOX/stow/tmux/shortcuts.txt"
  run python3 "$REPO_ROOT/tests/shortcut_catalog.py" "$SANDBOX"
  assert_status 1
  assert_output_contains "missing: x"
  cp "$REPO_ROOT/stow/tmux/shortcuts.txt" "$SANDBOX/stow/tmux/shortcuts.txt"
  printf 'P bogus | Invalid binding | bogus\n' >> "$SANDBOX/stow/tmux/shortcuts.txt"
  run python3 "$REPO_ROOT/tests/shortcut_catalog.py" "$SANDBOX"
  assert_status 1
  assert_output_contains "stale: bogus"
  cp "$REPO_ROOT/stow/tmux/shortcuts.txt" "$SANDBOX/stow/tmux/shortcuts.txt"
  sed '/^Cmd+Space |/d' "$SANDBOX/stow/skhd/shortcuts.txt" > "$SANDBOX/changed"
  mv "$SANDBOX/changed" "$SANDBOX/stow/skhd/shortcuts.txt"
  run python3 "$REPO_ROOT/tests/shortcut_catalog.py" "$SANDBOX"
  assert_status 1
  assert_output_contains "missing: cmd - space"
}

@test "sessions-only search lists sessions and never scans folders" {
  load helpers/common
  setup_sandbox
  export PATH="$STUB_BIN:$PATH"
  stub tmux 'if [ "$1" = list-sessions ]; then printf "1:\$1:1:alpha:zsh:/tmp\n"; fi'
  stub find 'exit 9'
  stub zoxide 'exit 9'
  stub fzf 'cat > "$CALLS.list"; exit 130'
  run "$REPO_ROOT/stow/tmux/.local/bin/tmux-sessionizer" --sessions
  assert_status 0
  grep -Fx '● alpha' "$CALLS.list"
  ! grep -Eq '^(find|zoxide) ' "$CALLS"
}

@test "menu refuses a missing index instead of guessing a working directory" {
  load helpers/common
  setup_sandbox
  cp "$REPO_ROOT/stow/tmux/.local/bin/tmux-sessionizer" "$HOME/picker"
  run "$HOME/picker" --keys
  assert_status 1
  assert_output_contains "Shortcut index missing"
}

@test "real fzf menu navigation works in a standalone pseudo-terminal" {
  command -v fzf >/dev/null || skip "fzf missing"
  load helpers/common
  run python3 "$REPO_ROOT/tests/shortcut_menu_pty.py" "$REPO_ROOT"
  assert_status 0
}
