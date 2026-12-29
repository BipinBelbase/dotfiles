# Plan: easier tmux keys and a shortcut menu

Status: **implementation on review branch feat/shortcut-menu; real tmux/Mac checks pending.** Base: `feat/terminal-workflow`.
**P** means Ctrl+Space, release, then the next key.

## Goal

The daily actions use one easy key after P where safe. Forgetting a key
costs nothing: P / opens a menu of every shortcut, and you find it with j, k and
Enter, without typing. Remember it as the **?** key: with or without Shift, it helps.

Before this change P K searched 33 lines written by hand inside `tmux-sessionizer`. It
leaves out the desktop keys, most zsh aliases and nearly all Neovim keys, and
nothing noticed when it went out of date.

## Keys: now and after

| What you want | Now | After | What P + that key does in plain tmux |
|---|---|---|---|
| Close this session, with y/n | P X | **P x** | Closes one pane. For that, type `q` Enter in the pane. |
| See only the open sessions | none (P s is a tree) | **P d** | Detaches |
| Leave tmux, work keeps running | P d | **P D** | Lists clients to detach. Rarely needed. |
| Jump to the last session | P Tab | **P Tab**, unchanged | Marks a pane. Your config already replaced it. |
| Shortcut menu | P K | **P /** or **P ?**, the same key without or with Shift | `/` describes one key, `?` lists the keys. Same meaning, so nothing new to learn. |
| Blocks and project search | Ctrl+F or P f | same | |
| Session tree | P s or P m | P s or P m | |
| Close all other sessions | P Q | same: Shift is a safety here | |

P X and P K stop existing, so there is one key for each action.

P t, P k and P f stay as they are. Neither config nor tmux-sensible uses `/` or `?`.

**Decided: `?` is the key for the shortcut menu**, in tmux and in the Mac launcher.
P / is the same key without Shift. The owner chose to keep P Tab as the only last-session key. P m remains a session-tree shortcut.

### P d: the open sessions

The same blocks as Ctrl+F, started with a new `--sessions` option:

- Enter, h j k l, arrows and 1 to 9 work as they do now.
- **x** asks y/n, then deletes the selected session. No Shift.
- `/` searches the open sessions only. Folders are not listed.
- Every other letter does nothing. That is why a plain x is safe here. In
  Ctrl+F letters start a search, so deleting stays on Shift+X there.
- It also opens when only one session exists.
- The line at the bottom shows these keys.

## The shortcut menu

```text
Shortcuts >                      tmux >
  j/k move  Enter open             j/k move  type to search  Esc back
  / search everything            > P x     Close this session, asks y/n
> tmux                             P d     Show the open sessions
  zsh                              P D     Leave tmux, work keeps running
  neovim                           P Tab   Jump to the last session
  desktop                          P 1-9   Go to window 1 to 9
  tmux live
```

| Key | In the list of tools | In one tool, or in everything |
|---|---|---|
| j / k, arrows | Move | Move, until you type something |
| Enter | Open that tool | Close the menu. It never runs anything. |
| `/` | Search all tools at once | Start a search that includes j and k |
| Other letters | Ignored | Search |
| Esc | Close | Back to the tools |

`ff --keys rename` keeps working and searches everything for "rename".

**tmux live** is the last entry, only inside tmux. It shows `tmux list-keys -T
prefix`, so keys from plugins or old reloads stay visible. The standard P ? used
`list-keys -N`, which leaves out every key bound without a note, so it never
showed your own keys.

## One file in each package, one index outside

```text
stow/shortcuts.index          the list of tools, in menu order
stow/tmux/shortcuts.txt       used by both tmux profiles
stow/zsh/shortcuts.txt        stow/linux-zsh/shortcuts.txt
stow/nvim/shortcuts.txt       stow/skhd/shortcuts.txt
stow/ghostty/shortcuts.txt    stow/linux-ghostty/shortcuts.txt
```

`stow/shortcuts.index`: name, file, and where it applies (`all`, `mac`, `linux`):

```text
tmux    | tmux/shortcuts.txt      | all
zsh     | zsh/shortcuts.txt       | mac
zsh     | linux-zsh/shortcuts.txt | linux
desktop | skhd/shortcuts.txt      | mac
```

A shortcuts file: keys, what it does, and the names used in the config:

```text
# keys | what it does | names in the config
P x    | Close this session, asks y/n | x
P 1-9  | Go to window 1 to 9 | 1,2,3,4,5,6,7,8,9
P [    | Start copy mode, v selects, y copies |
Ctrl+F | Open sessions as blocks | root C-f
```

The third part is for the test. It stays empty for a tool's built-in keys.
Write the middle part as the goal in simple words ("Split top and bottom").

The format stays this plain so that bash 3.2 and Swift can both read it without a
library: UTF-8, one shortcut a line, parts separated by the first two ` | `, spaces
trimmed, empty lines and lines starting with `#` skipped. The keys part never
contains ` | `.

**No installer change.** Both installers link only the files they name, so a
file at the top of a package is never linked into HOME. The menu finds the files
through the repository: `~/.local/bin/tmux-sessionizer` is a link into it.
Follow that link with plain `readlink`. If it is not a link, use
`$HOME/dotfiles`. If no index is there, say so and exit 1.

### The Mac launcher reads the same files

The launcher (branch `herbie/native-launcher`) should show the same menu later, so
a shortcut is written once and appears in both. It needs to read
`stow/shortcuts.index`, keep the lines marked `all` or `mac`, and read each file by
the rules above. Do not copy the files, and do not change the launcher in this work.

**Pending: decided, for later.** The owner does this in the launcher work. It is not
part of this build.

- `?` opens the shortcut menu in the launcher too.
- The question to Apple's on-device model moves from `?` to **Tab**.

Tab has no job of its own in `tools/launcher/main.swift` on that branch. While
typing, macOS uses it to move the focus out of the search box, so the launcher has
to catch the key first.

## Keeping the files true

A new `tests/shortcuts.bats` compares names in both directions: a key in the
config without a line fails, and a line naming a key that is gone fails.

| Tool | What the test can check |
|---|---|
| tmux | Every `bind` in both profiles. They have the same keys. Linux binds `C-[` inside an `if-shell` line, so read that one too. |
| skhd | Every active line (53 now). One line may cover a range such as 1 to 0. |
| zsh | Every `alias` and `bindkey`. Functions such as `ff`, `j` and `tm` are kept by hand. |
| Neovim | Single-line `vim.keymap.set` calls in `lua/config/keymaps.lua`. Calls over several lines and LazyVim's own keys **cannot be checked reliably**, so they are kept by hand. |
| Ghostty | Any `keybind` line. There is none now, so the file holds a few built-in keys. |

For Neovim, list the owner's own keys and the daily ones from
`stow/nvim/.config/nvim/REFERENCE.md`, not all LazyVim keys.

## Steps, one commit each

Run `tests/run.sh` before the first step and after each one.

1. **Get the Mac test green.** On GitHub's macOS runner, commit `6e46657` fails
   one of 140 tests: "interactive Ctrl+F restores a pending line and manual
   reload skips auto-attach" (`zsh did not exit`). Find the cause. Fix the
   product if it is a real fault, and the test only if the test is wrong.
2. **Change the keys.** Both `.tmux.conf` files: x, d, D. P Tab and P m retain existing behavior. Add `unbind X` and
   `unbind K`, because a reload does not remove old keys. For x use
   `confirm-before -p "Close session #S (#{session_windows} windows)? (y/n)"`.
   P d needs the popup and the window version for tmux below 3.3, like P f.
   Add `--sessions` to both copies of `tmux-sessionizer`.
3. **Add the index and the tmux and skhd files**, with `tests/shortcuts.bats`.
4. **Add the menu** as `tools/shortcuts`. `tmux-sessionizer --keys` runs it.
   Bind P / and P ? in both profiles, remove P K, and delete the list in `show_keys`.
   Move every line of that list that is still true into the new files first.
   Its "v file / v -r file" line becomes `vim file` and `vim -r file`.
5. **Remove the `v` shorthand, then add the zsh, Neovim and Ghostty files** and
   their checks. The owner only types `vim`. Delete `alias v='nvim'` in
   `stow/zsh/.zshrc` and `stow/linux-zsh/.zshrc`. Keep `alias vim='nvim'` beside it,
   and plain `nvim`. In `tests/editor.bats`, test `vim` with the two-word file name
   instead of `v`, and check that neither profile defines `v`.
6. **Update the guide**: `docs/config-reference/tmux/REFERENCE.md` ("the 7 keys",
   the tables, "Prefix d", "Prefix K") and the Mac trial in `HANDOFF.md`.
   Leave the measurements in HANDOFF as history.
   Teach `vim` wherever they teach the `v` command: in REFERENCE the 7 keys table,
   "Edit and run" and the two recovery lines (`-r`, `-n`), in HANDOFF the opening
   summary and minutes 3 and 5. The `v` that selects text in copy mode and in
   Neovim's Visual mode stays.

VS Code and IdeaVim can get a file later in the same way. Not now.

Tests that name the old keys: `tests/terminal.bats` (the entry point test, the
two `--keys` tests, one of which looks for the "v file" line, and the broken fzf
test), `tests/terminal_client.py` (X and d).
Some copy the picker into a test HOME. They must link it instead, or the menu
cannot find the repository.

### Menu notes, already tried

A throwaway version of this menu worked with real keys on fzf 0.44 and 0.65,
and with bash 3.2:

- Tools: `--expect=/ --bind 'j:down,k:up,J:down,K:up,change:clear-query'`
- One tool: `--bind 'j:down,k:up,J:down,K:up,change:unbind(j,k,/),/:unbind(j,k,/)'`

## Done when

- Real-key tests cover: P x with n and y, P D and attach again, P d with 1, 2
  and 6 sessions, x then n, x then y, other letters ignored in P d, P Tab there
  and back, and Ctrl+F unchanged.
- Real-key tests cover the menu, from both P / and P ?: move, open, Esc back, Esc
  closes, `/`, a search containing j and k, tmux live, `ff --keys rename`, and a
  missing index.
- Removing one line from a tmux or skhd file makes `tests/shortcuts.bats` fail.
- Both copies of `tmux-sessionizer` are identical and run on bash 3.2.
- All tests pass on Linux and on GitHub's macOS runner. Every skip has a reason.
- No text in the repository still teaches P X, P K or P d for detaching, except
  HANDOFF's history.
- In a new shell, `vim` and `nvim` open Neovim and the profiles define no `v`. The
  menu and the guide teach only `vim`, except HANDOFF's history.

## Only the owner can check, on the Mac

1. P x, then n. The session stays. P x, then y in a throwaway session.
2. P d shows the open sessions. Esc closes it.
3. P D leaves tmux. Open Ghostty again and the work is still there.
4. P Tab twice goes to the last session and back.
5. P /, j, Enter, Esc, Esc. Then P /, `/`, and search for "split".
6. Decide if P / feels right.

## Do not

- Add a plugin, a dependency, a config generator or a background job.
- Redesign the blocks or the project search, or change yabai, skhd, Ghostty or
  Neovim behaviour. Only describe their keys.
- Touch `tools/launcher`, the installers, `main` or other branches.
- Let the menu run a command.

## Prompt to paste into Codex

```text
Build the plan in docs/superpowers/plans/easier-keys-and-shortcut-menu.md in my repo BipinBelbase/dotfiles.

Start a new branch feat/shortcut-menu from feat/terminal-workflow. Read AGENTS.md, the whole plan and docs/config-reference/tmux/REFERENCE.md first. Check the plan against the code. Where the code proves the plan wrong, choose the smallest safe fix and tell me in the report. Do not wait for answers.

Follow the steps in the plan's order, one small commit each. Run tests/run.sh before you start and after every step. Test with real keys in real tmux, not only with stand-ins. Install missing test tools only in your own container.

Stop when every point under "Done when" is true, or say exactly which one is not and why. Build nothing that the plan does not ask for. List other ideas in one short list.

Do not open a pull request while hosted CI is unavailable. Never merge, and never touch main, tools/launcher or other branches. Commits are authored as me, with no AI co-author or attribution lines.

Report in simple English, also as the pull request text:
1. Ready for my Mac check or not, and why.
2. Key table: before and now.
3. Where you left the plan, and why.
4. Tests on Linux and on GitHub's macOS runner: passed, failed, skipped. Never claim a test you did not run.
5. The plan's Mac check, and the exact commands to try it and to go back.
```
