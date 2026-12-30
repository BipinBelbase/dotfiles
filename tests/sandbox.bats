#!/usr/bin/env bats

@test "sandbox ignores real user editor, shell and XDG paths" {
  load helpers/common
  local original="$BATS_TEST_TMPDIR/original"
  mkdir -p "$original"
  export ZDOTDIR="$original" XDG_CONFIG_HOME="$original" XDG_DATA_HOME="$original"
  export XDG_STATE_HOME="$original" XDG_CACHE_HOME="$original"
  export XDG_RUNTIME_DIR="$original" NVIM_LOG_FILE="$original/nvim.log"
  export NVIM_APPNAME=custom NVIM=personal
  unset PYTHONDONTWRITEBYTECODE
  setup_sandbox
  [ "$HOME" = "$SANDBOX/home" ]
  [ "$ZDOTDIR" = "$HOME" ]
  [ -z "${XDG_CONFIG_HOME:-}${XDG_DATA_HOME:-}${XDG_STATE_HOME:-}${XDG_CACHE_HOME:-}" ]
  [ "$XDG_RUNTIME_DIR" = "$SANDBOX/runtime" ]
  [ -d "$XDG_RUNTIME_DIR" ]
  [ "$NVIM_LOG_FILE" = "$SANDBOX/nvim.log" ]
  [ -z "${NVIM_APPNAME:-}${NVIM:-}" ]
  [ "$PYTHONDONTWRITEBYTECODE" = 1 ]
  [ -z "$(find "$original" -mindepth 1 -print)" ]
}

@test "single integration checklist links to existing documentation" {
  load helpers/common
  cd "$REPO_ROOT" || return 1
  python3 - <<'PY'
from pathlib import Path
import re
from urllib.parse import unquote

docs = (
    "README.md",
    "docs/INTEGRATION_CHECK.md",
    "docs/ENGINEERING_REVIEW.md",
    "docs/ROADMAP.md",
    "docs/INSTALLER_REVIEW.md",
    "CONTRIBUTING.md",
    "docs/config-reference/tmux/PREFIX_HINTS.md",
    "docs/launcher/README.md",
    "docs/launcher/DESIGN.md",
    "docs/config-reference/tmux/HANDOFF.md",
    "docs/config-reference/tmux/PICKER_DESIGN.md",
    "docs/config-reference/tmux/REFERENCE.md",
    "docs/config-reference/tmux/SHORTCUT_MENU_REPORT.md",
    "docs/launcher/MAC_CHECK.md",
)
for name in docs:
    document = Path(name)
    for link in re.findall(r"\]\(([^\s)]+)\)", document.read_text()):
        if "://" in link or link.startswith("#"):
            continue
        target = document.parent / unquote(link.split("#", 1)[0])
        assert target.exists(), f"{name}: broken local link {link}"
PY
}

@test "client lab does not inherit user's runtime or editor locations" {
  load helpers/common
  cd "$REPO_ROOT" || return 1
  export PYTHONPATH="$BATS_TEST_DIRNAME"
  python3 - <<'PY'
from pathlib import Path
import os
import tempfile
from sessionizer_client import Lab

with tempfile.TemporaryDirectory() as root:
    user = Path(root) / "user"
    user.mkdir()
    for key in ("XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_STATE_HOME",
                "XDG_CACHE_HOME", "XDG_RUNTIME_DIR", "NVIM_LOG_FILE", "ZDOTDIR"):
        os.environ[key] = str(user)
    os.environ["NVIM"] = "personal"
    os.environ["NVIM_APPNAME"] = "custom"
    lab = Lab("tmux", str(Path(root) / "lab"))
    assert lab.env["ZDOTDIR"] == str(lab.home)
    assert lab.env["XDG_RUNTIME_DIR"] == str(lab.dir / "runtime")
    assert lab.env["NVIM_LOG_FILE"] == str(lab.dir / "nvim.log")
    for key in ("NVIM", "NVIM_APPNAME", "XDG_CONFIG_HOME", "XDG_DATA_HOME",
                "XDG_STATE_HOME", "XDG_CACHE_HOME"):
        assert key not in lab.env, key
    assert not list(user.iterdir())
PY
}
