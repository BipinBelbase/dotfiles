"""Read the two local configurations and compare their installed revisions."""

import json
import os
import subprocess
from pathlib import Path


def directory(variable: str, default: str) -> Path:
    return Path(os.environ.get(variable) or default).expanduser()


def revision(checkout: Path) -> str:
    if not (checkout / ".git").exists():
        return "missing"
    result = subprocess.run(
        ["git", "-C", str(checkout), "rev-parse", "--verify", "HEAD"],
        text=True,
        capture_output=True,
    )
    return result.stdout.strip() if result.returncode == 0 else "unreadable"


def same_file(first: Path, second: Path) -> bool:
    return first.is_file() and second.is_file() and first.read_bytes() == second.read_bytes()


def main() -> int:
    preview = Path(__file__).absolute().parent
    config = directory("XDG_CONFIG_HOME", "~/.config")
    data = directory("XDG_DATA_HOME", "~/.local/share")
    original = config / "nvim"
    original_plugins = data / "nvim" / "lazy"
    preview_plugins = data / preview.name / "site" / "pack" / "core" / "opt"
    lock = json.loads((preview / "nvim-pack-lock.json").read_text())["plugins"]

    settings = (
        "lua/config/options.lua",
        "lua/config/keymaps.lua",
        "lua/config/autocmds.lua",
        "lua/plugins/ui.lua",
        "lua/plugins/editor.lua",
        "lua/plugins/lsp_masons.lua",
        "lua/plugins/debugging.lua",
    )
    different_files = [name for name in settings if not same_file(original / name, preview / name)]
    print(f"Personal Lua files matching: {len(settings) - len(different_files)}/{len(settings)}")
    for name in different_files:
        print(f"  {name}: differs or is missing")

    both_matching = 0
    for name, pin in sorted(lock.items()):
        expected = pin["rev"]
        old = revision(original_plugins / name)
        new = revision(preview_plugins / name)
        if old == new == expected:
            both_matching += 1
        else:
            print(f"  {name}: original {old[:12]}, preview {new[:12]}, expected {expected[:12]}")
    print(f"Plugin commits matching the preview lock in both profiles: {both_matching}/{len(lock)}")
    return int(bool(different_files) or both_matching != len(lock))


if __name__ == "__main__":
    raise SystemExit(main())
