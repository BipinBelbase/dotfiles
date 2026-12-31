"""Exercise a real client in a pseudo-terminal without opening a user's server."""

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


def check(config, socket):
    command = ["tmux", "-S", socket]

    def tmux(*args):
        return subprocess.check_output(command + list(args), text=True, timeout=5).strip()

    def sessions():
        return set(tmux("list-sessions", "-F", "#{session_name}").splitlines())

    def wait_for(predicate):
        deadline = time.monotonic() + 5
        while time.monotonic() < deadline:
            if predicate():
                return
            time.sleep(0.05)
        raise AssertionError(f"{config}: timed out, sessions={sessions()}")

    def attached(name):
        wait_for(lambda: tmux("list-clients", "-F", "#{session_name}") == name)
        # tmux 3.4 passes the prefix to the pane while it still draws a new client.
        while select.select([master], [], [], 0.6)[0]:
            os.read(master, 8192)

    def prompt(key, answer):
        os.write(master, b"\x00" + key)  # Ctrl+Space, then the prefix key
        data = b""
        deadline = time.monotonic() + 5
        while b"Delete" not in data:
            if time.monotonic() > deadline:
                raise AssertionError(f"{config}: missing prompt for {key}, {data[-200:]!r}")
            if select.select([master], [], [], 0.1)[0]:
                data += os.read(master, 8192)
        os.write(master, answer)
        # A following key is processed only after the answer. The next
        # prompt also verifies that the client is still accepting input.

    master, slave = pty.openpty()
    client = None
    try:
        fcntl.ioctl(slave, termios.TIOCSWINSZ, struct.pack("HHHH", 32, 120, 0, 0))
        tmux("-f", "/dev/null", "new-session", "-ds", "alpha", "sleep 60")
        tmux("source-file", str(config))
        assert tmux("show-options", "-gv", "detach-on-destroy") == "off"
        assert tmux("show-options", "-sv", "escape-time") == "0"
        for name in ("beta", "gamma"):
            tmux("new-session", "-ds", name, "sleep 60")
        client = subprocess.Popen(command + ["attach", "-t", "alpha"],
                                  stdin=slave, stdout=slave, stderr=slave)
        attached("alpha")
        prompt(b"x", b"n")
        assert sessions() == {"alpha", "beta", "gamma"}
        prompt(b"x", b"y")
        wait_for(lambda: sessions() == {"beta", "gamma"})
        current = tmux("list-clients", "-F", "#{session_name}")
        assert current in {"beta", "gamma"}
        prompt(b"Q", b"n")
        assert sessions() == {"beta", "gamma"}
        prompt(b"Q", b"y")
        wait_for(lambda: sessions() == {current})
        os.write(master, b"\x00D")
        assert client.wait(timeout=5) == 0
        assert sessions() == {current}
        # Detach must leave the session attachable with the same name.
        client = subprocess.Popen(command + ["attach", "-t", current],
                                  stdin=slave, stdout=slave, stderr=slave)
        attached(current)
        os.write(master, b"\x00D")
        assert client.wait(timeout=5) == 0
        assert sessions() == {current}
    finally:
        subprocess.run(command + ["kill-server"], check=False, timeout=5)
        if client is not None and client.poll() is None:
            client.terminate()
            client.wait(timeout=5)
        os.close(master)
        os.close(slave)


if __name__ == "__main__":
    os.environ.pop("TMUX", None)
    os.environ.update(TERM="xterm-256color", SHELL="/bin/sh")
    with tempfile.TemporaryDirectory(dir="/tmp") as directory:
        for profile in ("tmux", "linux-tmux"):
            check(Path("stow") / profile / ".tmux.conf", f"{directory}/{profile}")
