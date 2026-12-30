# Installer branch review · 30 December 2026

Review `herbie/installer-roadmap` separately from the
[integration candidate](INTEGRATION_CHECK.md) at `50a84ac`. No live rollout,
merge, package changes, service changes or license decision. The terminal,
TenDesks, app settings and archive are unchanged.

## Inspect first

Run `./install.sh --doctor` from the checkout you expect the links to point
into. A second clone will report links into the first as wrong. Requires an
already working Python 3.8+ on PATH. Exit 0 means all managed paths resolve
to the expected sources and all [core commands](../packages/core.txt) are
executable on PATH. Exit 1 signals findings or an error. Optional commands
are informational, including GUI commands that may lack a shell launcher.
All managed links count, even for optional apps. The doctor prints expected
sources, never reads personal config contents, and does not run package
managers, installers or the programs it checks. Relative symlinks can pass
even where a legacy installer expects an exact absolute target. Check
versions, plugins, permissions and app behavior separately.

The [inventory](../packages/links.txt) gives platform, HOME-relative target
and checkout-relative source. Arch uses Code - OSS in place of Code. Check
the doctor row for every destination before the behavior test below.

| App and source under stow | Destination under HOME | Behavior test | Restore |
| --- | --- | --- | --- |
| zsh or linux-zsh, shared zsh theme and apps | .zshrc, .p10k.zsh, .local/bin/apps and Mac .zprofile | Open a login shell and check prompt | A per path |
| bash or fedora-bash | .bashrc | Open interactive Bash | A |
| tmux or linux-tmux | .tmux.conf and .local/bin helpers in inventory | Try picker, clipboard and detach in a disposable session | A per path |
| nvim | .config/nvim | Open a scratch buffer and quit | A |
| ideavim | .ideavimrc | Check a mapping in a scratch editor | A or B for trial |
| ghostty or linux-ghostty | .config/ghostty on Mac, .config/ghostty/config on Linux | Open a fresh window | A |
| vscode | Library/Application Support/Code/User on Mac or .config/Code/User on Linux, individual files only | Check a binding | A per file |
| skhd | .config/skhd and .skhdrc on Mac | Owner-approved Cmd+number | A per path |
| yabai | .config/yabai and .yabairc on Mac | Verify actual Space and move-and-follow | A per path |

**A · Existing installers.** Stop the affected app. Inspect the original
sibling backup (`.bak.TIMESTAMP` on Mac or `.dotfiles-backup-TIMESTAMP`
on Linux, possibly numbered). Verify its contents and the current link with
`ls -ld` and `readlink`. Move only the confirmed installer link to an unused
holding name. Move the verified backup back only if the destination is
absent, including no dangling link. If there was no original, leave it
absent. Preserve newer work separately. For config edits restore just the
reviewed setting from the last known-good revision. Recheck the app.
See [Mac recovery](../INSTALL_MAC.md) and [Linux notes](PLANNING_FOR_LINUX.md).

**B · IdeaVim trial only.** In a disposable home, close editors and use
one stable checkout. Review the output of `./install.sh --ideavim plan`
before `./install.sh --ideavim apply`. Apply reevaluates current files.
Only an absent destination, regular file or already correct absolute link
is accepted. An existing correct link without a checkpoint needs no restore.
This is separate from normal installs. Never mix the two during recovery.

The trial locks HOME cooperatively, records intent under
`~/.dotfiles-ideavim/plan.json` and preserves the original by hard link at
`~/.dotfiles-ideavim/original` before unlinking the old name. Requires
local filesystem locking and hard links. Avoid concurrent edits. A healthy
repeat verifies the result without writing. After interruption inspect
both names and the plan. Choose **one** of the following.

- `./install.sh --ideavim resume` rechecks the checkpoint and finishes the link.
- `./install.sh --ideavim restore` returns the original or removes the trial
  link for a previously empty home. After verification the original is back
  at its old name. The plan remains, so resume can reapply it.

Changed source or destination, inconsistent state or a partial record
requires manual review. Keep the checkpoint and any original intact.
A partial record before backup can be set aside only after verifying the
untouched original. There is no automatic recovery for power loss, other
modules, packages or services. Next test interruption for each additional
link type, especially directories, before extending the trial.

## Evidence and next checks

| System | Evidence for this branch | Still required |
| --- | --- | --- |
| Apple Silicon macOS | Zsh installer fixtures on Linux | Real doctor comparison, clean install, GUI and rollback |
| Debian 13.7 x86_64 cloud | Unprivileged throwaway homes, stubbed installation and failure injection | Fresh Debian stable system with actual packages |
| Ubuntu, Fedora, Arch | Simulated OS identity and stubbed package calls, two passes each | Ubuntu LTS first, Fedora and dated Arch snapshot on clean systems |
| Native Windows | Unsupported | No adapter planned for this trial |

