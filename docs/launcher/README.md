# TenDesks

TenDesks is a keyboard launcher for ten Mac desktops. It has no Dock icon.
Use macOS 13 or newer with Apple command line tools. The target is an M4
Mac on macOS 27. Questions require a compatible SDK and Apple Intelligence.

From the repository root, build in a temporary folder, install, then open.

```sh
tools/launcher/install.sh --check
tools/launcher/install.sh
open "$HOME/Applications/TenDesks.app"
```

Opening the bundle again toggles the panel. The installer leaves Raycast,
login items, skhd and yabai alone. Install and uninstall refuse a symlinked
Applications folder or app. The check builds without touching the destination. Follow the [15-minute check](MAC_CHECK.md)
before assigning Cmd+D. You can also double-click the app in Finder.

| While open | Keys |
|---|---|
| Search | Type any letters, including h j k l. Search by app, window title or desktop number. |
| Select | Arrows or Shift+H/J/K/L on the grid, ↑ ↓ or Shift+J/K in results. Return opens the selection. Click any tile or result. |
| Close | Esc closes from anywhere, including with text typed. |
| Navigate | Shift+H/J/K/L also enters navigation. There, plain h j k l move left, down, up, right. 1–9 jump immediately. 0 jumps to desktop 10. |
| Resume typing | i or / in navigation. |
| Ask | Type anything and press Tab, or type `? your question` and press Return. Editing the text goes back to search. Shift+Tab asks Claude Sonnet instead. Capitals type normally here. Select text to copy. Esc cancels and closes. |

Desktop numbers appear in the upper-left. A separate Current label and check
mark show your actual desktop; the outline shows your selection. Larger app
icons occupy the center of each tile. Empty desktops are labeled, and crowded
desktops show up to three app groups plus a small overflow/window summary.
A count below an icon groups windows of the same app. Hover over a tile for
its complete app list. Type its name to pick an individual
window. Results page six at a time. **Focus** shows the window’s app icon,
title and desktop. **Open** uses the installed app’s icon and reuses an
existing window when possible. **Go** shows a numbered desktop symbol.
Existing windows stay where you put them.
For a new app the launcher reads the named rules in
`~/.config/yabai/yabairc`. To customize placement, follow the existing
`bipin-desk-` format there. Reopen for a fresh snapshot. Keep the launcher
and yabai rules in sync by using that one file.

Tab stays on this Mac. Shift+Tab runs the installed `claude` command in the
background, so the question goes to Anthropic and counts toward your Claude
usage. Web search is its only tool: it cannot read files or run commands.

## Fix a problem

- Missing desktops or icons? Check `/opt/homebrew/bin/yabai -m query --spaces`
  and the [troubleshooting guide](../YABAI_TROUBLESHOOTING.md).
  With no yabai, search apps normally. Exact window focus and placement need it.
- A window closed or moved? Reopen to refresh. A failed focus never starts a
  second copy. Check hidden and minimized windows in the app's Window menu.
- No answers? Check Apple Intelligence availability. Core search works without it.
- To update or remove, first undo any shortcut using the checklist. Quit TenDesks
  in Activity Monitor. Run the installer again to update or run
  `tools/launcher/install.sh --uninstall` to remove only its app bundle.

If an update fails, the installer tries to restore the old app when the
destination is empty. If it cannot, find `previous.app` in the reported
`~/Applications/.TenDesks-update.*` folder. In Finder press Cmd+Shift+.
to see hidden folders. Quit TenDesks, set aside any failed replacement,
then move the saved app back to `~/Applications` and rename it `TenDesks.app`.

## Code map

[Core.swift](../../tools/launcher/Core.swift) handles ranking, movement, modes,
routes and focus decisions. [Mac.swift](../../tools/launcher/Mac.swift) supplies
the app list and icons. [Yabai.swift](../../tools/launcher/Yabai.swift) runs
yabai commands with a one-second deadline per call. [main.swift](../../tools/launcher/main.swift)
owns the panel and keyboard. [Question.swift](../../tools/launcher/Question.swift)
isolates the optional model.
[Claude.swift](../../tools/launcher/Claude.swift) runs the Claude CLI. Run `tests/run.sh` with Bats to exercise the
core with fake adapters and build the app on Mac. See [design notes](DESIGN.md).
