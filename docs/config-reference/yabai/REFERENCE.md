# Yabai Reference

Yabai is the window manager and Space controller. It uses BSP tiling, similar to i3.

## Ten desktops

| Space | Purpose | Matched application names |
|---|---|---|
| 1 | files | Finder |
| 2 | zen | Zen, Zen Browser, zen |
| 3 | terminal | Ghostty, ghostty |
| 4 | ai | ChatGPT, Claude, Codex, Ollama |
| 5 | editors | Code, Visual Studio Code, PyCharm, PyCharm CE, Cursor, Zed, Xcode |
| 6 | safari | Safari |
| 7 | chrome | Google Chrome |
| 8 | study | Preview, Notion, Books, Pages, Numbers, Keynote, Microsoft Word, Microsoft Excel, Microsoft PowerPoint |
| 9 | inbox | Mail, Messages, Messenger, Slack, Discord, Microsoft Teams, Linear |
| 10 | music | Spotify, Music, TV |

With the login agents enabled, yabai loads the routes from `yabairc` and skhd
loads the shortcuts at login. The routes do not launch apps. Login Items and
macOS session restore can open windows before the routes load.

Clicking an app in the Dock routes a newly created standard window to the Space
listed above. Activating an existing window leaves it where it is. Dialogs and manual moves
are left alone. The rules do not request a focus change. Cmd + Return goes to
Ghostty on 3 and Cmd + Shift + Return goes to Zen on 2. Both reuse a running app.
An existing window you moved elsewhere can still be activated there by macOS.

## Focus after switching

The `bipin-space-focus` signal runs [focus_space.py](../../../stow/yabai/.config/yabai/focus_space.py)
when the desktop changes. If the destination already has a focused window,
the script leaves it alone. Otherwise it tries the first tiled window, then
a visible standard window if needed. It skips empty and native fullscreen
Spaces. It never opens an app or moves a window. `Cmd + Space` still focuses
the first tiled window manually.

## Activate and check

Use ten ordinary desktops in positions 1–10. Check that automatic Space
reordering is off in Desktop & Dock → Mission Control. A native fullscreen Space
among the first ten or a conflicting Dock assignment can disrupt routing.
The config does not create desktops or change system preferences.

From the checkout linked to ~/.config, run the read-only check first.

```sh
python3 tools/ten_spaces.py
python3 tools/ten_spaces.py --apply
```

The helper checks local bundles, symlinks, desktop order, and macOS symbolic
shortcuts. `--apply` loads the ten named routes and asks launchd to send SIGUSR1
to the running `com.asmvik.skhd` service. This reload needs no restart or PID file.
If screenshot keys overlap, `--apply` stops before changing anything. Review the
preview. To accept the alternative send keys, run
`python3 tools/ten_spaces.py --apply-alternate`. It backs up skhdrc and changes
only the ten send shortcuts locally before loading routes. Review the Git diff. To restore
the default bindings use `python3 tools/ten_spaces.py --undo` before editing
skhdrc further. This leaves the tracked routing rules active.

## Repeat the live Space test

Run `python3 tests/live_spaces.py --live` from the linked checkout with a normal
window focused. Leave the mouse and keyboard idle. This optional check visibly
switches desktops and sends real skhd key events. It runs separately from
`tests/run.sh` so the normal test suite never takes over the desktop.

The test checks the ten loaded rules, Ctrl + Tab in both directions,
both Option + bracket keys and a new
Finder window routed from Space 3 to 1. It uses that disposable window to check
jump, send and move-and-follow for every digit. It queries window and Space IDs
after each shortcut and attempts to close the test window and restore focus
even on failure. It does not log out or launch every listed app.

## Rollback

If you used the standalone TenSpaces.py on main, inspect your local diff before
switching branches. Keep a backup or use its own --undo first. To roll back
the entire feature, switch to the original clean checkout and reload the
previous configuration using the existing wm-doctor.sh restart command.
That restart affects both services.

## Maximize, fullscreen, and minimize

