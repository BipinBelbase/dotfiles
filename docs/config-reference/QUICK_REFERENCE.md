# My macOS Productivity Quick Reference

This is the short map. Use the detailed references for every setting and shortcut.

## Detailed references

- [Neovim reference](../../stow/nvim/.config/nvim/REFERENCE.md) — your custom keys first, inherited defaults, coding workflows, settings and complete keymap lookup.
- [Yabai reference](yabai/REFERENCE.md) — layout, window rules, macOS 27 patch, health checks, and recovery.
- [skhd reference](skhd/REFERENCE.md) — every global shortcut and the i3-style Space workflow.
- [tmux reference](tmux/REFERENCE.md) — panes, windows, sessions, project picker, and terminal workflow.

## The simple mental model

- yabai arranges windows and controls Spaces.
- skhd listens for global keyboard shortcuts and tells yabai what to do.
- tmux manages terminal panes, windows, and sessions inside Ghostty.
- Ghostty must not show the Secure Keyboard Entry lock when I want global Cmd shortcuts to work.

## The three Space shortcuts

- `Cmd + number`: go to a Space.
- `Cmd + Shift + number`: move the current window there and stay here.
- `Cmd + Ctrl + number`: move the current window there and follow it.

For adjacent Spaces, use `Option + [` for previous and `Option + ]` for next.
From Space 3, these go to Space 2 and Space 4 respectively. They do not wrap
at the first or last Space. Existing Command shortcuts are unchanged.

## The core window shortcuts

These are the main i3-style controls. The letters follow the Vim/i3 direction pattern.

| Action | Shortcut |
|---|---|
| Focus left / down / up / right | `Cmd + H/J/K/L` |
| Swap the current window | `Cmd + Shift + H/J/K/L` |
| Toggle floating | `Cmd + Shift + Space` |
| Fill this Space / restore tiled layout | `Option + Shift + F` |
| Minimize to Dock (macOS default) | `Cmd + M` |

`Option + Shift + F` toggles yabai zoom. Use the green window button for native Full Screen (a separate Space). Details: [Yabai reference](yabai/REFERENCE.md#maximize-fullscreen-and-minimize).

The default layout is BSP, similar to i3. New windows are placed as the second child. Padding and gaps are currently zero.

## tmux essentials

- Prefix: `Ctrl + Space`.
- Project picker: `Ctrl + F`.
- Last project session (toggle back): Prefix, then `Tab`.
- Next / previous project session: Prefix, then `n` / `p`.
- Choose a session: Prefix, then `s` or `m`.
- Activity window inside the project: Prefix, then `1–9`.
- Move between panes: Prefix, then `h/j/k/l`.
- Split panes: Prefix, then `\` or `-`.

Use one session per project; window 1 for code/Neovim, 2 for AI/Codex,
and 3 for run/tests/server (create these as needed). Panes keep processes
visible simultaneously. `n`/`p` navigate sessions, not windows.

## Recovery when something stops working

1. If the Ghostty lock icon is visible, disable **Ghostty → Secure Keyboard Entry**.
2. Check the services:

   `~/.config/yabai/wm-doctor.sh diagnose`

3. If the services are stopped, restart them:

   `~/.config/yabai/wm-doctor.sh restart`

4. Test a direct Space switch with `Cmd + 2`.
5. If only Ghostty fails, check Secure Keyboard Entry before changing yabai.

The important current result is `yabai socket: responsive`. The detailed references contain the full recovery notes and current design details.
