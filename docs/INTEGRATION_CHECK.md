# Integration record and future Mac checks

Updated 31 December 2026. The integration work is now merged into `main`.
The historical integration and installer-roadmap candidate branches have
been removed; their tested tips remain ancestors of `5c67b19`. The owner
reports the work finished. Do not try to check out the deleted branches
or repeat the merge.

## Coverage: what is included, what is not

The branch review checked ancestry against all five original work branches.
The following were included in the integration candidate, not five new
branches to test:

| Original work | Tip | Where to check behavior |
| --- | --- | --- |
| Native launcher | `e932459` | [Design](launcher/DESIGN.md), [Mac trial](launcher/MAC_CHECK.md) |
| Search and launcher polish | `358502f` | [Picker design](config-reference/tmux/PICKER_DESIGN.md), [launcher guide](launcher/README.md) |
| Picker workflow | `5a3ccd4` | [Field guide](config-reference/tmux/REFERENCE.md), [on-demand shortcuts](config-reference/tmux/PREFIX_HINTS.md) |
| Ghostty/tmux lifecycle | `4073710` | [Lifecycle checks](config-reference/tmux/REFERENCE.md#mac-lifecycle-verification-before-merging) |
| Engineering review | `e605b3c` | [Contributor guide](../CONTRIBUTING.md), [review](ENGINEERING_REVIEW.md) |

The integrated workflow includes the fzf-based project picker, pins and file
mode, read-only shortcuts, tmux/Neovim recovery and TenDesks. The final
merged state also adds Shift+X confirmed card closure and retires five
shell shortcuts. Cmd+D is mapped to TenDesks and Raycast is removed from
the maintained Brewfile. See the [current handoff](config-reference/tmux/HANDOFF.md)
for operating instructions.

Mac candidate test results, as reported by the owner's Mac Codex:

| Tested candidate | Commit | Passed | Failed | Skipped |
| --- | --- | ---: | ---: | ---: |
| Integration | `141933d` | 178 | 0 | 18 |
| Installer roadmap | `cf8ac2d` | 191 | 0 | 21 |

These are candidate results, not fresh tests of the final merged revision.
The source review verified ancestry and current files. The latest live
Mac GUI and later runtime changes have not been independently verified.
See the [installer evidence](INSTALLER_REVIEW.md) and [roadmap](ROADMAP.md)
for actual cross-platform scope. No clean install on every supported
distribution or native Windows support is implied.

## 1. Identify the exact revision

Only run this when you need to investigate an actual problem or validate
a future change. Use a separate checkout; never switch the live symlinked
checkout for an experiment. From a plain shell outside tmux:

```sh
cd ~/dotfiles
git status -sb
git remote get-url origin
git fetch origin
review=$(mktemp -d /tmp/dotfiles-review.XXXXXX)
git worktree add --detach "$review" origin/main
cd "$review"
git rev-parse HEAD
git diff --check
tests/run.sh --print-output-on-failure
```

Stop on unexpected changes, failures or missing tools. Record the exact
commit and failed/skipped tests. CI or Linux cannot prove physical Mac
keyboard input, AppKit, Ghostty, skhd or yabai behavior.

## 2. Try ordinary work without touching the real sessions

A detached worktree isolates tracked files only. It shares the account, GUI,
permissions and default tmux socket. Changing HOME alone does not isolate
that socket. Use a separate test account for GUI work; confirm that the
trial pane's `tmux display -p '#{socket_path} #S'` shows the disposable
`$lab/server` and session `trial`. From outside that pane always use
`tmux -S "$lab/server"`. Stop if any helper points at live sessions.

- [Isolated terminal setup](config-reference/tmux/HANDOFF.md#7-commands):
  temporary HOME and private socket. Skip duplicate worktree setup.
- [Picker checklist](config-reference/tmux/PICKER_DESIGN.md#test-in-this-order-not-on-the-live-configuration):
  search, pins, file mode, session-only view, both shortcut-guide keys and
  unsaved editor buffers. Also test Shift+X cancellation and confirmation
  against disposable sessions only.
- [Lifecycle checklist](config-reference/tmux/REFERENCE.md#mac-lifecycle-verification-before-merging):
  do not run kill tests against personal work.
- [TenDesks trial](launcher/MAC_CHECK.md): `tools/launcher/install.sh --check`
  builds without installing. Do not modify global shortcuts, install tools
  or restart real services merely to verify a change.

## 3. Review once, then decide

For future changes preserve the current shortcuts, real app routing and
ordinary status line. Compare against the exact base commit. Verify in an
isolated checkout before applying any runtime change to main; no need to
reintegrate the retired candidates. Keep a branch only when work genuinely
needs review, and verify ancestry before deletion.

Read the [installer precautions](../INSTALL_MAC.md) before applying a new
installation or recovery. Review exact commit and parent before rolling
back a merge. Git cannot restore an unsaved buffer or a killed job.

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
