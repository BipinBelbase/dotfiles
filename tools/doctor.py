"""Inspect expected paths only. No subprocesses, imports from HOME or repairs."""
import os
from pathlib import Path
import shutil
import sys

ROOT = Path(__file__).resolve().parents[1]


def profile():
    if sys.platform == "darwin":
        return "mac"
    if sys.platform.startswith("linux"):
        with open("/etc/os-release") as release:
            fields = dict(line.rstrip().split("=", 1) for line in release
                          if line.startswith(("ID=", "ID_LIKE=")))
        distro = fields.get("ID", "").strip('"\'')
        like = fields.get("ID_LIKE", "").strip('"\'').split()
        if distro in ("arch", "manjaro", "endeavouros", "artix") or "arch" in like:
            return "arch"
        return "linux"
    sys.exit("Unsupported OS")


def state(target, source):
    if not source.exists():
        return "SOURCE-MISSING"
    if target.is_symlink():
        try:
            return "OK" if target.resolve(strict=True) == source.resolve(strict=True) else "WRONG"
        except (RuntimeError, OSError):
            return "BROKEN"
    if target.is_dir():
        return "DIRECTORY"
    if target.is_file():
        return "FILE"
    return "OTHER" if target.exists() else "MISSING"


def main():
    if sys.argv[1:]:
        sys.exit("Usage: ./install.sh --doctor")
    system = profile()
    home = Path(os.environ["HOME"])
    failed = False
    checked = 0
    for row in (ROOT / "packages/links.txt").read_text().splitlines():
        platform, dest, src = row.split("|")
        if platform != "both" and platform != ("linux" if system == "arch" else system):
            continue
        if system == "arch":
            dest = dest.replace(".config/Code/User/", ".config/Code - OSS/User/")
        checked += 1
        status = state(home / dest, ROOT / src)
        print(f"{status} ~/{dest} -> {src}")
        failed |= status != "OK"
    core = (ROOT / "packages/core.txt").read_text().splitlines()
    if not checked or not core:
        sys.exit("Missing managed links or core commands. Inspect packages/ inventory.")
    optional = ["ghostty", "code"]
    if system == "mac":
        optional += ["yabai", "skhd"]
    for name in core + optional:
        found = shutil.which(name) is not None
        print("REQUIRED" if name in core else "OPTIONAL", name,
              "present" if found else "absent")
        failed |= not found and name in core
    print("PATH only. Versions, startup, services and shortcuts unchecked.")
    if failed:
        print("Inspect reported paths and PATH before making changes.")
    return int(failed)


if __name__ == "__main__":
    sys.exit(main())