For each clean VM record release, architecture and provider versions. Use
a normal account. Review the preview, test actual install and app startup,
capture rerun effects, then exercise conflicts and interrupted recovery in
a fresh home. The full installer can repeat package operations. No clean
system was provisioned here. The cloud lacks Docker, Podman and a prepared
guest image. The [historical Fedora test](PLANNING_FOR_LINUX.md) predates
this branch. Core provider tests check declared Brewfile and distro entries
including the Debian Neovim upstream path. Availability remains unverified.

On Mac obtain approval first. Record the active revision, dirty paths and
expected links. Keep the live checkout unchanged. Use a separate test
account with its own ~/dotfiles for the candidate. Compare the doctor
with actual links. Verify shell, Neovim, tmux, Ghostty, TenDesks and
Space shortcuts using the [Mac checklist](INTEGRATION_CHECK.md). Stop on
regression, use A or B above and return to the known-good checkout.
Retain upstream notices. A root license requires separate owner approval.

## Reproduction record

Run `tests/run.sh --filter 'doctor|ideavim|core commands|family fixtures'`
and `tests/run.sh`. On 30 December, the detached integration baseline
had 157 passes, 30 failures and 8 skips out of 195. The installer code at
`225a41b` with this documentation check had 165 passes, 30 failures and
8 skips out of 203. All eight added cases passed. Every failing name
matched the baseline and each trace contained Operation not permitted
on private tmux sockets. Repeat on a socket-capable runner. Skips cover
two socket cases, two Neovim 0.11 cases (cloud has 0.10.4), root refusal
under a normal user, Swift and two AppKit tests.

A separate chmod 555 fixture with spaces in HOME returned 1 from
`./install.sh --doctor`. Paths, symlink text and modification timestamps
were unchanged. Two exact lines from the report follow.

```text
OK ~/.config/nvim -> stow/nvim/.config/nvim
BROKEN ~/.ideavimrc -> stow/ideavim/.ideavimrc
```

The recovery tests injected failures before backup, between unlink and
link, and before link verification. They also checked lock contention,
modified backups, unrelated links, newer destinations and empty-home
rollback. These are process-level tests, with no package rollback.

## Follow-up review · 30 December

The baseline Mac table matches all 17 destinations and sources. Running
the old and new Linux mapping functions with the same paths, including
spaces, produced identical ordered output for Debian, Fedora and Arch
(15 each). Ubuntu selects Debian. Package lists and stow files have no
diff from integration.

An empty command inventory or a profile with no managed paths now fails
the doctor. The IdeaVim trial refuses an original with additional hard
links because a write through another name could change the saved file.
It permits the two expected names during an interrupted transfer. A
malformed original identity or an edited source stops recovery before
unlinking. Preserve both files and inspect the checkpoint manually.

Keep recovery limited to IdeaVim pending real filesystem checks on macOS.
The next small experiment is a disposable .p10k.zsh fixture, also a
shared regular file in HOME. Verify separate checkpoints, independent
restore and unchanged Zsh startup before adding another command. Do not
run recovery automatically from the existing installers.

After these guards, 14 focused checks passed. The full suite had 169
passes, the same 30 socket permission failures and 8 skips out of 207.
Two additional doctor runs with relative, cyclic, dangling, foreign and
absent links preserved fixture names and modification and change times.

## Pre-Mac safety check

The normal installers check the exact reviewed inventory using POSIX
`cksum` and check source existence before setup. This catches accidental
edits, including lost rows. It assumes a trusted checkout and stable
filesystem. It cannot authenticate the repository or prevent concurrent
edits. For intentional changes compare every mapping, update the checksum
in `packages/check-links.sh` and rerun the parity and preflight tests.
Fedora and Arch previews list optional candidates without querying package
metadata. Actual installs still query availability.

The integration checklist uses the integration ref. For this branch,
use `origin/herbie/installer-roadmap` instead and verify the exact SHA.
A worktree alone shares GUI and default tmux state. Use a disposable
account and private server as described in the checklist.

The four new preflight cases passed. The 211-test run had 173 passes,
30 baseline tmux socket permission failures and eight skips (two sockets,
two Neovim version checks, root refusal, Swift and two AppKit cases).
Mac results are fixtures only. No GUI or live installation was attempted.
