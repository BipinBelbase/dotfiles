# Zsh maintenance guide

This is the configuration for the Mac and Linux terminal, not a new shell
framework. Keep frequent commands short, but make unusual or destructive
actions explicit.

## Where to edit

- [Mac login (.zprofile)](../../stow/zsh/.zprofile): Homebrew shell environment
  and the existing guarded Ghostty/tmux login lifecycle. Do not put interactive
  aliases or key bindings here.
- [Mac interactive (.zshrc)](../../stow/zsh/.zshrc): instant prompt, paths,
  plugin loading, aliases, navigation utilities, project/tmux functions, keys,
  and Mac-only utilities, in that order. Keep related commands together.
- [Linux interactive (.zshrc)](../../stow/linux-zsh/.zshrc): equivalent shared
  behavior, Linux package/editor paths and existing guarded auto-attach.
- [Mac shortcut catalog](../../stow/zsh/shortcuts.txt) /
  [Linux shortcut catalog](../../stow/linux-zsh/shortcuts.txt): update the
  matching entry with each public shortcut change. The shortcut catalog test
  checks both directions. Prompt and platform-specific dotfiles stay separate.

The Mac profile declares 20 unique aliases and 16 functions (including the
two internal keyboard hooks): 36 definitions overall, compared with the
previous 23 aliases and 15 functions (38 definitions). Optional aliases exist only when the
tool is available. The Linux profile declares 13 aliases and six functions.
Plugin-provided commands are separate.

This organization intentionally keeps two platform profiles. No fragmented
module tree, new symlink, plugin manager, dependency or installer change.

## Daily commands

Keep using Ctrl+F to search/switch projects, Ctrl+P for pins, scoped Ctrl+T
for files, Ctrl+Space then Tab to switch between the previous two projects.
Shift+H/J/K/L still navigate cards in the project picker. Ctrl+R and ordinary
fzf searches can now accept literal uppercase J/K; arrow keys still navigate.
Ctrl+Y accepts a suggestion when installed. See the
[terminal field guide](tmux/REFERENCE.md) for all project controls.

| Command | Decision |
| --- | --- |
| q, c, .., back (Mac) | Keep frequent exit, clear and navigation shortcuts. q exits the shell; a last pane may end its session. |
| vim, lg, python | Keep optional aliases when the target tool exists. Without Neovim, vim keeps its ordinary meaning. |
| ls, ll | Use eza when installed, system ls otherwise. |
| ff, j, fzd, tm, tma, tls | Keep current project and session workflows. fzd is also j's fallback. On reload, tma/tls disappear if tmux is missing; Linux tm is removed, Mac tm reports the missing tool. The aliases return when tmux is available again. |
| reload | Syntax-check and source the current ZDOTDIR/.zshrc; do not re-run plugin initialization or auto-attach. Preserve active virtualenv/other PATH prefix priority and append only missing managed paths. New shell for plugin list/theme changes. |
| mkd DIR | Only enter the new directory if mkdir succeeded; accepts one quoted path. |
| cd PATH (Mac) | Retain existing listing and file-opening behavior. File-opening still returns failure (important for `cd file && command`). Use `builtin cd` for the standard operation, `vim FILE` to open a file explicitly. |
| cat, find | Preserve your interactive aliases to bat/fd (Linux also supports batcat/fdfind). Fall back to standard tools when unavailable. Use `command cat` or `command find` for standard syntax. |
| poweroff, reboot (Mac) | Removed immediate sudo shutdown aliases. Use macOS's explicit Power menu instead. |
| brew | Ordinary Homebrew, no longer overwrites the repository's desired Brewfile after install/remove. |
| brew-snapshot (Mac) | Prints installed-state Brewfile for review without touching the desired list. |
| ai, app, battery, sleepnow, apple, help, linux | Keep when target dependency exists. No guesses about which commands are unused. |
| extract, size, catr, jo, appledock, yabaireload | Retain existing optional utilities. jo reports missing fd/fzf and does not open an empty selection. appledock and recovery menu change system state; use deliberately. |

To review installed packages after a deliberate package change, run:

```zsh
brew-snapshot > "$HOME/Brewfile.snapshot"
diff -u "$HOME/dotfiles/packages/Brewfile" "$HOME/Brewfile.snapshot"
```

