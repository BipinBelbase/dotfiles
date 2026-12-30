"""Press real keys in the project switcher and read the real screen.

An outer tmux server plays the terminal. Inside it a client is attached to an
inner server that runs the repository's own config, so popups, keys and session
switches are the real ones. Both servers use private sockets and a throwaway
HOME; the user's server is never touched.

usage: sessionizer_client.py PROFILE SCENARIO
"""

import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import time

REPO = Path(__file__).resolve().parent.parent
SIX = ["one", "two", "three", "four", "five", "six"]


class Lab:
    def __init__(self, profile, directory, columns=110, lines=42):
        self.dir = Path(directory).resolve()
        self.size = (columns, lines)
        self.home = self.dir / "home"
        for folder in ("Projects/api/src", "Projects/web/src", "Projects/My API",
                       "Projects/alexandria/docs", ".local/bin", ".tmux/plugins/tpm"):
            (self.home / folder).mkdir(parents=True)
        tpm = self.home / ".tmux/plugins/tpm/tpm"
        tpm.write_text("#!/bin/sh\nexit 0\n")
        tpm.chmod(0o755)
        self.picker = self.home / ".local/bin/tmux-sessionizer"
        self.picker.symlink_to(REPO / "stow" / profile / ".local/bin/tmux-sessionizer")
        self.config = self.home / ".tmux.conf"
        self.config.symlink_to(REPO / "stow" / profile / ".tmux.conf")
        self.env = {k: v for k, v in os.environ.items()
                    if not k.startswith(("TMUX", "FZF_", "LC_", "XDG_"))
                    and k not in ("NVIM", "NVIM_APPNAME")}
        runtime = self.dir / "runtime"
        runtime.mkdir(mode=0o700)
        self.env.update(HOME=str(self.home), ZDOTDIR=str(self.home),
                        XDG_RUNTIME_DIR=str(runtime), NVIM_LOG_FILE=str(self.dir / "nvim.log"),
                        TERM="xterm-256color", LANG="C.UTF-8",
                        SHELL="/bin/sh", PS1="$ ", _ZO_DATA_DIR=str(self.dir / "zoxide"))
        if sys.platform == "darwin":
            self.env["LANG"] = "en_US.UTF-8"

    def _tmux(self, socket, *args):
        return subprocess.run(["tmux", "-u", "-S", str(self.dir / socket), *args], text=True,
                              env=self.env, timeout=10, check=True, stdout=subprocess.PIPE).stdout.rstrip("\n")

    def inner(self, *args):
        return self._tmux("inner", *args)

    def outer(self, *args):
        return self._tmux("outer", *args)

    def start(self, *names, folder="Projects"):
        """Create sessions and visit each, so the last name is the current one."""
        for name in names:
            config = ["-f", str(self.config)] if name == names[0] else []
            self.inner(*config, "new-session", "-ds", name, "-c", str(self.home / folder))
        self.terminal("t", f"exec tmux -u -S {self.dir}/inner attach -t '={names[0]}'")
        self.until(lambda: self.current() == names[0], "the client to attach")
        for name in names[1:]:
            # last-attached has whole seconds, so give each visit its own.
            time.sleep(1.02 - time.time() % 1)
            self.inner("switch-client", "-c", self.clients()[0], "-t", f"={name}")

    def terminal(self, name, command):
        columns, lines = self.size
        self.outer("-f", "/dev/null", "new-session", "-ds", name,
                   "-x", str(columns), "-y", str(lines), command)
        self.outer("set-option", "-g", "status", "off")

    def clients(self):
        return self.inner("list-clients", "-F", "#{client_name}").splitlines()

    def current(self, client=0):
        lines = self.inner("list-clients", "-F", "#{client_session}").splitlines()
        return lines[client] if len(lines) > client else None

    def sessions(self):
        return set(self.inner("list-sessions", "-F", "#{session_name}").splitlines())

    def keys(self, *keys, terminal="t"):
        self.outer("send-keys", "-t", f"{terminal}:", *keys)

    def screen(self, terminal="t"):
        return self.outer("capture-pane", "-p", "-t", f"{terminal}:")

    def until(self, test, what):
        deadline = time.monotonic() + 8
        while time.monotonic() < deadline:
            if test():
                return
            time.sleep(0.03)
        raise AssertionError(f"waited for {what}\nsessions: {self.sessions()}, "
                             f"current: {self.current()}\n{self.screen()}")

    def shows(self, text, **where):
        self.until(lambda: text in self.screen(**where), f"{text!r} on screen")

    def hides(self, text):
        self.until(lambda: text not in self.screen(), f"{text!r} to go away")

    def lands_on(self, name):
        self.until(lambda: self.current() == name and "Open sessions" not in self.screen()
                   and "Go to >" not in self.screen() and "╭─" not in self.screen(),
                   f"session {name}")

    def search(self):
        self.keys("C-f")
        self.shows("Go to >")
        self.shows("● ")

    def blocks(self):
        self.keys("C-Space", "d")
        self.shows("Open sessions")
        self.shows("Enter open")

    def stop(self):
        for socket in ("outer", "inner"):
            subprocess.run(["tmux", "-S", str(self.dir / socket), "kill-server"],
                           check=False, stderr=subprocess.DEVNULL)


