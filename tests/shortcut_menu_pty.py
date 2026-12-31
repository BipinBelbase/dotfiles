"""Drive the real fzf guide with a small disposable terminal, not a stub."""
import errno
import fcntl
import os
from pathlib import Path
import pty
import re
import select
import signal
import struct
import subprocess
import sys
import termios
import time

root = Path(sys.argv[1])
pid, fd = pty.fork()
if pid == 0:
    os.environ.update(TERM="xterm-256color")
    os.execv(str(root / "tools/shortcuts"), ["shortcuts"])
fcntl.ioctl(fd, termios.TIOCSWINSZ, struct.pack("HHHH", 35, 100, 0, 0))
buffer = bytearray()


def wait(marker):
    buffer.clear()
    deadline = time.monotonic() + 8
    while marker not in re.sub(rb"\x1b\[[0-?]*[ -/]*[@-~]", b"", buffer):
        if time.monotonic() >= deadline:
            raise AssertionError((marker, bytes(buffer)))
        if select.select([fd], [], [], .1)[0]:
            try:
                buffer.extend(os.read(fd, 8192))
            except OSError as exc:
                if exc.errno == errno.EIO:
                    raise AssertionError((marker, bytes(buffer))) from exc
                raise


try:
    wait(b"Shortcuts >")
    os.write(fd, b"j\r")
    wait(b"zsh >")
    os.write(fd, b"\x1b")
    wait(b"Shortcuts >")
    os.write(fd, b"/")
    wait(b"All shortcuts >")
    os.write(fd, b"jk")
    wait(b"jk")
    os.write(fd, b"\x15uv sync")  # Ctrl+U clears the old search.
    wait(b"uv sync --locked")
    os.write(fd, b"\x1b")
    wait(b"Shortcuts >")
    os.write(fd, b"\x1b")
    deadline = time.monotonic() + 5
    while True:
        child, result = os.waitpid(pid, os.WNOHANG)
        if child:
            pid = None
            assert result == 0, result
            break
        assert time.monotonic() < deadline, "menu failed to exit"
        if select.select([fd], [], [], .1)[0]:
            try:
                os.read(fd, 8192)
            except OSError:
                pass
finally:
    os.close(fd)
    if pid:
        os.kill(pid, signal.SIGKILL)
        os.waitpid(pid, 0)
