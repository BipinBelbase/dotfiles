# `apps` command — design

## Intent

One apt-style command for keeping this Mac's software current. The old
`update` alias (`brew update && brew upgrade`) skipped casks, App Store apps
and npm tools, never cleaned up, and left six apps stale. `apps` shows every
installed app, where it came from, and whether it needs an update, and
updates everything after one yes/no question.

## Commands

| Command | Does |
|---|---|
| `apps` / `apps help` | Short help. |
| `apps list` (`apps all`) | Every installed app grouped by source, with version and `current` / `update -> X`. |
| `apps status` | Refresh the brew index, then per-source counts, what needs updating, what in `packages/Brewfile` is missing, and macOS updates. Changes nothing. |
| `apps update` | Refresh, show everything that needs updating or installing, let the user check items in a list (`j`/`k` or arrows, Enter to check, `a` all, `u` update, `q` quit), then update or install each checked item and clean up. Without a terminal it asks `Update all of these? [y/N]` instead. |
| `apps install` | Install only what `packages/Brewfile` lists but the Mac lacks. (`npm-global.txt` is left out: it still lists `@anthropic-ai/claude-code`, which is now a cask.) |

## Sources

- Homebrew formulae (top-level `brew leaves` in the list) and casks
  (`--greedy`, so self-updating apps like VS Code count).
- App Store via `mas` (added to the Brewfile).
- npm globals.
- VS Code extensions (updated with `code --update-extensions`; no outdated check exists).
- uv tools, when any are installed.
- macOS itself (`softwareupdate -l`): shown only, never installed, because it
  needs sudo and a restart.
- Apps in `/Applications` from none of the above: listed as `manual`, with no
  update check, since they update themselves.

A source whose tool isn't installed is skipped.

## Goals, non-goals and anti-goals

- **Goals:** one command, one prompt, nothing missed, readable output.
- **Non-goals for now:** a `--yes` flag.
- **Anti-goals:** never upgrade without the yes, never install macOS updates,
  and never touch the Brewfile's contents during an update.

## Added 2026-12-22: Linux, browsing, skip and history

- **Linux:** apt, dnf, pacman or zypper, plus Flatpak, Snap and Homebrew.
  Chosen system packages update in one transaction. Arch and openSUSE
  Tumbleweed do not support partial updates, so there they are one row. AUR
  updates are only shown, because their build scripts should be read first.
  `install` and `save` stay macOS only; Linux uses `install_linux.sh`.
- **`apps list`** in a terminal is a grid: `hjkl` or arrows move, `/` finds,
  Enter updates, `x` uninstalls, `b` goes back a version, `n` installs, `i`
  shows details. Every change asks first. Piped, it prints the plain list.
- **Uninstall** refuses when other installed packages need the app, and also
  removes the app from `packages/`, or `apps update` would reinstall it.
- **Go back** works for npm, apt, dnf and Snap. Homebrew and the App Store
  keep no older versions.
- **`apps skip` / `unskip`** hide an app from updates
  (`~/.config/apps/skip`); `s` does the same in the checklist.
- **`apps history`** reads `~/.local/state/apps/history.tsv`.
- A failed check is reported, never shown as "up to date".

Ideas came from Topgrade (many sources, one command), UniGetUI (skipped
updates, details beside the list) and Nala (history, a clear summary).

## Approaches

1. **Chosen: a bash script at `stow/zsh/.local/bin/apps`.** It's linked by
   `install_mac.sh`, like `tmux-sessionizer`. It runs from any shell, it's
   covered by the existing shellcheck and bats tests, and it's one file.
2. **Rejected: a zsh function in `.zshrc`.** It grows `.zshrc`, isn't
   testable in isolation, and the user asked for something modular.
3. **Rejected: a folder of per-source scripts.** That's more files than one
   command needs.

The script uses bash 3.2 syntax (macOS `/bin/bash`) and has one function per
source.

## Other changes

- Remove `alias update` from `stow/zsh/.zshrc`. The Linux zshrc is untouched.
- Add the link to the `FILES` table in `install_mac.sh` and the script to
  `tests/static.bats`.
- Add a `tests/apps.bats` suite with stubbed tools.
