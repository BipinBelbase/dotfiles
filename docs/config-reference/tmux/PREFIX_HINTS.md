# Discover tmux keys on demand

Press Ctrl+Space, release it, then press either `/` or `?` to open
the same searchable shortcut guide. Type a command or action name to find
its binding. Close the guide with Escape.

The status bar keeps its original window name and clock even after the prefix.
There is no automatic hint, popup, forced timeout, or new background process.
Existing prefix bindings are unchanged: Tab switches to the previous project,
`f` opens the project picker, and `d` opens the sessions-only picker.

## Check on your computer

Use the private server and temporary HOME in the [Mac handoff](PICKER_DESIGN.md#test-in-this-order-not-on-the-live-configuration).
Press Ctrl+Space and confirm the clock remains visible. Press Escape.
Try each guide binding separately, then Tab, `f`, and `d`.
Avoid deleting real sessions just to test.
