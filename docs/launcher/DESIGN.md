# TenDesks design

The home screen answers “where are my windows?” before asking for a query.
Ten stable positions preserve spatial memory. A check mark identifies the
current desktop independently of the selection ring. The number occupies
the upper-left corner, while a separate upper-right Current label leaves the
middle for the apps. One or two apps use 56-point icons; three use 46-point
icons, with fixed gaps, a per-app duplicate count, and a short overflow/window
summary. Empty, loading, and unavailable desktops are distinct. Full app names
and counts remain available to assistive technology and in the tile tooltip.
Pure Swift layout tests cover the two-row grid and all icon-count cases.
Search gets the first
keystroke. Esc on an empty field deliberately changes how letters behave.

Launch Services reopens one accessory app. skhd stays the only global key
owner after opt-in. The AppKit panel uses a native text field for editing.
Each opening takes a fresh snapshot off the main thread. No timer, database,
focus history or title logging. Exact matches beat prefixes, then ordered
subsequences. Within a tier, desktop numbers and live windows precede apps.

| Source inspected | Decision and rejected alternative |
|---|---|
| [Apple OpenConfiguration](https://developer.apple.com/documentation/appkit/nsworkspace/openconfiguration/createsnewapplicationinstance) | Request reuse and check running bundle IDs first. Never request a new instance. |
| [yabai commands](https://github.com/asmvik/yabai/blob/master/doc/yabai.asciidoc) | Recheck window ID and PID, unhide the owner and use focus to restore minimized windows. Verify actual focus. Never move a window back to its default route. |
| [Apple Foundation Models](https://developer.apple.com/documentation/foundationmodels/generating-content-and-performing-tasks-with-foundation-models) | Gate by SDK, OS and model availability. Send only the submitted question to a fresh local session. No network fallback. |
| [Rofi desktop entries](https://github.com/davatorium/rofi/blob/next/source/modes/drun.c) | Keep app discovery separate from ranking. Skip a persistent cache and its invalidation rules. |
| [Flow Launcher startup](https://github.com/Flow-Launcher/Flow.Launcher/blob/dev/Flow.Launcher/App.xaml.cs) | Keep providers small. Skip plugin infrastructure and external runtimes. |
| [Albert entry point](https://github.com/AlbertLauncher/albert/blob/main/src/main.cpp) | Keep startup short. Show actionable errors inside the panel instead of relying on terminal output. |

These are design references only. All launcher code was written here.
The only accepted rule syntax is the repository's named desktop format.
Unknown lines are ignored. Configuration never becomes executable input.
Without yabai, normal macOS app opening remains available without repairs.
