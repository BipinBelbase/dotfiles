"""Prove uppercase search is literal after sourcing the whole Zsh profile."""
import errno
import fcntl
import os
from pathlib import Path
import pty
import select
import signal
import struct
import time
import termios

home = Path(os.environ["HOME"])
for profile in ("zsh", "linux-zsh"):
    result = home / "query"
    result.unlink(missing_ok=True)
    env = dict(os.environ, NO_TMUX="1", TERM="xterm-256color",
               FZF_DEFAULT_OPTS="--bind=J:down,K:up --cycle",
               FZF_DEFAULT_OPTS_FILE="")
    pid, fd = pty.fork()
    if pid == 0:
        os.execvpe("zsh", ["zsh", "-dfic", '''
          source "$1"
          printf 'alpha\nJK target\nomega\n' |
            fzf --prompt="Search > " --print-query >"$HOME/query"
        ''', "zsh", f"stow/{profile}/.zshrc"], env)
    fcntl.ioctl(fd, termios.TIOCSWINSZ, struct.pack("HHHH", 35, 100, 0, 0))
    buf = bytearray()
    deadline = time.monotonic() + 10
    try:
        while b"Search >" not in buf:
            assert time.monotonic() < deadline, (profile, bytes(buf))
            if select.select([fd], [], [], 0.1)[0]:
                buf.extend(os.read(fd, 4096))
        os.write(fd, b"JK")
        # Drain terminal output until fzf has filtered the three input rows.
        while b"1/3" not in buf:
            assert time.monotonic() < deadline, (profile, bytes(buf[-500:]))
            if select.select([fd], [], [], 0.1)[0]:
                buf.extend(os.read(fd, 4096))
        os.write(fd, b"\r")
        while True:
            child, status = os.waitpid(pid, os.WNOHANG)
            if child:
                pid = None
                assert status == 0, (profile, status, bytes(buf))
                break
            assert time.monotonic() < deadline, (profile, bytes(buf))
            if select.select([fd], [], [], 0.1)[0]:
                try:
                    buf.extend(os.read(fd, 4096))
                except OSError as exc:
                    if exc.errno != errno.EIO:
                        raise
        assert result.read_text() == "JK\nJK target\n", (profile, result.read_text())
    finally:
        os.close(fd)
        if pid:
            os.kill(pid, signal.SIGKILL)
            os.waitpid(pid, 0)
