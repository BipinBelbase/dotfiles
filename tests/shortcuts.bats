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
  cp "$REPO_ROOT/stow/skhd/shortcuts.txt" "$SANDBOX/stow/skhd/shortcuts.txt"
  sed '/^tls |/d' "$SANDBOX/stow/zsh/shortcuts.txt" > "$SANDBOX/changed"
  mv "$SANDBOX/changed" "$SANDBOX/stow/zsh/shortcuts.txt"
  run python3 "$REPO_ROOT/tests/shortcut_catalog.py" "$SANDBOX"
  assert_status 1
  assert_output_contains "missing: tls"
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

@test "catalog detects drift in Neovim options and plugin declarations" {
  load helpers/common
  setup_sandbox
  cp -R "$REPO_ROOT/stow" "$SANDBOX/stow"
  sed '/^Ctrl+a (N\/I) |/d' "$SANDBOX/stow/nvim/shortcuts.txt" > "$SANDBOX/changed"
  mv "$SANDBOX/changed" "$SANDBOX/stow/nvim/shortcuts.txt"
  run python3 "$REPO_ROOT/tests/shortcut_catalog.py" "$SANDBOX"
  assert_status 1
  assert_output_contains "missing: <C-a>"
  cp "$REPO_ROOT/stow/nvim/shortcuts.txt" "$SANDBOX/stow/nvim/shortcuts.txt"
  sed '/^Space h a \/ Space h h |/d' "$SANDBOX/stow/nvim/shortcuts.txt" > "$SANDBOX/changed"
  mv "$SANDBOX/changed" "$SANDBOX/stow/nvim/shortcuts.txt"
  run python3 "$REPO_ROOT/tests/shortcut_catalog.py" "$SANDBOX"
  assert_status 1
  assert_output_contains "missing: plugin:<leader>ha"
}

@test "catalog detects IdeaVim and VS Code shortcut omissions" {
  load helpers/common
  setup_sandbox
  cp -R "$REPO_ROOT/stow" "$SANDBOX/stow"
  sed '/^Space f f |/d' "$SANDBOX/stow/ideavim/shortcuts.txt" > "$SANDBOX/changed"
  mv "$SANDBOX/changed" "$SANDBOX/stow/ideavim/shortcuts.txt"
  run python3 "$REPO_ROOT/tests/shortcut_catalog.py" "$SANDBOX"
  assert_status 1
  assert_output_contains "missing: nmap:<leader>ff"
  cp "$REPO_ROOT/stow/ideavim/shortcuts.txt" "$SANDBOX/stow/ideavim/shortcuts.txt"
  sed '/^Space y \/ Space Y (N) |/d' "$SANDBOX/stow/vscode/shortcuts.txt" > "$SANDBOX/changed"
  mv "$SANDBOX/changed" "$SANDBOX/stow/vscode/shortcuts.txt"
  run python3 "$REPO_ROOT/tests/shortcut_catalog.py" "$SANDBOX"
  assert_status 1
  assert_output_contains "missing: vim:normal:space y"
}

@test "catalog detects missing Fedora Bash binding and missing menu index entry" {
  load helpers/common
  setup_sandbox
  cp -R "$REPO_ROOT/stow" "$SANDBOX/stow"
  sed '/^Ctrl+F |/d' "$SANDBOX/stow/fedora-bash/shortcuts.txt" > "$SANDBOX/changed"
  mv "$SANDBOX/changed" "$SANDBOX/stow/fedora-bash/shortcuts.txt"
  run python3 "$REPO_ROOT/tests/shortcut_catalog.py" "$SANDBOX"
  assert_status 1
  assert_output_contains 'missing: \C-f'
  cp "$REPO_ROOT/stow/fedora-bash/shortcuts.txt" "$SANDBOX/stow/fedora-bash/shortcuts.txt"
  sed '/^ideavim |/d' "$SANDBOX/stow/shortcuts.index" > "$SANDBOX/changed"
  mv "$SANDBOX/changed" "$SANDBOX/stow/shortcuts.index"
  run python3 "$REPO_ROOT/tests/shortcut_catalog.py" "$SANDBOX"
  assert_status 1
  assert_output_contains "ideavim/shortcuts.txt"
}

@test "global shortcut search includes editor and shell categories without executing entries" {
  load helpers/common
  setup_sandbox
  export PATH="$STUB_BIN:$PATH"
  unset TMUX
  stub fzf 'cat > "$CALLS.guide"; exit 0'
  run "$REPO_ROOT/tools/shortcuts" editor
  assert_status 0
  grep -F '[neovim]' "$CALLS.guide" | grep -F 'Harpoon'
  grep -F '[tmux]' "$CALLS.guide" | grep -F 'Open sessions-only'
  grep -F '[zsh]' "$CALLS.guide" | grep -F 'Open Neovim'
  if [[ "$(uname -s)" == Darwin ]]; then
    grep -F '[ideavim]' "$CALLS.guide" | grep -F 'project'
    grep -F '[vscode (repository snapshot)]' "$CALLS.guide" | grep -F 'Save'
    grep -F '[desktop]' "$CALLS.guide" | grep -F 'ChatGPT Dot'
  else
    grep -F '[fedora bash]' "$CALLS.guide" | grep -F 'Open Neovim'
  fi
}

@test "engineering commands appear in the existing global help without executing" {
  load helpers/common
  setup_sandbox
  export PATH="$STUB_BIN:$PATH"
  unset TMUX
  stub fzf 'cat > "$CALLS.guide"; printf "uv run pytest -q\n"; exit 0'
  stub uv 'exit 99'
  run "$REPO_ROOT/stow/tmux/.local/bin/tmux-sessionizer" --keys uv
  assert_status 0
  grep -F '[engineering commands]' "$CALLS.guide" | grep -F 'uv sync --locked'
  grep -F '[engineering commands]' "$CALLS.guide" | grep -F 'uv run pytest -q'
  grep -F '[engineering commands]' "$CALLS.guide" | grep -F 'fastapi dev'
  grep -F '[engineering commands]' "$CALLS.guide" | grep -F 'torch.backends.mps.is_available()'
  ! grep -q '^uv ' "$CALLS"
}
