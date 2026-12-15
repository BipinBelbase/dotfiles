# Dotfiles roadmap

Status: proposed. This file describes what to build next, not what the
installer already does. Start with the first unchecked item whose prerequisites
are met. Read [AGENTS.md](../AGENTS.md) before changing any code.

## What stays the same

Run one entry point, `./install.sh`. It already dispatches to a Mac installer
or a Linux installer. Keep those adapters separate. The existing Apple Silicon
Mac workflow is the reference: preserve its symlink destinations, app behavior,
keybindings, and desktop tools. Do not migrate to another dotfile manager or
rewrite both installers. Keep the legacy archive untouched.

Use the same **core tools and everyday behaviors** on macOS, Arch, Fedora,
Ubuntu, and Debian: Git, Zsh, tmux, fzf, and Neovim with the shared config.
Keep curl as a bootstrap dependency where needed. A tool has one name in the
core profile; each adapter says how to provide it. For example, the target is
a compatible `nvim` command, not an identical package name, version string,
or installation path. Existing package choices stay unchanged until a
specific change has been reviewed and tested. A tool without a verified
provider blocks the required core or is explicitly marked optional; never
silently substitute it.

Keep GUI apps and personal extras out of the shared core. Ghostty, VS Code,
fonts, language toolchains and add-ons can be opt-in profiles with explicit
availability. Yabai, skhd and Raycast stay Mac-only. Linux can preserve its
own clipboard/opener and file locations without copying Mac commands.
Windows: **planned, not supported yet**. No Windows code or failing matrix
job until there's a specific workflow and a machine to test it on.

## One place to make a change

Keep application config in `stow/<app>`. Share a file when its behavior
is genuinely the same. If it differs, prefer a small documented OS override.
Keep platform package maps as the adapters, not as independent definitions of
what “core” means. Start by extracting the core contract and its tool names
into one readable, checked inventory. Keep link mappings with the existing
installers until parity tests exist, then move one module at a time. Do not
introduce a second permanent mapping or a new parser unless it removes real
duplication.

Example: change a Neovim keybinding in the shared file once. Existing links
already point there, so the next editor session on each machine uses the
reviewed change after Git updates that checkout; there is no reinstall.
CI verifies the same intended behavior on both families. A shell-only Mac
change still runs the shared checks plus the Mac-specific ones. GitHub cannot
update machines that have not fetched, and CI must never push edits to HOME.
Prefer one short, reviewed sync and a check over unattended upgrades.

## Protect the live Mac

**Automate detection, not repair.** The Mac's live links point into the active
checkout. Changing a tracked config there can change what the next terminal
or editor launch reads, even if nobody runs the installer. Never auto-pull
into that checkout. CI can test and report on GitHub; it must not apply changes
to the Mac. A local checker can report drift, but it must not fix drift.

1. **Capture a baseline without changing anything.** Record the current Git
   revision and whether the working tree is dirty; inspect only the expected
   managed links and necessary tool paths. Record real shell, tmux, Neovim, and
   Ghostty behavior separately. For Mac desktop work, keep the established
   Cmd+number / skhd / yabai workflow as a manual check, not a command to
   rerun from CI. Do not collect secrets, personal Git settings, or a full
   environment dump.
2. **Test a candidate outside the active checkout.** Use a separate checkout
   and disposable HOME and XDG paths. A worktree alone is not isolation.
   Run syntax checks and fixture-based installer tests first; use stubbed
   package managers and downloads. For any later startup checks, use test
   sessions or sockets rather than the live tmux server or desktop daemons.
   No services, sudo, install scripts, or system settings need to change
   for this gate.
3. **Fail the review, not the workstation.** CI should flag missing config
   sources, broken or wrong symlinks, a destructive second run, and failed
   syntax or startup checks where supported. A report should name the module,
   expected result, actual result, and one safe next step, plus checks it
   did not run. Example: “tmux: link resolves outside the checkout; inspect
   the destination before replacing it.” Report findings in the PR. Do not
   create public issues from private logs or guess that an unchecked Mac
   shortcut works.
4. **Apply only after approval.** Show the exact files and effects before
   touching the live checkout. Preserve local edits and verify any needed
   backup before writing. Start with one reviewed module; do not run a full
   installer, relink unrelated apps, upgrade packages or plugins, restart
   services, change the login shell, or alter Mac permissions as a side
   effect. Keep the last known-good revision and original path handy.
5. **Stop on the first live regression.** Don't roll forward blindly. Show
   what changed and how to restore only the affected config from the
   known-good revision or verified backup. Never hard-reset unrelated
   work or overwrite a newer local edit. Recheck the affected behavior
   before proposing another change.

D01 starts with a read-only checker run on demand and CI fixtures that prove
it never invokes installers or auto-repairs. No background job on the Mac
is part of D01. If opted in later, local monitoring should report a change
once, not repeatedly alert about an unchanged issue.

## Installer contract

These are target behaviors, not new flags to run today.

| Operation | Allow | Never |
| --- | --- | --- |
| Check | Read the checkout, expected links and existing tools; report missing, mismatched and broken states. | Downloads, package-manager cache refresh, writes, or launching your live apps. |
| Preview | Describe required changes, conflicts, optional skips and backup intent before the first write. | Mutate files, refresh package metadata, install tools or change services. |
| Apply | Do the approved operations. Recheck a healthy result before skipping it; a healthy rerun is a no-op. | Overwrite unrelated or newer files, quietly upgrade packages, or modify login shell/services/permissions without explicit scope. |
| Resume | Recheck completed operations and retry from the first incomplete safe operation. | Trust a progress percentage, repeat a destructive step, overwrite a backup, or continue with stale checkpoint assumptions. |

