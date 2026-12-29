# Terminal workflow review

## 1. Verdict

**Ready for a five-minute Mac check.** Keep Ctrl+F for discovery and use
Ctrl+Space then Tab for the last project. That second route skips the picker
and directory scan entirely. Use `vim` to start Neovim, `ZZ` to finish a file
and Prefix D when you plan to return.

Sections 2–5 record the earlier terminal work. See the [current field guide](REFERENCE.md)
and [Mac trial](SHORTCUT_MENU_REPORT.md#mac-trial) for `feat/shortcut-menu`.
The current branch uses `vim` or `nvim`, P d for sessions, P D to detach,
P x to confirm closing a session, and P / or P ? for shortcuts. Compared
with main, Ghostty now requests exit after the last window closes.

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

On the shortcut-menu branch, also try P d with one disposable session, x then n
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
   Ctrl+F then `xyz` should search. Esc backs out. At the blocks try Shift+X
   then n. Verify no session disappeared.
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

### Try the branch without switching the live checkout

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
git worktree add --detach "$review" origin/feat/shortcut-menu
cd "$review"
git diff --check origin/main...HEAD
tmux -V
fzf --version
nvim --version | head -1
printf 'Outer terminal should say plain: %s\n' "${TMUX:-plain}"
lab=$(mktemp -d /tmp/terminal-home.XXXXXX)
mkdir -p "$lab/.local/bin" "$lab/.tmux/plugins/tpm" \
  "$lab/Projects/lab" "$lab/Projects/query/src" "$lab/Projects/xyz"
ln -s "$review/stow/tmux/.local/bin/tmux-sessionizer" "$lab/.local/bin/tmux-sessionizer"
ln -s "$review/stow/tmux/.tmux.conf" "$lab/.tmux.conf"
ln -s "$review/stow/zsh/.zshrc" "$lab/.zshrc"
printf '#!/bin/sh\nexit 0\n' > "$lab/.tmux/plugins/tpm/tpm"
chmod +x "$lab/.tmux/plugins/tpm/tpm"
test -z "${TMUX:-}" && HOME="$lab" ZDOTDIR="$lab" SHELL=/bin/zsh \
  XDG_DATA_HOME="$lab/.local/share" XDG_STATE_HOME="$lab/.local/state" \
  _ZO_DATA_DIR="$lab/.local/share/zoxide" \
  tmux -S "$lab/server" -f "$lab/.tmux.conf" new -s trial -c "$lab"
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

### Drop one improvement before merging

Example for new windows. The timing fix belongs to that test, so revert it
together with the window change in one commit. For any other feature use
only its ID from section 3. A separate worktree protects the live checkout.
Review the diff and update the affected guide row before pushing to the PR.

```sh
cd ~/dotfiles
git fetch origin
adjust=$(mktemp -d /tmp/terminal-adjust.XXXXXX)
git worktree add --detach "$adjust" origin/feat/shortcut-menu
cd "$adjust"
git revert --no-commit ae4f62c e0025fa
git diff --cached --stat
git commit -m "Restore default tmux window directory [skip ci]"
tests/run.sh --print-output-on-failure
git push origin HEAD:refs/heads/feat/shortcut-menu
```

### Merge later, only after review

These commands are for you after approving the branch. PR #12 is already merged into feat/terminal-workflow; the shortcut-menu branch contains that history. They have **not** been run. Use a clean main
checkout. Review the entire feature branch because it includes earlier work.
Keep merge commits so the rollback has a clear first parent. Stop on any
failure, unexpected diff or pending check. The last push publishes main.

```sh
cd ~/dotfiles
git status -sb
git fetch origin
git switch main
git pull --ff-only origin main
git diff --stat HEAD...origin/feat/shortcut-menu
git merge --no-ff origin/feat/shortcut-menu -m "Merge reviewed terminal workflow and shortcut menu"
terminal_merge=$(git rev-parse HEAD)
printf 'Keep this merge ID: %s\n' "$terminal_merge"
tests/run.sh --print-output-on-failure
git push origin main
```

### Go back

Before merging, cleanup of the isolated trial is enough. After merging,
verify the printed merge ID in the same shell. This reverts the **whole**
terminal workflow merge on main, preserving later history. To drop just one
commit instead, use `git revert --no-edit f74eeca` for swap recovery or the matching ID above on
clean main. Review and retest before pushing.

```sh
cd ~/dotfiles
git switch main
git show -s --format='%h %p %s' "$terminal_merge"
git revert -m 1 "$terminal_merge"
tests/run.sh --print-output-on-failure
git push origin main
```

A fresh login and a fresh tmux server pick up the restored defaults. Reloading
an old server can leave stale bindings. Save work and let sessions end normally.
Never kill the live server to reload. A Git revert cannot recover a killed job.
