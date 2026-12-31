#!/usr/bin/env bats

setup() {
  load helpers/common
  setup_sandbox
  cd "$REPO_ROOT" || return 1
  export PATH="$STUB_BIN:$PATH"
  unset TMUX NO_TMUX GHOSTTY_RESOURCES_DIR SSH_CONNECTION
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
    grep -E '^bind / new-window .*--keys' "$conf"
    grep -E '^bind \? new-window .*--keys' "$conf"
    grep -E '^bind d new-window .*--sessions' "$conf"
    grep -Fx 'bind D detach-client' "$conf"
    grep -Fx 'unbind X' "$conf"
    grep -Fx 'unbind K' "$conf"
    grep -Fx 'bind m choose-session' "$conf"
    grep -Fx 'bind-key Tab switch-client -l' "$conf"
    grep -Fx 'set -g detach-on-destroy off' "$conf"
    [ "$(grep -c 'escape-time' "$conf")" -eq 1 ]
    for key in x Q e; do
      grep -F "bind $key confirm-before " "$conf"
    done
  done
  if grep -q bindkey stow/zsh/.zprofile; then return 1; fi
}

@test "project help is searchable, read-only and independent of the directory scan" {
  stub fzf 'cat >"$CALLS.guide"; echo "kill-session"'
  stub find 'exit 9'
  for prefix in '' linux-; do
    run "stow/${prefix}tmux/.local/bin/tmux-sessionizer" --keys close
    assert_status 0
    grep -F 'P x' "$CALLS.guide"
    grep -F 'Enter copy mode' "$CALLS.guide"
    grep -F 'Select / copy text' "$CALLS.guide"
    grep -F 'vim file / vim -r file' "$CALLS.guide"
    grep -F -- '--bind=J:down,K:up' "$CALLS"
    guide="$REPO_ROOT/docs/config-reference/tmux/REFERENCE.md"
    awk '/^## / { first = ($0 == "## the 7 keys to learn first") }
         first && /^\| / && !/^\| Keys / { rows++ }
         END { exit rows != 7 }' "$guide"
    grep -F 'P $' "$CALLS.guide"
    [ -z "$output" ]
    if grep -Eq '^(tmux|find) ' "$CALLS"; then return 1; fi
  done
}