For a failure, show the action ID, expected result, actual error, exit code,
whether an original file was backed up, and one safe next action. Required
failure stops dependent steps and returns nonzero; optional failures remain
visible. Record only safe diagnostics by default. Do not log full environment
variables or secrets.

For staged changes, persist a local checkpoint only during apply. Bind it
to the target, platform and plan revision; take one lock to avoid concurrent
runs. Record the backup intent before moving a file. Mark a step done only
after verifying its result. If interrupted after backup but before linking,
show the saved original and offer a guarded restore or retry, not an
overwrite. If plan or file state changed, re-plan. Do not attempt automatic
OS-package rollback. Keep the existing Mac manual stage resume unchanged
until this behavior is covered by interruption tests.

## Work queue

- [ ] **D01: Read-only doctor.** Review the existing prototype before adding
  it. Check destination type, resolved source, missing/broken/wrong symlinks,
  required commands, and optional modules. Distinguish present executable
  from working app. Test for no writes and no calls to tools or package
  managers. Keep existing installers unchanged. First review checkpoint:
  one correct link and one broken link in a disposable home, with exact
  output and exit status; then verify the report against the current Mac
  without making changes.
- [ ] **D02: Shared core contract.** List the core modules once; resolve each
  logical dependency through the adapter. Start with Neovim, which already
  shares its config, and retain current paths. Compare generated or resolved
  results against the original Mac and Linux mappings before diverging.
  Check that adding one core tool yields either a supported provider or a
  clear CI failure on every enabled platform.
- [ ] **D03: Plan, apply and recovery.** Start with one non-critical link,
  not the package manager. Test the original file, interruption immediately
  after backup, retry, restoration and a second no-op run. Roll the proven
  pattern out to other links before choosing how to handle packages.
- [ ] **D04: Real clean installs.** Start with one Ubuntu LTS release; then
  Debian stable, Fedora and a dated Arch snapshot. Record exact versions and
  architecture. Use an unprivileged user in disposable systems. For each
  release verify first install, config startup, no-op rerun, recovery and
  existing-home conflicts. Before changing the live Mac, verify unchanged
  paths and representative shell, editor, tmux and GUI behavior with the
  owner's approval. Do not claim native Windows support.
- [ ] **D05: Docs and license.** Update the README with only real commands:
  how to check, edit one app, and recover. Give each app one short record:
  source, destination, test, and restore. Keep an evidence-based support
  matrix rather than repeating platform claims in multiple places. Confirm
  ownership and upstream notices before proposing MIT for original work;
  preserve third-party licenses and archive provenance. Adding a license
  is a separate owner decision.

### Verification standard

Current evidence: the repo has [Mac and Ubuntu Bats CI](../.github/workflows/tests.yml)
with throwaway homes and stubbed downloads/package managers. This tests
installer decisions, not real desktop software or all distros. See the
[Mac cutover report](CUTOVER_REPORT.md) and
[Linux setup notes](PLANNING_FOR_LINUX.md) for historical machine-specific
evidence. Neither replaces a current test. Add CI jobs only when they catch
a named failure. Keep CI read-only, avoid production credentials, and make
dependency upgrades reviewable separately from config changes.

| Change | Minimum evidence |
| --- | --- |
| Docs only | Relative links resolve; instructions match the current CLI. |
| Link map or shared config | Test exact destinations, existing-file preservation, broken links and a second no-op run. Use paths with spaces. Check the app starts in isolation on applicable systems. |
| Package adapter | Stub package calls in tests. Separately verify real package availability, a clean install and a second no-op on that distro/version. |
| Mac desktop module | Verify actual behavior on a Mac, with permission. A Linux fixture or successful shell startup isn't enough. |
| Resume | Inject a failure before/after backup and link; verify old files survive and only unfinished work is retried. |

### Handoff for any contributor or coding assistant

Read the live repo status, this roadmap, the relevant app's source and the
existing tests. Pick one task. State the paths you will touch and one test
that proves the intended result. Preserve unrelated work. In the PR, record
the task ID, commit, platform/version, commands actually run, results and
skips, and the next unchecked step. Check a roadmap item only after the
implementation and its evidence are reviewed and merged. If the check
was not run, say so. Do not announce a clean install or healthy live machine
based on fixtures.

Write short docs that answer a real question. Example: “To change the editor
shortcut, edit this file; to verify it, open a fresh Neovim session and try
this key.” Explain why a rule exists where it prevents a real failure.
No generated filler, invented benchmarks, or new tool just to copy someone
else's setup.

## Upstream patterns worth keeping

- [GNU Stow](https://www.gnu.org/software/stow/manual/stow.html#Conflicts):
  find conflicts before changing links.
- [chezmoi](https://www.chezmoi.io/user-guide/command-overview/):
  make the difference between preview and apply visible.
- [yadm](https://yadm.io/) and [Dotter](https://github.com/SuperCuber/dotter):
  use explicit platform variants rather than copying entire configurations.
- [Dotbot](https://github.com/anishathalye/dotbot) and
  [Home Manager](https://github.com/nix-community/home-manager):
  separate declared intent from execution.
- [Homebrew Bundle](https://docs.brew.sh/Brew-Bundle-and-Brewfile) and
  [Bats](https://bats-core.readthedocs.io/en/stable/writing-tests.html):
  keep package inventory readable and test failure paths in fixtures.
- [OpenAI Codex CLI](https://github.com/openai/codex/blob/main/codex-rs/models-manager/prompt.md),
  [Next.js](https://github.com/vercel/next.js/blob/canary/AGENTS.md), and
  [Sentry](https://github.com/getsentry/sentry/blob/master/AGENTS.md):
  keep rules close to the work and name the check that matches the change.
