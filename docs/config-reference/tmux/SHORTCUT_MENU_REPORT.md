# Shortcut menu verification

Branch `feat/shortcut-menu` starts at the combined terminal branch
`feat/terminal-workflow` (`920fe03`). Nothing is merged or applied to the Mac.

## What changes

P means press Ctrl+Space, release, then the next key.

| Action | Terminal workflow at 920fe03 | Shortcut menu |
|---|---|---|
| Switch to the last project | P Tab | P Tab (unchanged) |
| Open the tmux tree | P s / P m | P s / P m (unchanged) |
| Open all projects | Ctrl+F / P f | Ctrl+F / P f (unchanged) |
| Open only running sessions | No separate picker | P d, then x to ask and y to delete |
| Detach this client | P d | P D |
| Confirm closing current session | P X | P x |
| Shortcut guide | P K | P / and P ? |
| Start Neovim | v, vim, nvim | vim, nvim |

The project picker accepts text. Shift+X asks before deleting a session,
and a separate y confirms. The sessions-only picker does not scan folders; non-navigation letters
are ignored. A narrow terminal falls back to session name search.
The guide reads a small index and one text file per tool; its selections are
never executed. It deliberately ignores unrelated fzf options and includes the
live tmux prefix bindings when attached. The shared catalog can be read by a
future launcher, but no launcher behavior was changed here.

## Earlier Linux verification

Linux baseline: 110 passed, 28 failed before reaching their assertions because
tmux could not connect to a private socket (Operation not permitted), 2
skipped (root-only case and Neovim 0.11 minimum). After implementation:
115 passed, 30 socket-blocked failures (including the two new real tmux
scenarios), and the same 2 skips. The revised focused 11 tests passed, including
real fzf in a standalone pseudo-terminal, no-scan session search, read-only
menu tests, both profile binding checks, catalog drift checks in both
directions, and the vim alias. ShellCheck and syntax checks passed. The
previous failing zsh test also passed in the full Linux run.