def layout(lab):
    """Six sessions make two rows of three, last used first, this one at the end."""
    lab.start(*SIX)
    lab.blocks()
    rows = [line for line in lab.screen().splitlines() if "1 five" in line or "4 two" in line]
    assert len(rows) == 2, lab.screen()
    for row, names in zip(rows, (["1 five", "2 four", "3 three"], ["4 two", "5 one", "6 six"])):
        places = [row.index(name) for name in names]
        assert places == sorted(places), row
    assert rows[0].index("1 five") == rows[1].index("4 two")
    assert "you are here" in lab.screen()
    assert "five, right now" in lab.screen()
    # Enter goes to the last session, and the same two keys come straight back.
    lab.keys("Enter")
    lab.lands_on("five")
    lab.blocks()
    lab.keys("Enter")
    lab.lands_on("six")


def moving(lab):
    """hjkl, capitals and arrows move; the edges hold still."""
    lab.start(*SIX, "seven")  # blocks: six five four / three two one / seven
    lab.blocks()
    for keys, block in ((["h", "k", "Up", "Left"], 1), (["Down"], 4), (["Right"], 5),
                        (["J"], 7), (["j", "l", "Right"], 7), (["K"], 4), (["k"], 1),
                        (["L", "Right"], 3), (["j"], 6), (["j"], 7),
                        (["Up", "Down"], 7), (["k", "l", "l"], 6)):
        lab.keys(*keys)
        lab.until(lambda: selected(lab) == block, f"block {block} after {keys}")
    lab.keys("h", "Enter")  # keys that arrive together still count one by one
    lab.lands_on("two")


def selected(lab):
    """The number of the block whose title is drawn in reverse video."""
    title = re.search(r"\033\[(?:\d+;)*7(?:;\d+)*m(?:\033\[[\d;]*m)*\s*(\d+) ",
                      lab.outer("capture-pane", "-ep", "-t", "t:"))
    return title and int(title[1])


def numbers(lab):
    """A digit opens that block; a digit without a block does nothing."""
    lab.start(*SIX)
    lab.blocks()
    lab.keys("9", "4")
    lab.lands_on("two")


def delete(lab):
    """x asks first. Only a separate y deletes, never one typed ahead."""
    lab.start(*SIX)
    lab.inner("new-window", "-d", "-t", "=five:")
    lab.blocks()
    lab.keys("x")
    lab.shows("Delete five and its 2 windows?")
    lab.keys("n")
    lab.shows("Enter open")
    lab.keys("-l", "xy")
    lab.shows("Delete five")
    lab.keys("Escape")
    lab.shows("Enter open")
    assert lab.sessions() == set(SIX)
    lab.keys("x")
    lab.shows("Delete five")
    lab.keys("y")
    lab.hides("five")
    assert lab.sessions() == set(SIX) - {"five"}
    lab.keys("Enter")
    lab.lands_on("four")


def delete_here(lab):
    """Deleting the session you are in moves you to another one."""
    lab.start("one", "two")
    lab.blocks()
    lab.keys("l", "x")
    lab.shows("Delete two?")
    lab.keys("y")
    lab.until(lambda: lab.sessions() == {"one"} and lab.current() == "one", "session one")
    lab.keys("Escape")
    lab.hides("Open sessions")


