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
  and deeper folders into fzf. On both profiles, fzf builds with path
  scoring favor matches after a slash (for example, `pro` favors
  `~/programming` over `~/Notes/File Provider`). Newer fzf builds also
  break equal-score ties in favor of the last folder name, not an ancestor.
  Other ties retain the input order, so frequently used paths stay near the
  top. For an exact ending, type `api$`; ordinary typing is still fuzzy.
  Older fzf builds retain their existing input-order fallback. A query and Enter
  read together at the blocks wait for the scan to finish before choosing.
  Normal interactive selection can finish earlier.
- The scan starts at HOME. It skips Git internals, dependency and cache trees,
  including `.venv` and `node_modules`. The Mac profile also prunes Library,
  Trash and the top-level Applications, Music and Movies folders. The same
  exclusions apply to zoxide history under HOME. Deleted history folders
  are omitted, repeated paths with trailing slashes are deduplicated, and
  valid external locations from history are retained. Spaces work.
  Embedded newlines are unsupported. No persistent index or background
  scanner is needed.
- A unique matching session starting directory wins even after a rename.
  Multiple sessions started there use the name rules. The last folder name
  becomes the session name. Periods and colons become underscores. Linux also
  normalizes other punctuation and spaces. If `api/src` owns `src`, then
  `web/src` becomes `web_src`. Symlinks can give one folder different paths.

### Search performance note

On a synthetic 28,441-directory candidate set in the Linux development
environment, two alternatives to the original shallow/deep streaming scan
were tried and rejected: a per-directory Bash frontier loop (877 ms versus
268 ms median) and an awk/xargs frontier pass (269 ms versus 247 ms). Five
warm alternating runs of the final candidate and original measured about
278 ms and 336 ms respectively with a fake fzf sink. These noisy scan-only
measurements are not Mac timings or proof of a universal speedup. Keep the
simple streaming scan; measure real interactive latency on the Mac before
claiming performance gains.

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
   A normal detach exits the waiting login shell. The Mac Ghostty config asks
   the app to quit when its final window closes. A close warning is conditional.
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
`tks api` immediately kills the exact session named `api`. The Mac legacy
`tksa` still destroys the whole server without confirmation. Avoid it.

Other shell commands are `tls` (list), `tm api` (open or create), `tma`
(attach), `tas api` (attach by name), `trs old new` (rename) and `reloadtm`.
Use `NO_TMUX=1 zsh -l` from a plain shell to bypass auto-attach, or `/bin/zsh -f`
to bypass normal startup. [See the isolated Mac check and review report](HANDOFF.md).
