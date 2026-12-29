# Shortcut menu verification

Branch `feat/shortcut-menu` starts at the combined terminal branch
`feat/terminal-workflow` (`920fe03`). Nothing is merged or applied to the Mac.

## What changes

P means press Ctrl+Space, release, then the next key.

| Action | Before | Review branch |
|---|---|---|
| Switch to the last project | P Tab | P Tab (unchanged) |
| Open the tmux tree | P s / P m | P s / P m (unchanged) |
| Open all projects | Ctrl+F / P f | Ctrl+F / P f (unchanged) |
| Open only running sessions | No separate picker | P d; x confirms deletion |
| Detach this client | P d | P D |
| Confirm closing current session | P X | P x |
| Shortcut guide | P K | P / and P ? |
| Start Neovim | v, vim, nvim | vim, nvim |

The project picker still accepts text, and Shift+X still confirms deletion
there. The sessions-only picker does not scan folders; non-navigation letters
are ignored. A narrow terminal falls back to session name search.
The guide reads a small index and one text file per tool; its selections are
never executed. It deliberately ignores unrelated fzf options and includes the
live tmux prefix bindings when attached. The shared catalog can be read by a
future launcher, but no launcher behavior was changed here.

## Verification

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
Neither native macOS checks nor hosted CI were started. The full suite on
your Mac and the true keyboard checks below remain required.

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