def typing(lab):
    """Ctrl+F is the search at once, every letter types, and one Esc closes it."""
    lab.start("one", "two")
    for query in ("lab", "query", "xyz", "jk"):
        lab.search()
        assert "Open sessions" not in lab.screen()
        lab.keys("-l", query)
        lab.shows("Go to > " + query)
        lab.keys("Escape")
        lab.lands_on("two")
    assert lab.sessions() == {"one", "two"}
    lab.search()
    lab.keys("C-f")  # Ctrl+F again closes as well
    lab.lands_on("two")
    # A fast typist: everything arrives before the search has opened.
    lab.keys("C-f")
    lab.keys("-l", "alexdocs")
    lab.shows("Go to > alexdocs")
    lab.shows("  1/")
    lab.keys("Enter")
    lab.lands_on("docs")
    assert lab.inner("display-message", "-p", "-t", "=docs:", "#{session_path}").endswith("alexandria/docs")


def preview(lab):
    """The view follows the highlighted row and long lines are cut, never wrapped."""
    lab.start("one", "two")
    for name in ("one", "two"):
        lab.inner("send-keys", "-t", f"={name}:", f"clear; echo {name}-START{'x' * 88}END", "Enter")
        lab.until(lambda: f"{name}-STARTx" in lab.inner("capture-pane", "-p", "-t", f"={name}:"), "output")
    lab.search()
    lab.shows("one-STARTx")
    assert "END" not in "".join(l for l in lab.screen().splitlines() if "START" not in l), lab.screen()
    lab.keys("L")
    lab.shows("two-STARTx")
    lab.hides("one-STARTx")
    lab.keys("-l", "alexandria$")
    lab.until(lambda: any(l.strip("│ ") == "docs/" for l in lab.screen().splitlines()), "the folder's contents")
    lab.keys("Escape")
    lab.lands_on("two")
    lab.blocks()
    lab.shows("one-STARTx")
    popup = [l for l in lab.screen().splitlines() if "xxx" in l and "│" in l]
    assert len(popup) == 1 and popup[0].count("│") >= 2, lab.screen()


def burst(lab):
    """The search text and the final Enter can arrive before the search opens."""
    lab.start("one", "two")
    lab.keys("C-f")
    lab.keys("-l", "alexdocs\r")
    lab.lands_on("docs")


def early_enter(lab):
    """Enter arrives before the folders do."""
    zoxide = lab.home / ".local/bin/zoxide"
    zoxide.write_text('#!/bin/sh\ntouch "$HOME/scanning"\nsleep 1\n')
    zoxide.chmod(0o755)
    lab.env["PATH"] = str(zoxide.parent) + os.pathsep + lab.env["PATH"]
    lab.start("one", "two")
    lab.search()
    lab.keys("-l", "alexdocs")
    lab.until((lab.home / "scanning").exists, "folder discovery to start")
    lab.keys("Enter")
    lab.lands_on("docs")
    assert lab.inner("display-message", "-p", "-t", "=docs:", "#{session_path}") == str(
        lab.home / "Projects/alexandria/docs")


def card(lab):
    """The session whose card is drawn in reverse video, or None in the folder list."""
    title = re.search(r"\033\[(?:\d+;)*7(?:;\d+)*m(?:\033\[[\d;]*m)*\s*● (\S+)",
                      lab.outer("capture-pane", "-ep", "-t", "t:"))
    return title and title[1]


def cards(lab):
    """Five cards a row; Shift+HJKL and arrows move over them and into the folders."""
    lab.start(*SIX, "seven")  # six five four three two / one seven
    lab.search()
    lab.until(lambda: card(lab) == "six", "the first card")
    lines = lab.screen().splitlines()
    row = next(i for i, l in enumerate(lines) if "● six" in l)
    top = lines[row]
    corners = [i for i, c in enumerate(lines[row - 1]) if c in "╭╮"]
    assert len(corners) == 10, lab.screen()
    for line in lines[row:row + 2]:
        assert all(line[i:i + 1] == "│" for i in corners), lab.screen()  # borders line up
    assert [n for n in SIX[::-1] if f"● {n}" in top] == ["six", "five", "four", "three", "two"], lab.screen()
    assert any("● one" in l and "● seven" in l for l in lines), lab.screen()
    for keys, name in ((["H", "K"], "six"), (["L", "L"], "four"), (["J"], "seven"), (["H"], "one"),
                       (["K"], "six"), (["Right"], "five"), (["Left", "Down"], "one"), (["J"], None),
                       (["J", "K"], None), (["K"], "one"), (["Down"], None), (["Up"], "one")):
        lab.keys(*keys)
        lab.until(lambda: card(lab) == name, f"{name} after {keys}")
    lab.keys("Enter")
    lab.lands_on("one")


