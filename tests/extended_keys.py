"""Play a terminal that can send Shift+Enter on its own, and read what a program gets.

usage: extended_keys.py TMUX_CONF
"""
import fcntl
import os
import pty
import select
import struct
import subprocess
import sys
import tempfile
import termios
import time
from pathlib import Path

# What Claude Code and Codex do: ask for extended keys, then read raw bytes.
APP = """
import os, sys, tty
tty.setraw(0)
os.write(1, b"\\x1b[>4;2mREADY")
with open(sys.argv[1], "ab", 0) as log:
    while True:
        log.write(os.read(0, 100) + b"\\n")
"""


def main(config):
    with tempfile.TemporaryDirectory(dir="/tmp") as directory:
        home, log = Path(directory), Path(directory) / "keys"
        tpm = home / ".tmux/plugins/tpm/tpm"
        tpm.parent.mkdir(parents=True)
        tpm.write_text("#!/bin/sh\n")
        tpm.chmod(0o755)
        (home / "app.py").write_text(APP)
        env = {k: v for k, v in os.environ.items() if not k.startswith("TMUX")}
        env.update(HOME=directory, TERM="xterm-256color", LANG="C.UTF-8", SHELL="/bin/sh")
        tmux = ["tmux", "-u", "-S", directory + "/socket"]

        def ask(what):
            return subprocess.run([*tmux, "display-message", "-p", what], env=env, text=True,
                                  stdout=subprocess.PIPE, check=True, timeout=10).stdout.strip()

        child, terminal = pty.fork()
        if child == 0:
            os.execvpe("tmux", [*tmux, "-f", config, "new-session", sys.executable, "-I",
                                str(home / "app.py"), str(log)], env)
        fcntl.ioctl(terminal, termios.TIOCSWINSZ, struct.pack("HHHH", 30, 100, 0, 0))
        screen = b""

        def until(test, what):
            nonlocal screen
            deadline = time.monotonic() + 10
            while not test():
                assert time.monotonic() < deadline, f"{what}: {log.read_bytes() if log.exists() else screen!r}"
                if select.select([terminal], [], [], 0.05)[0]:
                    try:
                        data = os.read(terminal, 65536)
                    except OSError:
                        raise AssertionError(f"tmux ended early: {screen!r}") from None
                    screen += data
                    # Every terminal answers these; tmux sets up its keys after the reply.
                    for question, answer in ((b"\x1b[c", b"\x1b[?62;22c"), (b"\x1b[>c", b"\x1b[>1;10;0c")):
                        if question in data:
                            os.write(terminal, answer)

        def press(keys):
            before = log.read_bytes()
            os.write(terminal, keys)
            until(lambda: log.read_bytes() != before, f"no key after {keys!r}")
            return log.read_bytes()[len(before):].strip(b"\n")

        try:
            until(lambda: b"READY" in screen and log.exists(), "the program did not start")
            until(lambda: b"\x1b[>4;" in screen, "tmux never asked the terminal for extended keys")
            enter, shift_enter = press(b"\r"), press(b"\x1b[27;2;13~")
            assert enter == b"\r", enter
            assert shift_enter in (b"\x1b[27;2;13~", b"\x1b[13;2u"), shift_enter
            assert press(b"\x1b") == b"\x1b"
            # Ctrl+[ is copy mode where the config binds it (tmux 3.5 and newer).
            if ask("#{>=:#{version},3.5}") == "1":
                os.write(terminal, b"\x1b[27;5;91~")
                until(lambda: ask("#{pane_in_mode}") == "1", "Ctrl+[ did not open copy mode")
        finally:
            subprocess.run([*tmux, "kill-server"], env=env, check=False, stderr=subprocess.DEVNULL)
            os.close(terminal)
            os.waitpid(child, 0)


main(sys.argv[1])
