# Bipin's dotfiles

The shell, editor and terminal setup I use on Apple Silicon macOS and Linux.
Neovim shares one config. Zsh, tmux and Ghostty keep separate files where the
operating systems behave differently.

## Start here

| If you want to… | Read this |
| --- | --- |
| Find a shortcut or see where an app opens | **[Mac shortcut guide and desktop map](docs/config-reference/QUICK_REFERENCE.md)** |
| Look up editor and terminal controls | [Neovim](stow/nvim/.config/nvim/REFERENCE.md) · [tmux](docs/config-reference/tmux/REFERENCE.md) · [Zsh](docs/config-reference/ZSH.md) |
| Find Python, Git, API and AI/ML commands; resume a project | [Engineering workflow](docs/config-reference/ENGINEERING_WORKFLOW.md) |
| Try TenDesks on Mac | [Build and use the launcher](docs/launcher/README.md) · [Test and roll back](docs/launcher/MAC_CHECK.md) |
| Review the complete next version | [Single integration checklist](docs/INTEGRATION_CHECK.md) |
| Check or repair an existing Mac | [Mac setup and recovery](INSTALL_MAC.md) |
| Try the full install on a separate Mac | [New Mac checklist](docs/NEW_MAC_CHECKLIST.md) |
| Set up Arch, Fedora, Ubuntu, or Debian | [Linux setup](docs/PLANNING_FOR_LINUX.md) |
| Diagnose Mac desktop shortcuts | [yabai and skhd runbook](docs/YABAI_TROUBLESHOOTING.md) |
| Inspect links or recover IdeaVim | [Installer review and platform evidence](docs/INSTALLER_REVIEW.md) |
| See what still needs work | [Roadmap](docs/ROADMAP.md) |
| Find an older setup or Neovim experiment | [Archive](archive/) |

The [Mac cutover report](docs/CUTOVER_REPORT.md) records the working links
checked on the original machine. The [Linux notes](docs/PLANNING_FOR_LINUX.md)
separate the Fedora result from distros that still need a real install.
Windows is not supported yet.

## Check before installing

From the repository, run the command for your system:

```sh
./install.sh --doctor                 # Python 3.8+, links and PATH only
./install_mac.sh --check --module=nvim  # Mac: inspect the Neovim links
./install_linux.sh --check            # Linux: inspect managed links and tools
```

A full Mac check (`./install_mac.sh --check`) also checks the Brewfile.
Homebrew may refresh its metadata cache. Neither check installs packages.
For a new installation, start with `./install.sh --dry-run`. Read the preview
before running it without that flag: a full install can download tools and
move existing settings to backups.

## Edit one setting

Find the source under `stow/<app>/`. For example, change the shared Neovim
config in [`stow/nvim/.config/nvim/`](stow/nvim/.config/nvim/). On a configured
machine the link in your home directory already points there. Review the
diff and reload the app when needed. No reinstall is required for a config
edit. Test on a separate checkout first if the change could break startup.
Don't auto-pull into a checkout that your live configs use.

Mac packages are listed in [`packages/Brewfile`](packages/Brewfile). Linux
package names are in [`packages/linux/`](packages/linux/). The installers
create the links themselves; GNU Stow is not required. Keep private settings
outside the repo, and don't update the archive when changing live files.

## Recover one change

For a link conflict, inspect the exact backup reported by the installer.
Follow the [per-app checks and restore steps](docs/INSTALLER_REVIEW.md)
before moving anything. Only the separate IdeaVim trial has a checkpoint.

## Run the tests

```sh
tests/run.sh
```

The suite needs Bats and Python 3; some tests also need Zsh, ShellCheck, tmux
or Lua. GitHub Actions runs it on Ubuntu and macOS. The installer tests use
throwaway home directories and fake download and package commands. A pass
doesn't prove that every app opens or every shortcut works on your desktop.

On the live Mac, the [optional Space test](docs/config-reference/yabai/REFERENCE.md#repeat-the-live-space-test)
checks all 30 numbered shortcuts with a disposable Finder window. It visibly
switches desktops. Leave the keyboard and mouse idle while it runs.