@test "ff passes one query argument, j changes this shell and cancellation stays put" {
  command -v zsh >/dev/null || skip "zsh missing"
  stub zoxide 'exit 1'
  stub fzf 'cat >/dev/null; [ -z "$CANCEL_PICK" ] || exit 130; echo "$HOME/Projects/Personal/My API"'
  for prefix in '' linux-; do
    ln -sfn "$REPO_ROOT/stow/${prefix}tmux/.local/bin/tmux-sessionizer" "$HOME/.local/bin/tmux-sessionizer"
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
        env = dict(os.environ, ZDOTDIR=str(home), USER="demo", TERM_PROGRAM="Apple_Terminal", **extra)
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

@test "ff --keys passes a multiword help query without opening a project" {
  command -v zsh >/dev/null || skip "zsh missing"
  stub fzf 'cat >"$CALLS.guide"'
  for prefix in '' linux-; do
    ln -sfn "$REPO_ROOT/stow/${prefix}tmux/.local/bin/tmux-sessionizer" "$HOME/.local/bin/tmux-sessionizer"
    sed -n '/^ff() {/,/^}/p' "stow/${prefix}zsh/.zshrc" >"$SANDBOX/ff"
    run zsh -fc 'source "$SANDBOX/ff"; ff --keys rename session'
    assert_status 0
    grep -F -- '--query=rename session' "$CALLS"
    grep -F 'Rename session' "$CALLS.guide"
    if grep -q '^tmux ' "$CALLS"; then return 1; fi
    : >"$CALLS"
  done
}

@test "both pickers distinguish broken fzf from cancellation" {
  stub fzf 'cat >/dev/null; exit 2'
  for prefix in '' linux-; do
    for mode in --keys --print project; do
      run "stow/${prefix}tmux/.local/bin/tmux-sessionizer" "$mode"
      assert_status 2
      assert_output_contains "fzf failed"
    done
  done
  # Listing the open sessions is fine; opening one is not.
  if grep '^tmux ' "$CALLS" | grep -v '^tmux list-sessions '; then return 1; fi
}

@test "interactive Ctrl+F restores a pending line and manual reload skips auto-attach" {
  command -v zsh >/dev/null || skip "zsh missing"
  python3 - <<'PY'
import errno, os, pathlib, pty, select, signal, time

home = pathlib.Path(os.environ["HOME"])
for profile in ("zsh", "linux-zsh"):
    folder = pathlib.Path("stow") / profile
    rc = (folder / ".zshrc").read_text()
    startup = (folder / ".zprofile").read_text() if profile == "zsh" else rc
    startup = startup.split("# Auto-attach", 1)[1].split("\n", 1)[1].split("\nfi\n", 1)[0]
    (home / "reload").write_text(startup + "\nfi\n")
    widget = rc[rc.index("tmux_sessionizer_widget() {"):rc.index("zle -N tmux_sessionizer_widget")]
    (home / ".zshrc").write_text(widget + """
zle -N tmux_sessionizer_widget
bindkey -v
bindkey '^F' tmux_sessionizer_widget
ff() { print PICKED >> "$HOME/events" }
integer ready_count=0
zle-line-init() { print -rn -- "ZLE_READY$((++ready_count));" > /dev/tty }
zle -N zle-line-init
PROMPT='> '
""")
    events = home / "events"
    events.write_text("")
    # Give zsh a controlling terminal. Wait for the actual line editor
    # before each input, including the line restored by push-line.
    env = dict(os.environ, ZDOTDIR=str(home), TERM="xterm", USER="demo")
    pid, master = pty.fork()
    if pid == 0:
        os.execvpe("zsh", ["zsh", "-di"], env)

    transcript = bytearray()
    cursor = 0
    ready = 0
    eof = False

    def read_terminal():
        # Continue draining the PTY even while waiting for process exit:
        # terminal redraws must not block the child on a full output queue.
        if not eof and select.select([master], [], [], 0.1)[0]:
            try:
                data = os.read(master, 4096)
            except OSError as exc:
                if exc.errno != errno.EIO:  # Linux reports PTY hangup as EIO.
                    raise
                data = b""
            transcript.extend(data)
            return not data
        if eof:
            time.sleep(0.02)
        return eof

    def wait_for_input(expected_events):
        global cursor, ready, eof
        ready += 1
        marker = f"ZLE_READY{ready};".encode()
        deadline = time.monotonic() + 10
        while True:
            pos = transcript.find(marker, cursor)
            if pos >= 0 and events.read_text() == expected_events:
                cursor = pos + len(marker)
                return
            assert not eof and time.monotonic() < deadline, (
                profile, marker, expected_events, events.read_text(), bytes(transcript)
            )
            eof = read_terminal()

    try:
        wait_for_input("")
        os.write(master, b'source "$HOME/reload"\r')
        wait_for_input("")
        assert not pathlib.Path(os.environ["CALLS"]).read_text()
        os.write(master, b'print PRE\x06')
        wait_for_input("PICKED\n")
        os.write(master, b'SERVED >> "$HOME/events"\r')
        wait_for_input("PICKED\nPRESERVED\n")
        os.write(master, b'exit\r')
        deadline = time.monotonic() + 10
        while True:
            child, status = os.waitpid(pid, os.WNOHANG)
            if child:
                pid = None
                assert status == 0, (status, profile, bytes(transcript))
                break
            assert time.monotonic() < deadline, (
                "zsh did not exit", profile, events.read_text(), bytes(transcript)
            )
            eof = read_terminal()
        assert events.read_text() == "PICKED\nPRESERVED\n", events.read_text()
        assert not pathlib.Path(os.environ["CALLS"]).read_text()
    finally:
        os.close(master)
        if pid:
            try:
                os.kill(pid, signal.SIGKILL)
            except ProcessLookupError:
                pass
            os.waitpid(pid, 0)
PY
}

@test "Shift+Enter, Esc and Ctrl+[ reach programs in tmux as different keys" {
  rm "$STUB_BIN/tmux"
  command -v tmux >/dev/null || skip "tmux missing"
  case $(tmux -V) in *' '[0-2].* | *' '3.[0-4]*) skip "needs tmux 3.5 or newer" ;; esac
  for profile in tmux linux-tmux; do
    python3 "$REPO_ROOT/tests/extended_keys.py" "$REPO_ROOT/stow/$profile/.tmux.conf"
  done
}
