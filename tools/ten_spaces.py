"""Inspect ten desktops, load the checked-out routes or undo the local send-key override."""
import argparse
import difflib
import json
import os
from pathlib import Path
import plistlib
import re
import shlex
import stat
import subprocess
import sys
import tempfile

HOME = Path.home()
YABAI = '/opt/homebrew/bin/yabai'
BACKUPS = HOME / 'Library/Application Support/TenSpaces'
ROOT = Path(__file__).resolve().parents[1]
PREFIX = 'bipin-desk-'
SHIFT = 'cmd + shift'
TRIPLE = 'cmd + ctrl + alt'
DIGITS = '1234567890'
CODES = dict(zip([18,19,20,21,23,22,26,28,25,29], DIGITS))
MODS = {'shift': 1 << 17, 'ctrl': 1 << 18, 'alt': 1 << 19, 'cmd': 1 << 20}


def require(ok, why):
    if not ok:
        raise RuntimeError(why)


def run(*args):
    result = subprocess.run(args, capture_output=True, timeout=10)
    require(result.returncode == 0, ' '.join(map(str, args[:4])) + ' failed. ' +
            result.stderr.decode(errors='replace').strip())
    return result.stdout


def yabai(*args):
    return json.loads(run(YABAI, '-m', *args))



def rules():
    source = ROOT / 'stow/yabai/.config/yabai/yabairc'
    result = []
    for line in source.read_text().splitlines():
        if not line.startswith('yabai -m rule --add label=' + PREFIX):
            continue
        rule = dict(part.split('=', 1) for part in shlex.split(line)[4:])
        require(set(rule) == {'label', 'app', 'role', 'subrole', 'space'}, 'Unexpected routing fields')
        result.append(rule)
    require([r['space'] for r in result] == list(map(str, range(1,11))) and
            len({r['label'] for r in result}) == 10, 'Expected ten unique ordered routes')
    return result


def inventory():
    apps = set()
    for folder in (Path('/Applications'), HOME/'Applications', Path('/System/Applications'),
                   Path('/System/Library/CoreServices')):
        for pattern in ('*.app', '*/*.app'):
            for bundle in folder.glob(pattern):
                if folder.name != 'CoreServices' or bundle.stem == 'Finder':
                    apps.add(bundle.stem)
    print('Application bundles in standard locations (local scan only):')
    print(', '.join(sorted(apps, key=str.casefold)) or 'No bundles found')
    for rule in rules():
        i = int(rule['space'])
        name = rule['label'][len(PREFIX):]
        found = sorted(app for app in apps if re.fullmatch(rule['app'], app))
        print(f'{i:2}  {name:10} {", ".join(found) or "no exact bundle match"}')
    return apps


def sources():
    paths = []
    root = None
    for tool in ('yabai', 'skhd'):
        rc = tool + 'rc'
        live = HOME / '.config' / tool / rc
        source = live.resolve(strict=True)
        print(live, '->', source)
        xdg = Path(os.environ.get('XDG_CONFIG_HOME') or HOME/'.config')/tool/rc
        legacy = HOME / ('.' + rc)
        for other in (xdg, legacy):
            if other.exists() or other.is_symlink():
                require(other.resolve(strict=True) == source, f'Conflicting config at {other}. Inspect links first.')
        repo = Path(run('git', '-C', source.parent, 'rev-parse', '--show-toplevel').decode().strip())
        require(root is None or repo == root, 'The two files belong to different checkouts.')
        root = repo
        require(source == root/'stow'/tool/'.config'/tool/rc and source.is_file(),
                f'Expected a maintained Stow source for {rc}. Refusing to edit {source}.')
        paths.append(source)
    require(root.resolve() == ROOT, 'Run the helper from the linked checkout.')
    print('Git status for these two files:')
    print(run('git', '--no-optional-locks', '-C', root, 'status', '--short', '--', *paths).decode().strip() or 'clean')
    return paths


def system_keys():
    # Missing screenshot entries can mean the OS defaults are in force.
    try:
        prefs = plistlib.loads(run('/usr/bin/defaults', 'export', 'com.apple.symbolichotkeys', '-'))
        entries = prefs['AppleSymbolicHotKeys']
    except (RuntimeError, KeyError, plistlib.InvalidFileException, ValueError):
        raise RuntimeError('Could not read AppleSymbolicHotKeys. Check macOS keyboard shortcuts before installing.')
    used = {}
    require(isinstance(entries, dict), 'Unexpected AppleSymbolicHotKeys format.')
    for key in set(entries) | {'28','30','184'}:
        item = entries.get(key, {})
        if not item.get('enabled', True):
            continue
        params = item.get('value', {}).get('parameters', [])
        if len(params) >= 3 and params[1] in CODES:
            used[params[2] & 0x1e0000, CODES[params[1]]] = key
        elif key in ('28','30','184') and not params:
            used[MODS['cmd'] | MODS['shift'], {'28':'3','30':'4','184':'5'}[key]] = key
    spotlight = entries.get('64', {})
    shortcut = spotlight.get('value', {}).get('parameters', [32,49,1048576])
    if spotlight.get('enabled', True) and shortcut[1:3] == [49,1048576]:
        print('Note: the existing Cmd+Space binding may overlap Spotlight. Left unchanged.')
    print('Cmd+digits take precedence over app tab numbers while skhd is active.')
    return used


