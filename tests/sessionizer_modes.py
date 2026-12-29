"""Exercise fzf's real control keys without a tmux socket or personal HOME."""
import fcntl
import os
import pathlib
import pty
import re
import select
import signal
import struct
import tempfile
import termios
import time
picker = os.path.abspath('stow/tmux/.local/bin/tmux-sessionizer')
with tempfile.TemporaryDirectory() as t:
    root = pathlib.Path(t); home = root/'home'; project=home/'one-project'; project.mkdir(parents=True)
    (project/'hello world.py').write_text('x=1')
    bin=root/'bin'; bin.mkdir()
    log=root/'log'
    for name,code in {
       'tmux':'case "$1" in new-session|select-window|attach-session) exit 0;; new-window) printf "@1\\n"; exit 0;; *) exit 1;; esac',
       'zoxide':'exit 0', 'nvim':'exit 0',
    }.items():
        (bin/name).write_text('#!/bin/sh\nprintf "%s\\n" '+name+' "$@" >>"$CALLS"\n'+code+'\n')
        (bin/name).chmod(0o755)
    env = dict(os.environ, HOME=str(home), XDG_STATE_HOME=str(root/'state'), PATH=str(bin)+':'+os.environ['PATH'], CALLS=str(log), TERM='xterm-256color', FZF_DEFAULT_OPTS='', FZF_DEFAULT_OPTS_FILE='')
    env.pop('TMUX',None)
    pid,fd=pty.fork()
    if pid==0: os.execve(picker, [picker,'one-project'],env)
    fcntl.ioctl(fd,termios.TIOCSWINSZ,struct.pack('HHHH',30,120,0,0))
    transcript=b''
    reaped = False
    def wait_for(pattern, timeout=8):
        global transcript
        end=time.monotonic()+timeout
        while time.monotonic()<end:
            if pattern in re.sub(rb"\x1b\[[0-?]*[ -/]*[@-~]", b"", transcript): return
            r,_,_=select.select([fd],[],[],.1)
            if r:
                try: transcript+=os.read(fd,65536)
                except OSError: break
        raise AssertionError((pattern,transcript[-3500:]))
    def key(data):
        global transcript
        transcript=b''
        os.write(fd,data)
    try:
        wait_for(b'~/one-project')
        key(b'\x07')
        end=time.monotonic()+8
        pins=root/'state/tmux-sessionizer/pins'
        while time.monotonic()<end and not pins.exists(): time.sleep(.05)
        assert pins.read_text().strip()==str(project), transcript
        wait_for(b'Pinned project |')
        wait_for(b'~/one-project')
        key(b'\x10')
        wait_for(b'Pins >')
        wait_for(b'one-project')
        key(b'no-match')
        wait_for(b'no-match')
        key(b'\x10')
        wait_for(b'Go to >')
        wait_for(b'~/one-project')
        key(b'\x10')
        wait_for(b'Pins >')
        wait_for(b'one-project')
        key(b'\x14')
        wait_for(b'Files >')
        wait_for(b'hello world.py')
        key(b'\r')
        end=time.monotonic()+8
        status=None
        while time.monotonic()<end:
            r,_,_=select.select([fd],[],[],.1)
            if r:
                try: transcript+=os.read(fd,65536)
                except OSError: pass
            done,status=os.waitpid(pid,os.WNOHANG)
            if done:
                reaped = True
                break
        else: raise AssertionError('picker did not exit')
        assert os.waitstatus_to_exitcode(status)==0, transcript[-3000:]
        assert str(project/'hello world.py') in log.read_text(),log.read_text()
        print('real fzf PTY pin → pins-only → files → literal editor arg passed')
    finally:
        if not reaped:
            try:
                os.kill(pid, signal.SIGTERM)
            except ProcessLookupError:
                pass
            try:
                os.waitpid(pid, 0)
            except ChildProcessError:
                pass
        os.close(fd)
