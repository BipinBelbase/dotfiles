# Review the terminal changes on the real machine

**NOT TESTED ON MAC** applies to every macOS, Ghostty, yabai and skhd statement
and check in this handoff. The Linux tests cannot verify your installed programs,
local overrides, keyboard routing or GUI. Record observations before making changes.

This page was written for `feat/terminal-workflow`. `feat/session-blocks` builds on
it and replaces the folder-only picker with the blocks in the field guide, so on
that branch Ctrl+F opens a popup and Prefix K does too. The rest still applies.

Start with the [field guide](REFERENCE.md) for the actual keys. The review branch
is `feat/terminal-workflow`. It starts at `833045404db8e8fc61a3fb688d4d3924370f442a`.
The maintained checkout may already be linked into your home directory.
Switching that checkout to the review branch can change live behavior immediately.

## 1. Bring the branch home without activating it

From your existing terminal, inspect the live checkout first.

```sh
cd ~/dotfiles
git status --short --branch
git remote -v
git diff --stat
git diff --cached --stat
ls -ld ~/.zprofile ~/.zshrc ~/.tmux.conf ~/.local/bin/tmux-sessionizer ~/.config/ghostty
ls -l ~/.config/ghostty/config
ls -la "$HOME/Library/Application Support/com.mitchellh.ghostty" 2>/dev/null
```

Verify origin is BipinBelbase/dotfiles. Preserve any local changes, including
uncommitted X/Q bindings. Do not post credentials or personal terminal output.
Use a separate worktree, a second checkout sharing the same Git history.

```sh
git fetch origin feat/terminal-workflow
review=$(mktemp -d "$HOME/dotfiles-review.XXXXXX")
git worktree add --detach "$review" FETCH_HEAD
cd "$review"
git log --format='%h %an %s' 833045404db8e8fc61a3fb688d4d3924370f442a..HEAD
git diff --check 833045404db8e8fc61a3fb688d4d3924370f442a HEAD
git diff --stat 833045404db8e8fc61a3fb688d4d3924370f442a HEAD
cat AGENTS.md
cat docs/config-reference/tmux/REFERENCE.md
```

Stop on unexpected identity, missing branch or failed checkout. If your original
checkout has local edits, review their differences separately. Avoid copying
entire files over them. Do not run the installer, replace links, restart services
or change system settings for this review.

Run the automated suite separately from the five-minute interactive check.

```sh
for tool in bats python3 zsh tmux fzf shellcheck lua luac; do
  command -v "$tool" || printf 'Missing %s\n' "$tool"
done
tmux -V
zsh --version
fzf --version
tests/run.sh --print-output-on-failure
```

If Bats is missing, read tests/run.sh. Report unavailable tools before any installs.
The repository's [tests workflow](https://github.com/BipinBelbase/dotfiles/actions/workflows/tests.yml)
also supports **Run workflow**. Select `feat/terminal-workflow` in the branch menu.
A feature push alone does not trigger this workflow. Hosted macOS tests still
cannot verify your own shortcuts, kernel build, plugins or windows.

## 2. Five-minute interactive check

The first three minutes use disposable sessions. Save real work first. Start from
a plain terminal outside all tmux clients, otherwise the outer client can intercept
Ctrl+Space and Ctrl+F. For a plain shell, configure a one-off terminal command
`/bin/zsh -f`. Check `echo "${TMUX:-plain}"`. Simply clearing TMUX inside a pane
does not remove the outer client. Use the review directory from step 1.

### Minute 1 — inspect what is running

```sh
ps -axo pid,ppid,command | grep -E '[t]mux|[z]sh|[G]hostty|[n]vim'
tmux list-clients -F '#{client_pid} #{client_tty} #{session_name}'
tmux show-options -gv prefix
tmux show-options -gv detach-on-destroy
tmux show-options -gv destroy-unattached
tmux show-options -sv escape-time
tmux list-keys -T prefix | grep -E 'confirm-before|Tab|sessionizer'
tmux list-keys -T root | grep 'C-f'
ghostty_bin=$(command -v ghostty || printf '%s' /Applications/Ghostty.app/Contents/MacOS/ghostty)
"$ghostty_bin" +show-config | grep -E 'quit-after-last-window-closed|confirm-close-surface'
```

A server may not exist yet. Record that instead of starting the ordinary server
just to inspect it. A default omitted from CLI output is inconclusive. Also
check `"$ghostty_bin" +show-config --default --docs` and both config locations.
Look for conflicting settings and include files. Record the installed values.