def collisions(modifiers, used):
    mask = sum(MODS[m.strip()] for m in modifiers.split('+'))
    return [d for d in DIGITS if (mask, d) in used]


def choose_move(used):
    for chord in ('cmd', 'cmd + ctrl'):
        busy = collisions(chord, used)
        require(not busy, f'macOS already reserves {chord} with {busy}. No shortcuts changed.')
    busy = collisions(SHIFT, used)
    if busy:
        print('macOS reserves or may default to Cmd+Shift with', ', '.join(busy))
        require(not collisions(TRIPLE, used), 'Both send shortcuts conflict with macOS. Review Keyboard Shortcuts.')
        return TRIPLE
    return SHIFT


def args_for(rule):
    return [k+'='+v for k, v in rule.items()]


def validate(pair, move):
    run_shell = subprocess.run(['/bin/sh','-n'], input=pair[0], capture_output=True)
    require(run_shell.returncode == 0, run_shell.stderr.decode())
    bindings = {}
    for line in pair[1].decode().splitlines():
        if line.startswith('#') or ' : ' not in line:
            continue
        key, cmd = line.split(' : ', 1)
        mods, key = key.strip().split(' - ')
        ident = (frozenset(m.strip() for m in mods.split('+')), key.strip())
        require(ident not in bindings, 'Duplicate skhd binding: '+line)
        bindings[ident] = cmd
    for n,d in enumerate(DIGITS,1):
        send = f'{YABAI} -m window --space {n}'
        jump = f'{YABAI} -m space --focus {n}'
        for mods, cmd in [('cmd',jump), (move,send), ('cmd + ctrl',send+' && '+jump)]:
            require(bindings.get((frozenset(mods.split(' + ')),d)) == cmd, 'Invalid binding: '+mods+' '+d)
    print(f'{len(bindings)} unique active skhd chords. All 30 desktop commands checked.')
    print(f'Jump: cmd + digit    Send: {move} + digit    Follow: cmd + ctrl + digit    0 = 10')


def desktop_check():
    spaces = yabai('query','--spaces')
    ordinary = {s['index'] for s in spaces if not s['is-native-fullscreen']}
    print('Ordinary desktop indices:', sorted(ordinary))
    require(set(range(1,11)) <= ordinary, 'Use Mission Control to make desktops 1-10 ordinary desktops. Exit intervening native full screen first.')
    result = subprocess.run(['/usr/bin/defaults','read','com.apple.dock','mru-spaces'], capture_output=True)
    require(result.returncode == 0 and result.stdout.strip().lower() in (b'0',b'false',b'no'),
            'Verify “Automatically rearrange Spaces based on most recent use” is OFF in System Settings > Desktop & Dock > Mission Control. Then retry.')
    # Ask only for app, Space and accessibility role. Never collect window titles.
    wins = yabai('query','--windows','app,space,role,subrole')
    observed = {}
    for w in wins:
        if w['role'] != 'AXWindow' or w['subrole'] != 'AXStandardWindow':
            continue
        key = (w['app'], w['space'])
        observed[key] = observed.get(key, 0) + 1
    print('Current standard windows (app @ desktop):', ', '.join(f'{a} @ {n}' for a,n in sorted(observed)))
    routes = rules()
    for app,n in sorted(observed):
        for rule in routes:
            i = int(rule['space'])
            if re.fullmatch(rule['app'], app) and n != i:
                print(f'  {app} on {n} ({observed[app,n]}): send to {i} manually if desired. Existing windows stay put.')


def live_rules():
    return {r['label']:r for r in yabai('rule','--list') if r.get('label','').startswith(PREFIX)}


def agrees(rule, actual):
    # yabai's rule.h stores exclusions separately from the regex strings.
    # Only positive app, role and subrole filters are expected (1 | 4 | 8).
    expected = {
        **rule, 'space': int(rule['space']), 'flags': '0x0000000d',
        'title': '', 'display': 0, 'follow_space': False, 'one-shot': False,
        'opacity': 0, 'manage': None, 'sticky': None, 'mouse_follows_focus': None,
        'sub-layer': '', 'native-fullscreen': None, 'grid': '0:0:0:0:0:0', 'scratchpad': '',
    }
    return all(k in actual and actual[k] == v for k, v in expected.items())


