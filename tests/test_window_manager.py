"""Run with python3 tests/test_window_manager.py; no live macOS changes."""
import contextlib
import io
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / 'tools'))
import ten_spaces as desks
sys.path.insert(0, str(ROOT / 'stow/yabai/.config/yabai'))
import focus_space


class SpaceFocus(unittest.TestCase):
    def setUp(self):
        self.window = {'id': 12, 'space': 9, 'role': 'AXWindow', 'subrole': 'AXStandardWindow',
                       'has-focus': False, 'is-visible': True, 'is-hidden': False,
                       'is-minimized': False, 'is-sticky': False}
        self.space = {'id': 80, 'index': 9, 'is-native-fullscreen': False,
                      'first-window': 12, 'windows': [13, 12]}

    def run_event(self, snapshot, **changes):
        with patch.object(focus_space, 'query', side_effect=[snapshot, {**self.space, **changes}]), \
                patch.object(focus_space.subprocess, 'run') as run:
            focus_space.focus_missing(80, 9)
            return run

    def test_focus_first_only_when_missing(self):
        other = {**self.window, 'id': 13}
        self.run_event([other, self.window]).assert_called_once_with(
            [focus_space.YABAI, '-m', 'window', '--focus', '12'], check=True, timeout=2)
        self.run_event([{**other, 'has-focus': True}, self.window]).assert_not_called()
        self.run_event([other], **{'first-window': 0}).assert_called_once_with(
            [focus_space.YABAI, '-m', 'window', '--focus', '13'], check=True, timeout=2)

    def test_no_focus_on_empty_or_ineligible_windows(self):
        self.run_event([]).assert_not_called()
        for key, value in [('is-minimized', True), ('is-hidden', True), ('is-visible', False),
                           ('is-sticky', True), ('subrole', 'AXDialog'), ('space', 3)]:
            with self.subTest(key=key):
                self.run_event([{**self.window, key: value}]).assert_not_called()

    def test_ignore_late_events_and_fullscreen(self):
        for change in [{'id': 81}, {'index': 8}, {'windows': []}, {'is-native-fullscreen': True}]:
            self.run_event([self.window], **change).assert_not_called()


class Shortcuts(unittest.TestCase):
    def test_ctrl_tab_toggles_recent_space(self):
        config = (ROOT / 'stow/skhd/.config/skhd/skhdrc').read_text()
        bindings = [line for line in config.splitlines() if line.startswith('ctrl - tab :')]
        self.assertEqual(bindings, ['ctrl - tab : /opt/homebrew/bin/yabai -m space --focus recent'])
        self.assertNotRegex(config, r'(?m)^alt - tab\s*:')

    def test_number_keys_use_only_yabai(self):
        config = (ROOT / 'stow/skhd/.config/skhd/skhdrc').read_text()
        for digit, space in [(str(i), i) for i in range(1, 10)] + [('0', 10)]:
            command = re.search(r'^cmd - ' + digit + r' : (.+)$', config, re.M)[1]
            self.assertEqual(command, f'/opt/homebrew/bin/yabai -m space --focus {space}')

    def test_follow_requires_successful_move(self):
        config = (ROOT / 'stow/skhd/.config/skhd/skhdrc').read_text()
        for digit, space in [(str(i), i) for i in range(1, 10)] + [('0', 10)]:
            command = re.search(r'^cmd \+ ctrl - ' + digit + r' : (.+)$', config, re.M)[1]
            for move_status in (0, 1, 42):
                with self.subTest(digit=digit, status=move_status), tempfile.TemporaryDirectory() as d:
                    p = Path(d)
                    fake = p / 'yabai'
                    fake.write_text('#!/bin/sh\nprintf "%s\\n" "$*" >> "$CALLS"\n'
                                    'if [ "$2" = window ]; then exit "$MOVE_STATUS"; fi\n')
                    fake.chmod(0o755)
                    # Substitute only the executable; preserve the production shell logic.
                    r = subprocess.run(['/bin/sh', '-c', command.replace('/opt/homebrew/bin/yabai', str(fake))],
                                       env={**os.environ, 'CALLS': str(p / 'calls'), 'MOVE_STATUS': str(move_status)})
                    calls = (p / 'calls').read_text().splitlines()
                    expected = [f'-m window --space {space}']
                    if move_status == 0:
                        expected.append(f'-m space --focus {space}')
                    self.assertEqual(calls, expected)
                    self.assertEqual(r.returncode, move_status)


