# skhd Reference

skhd listens for global keyboard shortcuts and sends commands to yabai or opens applications.

## The Space shortcut pattern

| Shortcut | Meaning |
|---|---|
| `Ctrl + Tab` | Toggle between the two most recently visited Spaces |
| `Option + [` / `Option + ]` | Go left / right one Space |
| `Cmd + 1–9`, `Cmd + 0` | Go to Space 1–10 |
| `Cmd + Shift + 1–9`, `Cmd + Shift + 0` | Move the current window to a Space and stay here |
| `Cmd + Ctrl + 1–9`, `Cmd + Ctrl + 0` | Move the current window to a Space and follow it |

Zero means desktop 10. The default send chord overlaps macOS screenshots on many Macs.
[Check the local shortcuts](../yabai/REFERENCE.md#activate-and-check) before relying on it.
If the helper detects a conflict, it offers Cmd + Ctrl + Option + digit for all ten sends.
The jump and follow keys stay the same. Global Cmd + digits take priority over browser tab selection.
`Ctrl + Tab` takes precedence over browser tab cycling. With Control and Option
swapped, use the physical Option key. `Cmd + Tab` switches apps as usual.
See the [desktop map](../QUICK_REFERENCE.md#where-does-my-app-open) for app destinations.

## Window focus

| Shortcut | Action |
|---|---|
| `Cmd + H` | Focus the window to the left; fall back to the previous stack/display |
| `Cmd + J` | Focus the window below |
| `Cmd + K` | Focus the window above |
| `Cmd + L` | Focus the window to the right; fall back to the next stack/display |
| `Cmd + Space` | Focus the first window |

`Cmd + Space` can conflict with macOS Spotlight. If it becomes unreliable, use the directional bindings and leave the rest unchanged.

## Window movement and layout

| Shortcut | Action |
|---|---|
| `Cmd + Shift + H/J/K/L` | Swap the current window in that direction; fall back to moving across displays |
| `Cmd + Shift + Space` | Toggle floating and place the window in a 4×4 grid |
| `Option + Shift + F` | Toggle yabai zoom-fullscreen |
| `Cmd + M` | Minimize the front window to the Dock (macOS default; not a skhd binding) |
| `Cmd + Shift + Left/Right` | Resize horizontally |
| `Cmd + Shift + Up/Down` | Resize vertically |
| `Cmd + Shift + E` | Set the current Space to BSP layout |
| `Cmd + Shift + S` | Set the current Space to stack layout |

## Applications

For the difference between yabai zoom-fullscreen, native macOS Full Screen, and minimizing, see [Yabai Reference](../yabai/REFERENCE.md#maximize-fullscreen-and-minimize). In short: `Option + Shift + F` fills this Space and toggles back; use the green window button for macOS Full Screen; `Cmd + M` minimizes.

| Shortcut | Action |
|---|---|
| `Cmd + Return` | Focus Space 3 and open or activate Ghostty |
| `Cmd + Shift + Return` | Focus Space 2 and open or activate Zen Browser |
| `Cmd + Shift + R` | Run the yabai/skhd doctor restart and show a notification |

## skhd behavior

- VMware Fusion, VMware Fusion Tech Preview, `vmware-vmx`, and GIMP are blacklisted from skhd processing.
- This prevents those applications from interfering with the global shortcut daemon.
- The active service is `com.asmvik.skhd`.
- The active configuration is `~/.config/skhd/skhdrc`.

## Recovery

Read [the yabai/skhd troubleshooting runbook](../../YABAI_TROUBLESHOOTING.md) first. Keep the original direct yabai mappings; do not silently replace them with native shortcuts.

Run:

`~/.config/yabai/wm-doctor.sh diagnose`

If Ghostty has the Secure Keyboard Entry lock, turn it off before changing skhd.

If the service is stopped:

`~/.config/yabai/wm-doctor.sh restart`

## Currently inactive bindings

These are commented out and do not run:

- Alternative window insertion bindings.
- Old window-to-space-and-focus duplicates.
- Warp and recent-window experiments.

Keeping these inactive avoids duplicate Space backends and conflicting shortcuts.
