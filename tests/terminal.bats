#!/usr/bin/env bats

setup() {
  load helpers/common
  setup_sandbox
  cd "$REPO_ROOT" || return 1
  export PATH="$STUB_BIN:$PATH"
  unset TMUX NO_TMUX
  mkdir -p "$HOME/.local/bin" "$HOME/Projects/Personal/My API"
  stub tmux
}

@test "both profiles retain project picker entry points and protect destructive keys" {
  for prefix in '' linux-; do
    conf="stow/${prefix}tmux/.tmux.conf"
    rc="stow/${prefix}zsh/.zshrc"
    grep -F "bindkey '^F' tmux_sessionizer_widget" "$rc"
    grep -F 'BUFFER=' "$rc" | grep -F "'ff'"
    grep -E '^bind -n C-f new-window .*tmux-sessionizer' "$conf"
    grep -E '^bind-key -r f new-window .*tmux-sessionizer' "$conf"
    grep -E '^bind K new-window .*--keys' "$conf"
    grep -Fx 'bind-key Tab switch-client -l' "$conf"
    grep -Fx 'set -g detach-on-destroy off' "$conf"
    [ "$(grep -c 'escape-time' "$conf")" -eq 1 ]
    for key in X Q e; do
      grep -F "bind $key confirm-before " "$conf"
    done
  done
  if grep -q bindkey stow/zsh/.zprofile; then return 1; fi
}

@test "project help is searchable, read-only and independent of the directory scan" {
  stub fzf 'cat >"$CALLS.guide"; echo "kill-session"'
  stub find 'exit 9'
  for prefix in '' linux-; do
    run "stow/${prefix}tmux/.local/bin/tmux-sessionizer" --keys
    assert_status 0
    grep -F 'Prefix X' "$CALLS.guide"
    grep -F 'Prefix $' "$CALLS.guide"
    [ -z "$output" ]
    if grep -Eq '^(tmux|find) ' "$CALLS"; then return 1; fi
  done
}

@test "ff passes one query argument, j changes this shell and cancellation stays put" {
  command -v zsh >/dev/null || skip "zsh missing"
  stub zoxide 'exit 1'
  stub fzf 'cat >/dev/null; [ -z "$CANCEL_PICK" ] || exit 130; echo "$HOME/Projects/Personal/My API"'
  for prefix in '' linux-; do
    cp "stow/${prefix}tmux/.local/bin/tmux-sessionizer" "$HOME/.local/bin/"
    sed -n '/^fzd() {/,/^ff() {/p; /^ff() {/ ,/^}/ { /^ff() {/!p; }' "stow/${prefix}zsh/.zshrc" >"$SANDBOX/nav"
    run zsh -fc '
      source "$SANDBOX/nav" || exit 1
      j personal api || exit 2
      [[ $PWD == "$HOME/Projects/Personal/My API" ]] || exit 3
      CANCEL_PICK=1 fzd || exit 4
      [[ $PWD == "$HOME/Projects/Personal/My API" ]] || exit 5
      ff personal api || exit 6
      TMUX=fake ff "two words; echo wrong"
    '
    assert_status 0
    grep -F -- '--query=personal api' "$CALLS"
    grep -F "tmux new-session -A -s " "$CALLS"
    grep -Fx "tmux new-window $HOME/.local/bin/tmux-sessionizer two words; echo wrong" "$CALLS"
    : >"$CALLS"
  done
}

@test "zsh auto-attach exits on success and keeps a shell on failure or bypass" {
  command -v zsh >/dev/null || skip "zsh missing"
  stub tmux 'exit "${FAKE_STATUS:-0}"'
  python3 - <<'PY'
import os, pathlib, pty, subprocess

home = pathlib.Path(os.environ["HOME"])
for source in ("stow/zsh/.zprofile", "stow/linux-zsh/.zshrc"):
    block = pathlib.Path(source).read_text().split("# Auto-attach", 1)[1].split("\n", 1)[1]
    block = block.split("\nfi\n", 1)[0] + "\nfi\n"
    (home / ".zshrc").write_text(block + "print OUTER\nexit 0\n")
    for extra, called, outer in [
        ({}, True, False), ({"FAKE_STATUS": "1"}, True, True),
        ({"NO_TMUX": "1"}, False, True), ({"TMUX": "nested"}, False, True)
    ]:
        log = pathlib.Path(os.environ["CALLS"])
        log.write_text("")
        env = dict(os.environ, ZDOTDIR=str(home), USER="demo", **extra)
        master, slave = pty.openpty()
        try:
            subprocess.run(["zsh", "-di"], stdin=slave, stdout=slave,
                           stderr=slave, env=env, timeout=5, check=True)
            # Record a sentinel so even a silent successful exit is readable.
            os.write(slave, b"END\n")
            output = os.read(master, 8192)
            assert (b"OUTER" in output) == outer, (source, extra, output)
            assert log.read_text() == ("tmux new-session -A -s demo\n" if called else "")
        finally:
            os.close(master)
            os.close(slave)
PY
}

@test "real tmux client cancels, deletes, switches and detaches on a private socket" {
  # setup put a recording stub first. Only run this test with a real binary.
  rm "$STUB_BIN/tmux"
  command -v tmux >/dev/null || skip "tmux missing"
  mkdir -p "$HOME/.tmux/plugins/tpm"
  printf '#!/bin/sh\nexit 0\n' >"$HOME/.tmux/plugins/tpm/tpm"
  chmod +x "$HOME/.tmux/plugins/tpm/tpm"
  python3 tests/terminal_client.py
}

@test "Ghostty quits on last Mac window and keeps its close warning" {
  local config=stow/ghostty/.config/ghostty/config
  [ "$(grep -Ec '^[[:space:]]*quit-after-last-window-closed[[:space:]]*=' "$config")" -eq 1 ]
  grep -Fx 'quit-after-last-window-closed = true' "$config"
  if grep -Eq '^[[:space:]]*confirm-close-surface[[:space:]]*=[[:space:]]*false' "$config"; then return 1; fi
  if grep -Eq '^[[:space:]]*quit-after-last-window-closed[[:space:]]*=' stow/linux-ghostty/.config/ghostty/config; then return 1; fi
}
