# Mac setup and recovery

This installer expects an Apple Silicon Mac and a checkout at `~/dotfiles`.
The [cutover report](docs/CUTOVER_REPORT.md) documents the original Mac's
links. A full clean install still needs to be verified on a separate Mac.

## Check the existing setup

```sh
cd ~/dotfiles
git status --short --branch
./install_mac.sh --check --module=nvim
```

The last command checks one app's links. Use `./install_mac.sh --check` to
also check the default links, Brewfile, core commands and Zsh/tmux plugins.
It doesn't install anything; Homebrew may refresh its metadata cache.
A passing link check doesn't prove the app or its plugins can start.

## Repair one app

Preview first. If the proposed changes match what you intend, run the second
command to link the module. The app and its dependencies must already exist.

```sh
./install_mac.sh --module=nvim --dry-run
./install_mac.sh --module=nvim
```

Replace `nvim` with `zsh`, `tmux`, `ghostty`, `yabai`, `skhd`, `wm`,
`bash`, `ideavim`, `vscode`, or `ai` as needed. The installer skips links that
already resolve correctly and moves conflicts to timestamped backups.
Inspect the backup before retrying a failed link operation. VS Code is
opt-in on Mac. Raycast imports are manual. Leave ServBay's
`~/.bash_profile` and unrelated files alone.

If Cmd+number stops switching Spaces, use the [yabai/skhd runbook](docs/YABAI_TROUBLESHOOTING.md).
Don't replace the shortcut or change system permissions just to make a
check pass.

## Install on a separate Mac

Read the [test checklist](docs/NEW_MAC_CHECKLIST.md) before you start. Clone
the reviewed branch into `~/dotfiles` on the **test Mac**:

```sh
git clone --branch main https://github.com/BipinBelbase/dotfiles.git ~/dotfiles
cd ~/dotfiles
./install_mac.sh --dry-run
```

For an offline transfer of the repository itself, create a bundle on the
source Mac with `git -C ~/dotfiles bundle create ~/dotfiles.bundle main`,
then clone that bundle into `~/dotfiles` on the test Mac. Installation can
still need network access, package downloads, and OS permission prompts.

If the preview is right, run `./install_mac.sh` on the test Mac and follow
the checklist. It can install missing packages or plugins. It skips the
package stage when the bundle is satisfied, but a missing package can
require newer dependencies. TPM updates are opt-in (`--update-tpm`);
installing a missing plugin and updating TPM are different operations.
Use `--slow` only if you want pauses between the banners.

## Resume after a failure

The installer reports a stage and an exit status. Check the error and the
machine before you retry. For a package-stage failure, after fixing the
cause and checking the earlier prerequisites:

```sh
./install_mac.sh --from=packages
```

Valid stages are `homebrew`, `git`, `clone`, `packages`, `zsh`, `tmux`,
and `links`. Starting at a stage skips earlier ones; it does not read a
saved checkpoint or undo changes. A TPM plugin download can fail after the
links stage. Inspect the links and backups before retrying that stage.
If the expected destination changed since the failure, stop rather than
overwriting a newer file.

## Update a working Mac

Inspect local changes and the incoming commits first. A pull updates the
tracked files that your live links point to, so it can affect the next app
launch without running the installer. When you're ready and the checkout is
clean, `git pull --ff-only origin main` updates it without an automatic merge
commit. Reload only the affected app. Don't run the full installer for an
ordinary config edit.

## Maintain the Brewfile

Homebrew doesn't update the tracked Brewfile when you install an app. To see
what changed, export a **separate** snapshot and compare it:

```sh
cd ~/dotfiles
snapshot=$(mktemp /tmp/dotfiles-brew.XXXXXX)
HOMEBREW_NO_AUTO_UPDATE=1 brew bundle dump --file="$snapshot" --force --no-vscode --no-npm --no-cargo --no-mas --no-go --no-uv --no-flatpak --no-winget --no-krew --no-restart
diff -u packages/Brewfile "$snapshot"
```

Edit just the entries you meant to change. Preserve the existing npm, Cargo
and VS Code entries; the snapshot excludes them. Keep Karabiner-Elements
out of the maintained list even if it appears in the snapshot. Removing a
line from the Brewfile doesn't uninstall anything. The Brewfile is a
package list, not a version lockfile or a backup of app data and permissions.
