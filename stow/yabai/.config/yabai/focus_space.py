"""Restore missing focus after a yabai space_changed event."""
import json
import os
import subprocess

YABAI = '/opt/homebrew/bin/yabai'


def query(*args):
    return json.loads(subprocess.check_output([YABAI, '-m', 'query', *args], timeout=2))


def focus_missing(space_id, index):
    windows = query('--windows', 'id,space,role,subrole,has-focus,is-visible,is-hidden,is-minimized,is-sticky',
                    '--space')
    # Keep the user's current selection, including a dialog or a floating window.
    if any(w['has-focus'] for w in windows):
        return
    candidates = [w['id'] for w in windows
                  if w['space'] == index and w['role'] == 'AXWindow' and w['subrole'] == 'AXStandardWindow'
                  and w['is-visible'] and not (w['is-hidden'] or w['is-minimized'] or w['is-sticky'])]
    if not candidates:
        return

    # A fast second switch or a window move can overtake this asynchronous event.
    active = query('--spaces', 'id,index,is-native-fullscreen,first-window,windows', '--space')
    if active['id'] != space_id or active['index'] != index or active['is-native-fullscreen']:
        return
    for wid in [active['first-window'], *active['windows']]:
        if wid in candidates and wid in active['windows']:
            subprocess.run([YABAI, '-m', 'window', '--focus', str(wid)], check=True, timeout=2)
            return


if __name__ == '__main__':
    focus_missing(int(os.environ['YABAI_SPACE_ID']), int(os.environ['YABAI_SPACE_INDEX']))
