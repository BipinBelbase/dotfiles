#!/usr/bin/env bats

setup() {
  load helpers/common
  setup_sandbox
  cd "$REPO_ROOT" || return 1
  export PATH="$STUB_BIN:$PATH"
  unset TMUX TMUX_PANE NO_TMUX TERM_PROGRAM GHOSTTY_RESOURCES_DIR SSH_CONNECTION
  export TMUX_TMPDIR="$SANDBOX/sockets"
  mkdir -m 700 "$TMUX_TMPDIR"
  LIFECYCLE_SOCKET="$TMUX_TMPDIR/tmux-$(id -u)/default"
  export LIFECYCLE_SOCKET
  LIFECYCLE_REAL_SERVER=0
  command -v zsh >/dev/null || skip "zsh missing"
  stub tmux 'exit "${FAKE_STATUS:-0}"'
}

teardown() {
  if [[ ${LIFECYCLE_REAL_SERVER:-0} == 1 ]]; then
    # A stopped server can leave its socket file behind.
    local actual
    actual=$(tmux -S "$LIFECYCLE_SOCKET" display-message -p '#{socket_path}' 2>/dev/null) || return 0
    [[ "$actual" == "$LIFECYCLE_SOCKET" ]] || return 1
    tmux -S "$LIFECYCLE_SOCKET" kill-server
  fi
}

@test "Ghostty login shell ends with tmux even if the server exits unsuccessfully" {
  # Reproduce brew shellenv putting another tmux ahead of the recording stub,
  # including on machines without Homebrew. Guard the actual login branch.
  mkdir "$HOME/other-bin"
  printf '#!/bin/sh\nexit 97\n' > "$HOME/other-bin/tmux"
  chmod +x "$HOME/other-bin/tmux"
  cat > "$HOME/guard.zsh" <<'ZSH'
export PATH="$HOME/other-bin:$PATH"
[[ $(command -v tmux) == "$HOME/other-bin/tmux" ]] || exit 98
export PATH="$STUB_BIN:$PATH"
[[ $(command -v tmux) == "$STUB_BIN/tmux" ]] || exit 99
ZSH
  grep -q '^if \[\[ -t 0' stow/zsh/.zprofile
  sed '/^if \[\[ -t 0/i\
source "$HOME/guard.zsh" || exit 99
' stow/zsh/.zprofile > "$HOME/.zprofile"
  printf 'print OUTER_SHELL\nexit 0\n' > "$HOME/.zshrc"
  python3 - <<'PY'
import os, pathlib, pty, subprocess
home = pathlib.Path(os.environ["HOME"])
log = pathlib.Path(os.environ["CALLS"])
cases = [
    ("ghostty", 0, {}, True, False, 0),
    ("ghostty", 1, {}, True, False, 1),
    ("ghostty", 130, {}, True, False, 130),
    ("Apple_Terminal", 1, {}, True, True, 0),
    ("", 1, {"GHOSTTY_RESOURCES_DIR": "/fake/resources"}, True, False, 1),
    ("ghostty", 1, {"SSH_CONNECTION": "test"}, True, True, 0),
    ("ghostty", 0, {"NO_TMUX": "1"}, False, True, 0),
    ("ghostty", 0, {"TMUX": "existing"}, False, True, 0),
]
for terminal, code, extra, called, outer, want in cases:
    log.write_text("")
    env = dict(os.environ, ZDOTDIR=str(home), USER="demo",
               TERM="xterm", TERM_PROGRAM=terminal, FAKE_STATUS=str(code), **extra)
    master, slave = pty.openpty()
    try:
        proc = subprocess.run(["zsh", "-dil"], stdin=slave, stdout=slave,
                              stderr=slave, env=env, timeout=5)
        os.write(slave, b"END\n")
        output = os.read(master, 8192)
        assert proc.returncode == want, (terminal, code, proc.returncode, output)
        assert (b"OUTER_SHELL" in output) == outer, (terminal, code, output)
        assert log.read_text() == ("tmux new-session -A -s demo\n" if called else "")
    finally:
        os.close(master)
        os.close(slave)
PY
}