def close_card(lab):
    """Shift+X asks first. Only a y after the question closes the session."""
    lab.start(*SIX)  # cards: five four three two one / six
    lab.inner("new-window", "-d", "-t", "=five:")
    lab.search()
    lab.until(lambda: card(lab) == "five", "the first card")
    for no in ("n", "Escape", "Enter"):
        lab.keys("X")
        lab.shows("Close five?")
        assert "2 windows" in lab.screen()
        time.sleep(0.5)
        lab.keys(no)
        lab.hides("Close five?")
        assert re.search(r"Go to >\s*│", lab.screen()), lab.screen()
    lab.keys("-l", "Xy")  # typed ahead: a search, not an answer
    lab.shows("Go to > y")
    lab.hides("Close five?")
    lab.keys("BSpace")
    lab.until(lambda: card(lab) == "five", "the cards again")
    time.sleep(0.5)
    assert lab.sessions() == set(SIX)
    lab.keys("X")
    lab.shows("Close five?")
    time.sleep(0.5)
    lab.keys("y")
    lab.until(lambda: lab.sessions() == set(SIX) - {"five"}, "five to close")
    lab.until(lambda: card(lab) == "four" and "● five" not in lab.screen(), "the next card")
    lab.keys("-l", "yn")  # both type again
    lab.shows("Go to > yn")
    lab.keys("BSpace", "BSpace")
    lab.until(lambda: card(lab) == "four", "the cards again")
    lab.keys("L", "L", "L", "L")
    lab.until(lambda: card(lab) == "six", "the current session")
    lab.keys("X")  # closing the session you are in moves you to another
    lab.shows("Close six?")
    time.sleep(0.5)
    lab.keys("y")
    lab.until(lambda: "six" not in lab.sessions() and lab.current() in lab.sessions(), "another session")
    lab.keys("Escape")
    lab.hides("Go to >")


def terminal_quits(lab):
    """Quitting the terminal only detaches: every session keeps running."""
    lab.start("one", "two")
    lab.outer("kill-server")
    lab.until(lambda: not lab.clients(), "the client to leave")
    assert lab.sessions() == {"one", "two"}


def session_first(lab):
    """An open session that matches comes before folders; otherwise folders answer."""
    lab.start("one", "docs", "two")
    lab.search()
    lab.keys("-l", "docs")
    lab.until(lambda: card(lab) == "docs" and "● one" not in lab.screen(), "only the docs card")
    lab.shows("~/Projects/alexandria/docs")
    lab.keys("J")
    lab.until(lambda: card(lab) is None, "the folder list")
    lab.keys("K")
    lab.until(lambda: card(lab) == "docs", "the card again")
    lab.keys("Enter")
    lab.lands_on("docs")
    lab.search()
    lab.keys("-l", "alexandria$")
    lab.shows("  1/")
    lab.until(lambda: card(lab) is None and "● " not in lab.screen(), "no cards")
    lab.keys("Enter")
    lab.lands_on("alexandria")
    lab.search()
    lab.keys("-l", "zzz")
    lab.shows("  0/")
    lab.keys("BSpace", "BSpace", "BSpace")
    lab.until(lambda: card(lab) == "docs", "every card again")
    lab.keys("-l", "one\r")  # typed at once: the old selection must not win
    lab.lands_on("one")


def only_session(lab):
    """With nothing to switch to, the search opens at once."""
    lab.start("one")
    lab.keys("C-f")
    lab.shows("Go to >")
    lab.keys("-l", "My API")
    lab.shows("  1/")
    lab.keys("Enter")
    lab.until(lambda: lab.current() in ("My API", "My_API"), "the new session")


def same_name(lab):
    """api/src and web/src get their own sessions; going back reuses them."""
    lab.start("one")
    for folder, name in (("api/src", "src"), ("web/src", "web_src"), ("api/src", "src"),
                         ("web/src", "web_src")):
        lab.search()
        lab.keys("-l", f"{folder}$")
        lab.shows("  1/")
        lab.keys("Enter")
        lab.until(lambda: lab.current() == name, name)
        path = lab.inner("display-message", "-p", "-t", f"={name}:", "#{session_path}")
        assert path.endswith(folder), path
    assert lab.sessions() == {"one", "src", "web_src"}


