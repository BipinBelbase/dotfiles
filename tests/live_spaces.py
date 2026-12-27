"""Opt-in macOS test. Switches desktops visibly. Leave the keyboard and mouse idle."""
import argparse
from pathlib import Path
import subprocess
import sys
import tempfile
import time

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
import ten_spaces as desks


def wait_for(check, description):
    deadline = time.monotonic() + 4
    while time.monotonic() < deadline:
        result = check()
        if result:
            print('PASS', description, flush=True)
            return result
        time.sleep(0.08)
    raise RuntimeError('Timed out waiting for ' + description)


def space():
    return desks.yabai('query', '--spaces', 'index', '--space')['index']


def focused():
    return desks.yabai('query', '--windows', 'id', '--window')['id']


def positions():
    return {w['id']: w['space'] for w in desks.yabai('query', '--windows', 'id,space')}


def key(chord):
    desks.run('/opt/homebrew/bin/skhd', '-k', chord)
    time.sleep(0.15)


def jump(target, chord=None):
    chord = chord or f'cmd - {target % 10}'
    key(chord)
    wait_for(lambda: space() == target, f'{chord} reaches Space {target}')
    windows = desks.yabai('query', '--windows', 'space,subrole,is-visible,is-sticky', '--space')
    if any(w['space'] == target and w['subrole'] == 'AXStandardWindow' and w['is-visible']
           and not w['is-sticky'] for w in windows):
        wait_for(lambda: any(w['has-focus'] and w['space'] == target
                             for w in desks.yabai('query', '--windows', 'space,has-focus')),
                 f'window focused on Space {target}')


def finder_window(folder, original):
    for w in desks.yabai('query', '--windows', 'id,app,subrole'):
        if w['id'] in original or w['app'] != 'Finder' or w['subrole'] != 'AXStandardWindow':
            continue
        if desks.yabai('query', '--windows', 'title', '--window', str(w['id']))['title'] == folder.name:
            return w['id']


def exercise_moves(window, send):
    source = 1
    jump(source)

    def move(mods, target, expected_focus):
        desks.run(desks.YABAI, '-m', 'window', '--focus', str(window))
        wait_for(lambda: focused() == window, 'test window focused')
        desks.require(focused() == window, 'Focus changed before move')
        chord = f'{mods} - {target % 10}'
        key(chord)
        wait_for(lambda: positions().get(window) == target and space() == expected_focus,
                 f'{chord} moves window to {target}, focus on {expected_focus}')

    # Advance three Spaces per round. Both move chords visit all ten destinations.
    for _ in range(10):
        sent = source % 10 + 1
        followed = (source + 2) % 10 + 1
        move(send, sent, source)
        jump(sent)
        move('cmd + ctrl', followed, followed)
        source = followed


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--live', required=True, action='store_true',
                        help='Switch Spaces and move a disposable Finder window')
    parser.parse_args()
    desks.require(sys.platform == 'darwin', 'Requires macOS')
    y, skhd = desks.sources()
    desks.desktop_check()
    used = desks.system_keys()
    desks.choose_move(used)
    bindings = skhd.read_bytes()
    send = desks.TRIPLE if b'cmd + ctrl + alt - 1 :' in bindings else desks.SHIFT
    desks.require(not desks.collisions(send, used), 'Send keys overlap macOS shortcuts')
    desks.validate([y.read_bytes(), bindings], send)
    live = desks.live_rules()
    for rule in desks.rules():
        desks.require(desks.agrees(rule, live.get(rule['label'], {})), 'Check route ' + rule['label'])

    start, window, original = space(), focused(), positions()
    desks.require(start in range(1, 11) and original.get(window) == start,
                  'Start with a focused window on desktops 1–10')
    print(f'Starting on Space {start}, window {window}', flush=True)
    try:
        if start == 3:
            jump(2)
        jump(3)
        jump(2, 'alt - 0x21')
        jump(3, 'alt - 0x1E')
        jump(5)
        jump(3, 'ctrl - tab')
        jump(5, 'ctrl - tab')
        jump(3)
        with tempfile.TemporaryDirectory(prefix='TenSpacesCheck-') as tmp:
            folder = Path(tmp)
            try:
                desks.run('/usr/bin/open', '-g', tmp)
                probe = wait_for(lambda: finder_window(folder, original), 'new Finder window')
                wait_for(lambda: positions().get(probe) == 1, 'Finder routes from 3 to 1')
                exercise_moves(probe, send)
            finally:
                test_id = finder_window(folder, original)
                if test_id:
                    desks.run(desks.YABAI, '-m', 'window', str(test_id), '--close')
                    wait_for(lambda: test_id not in positions(), 'test window closed')
    finally:
        if space() != start:
            desks.run(desks.YABAI, '-m', 'space', '--focus', str(start))
        wait_for(lambda: space() == start, 'original Space restored')
        desks.run(desks.YABAI, '-m', 'window', '--focus', str(window))
        wait_for(lambda: focused() == window, 'original window restored')
        now = positions()
        desks.require(all(now.get(i) == n for i, n in original.items()), 'Original window positions changed')
    print('All ten jump, send and follow destinations passed.')


if __name__ == '__main__':
    try:
        main()
    except (RuntimeError, OSError, ValueError, KeyError, subprocess.TimeoutExpired) as error:
        sys.exit(f'Live Spaces test failed: {error}')
