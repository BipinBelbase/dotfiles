# One candidate, one Mac review

The integration branch combines the project picker (including TenDesks),
Ghostty/tmux lifecycle and contributor documentation. The earlier native
launcher and search polish are already ancestors of the picker. The previous
terminal and shortcut guide are in main. Keep the old branches intact until
the tested integration is accepted.

## Coverage: what is included, what is not

The branch review checked ancestry against all five work branches, not just
their names. Each tip below is an ancestor of this candidate; the terminal
and shortcut-menu work already exists in main.

| Original work | Tip | Where to check behavior |
| --- | --- | --- |
| Native launcher | `e932459` | [Design](launcher/DESIGN.md), [Mac trial](launcher/MAC_CHECK.md) |
| Search and launcher polish | `358502f` | [Picker design](config-reference/tmux/PICKER_DESIGN.md), [launcher guide](launcher/README.md) |
| Picker workflow | `5a3ccd4` | [Field guide](config-reference/tmux/REFERENCE.md), [on-demand shortcuts](config-reference/tmux/PREFIX_HINTS.md) |
| Ghostty/tmux lifecycle | `4073710` | [Lifecycle checks](config-reference/tmux/REFERENCE.md#mac-lifecycle-verification-before-merging) |
| Engineering review | `e605b3c` | [Contributor guide](../CONTRIBUTING.md), [review](ENGINEERING_REVIEW.md) |

The integrated release candidate includes all the above work. Inclusion
is not proof that every behavior passes on the physical Mac.

- Project workflow: retain fzf, zoxide and find; open sessions first on an
  empty search; matching relevance, Git-root and history tie-breaking;
  pins-only mode, pin/unpin, scoped file search and safe Neovim opening.
- Terminal workflow: existing keymaps, previous project, session-only
  picker, both shortcut-guide keys, original status bar, save/recover,
  and deliberate detach/close behavior.
- TenDesks: ten desktop tiles, real icons, search/navigation, optional local
  questions, and a missing-yabai fallback. The real GUI, global hotkey and
  window focusing are Mac checks, not Linux test results.

The broader [cross-platform roadmap](ROADMAP.md) remains a separate
maintenance queue. This candidate does **not** complete D01–D05, certify
all Linux distributions, add Windows support, add a root license, or
implement automatic repair or installer resume. Keep the unfinished items
visible. The immediate priority is accepting this release on the Mac,
not expanding it indefinitely before testing.

## 1. Identify the exact revision

Use a separate checkout. Never switch the live symlinked checkout just to
test an experiment. From a plain shell outside tmux:

```sh
cd ~/dotfiles
git status -sb
git remote get-url origin
git fetch origin
review=$(mktemp -d /tmp/dotfiles-review.XXXXXX)
git worktree add --detach "$review" origin/herbie/integration
cd "$review"
git rev-parse HEAD
git diff --check origin/main...HEAD
git diff --stat origin/main...HEAD
tests/run.sh --print-output-on-failure
```

Stop on unexpected changes, failures or missing tools. Record the commit
and each failed or skipped test. CI or a Linux run cannot establish actual
AppKit, Ghostty, skhd or yabai behavior.

## 2. Try ordinary work without touching the real sessions

A detached worktree isolates tracked files only. It shares the account,
GUI apps, permissions and default tmux socket. Changing HOME alone does
not isolate the default server. Use a separate test account for GUI work.
Inside the trial pane run `tmux display -p '#{socket_path} #S'` and
confirm the socket is the lab's `$lab/server` and the session is `trial`.
From the outer shell always address that server with `tmux -S "$lab/server"`.
Stop if the socket differs or if a helper uses the live server.

- [Isolated terminal setup](config-reference/tmux/HANDOFF.md#7-commands):
  use the temporary HOME and private socket; if already in the detached
  worktree, skip the duplicate worktree setup.
- [Picker checklist](config-reference/tmux/PICKER_DESIGN.md#test-in-this-order-not-on-the-live-configuration):
  search, pin, file mode, previous project, session-only mode and both
  shortcut-guide keys. Verify that an unsaved editor buffer survives.
- [Lifecycle checklist](config-reference/tmux/REFERENCE.md#mac-lifecycle-verification-before-merging):
  do not use your personal tmux server for kill tests. The GUI check needs
  a disposable Ghostty setup with the candidate login profile and private
  tmux server. If isolation cannot be confirmed, stop and mark it untested.
- [TenDesks trial](launcher/MAC_CHECK.md): first run
  `tools/launcher/install.sh --check`, which builds without installing.
  Installing or changing a global key is a separate explicit decision.
  Keep Raycast and Cmd+D as they are until the owner approves the trial.

## 3. Review once, then decide

The final diff should preserve the existing Mac shortcuts, app routing and
ordinary status line. No global setting changes are necessary for the
isolated tests. Examine all changes against the latest main. If main or the
candidate changed since testing, retest the resulting tree.

After actual Mac verification and explicit approval, merge the single
candidate into main from a clean, separate checkout, keep the merge commit
ID, and run the complete suite again before publishing. Leave the current
live installation alone until the owner approves updating it. Keep the
old branches until the new setup works; then verify ancestry before
deleting any branch. Never delete a branch containing unmerged work.

Review [the installer precautions](../INSTALL_MAC.md) before applying
changes. If a merged change needs rollback, inspect its exact merge commit
and first parent before reverting that merge in a new review checkout.
Git history cannot restore an unsaved buffer or stopped process.

## Cloud integration evidence · 30 December 2026

Merged picker tip `5a3ccd4` with lifecycle `4073710` and engineering
review `e605b3c` without conflicts. Native launcher `e932459` and polish
`358502f` were already contained in the picker. No changes to main or
the live Mac.

The first complete combined Linux run: 146 passed, 30 failed at private
Unix-socket startup (Operation not permitted), eight skipped. It also
left a Neovim log and Python bytecode in the disposable checkout. A new
regression test failed when the inherited ZDOTDIR pointed outside the
sandbox. Fixed the test harness to isolate inherited editor and XDG
paths, put Neovim logs in the disposable lab, and prevent bytecode in
the checkout. Added the launcher installer to existing static shell
checks and tested relative links in the current handoff documents.
No production shortcut or installer behavior changed by these fixes.

The repeat full suite: **149 passed, 30 socket-blocked failures, eight
skips (187 total)**. All 30 failure logs report the same sandbox socket
denial; this is not a passing test. No other failures and no untracked
test artifacts at suite exit. The three new focused tests passed again
after the documentation update. Environment: Linux 6.18.64 x86_64,
Bats 1.12.0, zsh 5.9, tmux 3.5a, fzf 0.60 (devel), Neovim 0.10.4.
Swift/AppKit, live Mac shortcuts and GUI lifecycle were not measured.
The two Neovim 0.11 cases and the root-only case also remain unverified
in this environment. Run the complete suite and manual trials on the Mac
before accepting this candidate.

### 10:20 review: prevent malformed project rows

A directory name containing a newline could split the folder scan into two
picker rows, including a suffix matching a real directory outside HOME.
The new test reproduced this before the fix. Both platform scripts now
prune directories with control characters before emitting any descendants;
history rows containing visible control characters are filtered as well.
No dependencies, shortcuts, ordinary filenames or pin order changed.
Zoxide's history is still line-delimited; this check does not establish
how zoxide stores names containing newlines.

14 focused cases passed (including the real fzf terminal test); the full
Linux suite then reported **150 passed, 30 socket-blocked failures, eight
skips (188 total)**. No other failures or generated artifacts. The new
test passed separately after the documentation/locale adjustment.
Five warm alternating scans of 20,101 synthetic rows on the same Linux
computer, with fzf replaced by a full-list consumer, took median 254 ms
before and 311 ms after. The extra 57 ms is the measured tradeoff for
pruning unsafe names in that fixture, not a Mac or first-input result.
All old work branches remain ancestors; Mac verification is still needed.

### Dedicated cloud review: Git scope and literal tmux arguments

Two file-mode failures were reproduced with actual temporary Git
repositories. A foreign `GIT_DIR`, `GIT_WORK_TREE` or index redirected
the selected project's discovery; a configured `core.worktree` could
also point outside the selected directory. The fixes clear Git's local
environment variables in a subprocess and reject a resolved Git root
that is not an ancestor of the selected physical path. The linked Git
worktree regression test verifies legitimate worktrees still work.

The tmux review found that direct argv is not sufficient for every
argument: `new-session -s` and `-c` are interpreted as tmux formats.
The picker now escapes literal hashes when creating sessions, including
from file mode, and refuses a trailing semicolon in a folder to be
opened in tmux. A plain directory-change request using `--print` still
returns the actual path. Tests capture literal argv in both outside and
inside tmux paths without invoking a real user's tmux server.

Sources: [Git hook environment](https://git-scm.com/docs/githooks.html),
[Git rev-parse](https://git-scm.com/docs/git-rev-parse),
[tmux parsing and formats](https://man.openbsd.org/tmux.1),
[tmux 3.5a new-session implementation](https://github.com/tmux/tmux/blob/3.5a/cmd-new-session.c)
and [pane spawning](https://github.com/tmux/tmux/blob/3.5a/spawn.c).

The four failing boundary tests were reproduced before the fixes; all
five new tests passed after (including the linked worktree control).
The prior Git-only full suite had 153 passing tests, 30 socket-blocked
failures and eight skips. See the final suite result below for the
combined change. The real tmux socket and final Mac GUI are still
unverified here.

Combined full Linux suite: **155 passed, 30 socket-blocked failures, eight
skipped (193 total)**. No other failures, no untracked test artifacts,
and both sessionizer copies remain byte-identical. No new dependencies,
new shortcuts, settings changes or installation were needed.

### Final coverage audit: state directory and roadmap

A fresh clone verified all five branch tips and main are ancestors. A
disposable pin store whose application directory pointed to an unrelated
folder allowed pinning to modify the unrelated file. The regression test
failed before the fix; both platform scripts now refuse that direct link
on read and write, without refusing an explicitly configured linked XDG
state root. The control test covers that supported configuration. This is
a guard against stale or misconfigured links, not protection from a
concurrent adversary with access to the same account.

Eight focused checks passed, including real fzf control keys and expanded
documentation link coverage. A separate Markdown heading-anchor check
found no missing local anchors in the thirteen current guides. The full
Linux suite reported **157 passed, 30 socket-blocked failures, eight
skipped (195 total)**, with no other failures or generated artifacts.
The roadmap now distinguishes the release candidate from outstanding
installer and cross-platform work. No new keys, dependencies, CI run,
main merge, or live installation.
