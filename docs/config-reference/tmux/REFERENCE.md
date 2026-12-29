# Terminal field guide

Use the [Mac trial](SHORTCUT_MENU_REPORT.md#mac-trial) to check Ghostty and
macOS keyboard shortcuts in disposable sessions.

## the 7 keys to learn first

**Prefix** means Ctrl+Space together, release, then the next key. Uppercase means Shift.

| Keys | Use |
|---|---|
| Ctrl+F | Pick a project. Enter returns to the selected session. |
| Prefix Tab | Toggle between the last two projects without opening a list. |
| `vim` Enter | Start Neovim. Add a filename to edit it. |
| `ZZ` | In Normal mode, save if changed and close the editor window. |
| Ctrl+R | Recall a command at the prompt. Enter selects, another Enter runs. |
| Prefix D | Detach. Save edits first. |
| Prefix / or Prefix ? | Search for any shortcut you forgot. |

## Start, switch and return

Cmd+Return is your configured way to open Ghostty. In a normal interactive login,
zsh attaches to the session named after your username or creates it. Two fresh
clients can show that same session. After detaching from a different project,
use Ctrl+F to choose it again. Ctrl+F, Prefix f and `ff` open the same picker.
Inside tmux, Ctrl+F takes precedence over Neovim and zsh bindings.

With other sessions open, the picker shows blocks. The previous session comes
first when known. The current session is last. The preview shows the active
pane at the last redraw. Treat it as potentially private when sharing a screen.

| At the blocks | Action |
|---|---|
| Enter or 1–9 | Open the selection or that numbered block |
| h j k l or arrows | Move left, down, up or right |
| Type `lab` | `l` moves right, then `a` starts a search for `la`, then `b` completes it |
| `/` or Ctrl+F | Start a fresh query, ignoring any earlier movement |
| Shift+X, then a separate y | Delete the selected session after checking the name. Any other answer cancels. |
| Esc or Ctrl+C | Close |

Lowercase `q` and `x` now search. Use `/` first for a number, a name made
entirely of movement keys, or after moving around. For example, type `/jk`.
If the search is already open, just type `jk`. A name starting with a digit
can select a block immediately, so check which screen is visible.

| In project search | Action |
|---|---|
| Type lowercase | Filter open sessions (●) and folders. Lowercase also finds capitals. |
| Shift+J / Shift+K | Down / up. Arrows and Ctrl+J / Ctrl+K also work. |
| Enter | Switch to a session or open the folder as a project |
| Esc or Ctrl+F | Back to blocks, or close if search opened directly |

With no other session or too little space, search opens directly. Narrow views
use fewer columns. On tmux before 3.3 the picker uses a temporary window.
At a plain zsh prompt Ctrl+F submits `ff` and restores an unfinished single
line on return. Finish a multiline command first. Outside tmux, selecting a
session attaches. With fzf missing use Prefix s, or select existing blocks.

### Open sessions only

Prefix d shows open session blocks even when there is just one. Use Enter,
1–9, hjkl and arrows as in the project picker. `/` searches session names only;
it never scans folders. Lowercase x asks before deleting a block. Other letters
are ignored. In Ctrl+F, lowercase x still searches and Shift+X deletes.

### One project, one session

- `ff personal alex` starts with both search terms filled in. Inside tmux
  `ff` uses a temporary window so the original shell stays put.
- `j personal alex` changes **this shell** to a zoxide match, or opens the
  chooser. `fzd alex` always asks. Check `pwd` before running a risky command.
- Search streams open sessions, zoxide results if installed, shallow folders
  and deeper folders into fzf. Matching can reorder them. A query and Enter
  read together at the blocks wait for the scan to finish before choosing.
  Normal interactive selection can finish earlier.
- The scan starts at HOME. It skips Git internals, dependency and cache trees,
  including `.venv` and `node_modules`. The Mac profile also prunes Library,
  Trash and the top-level Applications, Music and Movies folders. Spaces work.
  Embedded newlines are unsupported.
- A unique matching session starting directory wins even after a rename.
  Multiple sessions started there use the name rules. The last folder name
  becomes the session name. Periods and colons become underscores. Linux also
  normalizes other punctuation and spaces. If `api/src` owns `src`, then
  `web/src` becomes `web_src`. Symlinks can give one folder different paths.

## Edit and run

Use `vim notes.py` or `nvim notes.py`. The vim alias is set
when Neovim is on PATH. On Mac, `cd file` still opens a file but returns
failure because the directory stayed the same. That stops `cd file && run`.

| In Neovim Normal mode | Result |
|---|---|
| `:w` Enter / `:wa` Enter | Save one / all writable buffers. Check errors. |
| `ZZ` | Save the current file if modified and close this window |
| `:q` Enter or configured Ctrl+Q | Request a normal close. A modified buffer can block it. |
| Space q q | Quit all editor windows. Allow up to one second between keys. Unsaved edits can block quitting. |
| Ctrl+F inside tmux | Switch project without closing the editor |

Use window 1 for editing and Prefix c to start a shell for tests. Both new
windows and splits inherit the **pane's current directory**. Neovim has
`autochdir` enabled here, so this can be the file's subdirectory. Check `pwd`.
At a prompt Ctrl+R uses fzf when its shell bindings load. Review recalled
commands before running them. Without the bindings, zsh's own history keys apply.

## Keys after Prefix

| Key | Result |
|---|---|
| `\` or `-` | Split left and right or top and bottom |
| h j k l | Move between panes. Repeat the prefix for each move. |
| c / , / 1–9 | New window / rename window / choose window |
| [ | Enter copy mode. Move, press v, extend with hjkl, then y. q cancels. |
| ] | Paste the latest tmux buffer. Check the destination first. |
| s or m | Choose a session in the tmux tree. Check the highlighted item before using x. |
| Tab / n / p | Last session / next / previous in name order |
| $ | Rename the session |
| d | Open sessions-only picker (even one session) |
| D | Detach this client and leave jobs running |
| x / Q / e | Confirm killing this session / all other sessions / other panes in this window |
| f | Project picker |
| / or ? | Read-only shortcut menu, including live tmux bindings |
| o / r | Open the pane folder in Finder or Linux helper / reload tmux config |
| Ctrl+Space | Forward the prefix to a nested client |

### Copy text in Ghostty on Mac

For visible text, hold Shift while dragging across the text, then press Cmd+C.
Paste with Cmd+V. This uses Ghostty's selection and can cross pane boundaries.
Selecting alone leaves the clipboard unchanged.

For older output or text in just one pane, press Prefix [ and move to the
start. Press v, move to the end and press y. Paste with Cmd+V in a Mac app
or Prefix ] in tmux. Both methods work independently of zsh vi mode.

Ctrl+[ also enters copy mode on tmux 3.5+ if the terminal distinguishes it
from Escape. Prefix [ is the portable choice. Mac y sends the selection to
`pbcopy`. Linux uses `dotfiles-copy`. On 3.3a the extra OSC 52 clipboard path
is disabled to avoid a server crash. The helper and tmux buffer still work.

### Find shortcuts

Prefix / and Prefix ? open the same menu. Move with j/k or arrows, Enter opens
a category; / searches every category. Within a category, / starts literal
search (including j and k); Esc returns, Enter closes without running anything.
`ff --keys rename session` starts a global search directly. The live tmux
category lists actual prefix bindings. The catalog lives in
`stow/shortcuts.index` and each package’s `shortcuts.txt`;
`tests/shortcuts.bats` checks index coverage and literal bindings against these files.
Both platforms show tmux, zsh, Neovim and Ghostty with the appropriate
platform profiles. macOS adds desktop controls, IdeaVim and the repository
VS Code snapshot. Linux adds Fedora Bash. For the entire Neovim inventory and
context-specific bindings, see [its full reference](../../../stow/nvim/.config/nvim/REFERENCE.md)
or use Space s k in Neovim. The menu never executes a selected command.
Window and pane numbering starts at 1. Closing a window can renumber the rest.
Mouse, focus events and extended keys are enabled. History holds 20,000 lines
per pane. The bright border marks the active pane.

## Leave safely and recover

1. Save with `:wa` and check for errors in **each editor process**. Stop any
   expensive jobs you no longer need. Prefix D keeps remaining processes alive.
   In Ghostty, the login shell replaces itself with tmux (`exec`), so
   detaching or ending the server closes its terminal surface even when tmux
   exits with an error. When the final window closes, Ghostty quits. An
   unusually fast startup failure may still show Ghostty’s diagnostic screen.
   Other terminals keep their startup-failure recovery shell.
2. If only the terminal disappeared, reopen it and check Prefix s. If the
   server is still running, select the project. If the server died or the Mac
   restarted, recreate the session with Ctrl+F and restart jobs yourself.
3. For an interrupted file, check for another running editor first. Run
   `nvim -r` to list swap files or `vim -r notes.py` to recover a named file.
   Write `:w notes.recovered.py`, compare it with the original and keep the
   swap until you verify the result. Recent changes may be missing. Recovery
   data can contain sensitive text. Use `vim -n file` to opt out for a file.

`q` Enter exits a zsh shell. The last pane can close its window and session.
Killing a session can discard unsaved work for other attached clients too.
With `detach-on-destroy off`, tmux normally moves to another surviving session.
`tks api` immediately kills the exact session named `api`. On Mac,
`tksa` asks once before killing the entire current tmux server.
Save every open editor and stop jobs safely first: a confirmation does not
save files or stop work gracefully. All attached tmux clients on that server
exit; Ghostty quits if no other windows remain. Decline or press Enter to cancel.
Cmd+Q quits Ghostty without deliberately killing the server; tmux sessions
can still be accessed on reopening. Mac restart/shutdown does not preserve
the in-memory sessions.

Other shell commands are `tls` (list), `tm api` (open or create), `tma`
(attach), `tas api` (attach by name), `trs old new` (rename) and `reloadtm`.
For recovery use Apple Terminal with a shell that skips startup
(`/bin/zsh -f`), or use `NO_TMUX=1 zsh -l` from an existing plain shell.
Missing tmux retains a usable shell; no command installs anything automatically.
See the [isolated Mac check and review report](HANDOFF.md).

### Mac lifecycle verification (before merging)

Run `bats tests/ghostty_lifecycle.bats` and the full `tests/run.sh` on
the candidate checkout. The lifecycle tests cover real zsh login startup
with a fake tmux, successful and failed exits, explicit recovery, nested
shells, and cancellation or approval of complete shutdown. They do not
test the macOS GUI.

Use disposable sessions on a separate server and a temporary home for the
GUI trial. Confirm the candidate login profile is in use. Open Ghostty,
create two test sessions, then:

- Cmd+Q and reopen: both sessions should still exist.
- Prefix+x, then y: the selected session ends; the other remains.
- Prefix+D: the client exits, but the remaining session survives.
- Reopen, end the final session: the surface closes; if it was the final
  Ghostty window, the app quits. Confirm no plain shell remains.
- Open two disposable sessions again. Run `tksa` and decline, then verify
  both still exist. Run it again and confirm; only the isolated server and
  its clients should end.
- Check the recovery shell with `NO_TMUX=1`. If tmux cannot start, use
  another terminal or Ghostty's diagnostic to investigate before retrying.

Do not run shutdown checks against the live server. Do not disable
Ghostty's close warnings or short-lived process diagnostics.
See Ghostty's [shell detection](https://ghostty.org/docs/features/shell-integration)
and [surface exit options](https://ghostty.org/docs/config/reference#wait-after-command).
