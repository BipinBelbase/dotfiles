"""Check the declarative shortcut index against the config syntax we use."""
import json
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
        # Explicit function declarations are also public commands in these profiles;
        # bare helper declarations include private widgets and are documented separately.
        command = re.match(r"\s*function\s+([A-Za-z_][A-Za-z0-9_-]*)\s*\(", line)
        if alias:
            names.add(alias[1])
        if command:
            names.add(command[1])
        if bind:
            names.add(bind[1] or bind[2])
    return names


def nvim(path):
    # Inspect literal keys, including multiline calls, function callbacks and
    # aliases used here. Runtime-generated or inherited keys remain manual.
    names = set()
    for file in path.rglob("*.lua"):
        source = "\n".join(line for line in file.read_text().splitlines()
                           if not line.lstrip().startswith("--"))
        pattern = (r'(?<![\w.])(?:vim\.keymap\.set|vim\.api\.nvim_set_keymap|map)'
                   r'\s*\(\s*(?:"[^"]+"|\{[^}]+\}),\s*"([^"]+)"')
        names.update(key.replace("<Leader>", "<leader>")
                     for key in re.findall(pattern, source))
        names.update(re.findall(r'vim\.api\.nvim_buf_set_keymap\s*\(\s*[^,]+,\s*"[^"]+",\s*"([^"]+)"', source))
        if file.parent.name == "plugins":
            # Literal LazyVim plugin specs in a table. The DAP prefix spec is
            # documentation, not a direct binding; generated DAP keys are manual.
            for key in re.findall(r'\{\s*"(<leader>[^"]+)"\s*,\s*(?:false|function\b|"<cmd>)', source):
                names.add("plugin:" + key)
            for key in re.findall(r'\["(<C-[^"]+>)"\]\s*=\s*\{', source):
                names.add("blink:" + key)
            for key in re.findall(r'select_signature_key\s*=\s*"([^"]+)"', source):
                names.add("signature:" + key)
            # Harpoon's numeric entries are emitted by its loop, not literal calls.
            if re.search(r'"<leader>"\s*\.\.\s*i', source):
                match = re.search(r'for i = (\d+), (\d+) do', source)
                if not match:
                    raise ValueError(f"{file}: cannot find Harpoon key range")
                names.update(f"plugin:<leader>{i}"
                             for i in range(int(match[1]), int(match[2]) + 1))
    return names


def ideavim(path):
    names = set()
    for line in path.read_text().splitlines():
        mapping = re.match(r"\s*((?:[nvxisoct]?(?:nore)?map))\s+(\S+)\s+", line)
        if mapping:
            names.add(mapping[1] + ":" + mapping[2].replace(",", "comma"))
        quit_key = re.match(r'\s*let g:NERDTreeMapQuit = "([^"]+)"', line)
        if quit_key:
            names.add("NERDTreeMapQuit:" + quit_key[1])
    return names


def vscode(path):
    # These files currently use standalone // comments. Fail rather than
    # silently skip an unfamiliar JSONC format.
    def load(file):
        source = "\n".join(line for line in file.read_text().splitlines()
                           if not line.lstrip().startswith("//"))
        return json.loads(source)
    names = {item["key"].replace(",", "comma") for item in load(path / "keybindings.json")}
    for setting, items in load(path / "settings.json").items():
        mode = re.fullmatch(r"vim\.(\w+)ModeKeyBindings(?:NonRecursive)?", setting)
        if mode:
            names.update("vim:" + mode[1] + ":" + " ".join(item["before"]).replace(",", "comma")
                         for item in items)
    return names


def fedora_bash(path):
    source = path.read_text()
    names = set(re.findall(r"(?m)^\s*alias\s+([^=\s]+)=", source))
    if re.search(r"(?m)^\s*set -o vi\s*$", source):
        names.add("vi")
    names.update(re.findall(r'''(?m)^\s*bind -x '"([^"]+)"''', source))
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
           (root / "nvim/shortcuts.txt", nvim(root / "nvim/.config/nvim/lua"))]
checks += [(root / "ideavim/shortcuts.txt", ideavim(root / "ideavim/.ideavimrc")),
           (root / "vscode/shortcuts.txt", vscode(root / "vscode/Library/Application Support/Code/User")),
           (root / "fedora-bash/shortcuts.txt", fedora_bash(root / "fedora-bash/.bashrc"))]
for profile in ("ghostty", "linux-ghostty"):
    checks.append((root / profile / "shortcuts.txt", ghostty(root / profile / ".config/ghostty/config")))

ok = True
indexed = set()
on_platform = {"mac": set(), "linux": set()}
for line in (root / "shortcuts.index").read_text().splitlines():
    if not line.strip() or line.lstrip().startswith("#"):
        continue
    parts = [p.strip() for p in line.split("|")]
    if len(parts) != 3 or not all(parts) or parts[2] not in ("all", "mac", "linux"):
        raise ValueError(f"invalid shortcut index line: {line}")
    category, relative, platform = parts
    path = Path(relative)
    if path.is_absolute() or ".." in path.parts or not (root / path).is_file():
        raise ValueError(f"invalid shortcut file: {relative}")
    if relative in indexed:
        raise ValueError(f"duplicate shortcut file: {relative}")
    indexed.add(relative)
    for target in (on_platform if platform == "all" else [platform]):
        if category in on_platform[target]:
            raise ValueError(f"duplicate {target} shortcut category: {category}")
        on_platform[target].add(category)
# Example commands are read-only reference text, not declared bindings.
checks.append((root / "engineering-commands.txt", set()))
expected_index = {str(guide.relative_to(root)) for guide, _ in checks}
if indexed != expected_index:
    print(f"Index missing: {expected_index - indexed}; unexpected: {indexed - expected_index}")
    ok = False

for guide, expected in checks:
    actual = inventory(guide)
    for label, difference in (("missing", expected - actual), ("stale", actual - expected)):
        for name in sorted(difference):
            print(f"{guide.relative_to(root)}: {label}: {name}")
            ok = False
sys.exit(not ok)
