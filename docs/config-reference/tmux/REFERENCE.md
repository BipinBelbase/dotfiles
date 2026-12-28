# Terminal field guide

**NOT TESTED ON MAC** applies throughout to macOS, Ghostty, skhd and yabai.
These are the repository settings. Check the running configuration before relying on them.

**Prefix** means press Ctrl+Space together, release both, then type the next key.
Capital letters use Shift. Keep this prefix unless input switching intercepts it.

## Start here

| What you need | Keys |
|---|---|
| Open a project | Ctrl+F, Prefix f, or `ff personal alex` then Enter |
| Change directory in this shell | `j personal alex` or `fzd alex` |
| Search for a forgotten shortcut | Prefix K or `ff --keys` |
| Pick an existing session | Prefix s, arrows, Enter |
| Go back to the previous session | Prefix Tab |
| Save and leave the session running | Neovim `:wa`, check for errors, then Prefix d |
| End the current project session | Prefix X, check the name, then y |
| Switch desktops on the configured Mac | Cmd+2 for the browser, Cmd+3 for the terminal |

## Open a project without a chain of cd commands

Imagine the path is `~/Projects/Personal/alexandria-the-real-alex`.

- To work there regularly, type `ff personal alex`. The search opens with those
  words filled in. Check the whole path, move with the arrows and press Enter.
  Escape cancels. The same picker opens empty with Ctrl+F or Prefix f.
  At a plain zsh prompt, Ctrl+F restores a partially typed command on return.
  At a continuation prompt, finish the multiline command first.
  If the picker closes unexpectedly, try `fzd` from the shell to see errors.
- To stay in this pane, type `j personal alex`. If zoxide knows a match it jumps
  directly. Otherwise the directory picker opens. `fzd alex` always shows the picker.
  Check `pwd` before acting on an automatic match. Cancelling leaves the directory alone.
- Inside tmux, `ff` opens a temporary window so the existing shell and its working
  directory survive. Outside tmux it attaches directly. `j` and `fzd` never attach.
- The scan starts at HOME. It skips .git, .cache, .local, .oh-my-zsh, .tmux,
  .npm, node_modules, .venv and __pycache__. The Mac picker also skips Library,
  raycast and .DS_Store directories. Hidden folders outside these exclusions can appear.
  Paths with spaces work. The line-based picker does not handle embedded newlines.
- A new session starts in the selected folder. Reopening an existing session keeps
  its current windows, running jobs and directories. The final folder name becomes
  the session name. Periods and colons become underscores. Linux also normalizes
  characters outside letters, digits, underscores and hyphens.
- **Same folder name, different path?** Two folders called `backend` can share a
  session name. Check `pwd`. For the second one use an explicit name, for example
  `tmux new-session -ds uni-backend -c "$HOME/University/backend"` then Prefix s.
  Renaming a picker-created session can cause the next visit to create a new session.

## Search the controls

Prefix K opens a read-only list. Search for `rename`, `delete`, `other`, `detach`,
`split` or `directory`. Enter and Escape dismiss the list. Nothing in it runs.
`ff --keys` opens the same guide from zsh. Use `ff --keys rename session` to
start with a search already filled in. This is a curated guide.

Prefix ? shows tmux's actual key bindings, including plugin changes. In vi copy
mode use `/`, a command such as `switch-client`, Enter, then `n` for the next hit
and `q` to leave. From the shell, `tmux list-keys | fzf` searches the live list.

## Sessions, windows and panes

A session holds a project. Windows hold activities. Panes show activities side by side.
For Alexandria, use window 1 for Neovim, 2 for Codex and 3 for tests. Create them
as you need them. The picker creates only the initial window.

| Keys after Prefix | What happens |
|---|---|
| s or m | Choose a session. In the tree, x targets the highlighted item, which can also be a pane or window. Check the row carefully. |
| Tab | Toggle to this client's last session if it still exists |
| n / p | Next / previous session in name order |
| $ | Rename session. Edit the prefilled name and press Enter. |
| d | Detach this client. Processes keep running under normal settings. |
| X | Confirm deletion of this session. n cancels. |
| Q | Confirm deletion of **every other session** on this server. n cancels. |
| c / , | Create a window / rename the current window |
| 1 through 9 | Select a window by number |
| `\` / `-` | Split left and right / top and bottom in the pane directory |
| h j k l | Move left, down, up or right, with repeat support |
| e | Confirm deletion of all other panes in the current window |
| f / K | Open project picker / search shortcut guide |
| o | Open current pane directory using Finder or the Linux helper |
| r | Reload ~/.tmux.conf |
| Ctrl+Space | Forward the prefix to nested tmux |

**Without Prefix**, Ctrl+[ enters vi copy mode where supported. Use v to select
and y to copy and leave. The Mac profile uses pbcopy. Linux uses dotfiles-copy
and skips the Ctrl+[ override on tmux older than 3.5 to avoid an Escape conflict.
Check Escape in Neovim on the installed version.

### Shell commands

| Command | Behavior |
|---|---|
| `tm api` | Create or switch to api. Outside tmux create or attach. With no argument the existing default is bipinbelbase. |
| `tls` / `tma` / `tas api` | List sessions / attach / attach by name |
| `trs old new` | Rename a target session |
| `tks api` | Immediately kill the named session without the keyboard confirmation |
| `tksa` | Mac legacy alias for kill-server. Destroys **all** sessions on the server with no prompt. Avoid it. |
| `q` then Enter | zsh exit. With the usual settings the pane closes when its shell exits. |
| `reloadtm` | Source ~/.tmux.conf |

Deleting a session affects other clients sharing it. Unshared windows and their
processes can be lost. With detach-on-destroy off, tmux switches to the most
recently active remaining session. When none remain the client ends. There is
no undo for a terminated process.

## General settings and verification

Window and pane numbers start at 1. Windows renumber after closing. Mouse,
focus events and extended keys are enabled. History holds 20,000 lines per pane.
The status bar shows session, window, date and time. The brighter border marks
the active pane. Both files set escape-time to zero once.

`Prefix r` or `tmux source-file ~/.tmux.conf` reloads tmux only. Open a fresh
login terminal to test shell startup. Avoid sourcing .zprofile in a working shell.

```sh
tmux show-options -gv prefix
tmux show-options -gv detach-on-destroy
tmux show-options -gv destroy-unattached
tmux show-options -sv escape-time
tmux list-keys -T prefix | grep -E 'Tab|confirm-before|sessionizer'
tmux list-keys -T root | grep 'C-f'
```

Expect C-Space, off, off under normal defaults, and 0. Test A → B → Prefix Tab
→ A → Prefix Tab → B. A reload does not restart the desktop tools.

For startup, recovery and the test procedure, see [the review handoff](HANDOFF.md).
