#!/usr/bin/env bats

@test "real tmux Prefix o passes one literal directory to the desktop helper" {
  command -v tmux >/dev/null || skip "tmux missing"
  PYTHONPATH="$BATS_TEST_DIRNAME" python3 -B - <<'PY'
from sessionizer_client import Lab
import os, tempfile

for profile, helper in (("tmux", "open"), ("linux-tmux", "dotfiles-open")):
    with tempfile.TemporaryDirectory(dir="/tmp") as tmp:
        lab = Lab(profile, tmp)
        try:
            folder = "Projects/it's $HOME here"
            (lab.home / folder).mkdir()
            stub = lab.home / ".local/bin" / helper
            stub.write_text('#!/bin/sh\nprintf "%s\\n" "$@" > "$HOME/opened"\n')
            stub.chmod(0o755)
            lab.env["PATH"] = str(stub.parent) + os.pathsep + lab.env["PATH"]
            lab.start("demo", folder=folder)
            lab.keys("C-Space", "o")
            log = lab.home / "opened"
            lab.until(lambda: log.exists() and log.stat().st_size, "open folder")
            assert log.read_text() == str(lab.home / folder) + "\n", log.read_text()
        finally:
            lab.stop()
PY
}