The desired list is edited deliberately, not blindly replaced. Homebrew's
[manual](https://docs.brew.sh/Manpage#bundle-subcommand) documents the stdout
(`--file=-`) and dump options. The separate `apps` tool retains its existing
package-management behavior; review its operations before use.

## A safe review

From a separate worktree, run syntax and focused regression tests:

```sh
zsh -n stow/zsh/.zprofile
zsh -n stow/zsh/.zshrc
zsh -n stow/linux-zsh/.zshrc
bats --print-output-on-failure tests/zsh_organization.bats
python3 tests/shortcut_catalog.py .
tests/run.sh --print-output-on-failure
```

Do not switch the active symlinked checkout just to try this candidate.
An isolated cloud test proves shell behavior, not physical Mac keyboard,
real Homebrew plugins, Ghostty, AppKit or yabai. After review, on the intended
Mac verify a fresh login, Ctrl+F, Ctrl+R uppercase search, Ctrl+Y, `reload`,
`cat`/`find` (enhanced and explicit standard commands), the Brewfile snapshot, and recovery in disposable sessions.
Keep active tmux jobs and unsaved work untouched. Open a fresh shell for
first adoption; thereafter reload is intended for aliases/functions and paths.
Plugin/theme changes and an upgraded dependency should be tried in a fresh
shell, not by repeatedly sourcing a plugin.

### Five-minute real Mac shell check

In a disposable session using the candidate config, check the real plugin
stack (the cloud fixtures are not a replacement for zsh-vi-mode/P10k):

1. At a fresh prompt record `bindkey -M viins '^R'`,
   `bindkey -M viins '^F'` and `bindkey -M viins '^Y'`.
2. Run `print JK-test-history`, then Ctrl+R and type uppercase JK. Verify
   it matches the history entry with both letters, rather than moving.
   Recall with Enter if desired; cancel the test input.
3. Type `print PRE` without Enter. Ctrl+F, Esc, then type `SERVED` and
   Enter. Confirm the original pending line survives and prints PRESERVED.
4. Type a prefix of a recent harmless history command, accept its visible
   suggestion with Ctrl+Y, then clear the command.
5. Run `reload` twice in that shell, compare the three bindkey outputs and
   repeat steps 2–4. Confirm no duplicate PATH entries or surprise tmux
   attach. If using an activated venv, compare `command -v python3` before
   and after reload; it should still resolve to the venv. If a plugin or
   binding differs, stop before merging.

## Search development commands

Use `ff --keys uv` or Prefix `/` then `/` to search everyday command examples
without executing them. The [engineering workflow](ENGINEERING_WORKFLOW.md)
explains the shared command catalog, uv, and project-specific run/test/next notes.

## Productivity audit (no additional tools)

Cmd+D, Ctrl+F pins/scoped files, Prefix Tab and the searchable shortcut menu
cover the frequent operations. Do not add another launcher, UI, plugin or
shell framework. Use per-project commands documented alongside the project
(e.g. `uv run pytest -q` or `uv run python experiment.py`) rather than more
globals. Keep a small NEXT.md or the existing handoff for resuming work after
a reboot. The speed win is avoiding repetitive decisions, not chasing a
synthetic startup-time decimal.

Harpoon is unchanged: the owner reports resolving that workflow. The follow-up
fixes Space rr filename quoting and its floating-terminal q callback, as requested.
See the [Neovim guide](../../stow/nvim/.config/nvim/REFERENCE.md) for use.
The original Zsh cleanup and measurements below preceded that follow-up.

## Cleanup verification — 31 December 2026

Branch: `herbie/zsh-final-cleanup`, based on
`1be83e4b753d9e693e239192533ed8b7de40ce91` (main). Changes are confined
to the shell profiles, shortcut references, documentation and tests.

Eight new regression cases cover: stable PATH/fpath and one-time plugin
loading after two reloads, refusing invalid rc syntax before any execution,
missing optional tools, retired aliases and preservation of other fzf options,
mkdir failure, ordinary brew and stdout-only snapshot, actual uppercase JK
input to fzf in a pseudo-terminal, and Mac login file re-source/command-login
and nested-shell bypass. All eight failed on the untouched base and passed
on the candidate. The actual fzf reproduction previously produced an empty
query and selected alpha; now it preserves JK and selects JK target.
Existing tests also checked startup/lifecycle through simulated login, Ctrl+F
pending-line restoration, Ctrl+R fzf binding, editor aliases, custom cd exit
status, shortcut catalog, syntax and ShellCheck.

| Full suite | Passed | Failed (socket blocked) | Skipped | Total |
| --- | ---: | ---: | ---: | ---: |
| Original main | 174 | 34 | 9 | 217 |
| Cleanup candidate | 182 | 34 | 9 | 225 |

All **34 exact same failing test names** in both full runs include the
environment's private tmux socket error, Operation not permitted. They are
not passing tests. The nine skips are the same in both runs (two socket,
two Neovim version, one root-only, four Swift/AppKit). No other failures.
These were disposable Linux-host tests with Zsh 5.9, fzf 0.60 devel and tmux
3.5a; no install, real Mac GUI, package operation, or live session involved.

A small startup check used temporary HOME/ZDOTDIR, no user plugins and
30 alternating bare `zsh -dfic 'source "$1"'` runs per profile. Median
Mac-profile shell startup on this **Linux host** was 4.92 ms before and
4.44 ms after; Linux profile 5.32 ms before and 5.42 ms after. These are
not real Mac timings or proof of meaningful overall acceleration. The
benefits here are correct search and predictable commands, reloads and edits.

No CI run was requested. Test the actual Mac before merging runtime config;
do not rerun the whole installer simply to reorganize these linked files.

### Independent review follow-up

Review of the first cleanup commit (`f78a0e35`) found two inherited reload
edge cases: Linux aliases/functions for tmux could remain when tmux vanished
from PATH, and re-prepending managed PATH directories could displace an
activated Python virtual environment. Both were reproduced before fixes.
The final focused suite passed 10/10 regressions, including same-shell
available/removed/re-added fake tmux and virtualenv interpreter precedence
with an intentionally removed managed path. The 20-case combined Zsh, login,
editor and picker subset passed. A fresh initial shell retains the prior
managed PATH priority; reload preserves existing order and appends missing
managed entries. No new tool/dependency or live configuration change.

Full final run after both review fixes: **184 passed, 34 socket-blocked
failures, 9 skips (227 total)**. The 34 failing names and socket-denial
errors match the original main run exactly; the nine skips also match.
Shell syntax, ShellCheck, and shortcut catalog passed. The two full-suite
attempts interrupted by cloud reconnection are not counted. Repeated bare
startup measurements after the final suite (same Linux-host fixture and 30
alternating samples) gave 5.07 ms vs 5.15 ms for the Mac profile and 5.45 ms
vs 5.32 ms for Linux. No meaningful startup speed difference is established.

### Searchable commands and Space rr follow-up — 31 December 2026

The existing guide now includes 37 command examples for Python/uv, FastAPI,
Git, tests, Docker, AI/ML and local diagnostics. Nothing selected in the guide
is executed. It has one editable catalog, with the project README and NEXT.md
patterns documented in the engineering workflow. No new shell alias or key.
Space rr now passes filenames as argument data and its buffer-local q mapping
uses the callback directly. Harpoon and the launcher are unchanged.

Focused combined suite: 24 passed, 1 skipped (Neovim 0.11 unavailable), zero
failures. Real Neovim 0.10.4 ran Python and compiled C files with apostrophes
and shell metacharacters, and q closed the runner float. Real fzf found
`uv sync --locked` in the interactive guide; the stub test confirmed no uv command
was executed on selection. A dependency-free uv scratch project successfully
locked, synced and ran a sample Python script offline. The other example
commands are references, not a claim that every tool is installed or tested.

Full suite: 187 passed, 35 failed, 9 skipped (231 total). 34 failures and all
9 skips match the prior candidate; the additional Linux installer dry-run
snapshot failure was reproduced on the unchanged 7f4c356 tree under this
environment. `fc-list` created a disposable HOME fontconfig cache during the
preview. This inherited installer behavior is outside the command/runner
scope and was not changed. No new failing test attributable to the follow-up.
Mac physical keyboard, real plugin stack and other language toolchains still
need their own checks. No CI run requested.

### Personal alias correction — 31 December 2026

The owner confirmed the convenience aliases are intentional. Both profiles
now retain `cat` → bat and `find` → fd, with Linux distro-name alternatives
batcat/fdfind and ordinary system commands when absent. Reload removes stale
aliases when a tool disappears and restores them when it returns. For example,
`cat example.py` is a highlighted view, while `command cat example.py` returns
the original plain output; `find example` is the fd pattern search, while
`command find . -name 'example.py'` uses standard find syntax. Scripts and
noninteractive shells should use the actual tool names they require.

All 12 Zsh organization regressions pass in the isolated Linux environment,
including enhanced and standard command dispatch, tool removal/restoration,
and distro names. Shell syntax and shortcut inventory validation pass.
Final full suite on the exact alias-correction tree (commit `baf6b8a`):
**189 passed, 35 failed, 9 skipped (233 total)**. All 34 private-socket
failure identities and nine skips match the earlier run. The additional
Fedora/Arch preview snapshot failure is the same inherited fontconfig cache
issue reproduced on the untouched prior candidate. Both new alias tests pass;
no new failing test attributable to this correction. The physical Mac workflow
remains unverified. This verification note is documentation-only.
