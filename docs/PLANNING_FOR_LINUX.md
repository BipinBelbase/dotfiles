# Linux setup

Use a normal user account, not root. The installer selects a package map
from [`packages/linux/`](../packages/linux/) for Fedora/RHEL, Arch-family,
or Debian/Ubuntu-family systems. Unknown families stop before installation.

## Check or install

From the repository:

```sh
./install_linux.sh --check
./install.sh --dry-run
```

The first command checks the current links and whether core tools are on
PATH. The second shows planned changes. Neither proves the apps can start.
On a test machine, run `./install.sh` only after reviewing the preview.
The full run can use sudo for packages, fetch plugins or tools, change the
login shell, and move conflicting files into timestamped backups. Leave a
working machine alone if you only wanted a report.

## What the installer manages

- Bash, Zsh, tmux, Neovim, IdeaVim, VS Code settings and the Linux Ghostty
  config. The shared Neovim files live in [`stow/nvim/`](../stow/nvim/).
  Linux clipboard and opener helpers live with the Linux tmux config.
- Oh My Zsh, Powerlevel10k, TPM and the configured tmux plugins. A missing
  optional package or a plugin warning can leave a partial setup. Read the
  output; a final “finished” line does not prove everything was installed.
- A user-local Minikube binary and selected npm/Rust tools where their
  runtimes are available. Minikube doesn't start a cluster. Docker Desktop,
  yabai, skhd and Raycast aren't installed by the Linux path.

If the system Neovim is below 0.12, the script can fetch the official
Linux release into `~/.local/opt`. `./install_linux.sh --nvim-only` runs
just that version/install step and can download files. Use
`command -v nvim` and `nvim --version` first to see which copy your shell
would run. Desktop packages such as Ghostty and VS Code depend on what the
enabled repositories provide; linked settings do not mean an app is present.

## If something fails

Read the first actual error, then run the link/tool check again. If a
config was backed up and the destination is missing, inspect the backup
before rerunning. Don't run the full installer repeatedly to troubleshoot
one tool. Linux doesn't yet have the Mac installer's stage selector; for
progress on shared diagnostics and recovery see the [roadmap](ROADMAP.md).

## What has been tested

The notes below record the Fedora 43 KDE/Wayland setup, not the current
state of all Fedora systems. Ubuntu CI uses simulated install steps.
A real clean Arch, Debian and Ubuntu install still needs to be recorded.
Windows is planned; there is no native installer here.

### Fedora 43 test record

- The installer completed on Fedora 43 KDE Plasma on Wayland and set
  `/usr/bin/zsh` as the login shell.
- `~/.bashrc` links to `stow/fedora-bash/.bashrc`; the original was preserved
  at `~/.bashrc.before-dotfiles-20260930-185004`.
- `~/.tmux.conf`, the Linux tmux helpers under `~/.local/bin`, and
  `~/.config/nvim` link into this repository. The Neovim configuration itself
  is shared with macOS; `~/.local/bin/open` supplies its Linux HTML runner.
- The Fedora package set, JetBrainsMono Nerd Font, Minikube, npm tools,
  Rustlings, Oh My Zsh, Powerlevel10k, TPM, and the configured tmux plugin are
  installed. Podman is installed; Minikube has not created a cluster.
- The Fedora Neovim package was 0.11.6, below this profile's plugin requirement.
  The installer now uses the official user-local release when Neovim is older
  than 0.12; the test machine ran 0.12.5 at `~/.local/opt/nvim` via
  `~/.local/bin/nvim`. First-run plugins and 32 treesitter parsers installed,
  Neovim starts headlessly, and the configured Mason tools are present.
- Fedora repositories did not provide optional `ghostty`, `code`, or `lazygit`;
  their configs may be linked even though those applications were skipped.
- Bash and Zsh syntax checks, interactive Zsh startup, tmux config startup,
  Neovim startup, and `git diff --check` passed. Arch and Debian/Ubuntu remain
  untested on their own systems.
