# Terminal workflow handoff

Updated 31 December 2026. The maintained checkout is `main`; the source
review below is pinned to `5c67b19c8f0f470e9e96e834eb1bfde1e7c2f405`.
Both former candidates (`141933d` integration and `cf8ac2d` installer roadmap)
are ancestors of this revision. The separate candidate branches have been
removed. Do not switch the live symlinked checkout to an obsolete branch.

## 1. Verdict

The owner reports the integration is finished. The earlier Mac candidate
runs reported 178 passing / 18 skipped and 191 passing / 21 skipped,
respectively, with zero failures. These counts are for those exact candidate
commits, not a fresh test of `5c67b19`. The latest source review found no
new critical issue; live GUI and latest runtime tests were not independently
repeated after the final merge.

### Current daily workflow

**P** means Ctrl+Space, release, then the next key.

- Ctrl+F or P f: open the search-first project picker. Type to filter open
  session cards and folders. Enter opens the selection; P Tab switches back
  to the previous session without a scan.
- Shift+H/J/K/L (or arrows): navigate cards; Shift+X asks before closing
  the selected session card. Confirm only with a separate y. In P d's
  sessions-only blocks, use x then y instead.
- Ctrl+P: pinned projects only; Ctrl+G: pin/unpin; Ctrl+T: scoped file search.
- P x: confirm closing this session. P D: detach, preserving jobs.
  Cmd+Q closes Ghostty, not deliberately the server. Save edits and stop
  jobs before deleting a session; a confirmation does not save work.
- `vim` or `nvim` opens the editor; ZZ saves a changed file and closes its
  window; `q` Enter exits the shell (may close a last pane/session).
- P r reloads tmux; P $ renames the session; P / and P ? show the searchable
  shortcut guide. `tls` lists sessions, `tma` attaches, and `tm NAME` opens
  or creates a session. For current details see [REFERENCE.md](REFERENCE.md).

The shell commands `tks`, `tksa`, `tas`, `trs` and `reloadtm` were removed.
An already-open Zsh process may still retain them; a fresh shell loads the
current definitions. Do not kill active sessions merely to refresh them.
There is no need to re-run the installer for a documentation update.

### Zsh maintenance (recommendations, not implemented)

[Mac startup](../../../stow/zsh/.zshrc) declares 23 aliases and 15
functions (13 callable, two internal). [Mac login startup](../../../stow/zsh/.zprofile)
sets Homebrew's environment and handles the guarded tmux auto-attach.
[Linux Zsh](../../../stow/linux-zsh/.zshrc) has separate platform behavior.
The searchable [Zsh shortcuts](../../../stow/zsh/shortcuts.txt) are checked
by the shortcut catalog test. Oh My Zsh and fzf add runtime commands and keys.

Originally there were 26 aliases and 17 functions before the final cleanup.
Keep behavior that the owner uses; avoid new abstractions and unused-tool
work. Organize by startup phase: login environment; early instant prompt;
plugin and completion initialization; user aliases; navigation and project
functions; bindings; platform tools. Keep a small readable file with clear
headings first, and extract shared code only if proven beneficial on both
platforms. Preserve vi-mode hook order and fzf and Ghostty behavior.

Review usage before retiring optional shortcuts. Explicit tool names are
safer than silently changing `cat` or `find`. Prefer a deliberate Brewfile
snapshot over automatic writes; consider whether the custom `cd` behavior
is worth retaining. Avoid short aliases for irreversible shutdown.
Keep `fzd` as a helper for `j`; keep the two ZLE/plugin hooks. Scope uppercase
fzf navigation to the project picker rather than history if the owner
approves a behavior change. Profile startup before claiming speed gains.
For any future refactor, check both platform startup files, real interactive
keys, missing dependencies, shortcut catalog, shell status and startup
timings in an isolated checkout. Do not replace trusted live links or
restart live services during review.

## Historical engineering record

Sections 2–5 preserve the original branch's experiments, measurements and
alternatives. Historical shortcuts and candidate names in those sections
are not instructions for the current setup. Sections 6–7 are the current
optional regression procedure.

## 2. A day before and after

