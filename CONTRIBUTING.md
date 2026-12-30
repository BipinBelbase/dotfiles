# Changing the dotfiles

Work in a separate clone on a branch for one change. On the maintained Mac,
switching branches in `~/dotfiles` can change what a running app reads through
its symlinks. Read the [live Mac precautions](AGENTS.md) before touching it.

## Where a change belongs

| Change | Source | Check |
| --- | --- | --- |
| App settings | [stow](stow/) under the app name, or its `linux-` variant where present. Neovim is shared. | [Config checks](tests/static.bats) and the actual app |
| Package list | [Brewfile](packages/Brewfile) or [Linux lists](packages/linux/) | [Package tests](tests/apps.bats) and static checks |
| Link, backup or install step | [Link inventory](packages/links.txt), [Mac](install_mac.sh) or [Linux](install_linux.sh). [install.sh](install.sh) selects the OS. | [Mac](tests/install_mac.bats), [Linux](tests/install_linux.bats) and [dispatch](tests/install.bats) |
| Command or shortcut | Change the source and update the affected guide in the [README index](README.md#start-here). | [Script tests](tests/scripts.bats) and the shortcut itself |

Keep machine-specific settings outside Git. Review staged files for private
paths, identities, tokens and raw logs, including screenshots and exports.
Leave the archive alone.

## Check the change

From the repo root, use the [test runner](tests/run.sh) for both a focused
case and the full suite. For example, when changing link creation, run

```sh
tests/run.sh --filter 'is idempotent'
tests/run.sh
git diff --cached
git diff --check origin/main...HEAD
git diff origin/main...HEAD
```

The last two commands cover committed work against the fetched base. Check
`git status --short` for anything left out. For a bug, reproduce it with a
failing test first. Check the number of matches when filtering by test name.

For setup changes, preview with `./install.sh --dry-run` on the target OS.
Only run `./install.sh` for an intended install. Follow the
[Mac recovery guide](INSTALL_MAC.md) or [Linux guide](docs/PLANNING_FOR_LINUX.md)
for prerequisites and backups. On a configured machine use
`./install_mac.sh --check` or `./install_linux.sh --check`. For Mac Space
problems start with `~/.config/yabai/wm-doctor.sh report` and the
[runbook](docs/YABAI_TROUBLESHOOTING.md). A healthy service still needs
a real shortcut check.

## Leave work someone can finish

State the expected result in the issue or branch description. If interrupted,
leave the branch and commit, OS, commands and outcomes (including skips),
and the next unverified action there. Keep the issue open while a required
machine check is outstanding. After review and integration, link the fix and
its verification in the issue. Update the [roadmap](docs/ROADMAP.md) only
when the status of a planned item changes.
