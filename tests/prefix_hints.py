"""Check prefix hints with a real tmux client, away from the user's sessions."""

import fcntl
import os
from pathlib import Path
import pty
import select
import struct
import subprocess
import tempfile
import termios
import time

HINT = b"PREFIX / keys  f find  d sessions"


def check(config, folder):
    home = Path(folder) / "home"
    home.mkdir()
    # No user plugins or settings are loaded; use an inert TPM stub because
    # macOS unconditionally runs its existing TPM entry point.
    tpm = home / ".tmux/plugins/tpm/tpm"
    tpm.parent.mkdir(parents=True)
    tpm.write_text("#!/bin/sh\nexit 0\n")
    tpm.chmod(0o700)
    env = dict(os.environ, HOME=str(home), TERM="xterm-256color", SHELL="/bin/sh")
    env.pop("TMUX", None)
    command = ["tmux", "-S", str(Path(folder) / "socket")]

    def tmux(*args):
        return subprocess.check_output(command + list(args), text=True, env=env, timeout=5).strip()

    def wait(predicate):
        end = time.monotonic() + 5
        while time.monotonic() < end:
            if predicate():
                return
            time.sleep(0.05)
        raise AssertionError(f"{config}: expected state did not appear")

    master, slave = pty.openpty()
    client = None
    try:
        fcntl.ioctl(slave, termios.TIOCSWINSZ, struct.pack("HHHH", 32, 120, 0, 0))
        start = subprocess.run(command + ["-f", "/dev/null", "new-session", "-ds", "alpha", "sleep 60"],
                               text=True, env=env, capture_output=True, timeout=5)
        if start.returncode and "Operation not permitted" in start.stderr:
            raise SystemExit(77)
        assert start.returncode == 0, start.stderr
        tmux("source-file", str(config))
        tmux("new-session", "-ds", "beta", "sleep 60")
        client = subprocess.Popen(command + ["attach", "-t", "alpha"], env=env,
                                  stdin=slave, stdout=slave, stderr=slave)
        wait(lambda: tmux("list-clients", "-F", "#{session_name}") == "alpha")
        target = tmux("list-clients", "-F", "#{client_name}")

        def status():
            return tmux("display-message", "-p", "-c", target, "#{E:status-right}")

        def prefix():
            return tmux("list-clients", "-F", "#{client_prefix}")

        normal = status()
        assert "PREFIX" not in normal and "|" in normal, normal
        # Press Ctrl+Space by sending its terminal encoding (NUL). No second
        # key yet: both the client state and actual terminal render must change.
        os.write(master, b"\x00")
        wait(lambda: prefix() == "1")
        assert HINT.decode() in status(), status()
        data = b""
        deadline = time.monotonic() + 5
        while HINT not in data and time.monotonic() < deadline:
            if select.select([master], [], [], 0.1)[0]:
                data += os.read(master, 8192)
        assert HINT in data, f"{config}: hint missing from terminal: {data[-300:]!r}"
        # Esc dismisses without switching sessions. The original clock comes back.
        os.write(master, b"\x1b")
        wait(lambda: prefix() == "0")
        assert "PREFIX" not in status() and "|" in status()
        assert tmux("list-clients", "-F", "#{session_name}") == "alpha"
        # A real prefix command works immediately, with no menu interception.
        os.write(master, b"\x00n")
        wait(lambda: tmux("list-clients", "-F", "#{session_name}") == "beta")
        assert prefix() == "0" and "PREFIX" not in status()
        os.write(master, b"\x00\t")
        wait(lambda: tmux("list-clients", "-F", "#{session_name}") == "alpha")
        os.write(master, b"\x00D")
        assert client.wait(timeout=5) == 0
        assert set(tmux("list-sessions", "-F", "#{session_name}").splitlines()) == {"alpha", "beta"}
    finally:
        subprocess.run(command + ["kill-server"], env=env, check=False, timeout=5)
        if client is not None and client.poll() is None:
            client.terminate()
            client.wait(timeout=5)
        os.close(master)
        os.close(slave)


if __name__ == "__main__":
    repo = Path(__file__).resolve().parent.parent
    for profile in ("tmux", "linux-tmux"):
        with tempfile.TemporaryDirectory(dir="/tmp") as folder:
            check(repo / "stow" / profile / ".tmux.conf", folder)
