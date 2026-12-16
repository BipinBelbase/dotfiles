# Separate-Mac install checklist

Use a separate test Mac. Record the date, macOS version, architecture, and
Git commit before you start. For a failure, record what you expected, what
you saw, and the first error. Leave unchecked steps unchecked.

## 1. Before installing

- [ ] Confirm this is the intended test Mac and identify its macOS version.
- [ ] Confirm it is Apple Silicon. The current shell and window-manager paths
      use `/opt/homebrew`; stop before installation on Intel until those paths
      are made portable.
- [ ] Clone the reviewed, committed `main` branch into
      `~/dotfiles` (the installer expects that path).
- [ ] Run `git status --short --branch` and confirm the intended branch and
      clean checkout.
- [ ] Read the [README](../README.md) and [Mac install guide](../INSTALL_MAC.md).
- [ ] Run `./install_mac.sh --help`.
- [ ] Run `./install_mac.sh --dry-run`; review every destination and backup
      path it prints. A dry run does not install or validate software.
- [ ] Confirm files that would be moved to `.bak.<timestamp>` are safe to
      back up. The installer preserves conflicts by moving them; it does not
      merge their contents.

## 2. Install and check each area

- [ ] Run `./install_mac.sh` on the test Mac only.
- [ ] Open a new terminal. Confirm Zsh starts, Powerlevel10k loads, and Zsh
      aliases/functions and fzf work.
- [ ] Sign in to the App Store app, then run `apps install`. It installs
      everything in `packages/Brewfile`, App Store apps included, and lists the
      apps from `packages/manual-apps.txt` that you need to download yourself.
      Run `apps status` afterwards to confirm nothing is missing.
- [ ] Press Ctrl+F in Zsh and confirm the project picker launches. Confirm
      `~/.local/bin/tmux-sessionizer` exists and is executable.
- [ ] Start tmux. Confirm the prefix, pane/window commands, plugins, and
      session picker match the [tmux reference](config-reference/tmux/REFERENCE.md).
- [ ] Start Neovim. Check startup and plugin loading; use the [keymap reference](../stow/nvim/.config/nvim/docs/reference-keymap-inventory.md). Check the
      editing, LSP/formatting, debugging, and project workflows you use.
- [ ] On this test Mac, run the two existing repository checks:
      `nvim --headless -u NONE -c 'luafile tests/test_debugging.lua' -c 'qa'`
      and `python3 tests/test_window_manager.py`. These checks don’t replace using the apps.
- [ ] Open Ghostty and check fonts, colors, and terminal behavior.
- [ ] Check yabai/skhd. Grant macOS Accessibility and Input Monitoring
      permissions if requested; run the included WM doctor if available.
- [ ] Open IdeaVim and check the settings you rely on.
- [ ] If you want repository-managed VS Code settings, run
      `./install_mac.sh --module=vscode`; this preserves conflicting settings
      in a timestamped backup. Otherwise, leave VS Code out of managed links.
- [ ] Manually import a Raycast export if you use Raycast. Tasks are not
      automatically linked.
- [ ] Confirm the ServBay-managed `~/.bash_profile` is not targeted.
- [ ] Review symlink targets and confirm none are dangling.

## 3. If a stage fails

Read the reported failing `STEP` in the install output and inspect the machine
before retrying. The installer does not save progress or roll back completed
work. Resume from the stage that failed, after confirming its prerequisites:

| Stage | Use when |
| --- | --- |
| `homebrew` | Start the full sequence. |
| `git` | Homebrew is ready, but Git setup failed. |
| `clone` | Homebrew/Git are ready, but repository setup failed. |
| `packages` | The Brewfile installation or package pinning failed. |
| `zsh` | Oh My Zsh setup failed. |
| `tmux` | TPM or tmux plugin setup failed. |
| `links` | A link or subsequent plugin download failed; inspect backups first. |

Example: `./install_mac.sh --from=tmux`. If the error is unclear, stop and
record the full error plus the current `git status`; do not repeatedly rerun
the entire install without checking state.

## 4. Record the result

- [ ] Save a dated test report with passes, failures and skipped checks. Keep
      this checklist reusable.
- [ ] Make fixes only in the migration candidate, then transfer the reviewed
      change to the test Mac and repeat the affected checks.
- [ ] Keep the original checkout and backups until the candidate passes.
- [ ] Decide separately whether to use this configuration on another Mac.

A blank checklist is not a test result.