@test "full tmux shutdown requires explicit confirmation at a terminal" {
  # Use the actual managed zshrc with the throwaway HOME and a recording tmux.
  python3 - <<'PY'
import os, pathlib, pty, subprocess
home = pathlib.Path(os.environ["HOME"])
log = pathlib.Path(os.environ["CALLS"])
rc = str(pathlib.Path("stow/zsh/.zshrc").resolve())
env = dict(os.environ, ZDOTDIR=str(home), HOMEBREW_PREFIX=str(home), NO_TMUX="1")
cmd = ["zsh", "-dfi", "-c", 'source "$1"; eval tksa', "zsh", rc]
for input_text, expected in [(b"n\n", ""), (b"\n", ""), (b"y\n", "tmux kill-server\n")]:
    log.write_text("")
    master, slave = pty.openpty()
    try:
        os.write(master, input_text)
        subprocess.run(cmd, stdin=slave, stdout=slave, stderr=slave, env=env, timeout=5)
        assert log.read_text() == expected, (input_text, log.read_text())
    finally:
        os.close(master)
        os.close(slave)
log.write_text("")
subprocess.run(cmd, input=b"y\n", stdout=subprocess.PIPE, stderr=subprocess.PIPE, env=env, timeout=5)
assert log.read_text() == "", log.read_text()
PY
}

@test "Ghostty explicitly closes finished surfaces and keeps close confirmation" {
  config=stow/ghostty/.config/ghostty/config
  grep -Fx 'wait-after-command = false' "$config"
  grep -Fx 'quit-after-last-window-closed = true' "$config"
  if grep -E '^confirm-close-surface[[:space:]]*=[[:space:]]*false' "$config"; then
    return 1
  fi
}

@test "real Ghostty-style login detaches without ending the server and exits on final session" {
  rm "$STUB_BIN/tmux"
  command -v tmux >/dev/null || skip "tmux missing"
  # Refuse to use a pre-existing server. The private directory is unique to
  # the test, and the normal login command uses its default socket.
  run tmux -f /dev/null new-session -ds demo 'sleep 60'
  if [[ "$status" != 0 && "$output" == *"Operation not permitted"* ]]; then
    skip "private Unix socket blocked by environment"
  fi
  assert_status 0
  LIFECYCLE_REAL_SERVER=1
  cp stow/zsh/.zprofile "$HOME/.zprofile"
  printf 'print OUTER_SHELL\nexit 0\n' > "$HOME/.zshrc"
  python3 - <<'PY'
import errno, os, pty, select, signal, subprocess, time
env = dict(os.environ, ZDOTDIR=os.environ["HOME"], USER="demo",
           TERM="xterm", TERM_PROGRAM="ghostty")
socket = env["LIFECYCLE_SOCKET"]
def tmux(*args):
    return subprocess.check_output(["tmux", "-S", socket, *args], env=env, timeout=5).decode()
assert tmux("display-message", "-p", "#{socket_path}").strip() == socket
def exercise_login():
    for action in ("detach-client", "kill-session"):
        pid, master = pty.fork()
        if pid == 0:
            os.execvpe("zsh", ["zsh", "-dil"], env)
        transcript = bytearray()
        reaped = False
        def drain():
            if select.select([master], [], [], 0.05)[0]:
                try:
                    transcript.extend(os.read(master, 8192))
                except OSError as exc:
                    if exc.errno != errno.EIO: raise
        try:
            deadline = time.monotonic() + 5
            while not tmux("list-clients").strip():
                drain()
                assert time.monotonic() < deadline, "client did not attach"
            assert tmux("display-message", "-p", "#{socket_path}").strip() == socket
            tmux(action, "-s" if action == "detach-client" else "-t", "demo")
            deadline = time.monotonic() + 5
            while True:
                drain()
                if os.waitpid(pid, os.WNOHANG)[0]:
                    reaped = True
                    break
                assert time.monotonic() < deadline, "login shell did not exit"
            drain()
            assert b"OUTER_SHELL" not in transcript, transcript
            if action == "detach-client":
                assert tmux("list-sessions", "-F", "#S").strip() == "demo"
        finally:
            if not reaped:
                try:
                    os.kill(pid, signal.SIGKILL)
                    os.waitpid(pid, 0)
                except ProcessLookupError:
                    pass
            os.close(master)
exercise_login()
PY
}
