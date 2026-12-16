# `apps` Command Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add an apt-style `apps` command (help/list/status/update/install) for keeping this Mac's software current.

**Architecture:** One bash script, `stow/zsh/.local/bin/apps`, with one function per source (brew formulae, casks, mas, npm, VS Code, uv, macOS, manual). It's linked into `~/.local/bin` by `install_mac.sh` as part of the `zsh` module.

**Tech Stack:** bash 3.2, Homebrew, mas, npm, bats, shellcheck.

**Spec:** `docs/superpowers/specs/2026-12-16-apps-command-design.md`

## Global Constraints

- bash 3.2 compatible: no associative arrays, no `mapfile`, no `${x,,}`.
- `uname -s` other than `Darwin` prints `apps: macOS only for now` and exits 1.
- A missing tool (`mas`, `npm`, `code`, `uv`) skips its source silently.
- `apps update` changes nothing unless the answer is `y` or `yes`.
- It never runs `softwareupdate -i`.
- `shellcheck --severity=warning` is clean.
- Brewfile path: `$DOTFILES/packages/Brewfile`, where `DOTFILES` defaults to `$HOME/dotfiles`.

## Review Focus

- Everything is current: `update` prints `Everything is up to date.` and makes no upgrade calls.
- An empty answer or `n` at the prompt: no upgrade calls, exit 0.
- Not a TTY (piped stdin, empty read): treated as no.
- A cask upgrade that fails (sudo prompt refused): the remaining steps still run, and the exit is non-zero with a summary.
- App names with spaces (`Visual Studio Code.app`) are listed intact.

---

### Task 1: `apps` script + tests

**Files:**
- Create: `stow/zsh/.local/bin/apps` (executable)
- Create: `tests/apps.bats`
- Modify: `tests/static.bats` (add the script to `bash_scripts` and to the executable list)

**Interfaces:**
- Produces: the CLI `apps [help|list|all|status|update|install]`, plus the per-source functions
  `outdated_<src>` (prints `name  installed -> latest`) and `upgrade_<src>`.

- [ ] Write `tests/apps.bats` with stubbed `uname`, `brew`, `mas`, `npm` and `code`:
  - `help` lists the `list`, `status`, `update` and `install` commands.
  - On Linux it prints "macOS only for now" and exits 1.
  - `update` with nothing outdated prints "Everything is up to date." and makes no `brew upgrade` call.
  - `update` answered `n`, or with no input, makes no `brew upgrade` call and exits 0.
  - `update` answered `y` calls `brew upgrade --formula`, `brew upgrade --cask --greedy`, `mas upgrade`, `npm update -g`, `code --update-extensions` and `brew cleanup`.
  - A failing cask upgrade still runs `brew cleanup` and exits non-zero.
  - `status` shows the outdated formula line `curl` and makes no upgrade call.
- [ ] Run `bats tests/apps.bats` and confirm it fails because the script doesn't exist.
- [ ] Implement the script.
- [ ] Run `bats tests/apps.bats tests/static.bats` and confirm they pass.

### Task 2: Wire-up

**Files:**
- Modify: `install_mac.sh` (add `.local/bin/apps "stow/zsh/.local/bin/apps"` to `FILES`, and `.local/bin/apps` to `MODULES[zsh]`)
- Modify: `tests/install_mac.bats` (add the `zsh` module link)
- Modify: `stow/zsh/.zshrc` (remove `alias update=...`)
- Modify: `packages/Brewfile` (add `brew "mas"`)

- [ ] Make the edits, then run `tests/run.sh` and confirm the whole suite passes.
- [ ] Link the script on this Mac with `ln -s`, then run `apps status` for real.
- [ ] Commit and push after the user's go-ahead.
