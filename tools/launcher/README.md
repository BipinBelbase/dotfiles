# Mac launcher preview

This standalone Swift/AppKit experiment searches app bundles and live yabai
windows. Raycast still owns Cmd+D. The preview does not register a hotkey,
install a login item or change your app assignments.

## Try it

From the repo root on the configured Apple Silicon Mac, run:

```sh
tools/launcher/preview.sh
```

The script builds a temporary app and prints a command to reopen that build.
After macOS clears temporary files, rerun the script. It needs a Swift toolchain
with the Foundation Models SDK and macOS 26 or later. Live windows require the
running Homebrew-path yabai. Routing comes from the linked `~/.config/yabai/yabairc`.

- Type an app name, window title or Space number. Try `gho`, `gchr` or `calc`.
- Use the arrows and Return or click a row. Escape closes the panel.
- A Space number shows a live window's location. “Open → 7” is a proposed
  destination for a launch. Existing windows keep their manual placement.
- Type `? Explain git rebase briefly` and press Return to ask Apple's on-device
  model. Only the question goes to the model. No clipboard monitoring, chat
  history or cloud fallback. Availability depends on local Apple Intelligence.

## Checks

`tools/launcher/preview.sh --check` tests search with synthetic data.
`tools/launcher/preview.sh --check-ai` asks a fixed geography question locally.
Neither replaces a GUI test. The app is still a prototype. Catalog scans and
focus retries can block the UI, the app list is a snapshot, and the route
reader expects the current shell syntax. Hidden, minimized and multi-window
cases need more live coverage before switching launchers.

See the [implementation handoff](../../docs/LAUNCHER_HANDOFF.md).
