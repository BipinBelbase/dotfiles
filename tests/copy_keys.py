"""Use a real client. Replace only the Mac clipboard with a recording command."""
import os
import tempfile
from sessionizer_client import Lab

with tempfile.TemporaryDirectory(dir="/tmp") as tmp:
    lab = Lab("tmux", tmp)
    try:
        clip = lab.home / ".local/bin/pbcopy"
        clip.write_text('#!/bin/sh\ncat > "$HOME/copied"\n')
        clip.chmod(0o755)
        lab.env["PATH"] = str(clip.parent) + os.pathsep + lab.env["PATH"]
        lab.start("copy")

        def in_copy_mode():
            return lab.inner("display-message", "-p", "-t", "=copy:", "#{pane_in_mode}") == "1"

        lab.keys("read dummy", "Enter")
        lab.keys("Escape", "Enter")
        lab.keys("echo MARKER", "Enter")
        lab.until(lambda: lab.screen().count("MARKER") >= 2, "command output after Escape")
        lab.keys("C-Space", "[")
        lab.until(in_copy_mode, "copy mode")
        # Separate key events. tmux can interpret a long burst as pasted text.
        for key in "k0vllllly":
            lab.keys(key)
        lab.until(lambda: not in_copy_mode(), "y to exit copy mode")
        result = lab.home / "copied"
        lab.until(lambda: result.exists() and result.read_text().strip() == "MARKER", "copied text")
    finally:
        lab.stop()