def replace(path, expected, new):
    require(path.read_bytes() == expected and not path.is_symlink(), f'File changed during installation: {path}')
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as f:
        temp = Path(f.name)
        try:
            f.write(new)
            f.flush()
            os.fchmod(f.fileno(), stat.S_IMODE(path.stat().st_mode))
            os.fsync(f.fileno())
            os.replace(temp, path)
        finally:
            if temp.exists():
                temp.unlink()


def alternate(data):
    changed, count = re.subn(rb'^cmd \+ shift - ([0-9]) : /opt/homebrew/bin/yabai -m window --space ',
                             rb'cmd + ctrl + alt - \1 : /opt/homebrew/bin/yabai -m window --space ',
                             data, flags=re.M)
    require(count == 10, 'Expected ten default send bindings. Inspect skhdrc.')
    return changed


def reload_skhd():
    # skhd --reload depends on a temporary PID file that can vanish at runtime.
    run('/bin/launchctl', 'kill', 'SIGUSR1', f'gui/{os.getuid()}/com.asmvik.skhd')


def reload_config(path, before, after):
    present = live_rules()
    pending = []
    for rule in rules():
        name = rule['label']
        if name in present:
            require(agrees(rule, present[name]), 'Unexpected live rule: ' + name)
        else:
            pending.append(rule)
    added = []
    if before != after:
        BACKUPS.mkdir(mode=0o700, parents=True, exist_ok=True)
        folder = Path(tempfile.mkdtemp(prefix='keys-', dir=BACKUPS))
        (folder/'skhdrc').write_bytes(before)
        print('Backup:', folder)
        replace(path, before, after)
    try:
        for rule in pending:
            run(YABAI, '-m', 'rule', '--add', *args_for(rule))
            added.append(rule['label'])
        found = live_rules()
        require(all(agrees(r, found.get(r['label'], {})) for r in rules()), 'Route verification failed.')
        reload_skhd()
    except (Exception, KeyboardInterrupt):
        if before != after:
            replace(path, after, before)
        for name in added:
            run(YABAI, '-m', 'rule', '--remove', name)
        if before != after:
            reload_skhd()
        raise
    print('Ten routes verified. skhd reload requested. Test the keys in a normal window.')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    group = parser.add_mutually_exclusive_group()
    group.add_argument('--apply', action='store_true')
    group.add_argument('--apply-alternate', action='store_true',
                       help='Apply routes and accept the proposed send-key change on conflict')
    group.add_argument('--undo', action='store_true', help='Restore the previous send bindings only')
    options = parser.parse_args()
    require(sys.platform == 'darwin' and os.geteuid() != 0, 'Run as your regular Mac user.')
    y, path = sources()
    before = path.read_bytes()
    if options.undo:
        for backup in sorted(BACKUPS.glob('keys-*/skhdrc'), key=lambda p: p.stat().st_mtime, reverse=True):
            original = backup.read_bytes()
            if alternate(original) == before:
                replace(path, before, original)
                try:
                    reload_skhd()
                except (Exception, KeyboardInterrupt):
                    replace(path, original, before)
                    raise
                print('Send keys restored. Routing unchanged.')
                return
        raise RuntimeError('No exact matching backup. No changes made.')
    inventory()
    desktop_check()
    used = system_keys()
    move = choose_move(used)
    after = before
    if b'cmd + ctrl + alt - 1 :' in before:
        move = TRIPLE
        require(not collisions(move, used), 'Existing send chord overlaps a system shortcut.')
    elif move == TRIPLE:
        after = alternate(before)
    validate([y.read_bytes(), after], move)
    if before != after:
        print(''.join(difflib.unified_diff(before.decode().splitlines(True), after.decode().splitlines(True),
                                           str(path), str(path)+' (proposed)', n=1)))
    if options.apply or options.apply_alternate:
        require(before == after or options.apply_alternate,
                'No changes made. Use --apply-alternate to accept the proposed send keys.')
        reload_config(path, before, after)
    elif before != after:
        print('Read-only preview. Use --apply-alternate to accept the proposed send keys and load routes.')
    else:
        print('Read-only preview. Use --apply to load routes and reload skhd.')


if __name__ == '__main__':
    try:
        main()
    except (RuntimeError, OSError, ValueError, KeyError, subprocess.TimeoutExpired) as exc:
        sys.exit('Ten Spaces: ' + str(exc))