When two windows share a Space, yabai arranges them side by side (or in your current tiling layout). Focus the one you want with `Cmd + H/J/K/L`, then press `Option + Shift + F` to make it fill the current Space. Press `Option + Shift + F` again to restore the tiled layout. This is yabai's reversible `zoom-fullscreen`; it does not create a new macOS Space.

macOS Full Screen is different: use the window's green button to enter or leave native Full Screen. That moves the app into its own macOS Space. Use the yabai zoom shortcut to keep the desktop numbering stable.

To minimize the focused window to the Dock, use macOS's `Cmd + M`. This is the standard macOS shortcut, not a custom yabai/skhd binding. `Option + Shift + F` is the useful maximize/restore shortcut for keeping the app in the same Space. `Cmd + Shift + Space` is not maximize: it toggles floating and applies your configured grid placement.

See [yabai window commands](https://github.com/asmvik/yabai/wiki/Commands) for the zoom and native-fullscreen command distinction, and [Apple's Full Screen guide](https://support.apple.com/en-bw/guide/mac-help/mchl9c21d2be/mac) for the green button behavior.

## Current behavior

- Layout: BSP.
- New-window placement: second child.
- Padding: zero on every side.
- Window gap: 1 px between tiled windows on all Spaces.
- Window animation: disabled.
- Window shadow: disabled.
- Focused windows are fully opaque. Other eligible windows use 95% opacity.
  To remove the focus effect, set `normal_window_opacity` to `1.0` in
  [yabairc](../../../stow/yabai/.config/yabai/yabairc) and run
  `yabai -m config normal_window_opacity 1.0` for the current session.
- Mouse follows focus: off.
- Signed local [yabai fork](../../YABAI_TROUBLESHOOTING.md#installed-state-and-evidence), Dock payload 2.1.32, required capabilities 0x4D.
- Space switching: direct yabai through skhd, with the original Cmd+number shortcuts.
- Dock restart recovery: configured through a yabai signal.

## Mouse controls

- `Option + left-drag`: move a window.
- `Option + right-drag`: resize a window.

## Applications excluded from tiling

These windows are left floating or managed by macOS:

- Finder and Preview
- Music
- TV
- System Settings and System Preferences
- App Store
- System Information
- Raycast
- Stretchly
- GIMP
- VMware Fusion
- VMware Fusion Tech Preview
- `vmware-vmx`
- Windows titled `Preferences`
- Windows titled `General...`

## Important files

- Main configuration: `yabairc`
- Health and repair tool: `wm-doctor.sh`
- Human shortcut guide: `../skhd/REFERENCE.md`
- Global guide: `../QUICK_REFERENCE.md`

## Health checks

Run the normal diagnosis:

`~/.config/yabai/wm-doctor.sh diagnose`

`yabai socket: responsive` checks daemon communication only. The doctor also reads the Dock payload version and capabilities. Actual Space focus and shortcuts must still be tested after an approved repair.

For a fuller read-only report:

`~/.config/yabai/wm-doctor.sh report`

If yabai or skhd really stops working:

`~/.config/yabai/wm-doctor.sh restart`

After replacing or upgrading the yabai binary, refresh the hash-pinned authorization and scripting addition:

`~/.config/yabai/wm-doctor.sh after-upgrade`

## macOS 27 notes

Read [the troubleshooting runbook](../../YABAI_TROUBLESHOOTING.md) before changing settings, rebuilding, or replacing the backend. It records the verified 27.2 repair, source patch, backups, and recovery steps.

- The patched binary is `/opt/homebrew/bin/yabai`.
- The active launchd service is `com.asmvik.yabai`.
- The scripting addition must be reloaded after Dock restarts.
- The config attempts a non-interactive scripting-addition load at startup.
- Accessibility and the sudo authorization must remain valid for the patched binary.

## Recovery order

1. Check whether Ghostty shows the Secure Keyboard Entry lock.
2. If it does, use **Ghostty → Secure Keyboard Entry** to turn it off.
3. Run `wm-doctor.sh diagnose`.
4. If the socket is not responsive, run `wm-doctor.sh restart`.
5. Test `Cmd + 2` and `Cmd + Ctrl + 3`.

Do not reinstall InstantSpaceSwitcher; direct yabai Space commands are now the active backend.
