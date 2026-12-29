"""Check the declarative shortcut index against the config syntax we use."""
from pathlib import Path
import re
import shlex
import sys

root = Path(sys.argv[1]) / "stow"


def inventory(path):
    names = set()
    for line in path.read_text().splitlines():
        if not line.strip() or line.lstrip().startswith("#"):
            continue
        parts = line.split("|")
        if len(parts) != 3 or not parts[0].strip() or not parts[1].strip():
            raise ValueError(f"{path}: invalid guide line: {line}")
        names.update(n.strip() for n in parts[2].split(",") if n.strip())
    return names


def tmux(path):
    names = set()
    for line in path.read_text().splitlines():
        if line.startswith(("bind ", "bind-key ")):
            # Preserve the quoted backslash in this config: shlex retains it in single quotes.
            tokens = shlex.split(line)
            table = ""
            i = 1
            while tokens[i].startswith("-") and len(tokens[i]) > 1:
                if tokens[i] == "-n":
                    table = "root "
                elif tokens[i] == "-T":
                    i += 1
                    table = tokens[i] + " "
                i += 1
            key = tokens[i]
            names.add(table + ("backslash" if key == "\\" else "comma" if key == "," else key))
        if "'bind -n C-[ copy-mode'" in line:
            names.add("root C-[")
    return names


def skhd(path):
    return {line.split(":", 1)[0].strip() for line in path.read_text().splitlines()
            if line.strip() and not line.strip().startswith("#") and " : " in line}


def zsh(path):
    names = set()
    for line in path.read_text().splitlines():
        alias = re.match(r"\s*alias\s+([^=\s]+)=", line)
        bind = re.match(r"\s*bindkey\s+(?:'([^']+)'|(-v))(?:\s|$)", line)
        if alias:
            names.add(alias[1])
        if bind:
            names.add(bind[1] or bind[2])
    return names


def nvim(path):
    names = set()
    for line in path.read_text().splitlines():
        # Simple, single-line calls only. A function/multi-line mapping is manual.
        match = re.match(r'\s*vim\.keymap\.set\((?:"[^"]+"|\{[^}]+\}),\s*"([^"]+)",\s*(?!function\b).+\)\s*(?:--.*)?$', line)
        if match and ", function(" not in line:
            names.add(match[1])
    return names


def ghostty(path):
    return {m[1].strip() for line in path.read_text().splitlines()
            if (m := re.match(r"\s*keybind\s*=\s*([^=]+)=", line))}


checks = []
for profile in ("tmux", "linux-tmux"):
    checks.append((root / "tmux/shortcuts.txt", tmux(root / profile / ".tmux.conf")))
for profile in ("zsh", "linux-zsh"):
    checks.append((root / profile / "shortcuts.txt", zsh(root / profile / ".zshrc")))
checks += [(root / "skhd/shortcuts.txt", skhd(root / "skhd/.config/skhd/skhdrc")),
           (root / "nvim/shortcuts.txt", nvim(root / "nvim/.config/nvim/lua/config/keymaps.lua"))]
for profile in ("ghostty", "linux-ghostty"):
    checks.append((root / profile / "shortcuts.txt", ghostty(root / profile / ".config/ghostty/config")))

ok = True
for guide, expected in checks:
    actual = inventory(guide)
    for label, difference in (("missing", expected - actual), ("stale", actual - expected)):
        for name in sorted(difference):
            print(f"{guide.name}: {label}: {name}")
            ok = False
sys.exit(not ok)