def renamed(lab):
    """Return to a renamed session even after changing the pane directory."""
    lab.start("one")
    lab.inner("new-session", "-ds", "editing", "-c", str(lab.home / "Projects/alexandria"))
    lab.inner("send-keys", "-t", "=editing:", "cd docs", "Enter")
    lab.until(lambda: lab.inner("display-message", "-p", "-t", "=editing:",
                               "#{pane_current_path}").endswith("/docs"), "cd docs")
    lab.inner("rename-session", "-t", "=editing", "renamed")
    lab.search()
    lab.keys("-l", "alexandria$")
    lab.shows("  1/")
    lab.keys("Enter")
    lab.lands_on("renamed")
    assert lab.sessions() == {"one", "renamed"}


def type_ahead(lab):
    """Ctrl+F and Enter hit together: nothing may reach the shell underneath."""
    lab.start("one", "two")
    lab.inner("send-keys", "-t", "=two:", "touch LEAKED")
    lab.keys("C-f")  # no waiting: a few milliseconds later, faster than fingers
    lab.keys("Enter")
    lab.lands_on("one")
    time.sleep(0.3)
    assert not (lab.home / "Projects/LEAKED").exists()


def odd_names(lab):
    """Spaces, quotes, wide characters and very long names stay inside a block."""
    names = ["a b", "it's $(touch LEAKED)", "프로젝트", "x" * 60, "last"]
    lab.start(*names)
    lab.blocks()
    edges = {line.rindex("╮") for line in lab.screen().splitlines() if line.count("╮") >= 3}
    assert len(edges) == 1, lab.screen()
    lab.keys("1")
    lab.lands_on(names[3])
    lab.blocks()
    lab.keys("3")
    lab.lands_on(names[1])
    assert not (lab.home / "Projects/LEAKED").exists()


def many(lab):
    """Fifteen sessions in a small window scroll with the selection."""
    names = [f"s{n:02}" for n in range(15)]
    lab.start(names[0], *names[-1:])
    for name in names[1:-1]:
        lab.inner("new-session", "-ds", name)
    lab.blocks()
    lab.shows(" of 15")
    lab.keys(*"jjjj")
    lab.shows("you are here")
    lab.keys(*"kkkk", "Enter")
    lab.lands_on("s00")


def narrow(lab):
    """A narrow window gets fewer columns, and a tiny one gets the search."""
    lab.start("one", "two", "three")
    lab.blocks()
    rows = [line for line in lab.screen().splitlines() if "1 two" in line]
    assert rows and "2 one" not in rows[0], lab.screen()
    lab.keys("j", "Enter")
    lab.lands_on("one")


def tiny(lab):
    lab.start("one", "two")
    lab.keys("C-f")
    lab.shows("Go to >")
    lab.shows("● one")
    lab.keys("Enter")
    lab.until(lambda: lab.current() == "one", "session one")


def two_windows(lab):
    """Two terminals on one server: only the one with the popup switches."""
    lab.start("one", "two", "three")
    lab.terminal("u", f"exec tmux -u -S {lab.dir}/inner attach -t =three")
    lab.until(lambda: len(lab.clients()) == 2, "a second client")
    time.sleep(0.2)
    lab.blocks()
    lab.keys("l", "Enter")
    lab.until(lambda: sorted((lab.current(0), lab.current(1))) == ["one", "three"], "one switch")
    lab.keys("C-f", terminal="u")
    lab.shows("Go to >", terminal="u")


def outside(lab):
    """From a plain terminal, the blocks open in place and Enter attaches."""
    lab.inner("-f", str(lab.config), "new-session", "-ds", "one", "-c", str(lab.home))
    # The picker finds the default socket through TMUX_TMPDIR.
    default = lab.dir / f"tmux-{os.getuid()}"
    default.mkdir(mode=0o700)
    (default / "default").symlink_to(lab.dir / "inner")
    lab.terminal("t", f"TMUX= TMUX_TMPDIR={lab.dir} {lab.picker} --sessions")
    lab.shows("Open sessions")
    lab.keys("Enter")
    lab.until(lambda: lab.current() == "one", "an attached client")


def hang_up(lab):
    """When the terminal goes away with the blocks open, the picker ends too."""
    lab.start("one", "two")
    lab.blocks()
    find = ["pgrep", "-f", str(lab.picker)]
    assert subprocess.run(find, stdout=subprocess.DEVNULL).returncode == 0
    lab.inner("kill-server")
    deadline = time.monotonic() + 5
    while subprocess.run(find, stdout=subprocess.DEVNULL).returncode == 0:
        assert time.monotonic() < deadline, "the picker is still running"
        time.sleep(0.05)