class Report(unittest.TestCase):
    def run_report(self, labels, socket_status=0, logs=False):
        with tempfile.TemporaryDirectory() as d:
            p = Path(d)
            def executable(name, body):
                f = p / name
                f.write_text('#!/bin/sh\nset -eu\n' + body)
                f.chmod(0o755)
                return str(f)
            yabai = executable('yabai', 'case "$1" in\n --version) echo yabai-test;;\n'
                               ' -m) exit "$SOCKET_STATUS";;\n *) echo UNEXPECTED >&2; exit 99;;\nesac\n')
            skhd = executable('skhd', '[ "$1" = --version ] || exit 99\necho skhd-test\n')
            executable('launchctl', '[ "$1" = print ] || { echo MUTATION >&2; exit 99; }\n'
                       'case "$LABELS:$2" in\n both:*|current:*/com.asmvik.*|legacy:*/com.koekeishiya.*) echo "state = running";;\n *) exit 1;;\nesac\n')
            executable('sw_vers', 'echo ProductVersion: test\n')
            executable('csrutil', '[ "$1" = status ] || exit 99\necho SIP-test\n')
            executable('defaults', '[ "$1" = read ] || { echo MUTATION >&2; exit 99; }\nexit 1\n')
            executable('sudo', 'echo MUTATION >&2\nexit 99\n')
            source = (ROOT / 'stow/yabai/.config/yabai/wm-doctor.sh').read_text()
            source = source.replace('YABAI=/opt/homebrew/bin/yabai', f'YABAI="{yabai}"')
            source = source.replace('SKHD=/opt/homebrew/bin/skhd', f'SKHD="{skhd}"')
            for name in ('yabai', 'skhd'):
                source = source.replace(f'{name.upper()}_ERR="/tmp/{name}_${{USER_NAME}}.err.log"',
                                        f'{name.upper()}_ERR="{p}/{name}.log"')
            if logs:
                (p / 'yabai.log').write_text('sample old error\n')
            script = p / 'doctor.sh'
            script.write_text(source)
            r = subprocess.run(['/bin/sh', str(script), 'report'], text=True, capture_output=True,
                               env={**os.environ, 'PATH': str(p) + ':' + os.environ['PATH'],
                                    'LABELS': labels, 'SOCKET_STATUS': str(socket_status)})
            output = r.stdout + r.stderr
            self.assertEqual(r.returncode, 0, output)
            self.assertNotIn('MUTATION', output)
            self.assertNotIn('UNEXPECTED', output)
            self.assertIn('Report only:', output)
            self.assertIn('ProductVersion: test', output)
            return output

    def test_current_and_legacy_labels(self):
        for labels in ('current', 'legacy', 'none'):
            with self.subTest(labels=labels):
                self.assertNotIn('Multiple yabai', self.run_report(labels))

    def test_duplicate_labels(self):
        output = self.run_report('both')
        self.assertIn('Multiple yabai service labels', output)
        self.assertIn('Multiple skhd service labels', output)

    def test_socket_failure_and_old_logs(self):
        output = self.run_report('current', socket_status=1, logs=True)
        self.assertIn('socket: FAILED', output)
        self.assertIn('sample old error', output)
        self.assertIn('may include old failures', output)

    def test_missing_logs(self):
        self.assertIn('No log file.', self.run_report('none'))