A cloud socket failure is not evidence that the real tmux behavior works.
That run covered Linux only. See [Mac verification](#mac-verification) for the local run.

## Expanded catalog audit (Dec 29)

Rechecked the active repository files, not the legacy archive. The index now
contains ten catalogs with 311 searchable rows across both platforms, including
the Mac fzf file and directory bindings. Some rows group several keys.

| Tool | Coverage checked against |
| --- | --- |
| tmux | 36 literal binding identifiers in each profile, picker modes and built-in keys |
| zsh | 29 Mac and 19 Linux alias/key identifiers, plus callable commands |
| yabai/skhd | 53 active skhd bindings; the desktop map and system defaults are separate |
| Neovim | 55 literal/custom plugin identifiers across Lua config and plugins, including multiline maps, Harpoon, Blink, signature help and UndoTree; common inherited editing/LSP/debug keys are labeled |
| IdeaVim | 58 declared mapping identifiers, including normal/visual modes and project tree close |
| VS Code | 58 distinct binding identifiers across repository keybindings and VSCodeVim declarations; this is the repository snapshot, not the active private local profile |
| Fedora Bash | 19 configured alias/mode/key identifiers, conditional tools labeled |
| Ghostty | No custom keybind declarations in either profile; defaults and live inspection command |

For Neovim the existing [custom reference](../../../stow/nvim/.config/nvim/docs/reference-custom.md),
[inherited reference](../../../stow/nvim/.config/nvim/docs/reference-defaults.md)
and [full recorded inventory](../../../stow/nvim/.config/nvim/docs/reference-keymap-inventory.md)
remain the detailed source. Dynamic, built-in, inherited and plugin-buffer
mappings are not guaranteed by a static parser; verify actual bindings with
Space s k or :verbose nmap KEY. The menu does not read the private Code profile,
installed app preferences, or infer keys for other apps not configured here.

The checker now rejects absent or stale literal declarations and missing,
duplicate or invalid index entries. Mutation tests remove Neovim options and
plugin keys, IdeaVim, VSCodeVim, Fedora Bash and an index entry. The global
search test checks available categories without running commands. This is
a coverage check, not a proof that every action works or a description is
automatically correct.

External application defaults are separate: [Ghostty keybindings](https://ghostty.org/docs/config/keybind),
[config reload](https://ghostty.org/docs/config), [Ghostty 1.3 search](https://ghostty.org/docs/install/release-notes/1-3-0),
[Ghostty 1.4 prompt navigation](https://ghostty.org/docs/install/release-notes/1-4-0),
[ChatGPT Dot panel](https://learn.chatgpt.com/docs/dots/channels) and
[Claude Duet for Mac](https://support.claude.com/en/articles/18942477-install-and-use-claude-duet-for-mac).
Raycast remains the local Cmd+D default until the separate TenDesks trial.
No runtime configs, keybindings, packages, or live Mac settings changed here.

Final Linux suite with Bats 1.12, tmux 3.5a, Lua 5.4 and the workspace tools:
119 passed, 30 failed before assertions because of the same cloud socket
restriction, 2 skipped (root-only and Neovim 0.11). All seven focused catalog
and menu cases passed; the four new tests passed in the full suite.
Physical keyboard and GUI checks remain open.

## Mac verification

On 2026-12-29 the Apple Silicon Mac ran macOS 27.3.1, tmux 3.8a, zsh 5.9.3,
fzf 0.77.0, Ghostty 1.4.0 and Neovim 0.13.0. Tests used a separate worktree,
temporary homes and private tmux sockets. The live checkout stayed on main.

| Check | Result |
|---|---|
| `tests/run.sh --print-output-on-failure` | Before the fix, 133 passed. After adding the regression test, 134 passed, 0 failed and 18 skipped. |
| Skips | 17 Linux installer tests require Linux. The Mac lacked luac. LuaJIT separately compiled all 11 tracked Lua config and test files. |
| Interactive zsh | With a copy of the installed vi-mode plugin, Ctrl+R originally opened plain history search. The plugin's local `commands` array hid zsh's command table. The hook now uses `command -v fzf`. The regression test failed before the change and passed after it. |
| History and editing | Ctrl+R recalled the selected command on Enter and ran it on a second Enter. Ctrl+F, Ctrl+Y, Ctrl+T and Alt+C had their expected bindings. `vim` resolved to `nvim` and `v` was absent. |
| Projects and sessions | Real tmux clients exercised Ctrl+F, P f, P d with one, two and six sessions, P Tab, P s/m, P n/p, deletion confirmation and cancellation. A clean Neovim draft survived two P Tab switches, P D and reattachment. ZZ saved the expected text. |
| Menu | P / and P ? opened the guide. All seven Mac categories (266 rows) and tmux live opened. Global search, literal j/k input and `ff --keys rename` worked. The five Linux categories also opened using the Linux profile selector on macOS. |
| Neovim | A headless startup with copied plugins and downloads disabled found no missing active plugin directories. Sampled mappings included Ctrl+F, save, Harpoon, Telescope, diagnostics, terminal and debugger keys. Swap and persistent undo were enabled. The recovery test preserved the original file. |
| Ghostty | The CLI validated the branch config and reported both close confirmation and last-window quit enabled. Checked the listed default keys. |
| Setup | The live read-only check found 15 matching links and satisfied Brewfile dependencies. The installer and Brewfile match main. A temporary home with the branch links passed a preview and full rerun with package commands stubbed. All 15 links stayed in place. No package, pin, clone or plugin installation was requested. |

Physical shortcuts, input-source conflicts, window closing, Finder and clipboard
delivery still need a GUI trial. Automated tests recorded the arguments to the
Finder and clipboard helpers. Language-specific editor actions require their
plugins and servers. No clean-machine install or live setup rerun was performed.

## Mac trial

Fetch the review branch and create a detached worktree separately from the
live checkout, then run `tests/run.sh --print-output-on-failure`. Use the
temporary HOME/private server procedure in [HANDOFF.md](HANDOFF.md); the
worktree should be on this review branch. In disposable sessions, check:

1. P x then n keeps a session; P x then y removes only the named disposable
   session. P d presents one, two and six open sessions; x then n cancels, x
   then y deletes only the chosen session. / searches sessions, not folders.
2. P D detaches; reattach and confirm jobs are still there. P Tab switches
   between two projects in both directions. P m remains the session tree.
3. P / and P ? open the same menu; j/k moves, Enter opens a category,
   Esc returns, / searches everything. A search containing j and k stays
   literal. Try the live tmux category and `ff --keys rename`.
4. Ctrl+F still searches projects; type x in the search and confirm it is
   text. In a fresh zsh, vim and nvim behave as before; v is not defined.

Stop if anything fails. Do not apply changes to the live Mac, merge, or start
CI until the owner approves. Until merged, deleting the isolated worktree
after saving its changes is enough to abandon the trial. To undo a later
integration, revert the recorded merge commit rather than resetting main.
