# Contributor workflow review · base 8330454

[CONTRIBUTING.md](../CONTRIBUTING.md) maps changes to their sources and tests.
[AGENTS.md](../AGENTS.md) points there and distinguishes a review clone from
the live Mac. This report is the third file. No installer, settings, tests
or dependencies changed.

## Decisions

- [Holman's topic layout](https://github.com/holman/dotfiles/blob/master/README.md)
  makes app ownership easy to find. Map the existing app directories and
  retain explicit installer mappings to avoid automatic script execution.
- [Mathias Bynens' local overrides](https://github.com/mathiasbynens/dotfiles/blob/main/README.md)
  keep personal details out of Git. Keep the existing local directory.
  Another sourced shell file would add startup behavior.
- [chezmoi's review before apply](https://www.chezmoi.io/user-guide/daily-operations/)
  fits installer previews. Linked config edits can take effect immediately,
  so review those in another clone. No manager migration is needed.
- [Bats filtering](https://bats-core.readthedocs.io/en/stable/usage.html)
  already works through the runner. A Makefile would repeat that interface.
  Keep unfinished checks with the issue instead of maintaining a session log.

## Linux evidence

Debian 13, before and after, via `tests/run.sh` with existing workspace
tools: 95 passed, 1 failed, 1 skipped. Test 92 could not start the isolated
tmux server (socket operation not permitted), before either config loaded.
Test 45 requires running as root. The initial baseline with only Bats added
to PATH passed 79 and skipped 18 (13 Expect, Lua, luac, ShellCheck, tmux
and root). Both idempotence tests passed. With an empty temporary HOME,
`./install.sh --dry-run` exited 0 and `./install_linux.sh --check` exited 1
as expected for missing links. No installation or live desktop test.

## Mac handoff

This report records the original documentation-only review. Those changes
are now included in the single integration candidate with the terminal
and launcher work. Use [the current verification checklist](INTEGRATION_CHECK.md)
rather than merging its historical branches again.