class Desktops(unittest.TestCase):
    def setUp(self):
        self.y = (ROOT/'stow/yabai/.config/yabai/yabairc').read_bytes()
        self.s = (ROOT/'stow/skhd/.config/skhd/skhdrc').read_bytes()

    def test_standard_windows_only(self):
        routes = desks.rules()
        for rule in routes:
            self.assertEqual(rule['role'], '^AXWindow$')
            self.assertEqual(rule['subrole'], '^AXStandardWindow$')
        for i, app in enumerate(['Finder', 'Zen', 'Ghostty', 'ChatGPT', 'Code', 'Safari',
                                 'Google Chrome', 'Preview', 'Mail', 'Spotify'], 1):
            matches = [r['space'] for r in routes if re.search(r['app'], app)]
            self.assertEqual(matches, [str(i)])
        self.assertFalse(any(re.search(r['app'], 'Google Chrome Helper') for r in routes))

    def test_launchers(self):
        for mods, app, index in [('cmd', 'Ghostty', 3), ('cmd + shift', 'Zen', 2)]:
            self.assertIn(f'{mods} - return : {desks.YABAI} -m space --focus {index}; /usr/bin/open -a {app}',
                          self.s.decode().splitlines())

    def test_number_keys(self):
        original = self.s.replace(b'cmd + ctrl + alt - ', b'cmd + shift - ')
        with contextlib.redirect_stdout(io.StringIO()):
            desks.validate([self.y, original], desks.SHIFT)
            desks.validate([self.y, desks.alternate(original)], desks.TRIPLE)
            self.assertEqual(desks.choose_move({}), desks.SHIFT)
            used = {(0x120000, '3'): '28'}
            self.assertEqual(desks.choose_move(used), desks.TRIPLE)
            with self.assertRaises(RuntimeError):
                desks.choose_move({**used, (0x1c0000, '5'): 'custom'})

    def live_rule(self, rule):
        return {
            **rule, 'index': 15, 'space': int(rule['space']), 'title': '', 'display': 0,
            'follow_space': False, 'opacity': 0.0, 'manage': None, 'sticky': None,
            'mouse_follows_focus': None, 'sub-layer': '', 'native-fullscreen': None,
            'grid': '0:0:0:0:0:0', 'scratchpad': '', 'one-shot': False, 'flags': '0x0000000d',
        }

    def test_rejects_different_live_rule_with_same_label(self):
        rule = desks.rules()[5]
        live = self.live_rule(rule)
        self.assertTrue(desks.agrees(rule, live))
        for key, value in [('flags', '0x0000001d'), ('title', '^OnlyThis$'), ('one-shot', True),
                           ('manage', False), ('follow_space', True), ('space', 7)]:
            with self.subTest(key=key):
                self.assertFalse(desks.agrees(rule, {**live, key: value}))

    def test_conflict_requires_opt_in_and_undo_restores_exact_file(self):
        with tempfile.TemporaryDirectory() as tmp, contextlib.ExitStack() as stack:
            path = Path(tmp) / 'skhdrc'
            original = self.s.replace(b'cmd + ctrl + alt - ', b'cmd + shift - ')
            path.write_bytes(original)
            routes = {r['label']: self.live_rule(r) for r in desks.rules()}
            stack.enter_context(contextlib.redirect_stdout(io.StringIO()))
            stack.enter_context(patch.object(sys, 'platform', 'darwin'))
            stack.enter_context(patch.object(os, 'geteuid', return_value=501))
            stack.enter_context(patch.object(desks, 'BACKUPS', Path(tmp)))
            stack.enter_context(patch.object(desks, 'sources', return_value=(
                ROOT / 'stow/yabai/.config/yabai/yabairc', path)))
            stack.enter_context(patch.object(desks, 'inventory'))
            stack.enter_context(patch.object(desks, 'desktop_check'))
            stack.enter_context(patch.object(desks, 'system_keys', return_value={(0x120000, '3'): '28'}))
            stack.enter_context(patch.object(desks, 'live_rules', return_value=routes))
            run = stack.enter_context(patch.object(desks, 'run'))
            with patch.object(sys, 'argv', ['ten_spaces.py', '--apply']):
                with self.assertRaisesRegex(RuntimeError, '--apply-alternate'):
                    desks.main()
            run.assert_not_called()
            self.assertEqual(path.read_bytes(), original)
            with patch.object(sys, 'argv', ['ten_spaces.py', '--apply-alternate']):
                desks.main()
            self.assertEqual(path.read_bytes(), desks.alternate(original))
            run.assert_called_once_with('/bin/launchctl', 'kill', 'SIGUSR1', f'gui/{os.getuid()}/com.asmvik.skhd')
            with patch.object(sys, 'argv', ['ten_spaces.py', '--undo']):
                desks.main()
            self.assertEqual(path.read_bytes(), original)

    def test_failed_reload_removes_new_routes(self):
        routes = desks.rules()
        loaded = {r['label']: self.live_rule(r) for r in routes}
        with patch.object(desks, 'live_rules', side_effect=[{}, loaded]), \
                patch.object(desks, 'run') as run, \
                patch.object(desks, 'reload_skhd', side_effect=RuntimeError('reload failed')):
            with self.assertRaisesRegex(RuntimeError, 'reload failed'):
                desks.reload_config(None, self.s, self.s)
        self.assertEqual([args[0][-1] for args in run.call_args_list if '--remove' in args[0]],
                         list(loaded))

    def test_failed_rule_load_rolls_back_only_added_rules(self):
        routes = desks.rules()
        calls = []
        def fake(*args):
            calls.append(args)
            if 'space=4' in args:
                raise RuntimeError('failed route')
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp)/'skhdrc'
            path.write_bytes(self.s)
            existing = {routes[0]['label']: self.live_rule(routes[0])}
            with patch.object(desks, 'live_rules', return_value=existing), patch.object(desks, 'run', fake), \
                    patch.object(desks, 'BACKUPS', Path(tmp)), contextlib.redirect_stdout(io.StringIO()):
                with self.assertRaisesRegex(RuntimeError, 'failed route'):
                    desks.reload_config(path, self.s, self.s + b'# changed\n')
            self.assertEqual(path.read_bytes(), self.s)
            self.assertEqual([c[-1] for c in calls if '--remove' in c],
                             [r['label'] for r in routes[1:3]])


if __name__ == '__main__':
    unittest.main()
