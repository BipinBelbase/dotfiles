# Remember fewer tmux keys

Press Ctrl+Space and release it. The right end of the tmux status line changes
from the clock to a short hint:

```text
PREFIX / keys  f find  d sessions
```

Press `/` for the existing searchable shortcut guide, `f` for the project picker,
or `d` for the sessions-only picker. Every other prefix binding still works.
For example, Tab switches to your previous project, and Shift+D detaches without
stopping your programs. Escape cancels the prefix in ordinary pane mode. When
not waiting for a prefix command, the usual clock and window name return.
The status line must be visible; a narrow terminal may crop the hint.

## Why there is no automatic popup or forced timeout

The hint reads tmux's own `client_prefix` state. It doesn't consume a key, start
another process, change a binding, or install a plugin. A popup that captures
Ctrl+Space would get in the way of shortcuts you already use. If you want the
full guide, `/` and `?` already do that without changing the other keys.

Version 3.5 introduced `prefix-timeout`; older versions do not support that
option. In 3.5a, the implementation checks elapsed time when the next key arrives,
not via a timer that closes the hint after a fixed delay. A short timeout can
send the next intended command to your shell or editor instead of tmux.
The profiles deliberately leave existing timeout behavior unchanged.

Sources: [tmux manual](https://man.openbsd.org/tmux),
[3.5a changes](https://github.com/tmux/tmux/blob/3.5a/CHANGES),
[3.5a key handling](https://github.com/tmux/tmux/blob/3.5a/server-client.c),
[tmux-which-key's separate menu approach](https://github.com/alexwforsythe/tmux-which-key).

## Check on your computer

1. Use the private server and temporary HOME in the [Mac handoff](PICKER_DESIGN.md#test-in-this-order-not-on-the-live-configuration). Reload only that server's candidate configuration (Ctrl+Space, r).
2. Press Ctrl+Space, wait and check the hint. Press Escape and check the clock.
3. Press Ctrl+Space, `/`; the searchable guide should open as before. Close it.
4. Try Ctrl+Space then Tab, `f`, and `d`. Avoid deleting real sessions just to test.
5. To remove only the hint, restore the previous `status-right` line in the
   appropriate profile and reload. No other settings need to change.