def new_window(lab):
    """The fallback for tmux before 3.3: the same blocks in a window."""
    lab.start("one", "two")
    lab.inner("bind-key", "d", "new-window", f"exec {lab.picker} --sessions")
    lab.blocks()
    lab.keys("C-c")
    lab.hides("Open sessions")
    assert lab.inner("list-windows", "-t", "=two:").count("\n") == 0
    lab.blocks()
    lab.keys("Enter")
    lab.lands_on("one")


def no_fzf(lab):
    """Without fzf the blocks still work and the search says what is missing."""
    tools = lab.dir / "tools"
    tools.mkdir()
    for tool in ("bash", "sh", "tmux", "stty", "dd", "sort", "date", "tail", "sleep", "env",
                 "basename", "dirname", "tr", "awk", "find", "grep", "cat"):
        (tools / tool).symlink_to(shutil.which(tool))
    lab.env["PATH"] = str(tools)
    lab.start("one", "two")
    lab.keys("C-f")
    lab.shows("Open sessions")
    lab.keys("a")
    lab.shows("Search needs fzf")
    lab.keys("Enter")
    lab.lands_on("one")


def sessions_only(lab):
    """One session still shows blocks, letters don't search, x confirms."""
    lab.start("one")
    lab.keys("C-Space", "d")
    lab.shows("Open sessions")
    lab.shows("x delete")
    lab.keys("a", "b", "c", "X")
    lab.shows("Open sessions")
    assert lab.sessions() == {"one"}
    lab.keys("Escape")
    lab.lands_on("one")
    for name in ("two", "three", "four", "five", "six"):
        lab.inner("new-session", "-ds", name)
        if name == "two":
            lab.keys("C-Space", "d")
            lab.shows("Open sessions")
            lab.keys("Escape")
            lab.lands_on("one")
    lab.keys("C-Space", "d")
    lab.shows("Open sessions")
    lab.shows("6 one")
    lab.keys("x")
    lab.shows("Delete ")
    lab.keys("n")
    lab.shows("x delete")
    assert len(lab.sessions()) == 6
    lab.keys("x")
    lab.shows("Delete ")
    lab.keys("y")
    lab.until(lambda: len(lab.sessions()) == 5, "one session deleted")
    lab.keys("/")
    lab.shows("Go to >")
    lab.keys("-l", "alexandria")
    lab.shows("alexandria")
    assert "~/Projects/alexandria" not in lab.screen()
    lab.keys("Escape")
    lab.shows("Open sessions")
    lab.keys("Escape")
    lab.lands_on("one")
    lab.inner("switch-client", "-c", lab.clients()[0], "-t", "two" if "two" in lab.sessions() else "three")
    target = lab.current()
    lab.keys("C-Space", "Tab")
    lab.lands_on("one")
    lab.keys("C-Space", "Tab")
    lab.lands_on(target)


def shortcut_menu(lab):
    lab.start("one")
    for key in ("/", "?"):
        lab.keys("C-Space", key)
        lab.shows("Shortcuts >")
        lab.keys("j", "Enter")
        lab.shows("zsh >")
        lab.keys("Escape")
        lab.shows("Shortcuts >")
        lab.keys("Escape")
        lab.hides("Shortcuts >")
    lab.keys("C-Space", "/")
    lab.shows("Shortcuts >")
    lab.keys("/")
    lab.shows("All shortcuts >")
    lab.keys("-l", "jk")
    lab.shows("jk")
    lab.keys("Escape")
    lab.shows("Shortcuts >")
    lab.keys(*(["j"] * 10), "Enter")
    lab.shows("tmux live >")
    lab.keys("Escape")
    lab.shows("Shortcuts >")
    lab.keys("Escape")
    lab.hides("Shortcuts >")


SCENARIOS = {f.__name__: f for f in (sessions_only, shortcut_menu,
    burst, early_enter,
    layout, moving, numbers, delete, delete_here, typing, preview, cards, close_card, terminal_quits, session_first, only_session, same_name,
    renamed, type_ahead, odd_names, many, narrow, tiny, two_windows, outside, hang_up, new_window, no_fzf)}
SIZES = {"cards": (170, 42), "close_card": (170, 42), "many": (90, 30), "narrow": (50, 34), "tiny": (30, 11)}

if __name__ == "__main__":
    profile, scenario = sys.argv[1:]
    directory = tempfile.mkdtemp(dir="/tmp", prefix="switch.")
    lab = Lab(profile, directory, *SIZES.get(scenario, (110, 42)))
    try:
        SCENARIOS[scenario](lab)
    finally:
        lab.stop()
        shutil.rmtree(directory, ignore_errors=True)