The baseline is `69e9819` on `feat/terminal-workflow`. **P** means Ctrl+Space.
Each chord counts once, including Shift. Counts assume a named writable file,
Normal mode, two projects for the blocks, no extra prompts and a unique match.
Examples count the actual letters shown. Command runtime and app launch time
are separate. The [field guide](REFERENCE.md) covers the exceptions.

| Step | Old keys | New keys | Count |
|---|---|---|---|
| Open Ghostty | Cmd+Return | same | 1 → 1 |
| Find alex from blocks | Ctrl+F alex Enter | same | 6 → 6 |
| Search literally for lab, query or xyz | Ctrl+F / lab Enter | Ctrl+F lab Enter | 6 → 5 for lab |
| Edit file a | vim a Enter | v a Enter | 6 → 4 |
| Save and close editor window | ZZ | same | 2 → 2 |
| Run tests from a shell | pytest Enter | same | 7 → 7 |
| Switch to previous project | P Tab or Ctrl+F Enter | P Tab or Ctrl+F Enter | 2 → 2 |
| Recall and run a command | Ctrl+R test Enter Enter | same | 7 → 7 |
| New shell from src, session started one level up | P c, cd src Enter | P c | 9 → 2 |
| Split and move back | P - then P k | same | 4 → 4 |
| Copy two characters at cursor | P [ v l y | same | 5 → 5 |
| Save a file, leave jobs running | :w Enter P d | same | 5 → 5 |
| Reopen, choose previous project if first | Cmd+Return Ctrl+F Enter | same | 3 → 3 |
| Recover file a after a crash | vim -r a Enter, no swap by default | v -r a Enter if swap exists | 9 → 7 |
| Close blocks / delete selected session | q / x then y | Esc / Shift+X then y | 1 → 1 / 2 → 2 |
| Finish a shell / quit Ghostty | q Enter / Cmd+Q | same | 2 → 2 / 1 → 1 |
| End two sessions after saving and stopping jobs | P Q y then P X y | same | 6 → 6 |

The counts cover the listed paths. A full session name for `tks` can take
more letters than an abbreviation. The table is historical; now use P x y for the current session.
Shift+X adds a modifier if counting physical fingers. Ghostty may prompt.
When you need a shell at the session root after changing directory, P c
now follows the pane. Use an existing root shell or `cd` back.

## 3. What earned a place

Savings are examples per use. Frequency, risk and upkeep are judgments for
this workflow. H, M and L mean high, medium and low. Risk includes a change
to familiar behavior. Commit IDs are the individual rollback handles.

| Commit and decision | Keys saved | Use | Risk | Upkeep | Reason and source |
|---|---:|:---:|:---:|:---:|---|
| `6347db0` Fix Mac cd status | 0 | H | L | L | A failed change or file visit used to allow the next command after && to run in the old folder. [zsh builtins](https://zsh.sourceforge.io/Doc/Release/Shell-Builtin-Commands.html) |
| `2d33bb4` Add v and restore nvim | 2 | H | L | L | nvim printed a reminder. vim and v now use the available binary. Existing EDITOR and VISUAL choices survive. [Neovim startup](https://neovim.io/doc/user/starting/) |
| `f74eeca` Restore default swap behavior | 0 | L | M | L | A dead editor can leave a recoverable draft. Swap may contain private text. `v -n file` opts out. [Recovery](https://neovim.io/doc/user/recover/) |
| `c6ac51c` Keep keys without plugins | 0 | H | L | L | Bind after vi-mode initialization or immediately if absent. Skip missing plugin files and remove startup dots. [vi-mode](https://github.com/jeffreytse/zsh-vi-mode) and [fzf](https://github.com/junegunn/fzf#key-bindings-for-command-line) |
| `e0025fa` New windows follow the pane | 7 in src | H | M | L | Matches the existing split behavior. [tmux new-window](https://man.openbsd.org/tmux.1#new-window) |
| `9a90daa` Reuse a renamed project | 0 | M | L | L | Match a unique session starting path, then use exact names. Multiple sessions sharing a path fall back to naming rules. [tmux formats](https://man.openbsd.org/tmux.1#FORMATS) |
| `2e8378e` Keep the full typed query | 0–1 | H | M | M | Lowercase q and x search. Esc closes. Shift+X asks before deletion. Leading hjkl still move and become part of a search once another letter follows. A buffered Enter waits for fzf to finish loading. [fzf events](https://github.com/junegunn/fzf/blob/master/man/man1/fzf.1) |
| `f57a463` Protect Escape and copy | 0 | H | L | L | Gate Ctrl+[ at 3.5 on Mac. Disable the extra OSC 52 copy on 3.3a only after reproducing a server crash. P [ and explicit clipboard helpers still work. [Key handling](https://github.com/tmux/tmux/blob/master/CHANGES) and [clipboard](https://github.com/tmux/tmux/wiki/Clipboard) |
| `600d793` Quote P o directory paths | 0 | M | L | L | Finder and the Linux helper receive one literal path, including quotes and dollar signs. [tmux quoting](https://man.openbsd.org/tmux.1#FORMATS) |
| `953c4f8` Make tks exact | 0 for full name | L | M | L | Reject missing and abbreviated names. It still kills immediately. [tmux targets](https://man.openbsd.org/tmux.1#COMMANDS) |
| `e322083` Update the guide and P K | 0 | H | L | L | Search copy, paste, opening and recovery without leaving the terminal. [zsh line editor](https://zsh.sourceforge.io/Doc/Release/Zsh-Line-Editor.html) |

## 4. Alternatives considered

The existing blocks earn their place for numbered sessions and previews. For
two projects, P Tab is simpler. The picker does no folder scan until search.
A full HOME scan can still take time. I did not measure your Mac or invent
a latency target.

| Decision | Keys saved | Use | Risk | Upkeep | Reason |
|---|---:|:---:|:---:|:---:|---|
| Keep [zoxide](https://github.com/ajeetdsouza/zoxide) plus folder search | variable | H | L | L | Known folders appear early and unknown ones remain reachable. |
| Keep Ghostty's existing close policy | 0 | H | L | L | It already requests last-window exit and leaves confirmation enabled by default. [Ghostty](https://ghostty.org/docs/config/reference#quit-after-last-window-closed) |
| Replace blocks with [sessionizer](https://github.com/ThePrimeagen/tmux-sessionizer) | 0 for last project | H | M | L | Loses direct numbered picks. |
| Add [sesh](https://github.com/joshmedeski/sesh) or [sessionx](https://github.com/omerxx/tmux-sessionx) | 0 for common paths | H | M | M | Another session manager duplicates search and preview. |
| Import [Oh my tmux](https://github.com/gpakosz/.tmux) or [thoughtbot's dotfiles](https://github.com/thoughtbot/dotfiles) | 0 demonstrated | H | H | H | Broad defaults would hide ownership of your bindings. |
| Move splits into Ghostty and drop tmux | 0 demonstrated | H | H | M | [Bower's case for fewer layers](https://bower.sh/you-might-not-need-tmux) is persuasive for simple tabs. [Best's return to tmux](https://jamesbest.uk/blog/2026-03-starting-again/) highlights why persistent jobs matter here. |
| Add [Atuin](https://github.com/atuinsh/atuin) | 0 for Ctrl+R | H | M | M | Current history search already lets you review before running. |
| Restore layouts with [resurrect](https://github.com/tmux-plugins/tmux-resurrect) or [persistence.nvim](https://github.com/folke/persistence.nvim) | variable | L | M | M | Layout restoration cannot restore arbitrary process memory. |
| Automatically resume the last active project | up to 2 | H | M | L | A second window could open the wrong client's work. |
| Start an editor and three windows automatically | up to 6 | M | M | M | Many visits only need one command. |
| Cache every folder or watch HOME | 0 | H | M | H | Stale paths and background work need a measured benefit first. |
| Restrict search to Git roots | 0 | H | M | L | Would hide coursework and scratch folders. |
| Bind a global one-chord session toggle | 1 | H | H | L | Risks taking a key from zsh or Neovim. |
| Auto-save on focus loss or force-quit | 1–3 | H | H | M | Can write unfinished edits or discard them. |
| Disable Ghostty close confirmation | at most 1 | M | H | L | Removes a useful warning. |
| Add an alias for kill-server on Linux | variable | L | H | L | The former unconfirmed Mac `tksa` showed why this shortcut is risky; it now asks before killing the server. |

Open questions for the Mac check are whether Ctrl+Space reaches tmux, whether
Ghostty distinguishes Ctrl+[ from Esc, and whether following the editor's
current subdirectory suits your usual tests. No OS shortcut or service changes.

## 5. Verification

| Linux checks | Passed | Failed | Skipped |
|---|---:|---:|---:|
| Untouched first run in host | 107 | 22 | 1 |
| Untouched after rerunning blocked cases in the guest, unique cases | 130 | 0 | 0 |
| Final host group | 109 | 0 | 0 |
| Final guest group | 31 | 0 | 0 |
| Final unique cases | **140** | **0** | **0** |

The host blocks Unix sockets. The 22 initial failures were tmux startup
errors. The initial skip was the root refusal test because the host runs as
a normal user. I ran that case as root in a disposable offline Linux guest.
The final groups use complementary filters on `tests/run.sh`. The guest
covers switcher tests, real tmux, both config loads and root refusal.
I reran affected checks separately after changes to help and test timing.
The host covers everything else. Test tools stayed in the container.

- Linux used Bats 1.11.1, zsh 5.9, tmux 3.5a, fzf 0.60 and Neovim 0.11.5.
  I also exercised layout, search, rapid Enter and renamed sessions with
  GNU Bash 3.2.57 and tmux 3.3a. Copy, folder opening, windows and splits
  passed on both tmux releases. Clipboard and folder helpers recorded their
  inputs. The GUI apps were absent.
- A real vi-mode zsh with zsh-vi-mode, autosuggestions and fzf restored
  partially typed input on Ctrl+F cancellation. Ctrl+R waited for the second
  Enter. The pseudo-terminal used full-height fzf. A separate tmux and zsh
  run kept a Neovim draft through P Tab twice, detach and reattach, then
  verified the file after ZZ and the remaining session after shell exit.
- The crash test flushed a draft with `:preserve`, stopped the disposable
  Neovim process, recovered to another file and checked both contents.
  There is no guarantee for unflushed changes or restarted processes.
- **NOT TESTED ON MAC.** Ghostty launch and quit, input sources, live
  plugins, physical clipboard, Finder and post-reboot behavior remain local
  checks. The Ghostty test checks configuration text only.

**GitHub Actions is separate from the 140 Linux cases.** The [first hosted
run](https://github.com/BipinBelbase/dotfiles/actions/runs/52312471688)
caught two test timing issues. Ubuntu saw the new window before its shell
entered the directory. Commit `ae4f62c` waits for both. The macOS runner
timed out after the prompt appeared. Commit `b45c476` gives zsh a controlling
terminal and waits for line editor readiness. Both tests keep their original
assertions about the resulting path or command. The [PR checks](https://github.com/BipinBelbase/dotfiles/pull/12/checks)
show the latest hosted results. In the first run, Ubuntu skipped 13 cases
without Expect, seven without fzf, one without Neovim and one requiring root.
The macOS runner skipped 17 Linux installer cases, seven without fzf and
one without Neovim. The Linux setup above exercised all of them.

## 6. Five-minute Mac check

On the isolated checkout of the current main, also try P d with one disposable session, x then n
to cancel deletion (and y on a spare session), P x then n, and P Tab twice.
P / and P ? should show the same categories; j/k then Enter opens a category,
Esc goes back, / searches all. Neither executes a selected item. P D detaches.
Use P m only for the existing session tree. The measurements above are historical.

Run the setup below first. Use only the disposable sessions.

1. **Minute 1.** Confirm `tmux display -p '#{socket_path} #S'` shows the
   temporary server. Ctrl+F from the only session should open search.
   Type `lab` and Enter. Check `pwd`.
2. **Minute 2.** Ctrl+F, type `query` and Enter. Check that `pwd` ends in
   `query`. P Tab twice should toggle.
   Ctrl+F then `xyz` should search. Esc backs out. Reopen Ctrl+F, select a disposable
   session card and press Shift+X then n. Verify no session disappeared.
3. **Minute 3.** Run `vim --clean notes`, insert a line, Esc, ZZ. Verify the file
   with `command cat notes`. Run `echo marker`. Ctrl+R, type
   `marker` and press Enter once. Check that it waits. Ctrl+C cancels.
4. **Minute 4.** In `query` run `cd src`. Use P c and check `pwd`. Try P -
   and P k. P [ then v, move with l and press y. Paste into an empty document
   to verify the Mac clipboard. Check P / and ?; search `recover`.
5. **Minute 5.** Open `vim --clean notes`, type a disposable line, Esc, P D.
   Reattach from the same outer shell with `tmux -S "$lab/server" attach -t query`.
   Check the line, ZZ, then P D. Leave the actual last-window quit test until
   the intended Ghostty config is active and real work is saved. Close one
   of two windows, then the last, and confirm the app exits. Reopen and
   check Prefix s. A worktree alone cannot change Ghostty's active config.

## 7. Commands

### Test current main without switching the live checkout

Use a plain shell outside tmux. Stop if the remote is unexpected, a command
fails or `TMUX` is set. Keep this shell for cleanup. This trial uses a
temporary HOME, a private socket, a stand-in for TPM and clean Neovim. It
does not install anything. The full suite is separate from the five minutes.

```sh
cd ~/dotfiles
git status -sb
git remote get-url origin
git fetch origin
review=$(mktemp -d /tmp/terminal-review.XXXXXX)
git worktree add --detach "$review" origin/main
cd "$review"
git rev-parse HEAD
git diff --check
tmux -V
fzf --version
nvim --version | head -1
printf 'Outer terminal should say plain: %s\n' "${TMUX:-plain}"
lab=$(mktemp -d /tmp/terminal-home.XXXXXX)
mkdir -p "$lab/.local/bin" "$lab/.tmux/plugins/tpm" \
  "$lab/Projects/lab" "$lab/Projects/query/src" "$lab/Projects/xyz"
mkdir -m 700 "$lab/runtime"
ln -s "$review/stow/tmux/.local/bin/tmux-sessionizer" "$lab/.local/bin/tmux-sessionizer"
ln -s "$review/stow/tmux/.tmux.conf" "$lab/.tmux.conf"
ln -s "$review/stow/zsh/.zshrc" "$lab/.zshrc"
printf '#!/bin/sh\nexit 0\n' > "$lab/.tmux/plugins/tpm/tpm"
chmod +x "$lab/.tmux/plugins/tpm/tpm"
(
  test -z "${TMUX:-}" || exit 1
  unset NVIM NVIM_APPNAME
  HOME="$lab" ZDOTDIR="$lab" SHELL=/bin/zsh \
    XDG_DATA_HOME="$lab/.local/share" XDG_STATE_HOME="$lab/.local/state" \
    XDG_CONFIG_HOME="$lab/.config" XDG_CACHE_HOME="$lab/.cache" \
    XDG_RUNTIME_DIR="$lab/runtime" NVIM_LOG_FILE="$lab/nvim.log" \
    _ZO_DATA_DIR="$lab/.local/share/zoxide" \
    tmux -S "$lab/server" -f "$lab/.tmux.conf" new -s trial -c "$lab"
)
```

After detaching and saving anything you need, check the session list. Run
the kill command only for the disposable server. Leave the temporary home
for inspection. The review worktree can be removed once clean.

```sh
tmux -S "$lab/server" list-sessions
if [[ "$lab" == /tmp/terminal-home.* && -S "$lab/server" ]]; then
  tmux -S "$lab/server" kill-server
fi
cd ~/dotfiles
git worktree remove "$review"
```

### Review, merge or roll back

The former candidates are already merged. The [integration record](../../INTEGRATION_CHECK.md) preserves earlier verification; it is not a pending merge instruction. For a future change, test from a separate checkout, compare against the recorded base and review the exact commits before publishing. Never repeat historical merges or run destructive tests against live sessions. A Git revert cannot recover a killed job.