### Minute 2 — run the proposed picker without changing live files

In the review directory, use a temporary HOME and unique socket. The source
config uses HOME for the picker and plugin manager. The test creates only a
harmless plugin stub, sample directories and links inside this temporary home.

```sh
review=$PWD
sandbox=$(mktemp -d /tmp/terminal-review.XXXXXX)
mkdir -p "$sandbox/.local/bin" "$sandbox/.tmux/plugins/tpm" \
  "$sandbox/Projects/Personal/My API" "$sandbox/Projects/Personal/Alexandria"
ln -s "$review/stow/tmux/.local/bin/tmux-sessionizer" "$sandbox/.local/bin/tmux-sessionizer"
ln -s "$review/stow/tmux/.tmux.conf" "$sandbox/.tmux.conf"
printf '#!/bin/sh\nexit 0\n' > "$sandbox/.tmux/plugins/tpm/tpm"
chmod +x "$sandbox/.tmux/plugins/tpm/tpm"
HOME="$sandbox" SHELL=/bin/zsh tmux -S "$sandbox/server" -f "$sandbox/.tmux.conf" new-session -s review-home -c "$sandbox"
```

Inside **review-home**, try Ctrl+F and pick My API. Check `pwd`.
Use Prefix f to pick Alexandria. Prefix Tab should return to My API.
Use Prefix K and search for `delete`. Enter must only close help. Prefix ?
should show the live bindings. If Escape freezes or enters copy mode in Neovim,
inspect `tmux -V` and the Ctrl+[ mapping before changing the prefix.

The temporary HOME intentionally excludes shell plugins. To try the branch's
navigation functions alone in a test pane, run these commands **inside that pane**.

```sh
picker=$(readlink "$HOME/.local/bin/tmux-sessionizer")
rc="${picker%/tmux/.local/bin/tmux-sessionizer}/zsh/.zshrc"
source <(sed -n '/^fzd() {/,/^ff() {/p; /^ff() {/ ,/^}/ { /^ff() {/!p; }' "$rc")
ff personal api
```

After returning to this pane try `fzd alex` and cancel. Verify `pwd` did not
change. Run `j personal api` and check `pwd`. Try `ff --keys rename session`. Check that the guide opens with both words
filled in and that pressing Enter does not rename anything. This is a function
test. Repeat in a normal fresh shell after any approved activation to cover
Oh My Zsh, zsh-vi-mode and zoxide.

### Minute 3 — cancellation and survival

Check `tmux display-message -p '#{socket_path} #S'`. Continue only if this is
the private terminal-review socket and **every** listed session is disposable.

1. Prefix X then n. Verify all three sessions remain with Prefix s.
2. Prefix X then y. Verify one disappears and the client stays attached.
3. Prefix Q then n. Verify both remaining sessions survive.
4. Prefix Q then y. Verify only the current session remains.
5. Open `nvim --clean`, run `:setlocal noswapfile`, type disposable text and
   return to Normal mode. Prefix d should detach without closing Neovim.
6. From the outer shell run `tmux -S "$sandbox/server" attach`. Confirm the
   text remains. Discard only this disposable buffer with `:q!` and detach again.

Back at the original plain shell, clean up the private server only.

```sh
if [[ $sandbox == /tmp/terminal-review.* && -S "$sandbox/server" ]]; then
  tmux -S "$sandbox/server" kill-server
fi
```

Inspect the temporary directory before removing it. Never use `tksa` for testing.

### Minute 4 — desktop and keyboard

Check `yabai -m query --spaces --space` before and after Cmd+2 and Cmd+3.
Verify the actual focused index. Cmd+Return requests Space 3 and activates
Ghostty. Cmd+Shift+Return requests Space 2 and activates Zen. Restore the
original Space. If Ctrl+Space changes language instead of showing tmux's prefix,
inspect System Settings → Keyboard → Keyboard Shortcuts → Input Sources.
Cmd+H already controls westward focus in skhd. Keep all these bindings unchanged.
Inside your regular Neovim inspect `:verbose nmap <C-f>`, `:verbose nmap <C-q>`,
`:setlocal swapfile?` and `:set undofile?`. Check `bindkey '^F'` at a plain zsh
prompt. A tmux root binding normally intercepts Ctrl+F before either program.

After approved activation, use a fresh plain zsh with NO_TMUX=1 and no parent
tmux client. Type `echo hello` without pressing Enter. Press Ctrl+F, cancel with
Escape, and check that the unfinished line returns. Clear it with Ctrl+C.
Exit that test shell. In an ordinary plain shell, a manual reload of the
startup block must skip auto-attachment. Do not source the full live profile
just to test this. The automated test exercises that block in isolation.

### Minute 5 — actual close behavior, only after approved activation

The review worktree alone does not activate Ghostty settings. Record this step
as pending until the intended files are live. Restart Ghostty only after saving.
Open two normal windows. Run `tmux display-message -p '#{client_pid} #S'` in each.
Expect distinct clients and the same username session on initial automatic startup.
Switch one client to a project if independent views are needed. Close one window,
accept any appropriate prompt and verify the app stays open. Close the last one.
Check the Dock or Activity Monitor for application exit. Reopen with Cmd+Return.
Choose the project again with Prefix s. Confirm its processes survived.

Also test Prefix d in a single fresh window. Record whether an extra zsh prompt
appears, whether the window closes and whether Ghostty quits. If a prompt remains,
inspect the client exit status and nested shells before changing any settings.
For Zen or another app, compare the red close button with Cmd+Q while watching
Activity Monitor. Verify locally whether that app has its own close preference.

## 3. Why the changes work

### Startup and exit

Ghostty normally launches a login shell on macOS. The outer zsh reads .zprofile
before .zshrc. Previously it ran attach, tried new when attach failed, then
continued startup after the client returned. That explains the extra prompt.
The Linux profile did the same at the end of .zshrc. Linux now checks earlier,
before prompt plugins can temporarily redirect the terminal.

Both profiles use `tmux new-session -A -s "$USER"`. A successful client return
exits the waiting shell. A failed return prints a warning and continues into zsh.
This leaves one waiting process during use. Plain `exec` would replace the shell
entirely, removing its ability to resume after tmux itself fails. Missing tmux,
noninteractive shells, redirected input or output, an existing TMUX value,
a nonempty NO_TMUX or a nonempty zsh command string bypass automatic attachment.
The policy applies to eligible interactive terminals, including remote logins.
Set `NO_TMUX=1` in the launching environment to opt out. Use `NO_TMUX=1 zsh -l`
from a plain shell to test it. Run `/bin/zsh -f` for recovery without ordinary
user startup files. A config error can be nonfatal, so also inspect tmux messages.

The terminal owns the outer shell's terminal connection. Outer zsh launches
the client. The independent server manages sessions, windows and panes, which
are logical objects. It starts pane shells. A pane shell can launch Neovim,
a test runner or a server. Closing a client normally leaves that server running
with destroy-unattached off. Ending the last shell in a pane usually closes
that pane, then an empty window, then an empty session. Closing the last
session ends the client. A nonzero return may deliberately leave a recovery
prompt. Detaching at the end of a day is usually the simpler operation.

### What changed and what stayed

| File under stow | Earlier behavior | Review branch |
|---|---|---|
| zsh/.zprofile | Early Ctrl+F binding, attach or new and return to shell | Remove duplicate binding, attach or create with success exit and failure recovery |
| zsh/.zshrc | j fallback used command substitution around a directory change | j changes this shell, fzd forces the chooser, ff accepts a query, tm can reattach |
| linux-zsh/.zshrc | Late auto-start and separate widget | Early guarded startup, same navigation, query and Ctrl+F behavior, named aliases |
| Both tmux profiles | Two chooser keys, unconfirmed pane cleanup | Keep s and m, confirm e/X/Q, stay attached when possible, add K, align Tab and direct picker windows |
| Both tmux-sessionizer scripts | Different directory filters and cancellation handling | Keep platform naming, prune common large trees, accept a query, support print-only and help |
| ghostty/.config/ghostty/config | No explicit last-window policy | Quit after the last surface, retain confirmation default |
| linux-ghostty | Uses documented Linux default | No change |

Mac tmux previously set escape-time to 1000 then 0. The second value remains.
The earlier shell binding could be reset by zsh-vi-mode. The Mac widget stays
in zvm_after_init. Inside tmux the root Ctrl+F mapping wins over both the shell
and Neovim. The existing Neovim mapping is unchanged. Ctrl+Q there runs :q.
Use Enter or Backspace for your configured editor scrolling. The picker
bindings now use tmux's own new-window command instead of starting another
tmux command through run-shell. Ctrl+F at a plain prompt saves pending single-line
input with the zsh line editor and restores it on the next prompt. During a
continuation prompt, finish the multiline command first. The startup guard
checks the zsh evaluation context so manually sourcing the block from the
prompt cannot start a new client and exit the shell on detach.

The desktop mapping, swapfile setting, installer, services, OS shortcuts and
plugins are unchanged. The existing Mac tksa is still dangerous. Linux does
not gain a kill-server alias. Both platforms retain separate startup and
clipboard files. The sessionizer must be linked at ~/.local/bin/tmux-sessionizer.
The two project pickers still scan HOME on demand. No cache, new plugin or
background watcher was added.

### What to close

| Intent | Action | Remaining work |
|---|---|---|
| Look up a reference | Cmd+2, then Cmd+3 | Editor and jobs stay live |
| Save the current file | `:w` | Editor stays open |
| Save all changed buffers | `:wa` and inspect errors | Unwritable or unnamed buffers need attention |
| Finish an editor window | `ZZ` or `:wq` | Shell returns when the editor exits |
| Leave this development environment | Prefix d after saving | Session remains under normal settings |
| Finish one shell | `q` and Enter | Other panes normally continue |
| Delete a session | Prefix X and y | Other sessions survive, unshared work in this one can be lost |
| Quit only the front app | Cmd+Q | Independent tmux jobs can still consume resources |
| End everything for a reboot | Save each editor, stop important jobs cleanly | On-disk files remain, live processes end |

The red close button closes a window. The application decides whether to quit
after the last one. The system preference “Close windows when quitting an
application” controls reopening. It does not force every app to quit on close.
For apps used every few minutes, switch desktops or use Cmd+Tab. Quit idle
heavy apps with Cmd+Q. Keep Ghostty confirmation at its default true, which
can warn depending on the process and shell integration. It is not a file save
or an unconditional warning. Do not count on a prompt protecting unsaved edits.

On the 24 GB laptop, check Activity Monitor → Memory. Compare Ghostty, Zen and
its helpers, tmux, nvim, language servers and Python before and after detaching.
Look at memory pressure, CPU and energy use. Green pressure usually needs no
cleanup. Investigate sustained yellow or red. Avoid assuming any fixed RAM
saving. A detached model server can use far more memory than its terminal.
Stop it in its own pane when finished. Closing the terminal alone may achieve
little. For a quick snapshot use `ps -axo pid,ppid,rss,comm`. Shared pages can
make summed RSS misleading.

Neovim options.lua disables swap files. Detaching keeps unsaved buffers only
while the editor process remains alive. A crash, session kill or restart can
lose them. Persistent undo, when enabled, is saved on writes. It cannot be
relied on for changes since the last write. Review swap recovery separately
if desired. Skip tmux-resurrect for now. Restoring layouts cannot recreate
arbitrary process memory. The built-in chooser plus the existing directory
picker covers ordinary project changes.

### Count the actual input

One chord counts as one keystroke. Physical counts include each modifier
pressed separately. These examples assume a US layout, Normal mode, a named
writable file, no extra prompts and a single relevant window.

| Task | Old sequence | New sequence | Chords or keystrokes | Physical presses |
|---|---|---|---|---|
| List current sessions | tls Enter | Prefix s | 4 → 2 | 4 → 3 |
| Delete current dotfiles session from shell | tks space dotfiles Enter | Prefix X y | 13 → 3 | 13 → 5 |
| Delete all except current | tmux kill-session -a Enter | Prefix Q y | 21 → 3 | 21 → 5 |
| Save and leave the screen | :wq Enter, q Enter, Cmd+Q | :w Enter, Prefix d | 7 → 5 | 9 → 7 |
| Same with a second q Enter | As above plus outer exit | :w Enter, Prefix d | 9 → 5 | 11 → 7 |
| Temporarily look away | Same seven-key exit sequence | Cmd+2 | 7 → 1 | 9 → 2 |

Detaching and switching intentionally preserve more work than exiting. Add
another chord to return from the browser. Session selection, additional prompts
and file errors vary. The shortcut for previous session already took two strokes
on the Mac. Linux gains the same shortcut.

## 4. Results and release decision

Linux cloud run with Bats 1.11.1 in a temporary tools directory. The original
runner first stopped because Bats was missing. After provisioning Bats outside
the repo, the same runner completed against a GitHub file snapshot containing
the active configs, installers, package lists, scripts and tests. The frozen
archive, personal exports and unrelated files were not all downloaded. Git
inventory checks cover the local snapshot only.

| Stage | Cases | Passed | Failed | Skipped |
|---|---:|---:|---:|---:|
| Before | 97 | 79 | 0 | 18 |
| Terminal changes | 102 | 83 | 0 | 19 |
| With Ghostty policy test | 103 | 84 | 0 | 19 |
| Final keyboard and picker review | 106 | 87 | 0 | 19 |

Skipped cases include missing expect, ShellCheck, Lua/luac, tmux and a root-only
test. Real zsh ran in a pseudo-terminal against extracted startup logic and a
fake tmux command. Picker tests used stand-ins for fzf and tmux. They exercised
queries, cancellation, spaces, navigation and help. The final regression test
sends a real Ctrl+F byte to a zsh line editor in vi mode using the extracted
widget. It substitutes a harmless function for the actual picker and checks
that the original partial command can be completed. Static checks read the
bindings and Ghostty policy. They cannot demonstrate real keystrokes. The real
client test uses a private socket with a disposable HOME and should run where
tmux is installed. The graphical checks, real plugin interactions, browser
behavior and memory readings remain pending.

### Rollback

Until activated, keep using the original checkout. Review `git worktree list`.
When the review worktree is clean and no longer needed, return to ~/dotfiles
and run `git worktree remove "$review"` from the shell where review was set.
No forced cleanup. If the changes have been committed to an active branch,
inspect `git log --oneline` first and revert just the relevant reviewed commit,
newest first if undoing both. Preserve other work. Remove the added Ghostty
last-window setting to return to the platform default.

Reloading a file cannot remove stale tmux bindings by itself. If you confirmed
X, Q and K were previously unbound, remove only these additions with
`tmux unbind-key X`, `tmux unbind-key Q` and `tmux unbind-key K`. Restore the
prior detach-on-destroy value (normally `tmux set -g detach-on-destroy on`),
then source the original ~/.tmux.conf to restore e and the picker. On Linux
also restore the former Tab binding, or unbind it if originally absent. Restore
any local overrides from your recorded baseline. A fresh login tests the old
startup behavior. Do not kill a live server to reload settings. Rollback
cannot recover destroyed processes.

### Paste this into Codex at home

> Review BipinBelbase/dotfiles branch feat/terminal-workflow. Read AGENTS.md,
> docs/CUTOVER_REPORT.md, docs/YABAI_TROUBLESHOOTING.md and both tmux guides.
> Preserve my live ~/dotfiles checkout, local changes, symlinks and working sessions.
> Use an isolated worktree and disposable server. Compare installed and proposed
> files, show exact conflicts, run tests/run.sh, and report pass/fail/skip counts.
> Check real zsh startup and failure recovery, Ctrl+F, Prefix f, ff with a query,
> j, fzd, Prefix K and ?, confirmation cancellation, last-session exit and detach.
> Verify actual keyboard focus, Ghostty config precedence and last-window exit
> with me. Record what you could not test. Keep Ctrl+Space unless a real conflict
> is demonstrated. Show me the smallest diff for any fix and a rollback path.
> Ask before applying to the live checkout, installing tools, restarting services,
> changing OS settings, merging or pushing. Never kill my normal server.

### Primary references and workflow comparisons

- [tmux manual](https://man.openbsd.org/tmux.1) and [default key bindings](https://github.com/tmux/tmux/blob/master/key-bindings.c)
- [tmux getting started](https://github.com/tmux/tmux/wiki/Getting-Started), [sessionizer](https://github.com/ThePrimeagen/tmux-sessionizer) and [tmux-resurrect](https://github.com/tmux-plugins/tmux-resurrect)
- [zsh startup files](https://zsh.sourceforge.io/Doc/Release/Files.html) and [exec semantics](https://zsh.sourceforge.io/Doc/Release/Shell-Grammar.html)
- [Ghostty login shells](https://ghostty.org/docs/help/macos-login-shells) and [configuration](https://ghostty.org/docs/config/reference)
- [Apple application quitting](https://support.apple.com/guide/mac-help/mchl834d18c2/mac), [keyboard shortcuts](https://support.apple.com/102650) and [Activity Monitor memory](https://support.apple.com/guide/activity-monitor/actmntr1004/mac)
- [Neovim editing](https://neovim.io/doc/user/editing/), [recovery](https://neovim.io/doc/user/recover/) and [undo](https://neovim.io/doc/user/undo/)
