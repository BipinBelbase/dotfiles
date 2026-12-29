#!/usr/bin/env bats

@test "Neovim recovers a changed file after a crash without overwriting the original" {
  command -v nvim >/dev/null || skip "Neovim missing"
  load helpers/common
  setup_sandbox
  export XDG_STATE_HOME="$HOME/state" XDG_DATA_HOME="$HOME/data" XDG_CONFIG_HOME="$HOME/config"
  export XDG_CACHE_HOME="$HOME/cache"
  unset NVIM_APPNAME NVIM
  # The existing options file uses winborder, added in 0.11.
  nvim --headless -u NONE -i NONE -c 'if !has("nvim-0.11") | cquit | endif' -c qa || skip "needs Neovim 0.11"
  cd "$HOME" || return 1
  python3 - <<'PY'
import os, signal, subprocess
from pathlib import Path

options = Path(os.environ["REPO_ROOT"]) / "stow/nvim/.config/nvim/lua/config/options.lua"
Path("notes").write_text("original\n")
editor = ["nvim", "--headless", "-u", str(options), "-i", "NONE", "--noplugin"]
# Stop only this disposable child after Neovim has flushed its recovery data.
proc = subprocess.run(editor + ["notes", "+call setline(1, 'draft')", "+preserve",
                                "+lua vim.uv.kill(vim.fn.getpid(), 9)", "+qa!"], timeout=8)
assert proc.returncode == -signal.SIGKILL
assert list(Path("state").rglob("*.swp"))
assert not list(Path(".").glob("*.swp"))
subprocess.run(editor + ["-r", "notes", "+write recovered", "+qa!"], timeout=8, check=True)
assert Path("recovered").read_text() == "draft\n"
assert Path("notes").read_text() == "original\n"
PY
}
