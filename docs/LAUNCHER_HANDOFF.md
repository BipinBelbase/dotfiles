# Next session · Finish my Mac launcher

Use the following as my task brief. Work in `~/dotfiles` on my live Mac.
Build and test a small, maintainable launcher for my daily workflow. Replace
Raycast on Cmd+D once the new app is verified. Keep today's working setup
available until the replacement passes.

## Start from today's work

1. Read `AGENTS.md`, `docs/CUTOVER_REPORT.md`, `docs/YABAI_TROUBLESHOOTING.md`,
   [the shortcut guide](config-reference/QUICK_REFERENCE.md) and
   [the launcher README](../tools/launcher/README.md). Check Git status, diff,
   live links, remote and branch heads. Fetch first. Fast-forward only if clean
   and safe. Preserve any new work. No edits to the archive or private settings.
2. Use the saved source in `tools/launcher/`. Run `tools/launcher/preview.sh --check`
   and try the preview before editing. Build in a temporary directory. The
   old /tmp preview is disposable. Do not depend on its files.
3. The Dec 27 prototype found 113 entries including four accessible windows.
   It focused the existing Spotify window on 1, launched Calculator, and
   answered a sample question locally. These are observations, not fixtures.
   Verify current state again. Raycast still owns Cmd+D. The grid, Vim modes,
   permanent install, cutover and removal are pending.
4. Preserve the signed yabai fork, skhd, Spaceman, tmux and Neovim. The legacy
   yabai agent was disabled. Check after a natural login if one occurred.
   Do not reboot, restart services, rebuild yabai, change security settings
   or replace the Space switching backend for this task.

## Make the home screen useful

- Build a native lightweight Swift/AppKit panel with keyboard focus, readable
  type, real app icons, good contrast, light/dark support and visible selection.
  No Dock tile, permanent polling or second launcher process on repeated opens.
  Keep the panel floating on the active display without disturbing tiling.
- With an empty query, show **two rows of five Space tiles**, 1–5 above 6–10.
  Show 10 with a small 0 shortcut hint. Use the actual active Space and live
  app icons inside each tile. Group windows of one app with a count and show
  overflow gracefully. Keep empty Spaces selectable. Distinguish the current
  Space from the keyboard selection with more than color.
- The usual map is Finder, Zen, Ghostty, AI, editors, Safari, Chrome, study,
  inbox and media. Read the named routes in the linked yabairc as the source
  of truth. No duplicated routing table. A tile shows what's actually there,
  even if an app was manually moved. Leave Spaceman's numbered labels alone.
- Clicking a tile or pressing Return on it jumps via yabai. Let me drill into
  a tile's windows and pick an exact one. Also offer a compact recent-window
  list if useful. Only call it recent if you have real focus history.
- Type to search immediately. Rank exact and prefix matches ahead of fuzzy
  matches. Search app names, titles and Space numbers. Include built-in apps,
  Utilities, Finder, Safari, /Applications and ~/Applications. Deduplicate
  bundles while keeping separate windows. Show app, title, actual desktop,
  minimized state and a clear Open or Focus action. Never log private titles.
- Focus a live window by revalidating ID, PID and actual Space. Restore hidden
  or minimized windows. Reuse running apps with no window when appropriate.
  Launch a closed app on its assigned desktop, or open normally if unassigned.
  Respect manual placement. Handle stale results, unavailable yabai, empty
  results, fullscreen and failed focus without silently opening duplicates.
  Keep scans and bounded focus retries off the main thread. Measure latency.

## Keyboard design

- Cmd+D opens or dismisses the panel globally. Use one owner for this key.
  Search starts ready to type. In search mode letters including h/j/k/l must
  enter text normally. Arrow keys navigate and Return confirms.
- Provide Vim-style navigation inside the panel only. Suggested design:
  Escape from search enters navigation, h/l move left/right, j/k move down/up,
  j/k navigate a list, i or / returns to search, Return selects, Escape from
  navigation dismisses. Make the mode obvious. Support mouse and keyboard,
  normal editing, international input and a compact shortcut legend.
- Keep Cmd+Tab for apps, Ctrl+Tab for recent Spaces, Option+brackets for
  adjacent Spaces, Cmd+digits for jumps, Cmd+Shift+digits for send and
  Cmd+Ctrl+digits for follow. Preserve Cmd+Return for Ghostty and
  Cmd+Shift+Return for Zen, Cmd+Shift+R for restart, Ctrl+Space for tmux
  and Ctrl+[ for copy mode. My physical Control and Option keys are swapped.
  Leave Cmd+Space alone unless I request a separate Spotlight change.
- Do not add another clipboard history. Spotlight has one. Document a usable
  mouse path because Cmd+Space and Cmd+4 are already global bindings.

## Keep AI simple and optional

Keep `? question` then Return for a short answer using Apple's on-device model.
Support cancellation, selectable text and graceful unavailability. The launcher
must work without AI. Only use the submitted question. Do not send window titles,
files, clipboard, selected text or background queries. No API keys in Git.

For deeper questions, prefer opening the installed ChatGPT or Claude app via
its supported native entry point. Verify the installed version and hotkeys
first. Do not assume a ChatGPT Classic shortcut applies to the new app.
Offer an explicit provider choice and preview before any external handoff.
If no supported prompt handoff exists, open the app and let me paste manually.
No silent cloud fallback, UI auto-send, paid API setup or automatic downloads.
Ollama had no local models last time. Skip extra providers unless useful.

## Verify before removing Raycast

1. Add deterministic tests for search, deduplication, route parsing, grid
   positions, navigation modes, stale windows and missing services. Run
   `tests/run.sh`, launcher checks and `git diff --check`. Keep live tests
   opt-in. Check real focus, not only return codes.
2. Explain visible tests first. Record the starting Space, focused window,
   existing IDs and app state. Test from Ghostty, Zen, Chrome and Spotify.
   Verify Calculator cold launch, Finder, a manually moved disposable
   window, repeated activation without duplicates, multiple windows, empty
   Spaces, Vim and typing modes, cancel, local AI and app-only fallback.
   Use disposable windows. Preserve tabs, terminals, playback and unsaved work.
   Close only test windows and restore focus even on failure.
3. Show me the working preview and test results before removing Raycast.
   Install a reproducible user-local app from the tracked source, with a
   stable path and a documented update and rollback command. Keep binaries,
   caches, user data and private exports outside the repo.
4. Check how Raycast was installed, login items, global shortcuts and features
   I still rely on. Make a restorable private backup using supported export
   options. Keep it outside Git. Preserve extension data and credentials.
   If backup or verification fails, keep Raycast and report the blocker.
5. Temporarily release Raycast's Cmd+D, bind the new launcher in skhd and
   reload without restarting services. Test repeated open, close, typing
   and focus from several Spaces. If this fails, restore the original
   shortcut and Raycast immediately. Run `python3 tests/live_spaces.py --live`
   with the keyboard idle and confirm the original navigation still works.
6. Once the replacement passes and I accept the preview, remove Raycast
   through its actual installation method, remove its login item, desired
   Brewfile entry and obsolete live rules. Verify the new launcher still
   opens. No broad cleanup commands or deletion of unrelated data. Report
   any retained backup or residual settings. Do not claim a fresh login
   passed unless it was observed.
7. Update the README, shortcut guide and recovery instructions for humans.
   Show the diff, measured results, trade-offs, failures and remaining work.
   Follow my Git workflow for that session. Today's push authorization
   covers today's work only.
