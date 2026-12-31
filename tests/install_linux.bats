#!/usr/bin/env bats
# Behaviour of install_linux.sh. Package managers, sudo, downloads and git
# clones are replaced by logging stubs, so these tests only exercise the
# installer's own decisions and the links it makes inside a throwaway HOME.

setup() {
  load helpers/common
  [ "$(uname -s)" = Linux ] || skip "the Linux installer only runs on Linux"
  [ -r /etc/os-release ] || skip "no /etc/os-release on this machine"
  setup_sandbox

  for tool in sudo apt-get apt-cache dnf pacman curl npm cargo chsh fc-cache; do
    stub "$tool"
  done
  # A clone only needs to leave a checkout behind for the next run to see.
  stub git 'if [ "$1" = clone ]; then for last; do :; done; mkdir -p "$last/.git"; fi'
  stub fc-list 'echo "JetBrainsMono Nerd Font"'
  stub nvim 'echo "NVIM v0.12.1"'
  stub minikube 'echo "minikube version: v1.0.0"'
}

run_linux() {
  mkdir -p "$SANDBOX/tmp"
  run env -i HOME="$HOME" USER="$(id -un)" CALLS="$CALLS" TMPDIR="$SANDBOX/tmp" \
    PATH="$STUB_BIN:$BASE_PATH" "$REPO_ROOT/install_linux.sh" "$@"
}

require_normal_user() {
  [ "$(id -u)" -ne 0 ] || skip "the installer refuses root; run the suite as a normal user"
}

# destination (relative to HOME) and source (relative to the repo)
linux_links() {
  local code_dir=.config/Code/User
  # shellcheck disable=SC1091
  if (. /etc/os-release && case " ${ID:-} ${ID_LIKE:-} " in *" arch "*) exit 0 ;; *) exit 1 ;; esac); then
    code_dir=".config/Code - OSS/User"
  fi
  cat <<EOF
.bashrc|stow/fedora-bash/.bashrc
.zshrc|stow/linux-zsh/.zshrc
.p10k.zsh|stow/zsh/.p10k.zsh
.tmux.conf|stow/linux-tmux/.tmux.conf
.local/bin/apps|stow/zsh/.local/bin/apps
.local/bin/tmux-sessionizer|stow/linux-tmux/.local/bin/tmux-sessionizer
.local/bin/dotfiles-copy|stow/linux-tmux/.local/bin/dotfiles-copy
.local/bin/dotfiles-open|stow/linux-tmux/.local/bin/dotfiles-open
.local/bin/open|stow/linux-tmux/.local/bin/open
.config/nvim|stow/nvim/.config/nvim
.ideavimrc|stow/ideavim/.ideavimrc
.claude/CLAUDE.md|stow/ai/rules.md
.codex/AGENTS.md|stow/ai/rules.md
.config/ghostty/config|stow/linux-ghostty/.config/ghostty/config
$code_dir/settings.json|stow/vscode/Library/Application Support/Code/User/settings.json
$code_dir/keybindings.json|stow/vscode/Library/Application Support/Code/User/keybindings.json
$code_dir/tasks.json|stow/vscode/Library/Application Support/Code/User/tasks.json
EOF
}

@test "--help prints usage and changes nothing" {
  before="$(home_snapshot)"
  run_linux --help
  assert_status 0
  assert_output_contains "Usage:"
  [ "$(home_snapshot)" = "$before" ]
}

@test "unknown options are rejected with exit status 2" {
  run_linux --no-such-option
  assert_status 2
  assert_output_contains "Usage:"
}

@test "refuses to run as root" {
  [ "$(id -u)" -eq 0 ] || skip "only meaningful when the suite itself runs as root"
  run_linux --dry-run
  assert_status 1
  assert_output_contains "normal user"
}

@test "--dry-run changes nothing in HOME and calls no package manager" {
  require_normal_user
  before="$(home_snapshot)"
  run_linux --dry-run
  assert_status 0
  assert_output_contains "Dry run finished"
  [ "$(home_snapshot)" = "$before" ]
  run grep -E '^(sudo|npm|cargo|git|curl|chsh) ' "$CALLS"
  [ "$status" -ne 0 ]
}

@test "a fresh install links every managed config to this repository" {
  require_normal_user
  run_linux
  assert_status 0
  while IFS='|' read -r dest src; do
    assert_link_to "$HOME/$dest" "$REPO_ROOT/$src"
  done < <(linux_links)
}

@test "a second install is idempotent and makes no backups" {
  require_normal_user
  run_linux
  assert_status 0
  first="$(home_snapshot)"

  run_linux
  assert_status 0
  assert_output_contains "Already linked: $HOME/.zshrc"
  refute_output_contains "Preserved existing path"
  [ "$(home_snapshot)" = "$first" ]
}

@test "existing files are moved aside with their contents, never overwritten" {
  require_normal_user
  printf 'my own zshrc\n' >"$HOME/.zshrc"
  mkdir -p "$HOME/.config/nvim"
  printf 'my own init\n' >"$HOME/.config/nvim/init.lua"

  run_linux
  assert_status 0
  assert_link_to "$HOME/.zshrc" "$REPO_ROOT/stow/linux-zsh/.zshrc"
  assert_link_to "$HOME/.config/nvim" "$REPO_ROOT/stow/nvim/.config/nvim"

  zsh_backup=( "$HOME"/.zshrc.dotfiles-backup-* )
  nvim_backup=( "$HOME"/.config/nvim.dotfiles-backup-* )
  [ "${#zsh_backup[@]}" -eq 1 ] && [ -f "${zsh_backup[0]}" ]
  [ "$(cat "${zsh_backup[0]}")" = "my own zshrc" ]
  [ "$(cat "${nvim_backup[0]}/init.lua")" = "my own init" ]
}

@test "a symlink that points elsewhere is preserved as a backup" {
  require_normal_user
  printf 'elsewhere\n' >"$SANDBOX/other-tmux.conf"
  ln -s "$SANDBOX/other-tmux.conf" "$HOME/.tmux.conf"

  run_linux
  assert_status 0
  assert_link_to "$HOME/.tmux.conf" "$REPO_ROOT/stow/linux-tmux/.tmux.conf"
  backup=( "$HOME"/.tmux.conf.dotfiles-backup-* )
  [ "$(readlink "${backup[0]}")" = "$SANDBOX/other-tmux.conf" ]
}

@test "required packages from the distro map are installed with sudo" {
  require_normal_user
  # shellcheck disable=SC1091
  family="$(. /etc/os-release; case " ${ID:-} ${ID_LIKE:-} " in
    *" debian "*|*" ubuntu "*) echo debian ;; *" fedora "*) echo fedora ;; *" arch "*) echo arch ;; esac)"
  [ -n "$family" ] || skip "unsupported distribution for this check"

  run_linux
  assert_status 0
  while IFS= read -r package; do
    grep -E "^sudo .*(install|-S).* $package( |$)" "$CALLS" >/dev/null || {
      printf 'required package not installed: %s\n' "$package" >&2
      cat "$CALLS" >&2
      return 1
    }
  done < <(sed '/^[[:space:]]*#/d; /^[[:space:]]*$/d' "$REPO_ROOT/packages/linux/$family-required.txt")
}

@test "--nvim-only stops after the Neovim check" {
  require_normal_user
  before="$(home_snapshot)"
  run_linux --nvim-only
  assert_status 0
  assert_output_contains "new enough"
  [ "$(home_snapshot)" = "$before" ]
  run grep -E '^sudo ' "$CALLS"
  [ "$status" -ne 0 ]
}

nvim_asset() {
  case "$(uname -m)" in
    x86_64 | amd64) echo x86_64 ;;
    aarch64 | arm64) echo arm64 ;;
  esac
}

@test "an old Neovim is replaced by the official release, keeping backups" {
  require_normal_user
  asset="$(nvim_asset)"
  [ -n "$asset" ] || skip "no Neovim release mapped for $(uname -m)"
  # A fake release archive with the layout of the real one
  mkdir -p "$SANDBOX/release/nvim-linux-$asset/bin" "$SANDBOX/release/nvim-linux-$asset/share/nvim/runtime"
  printf '#!/bin/sh\necho "NVIM v0.12.0"\n' >"$SANDBOX/release/nvim-linux-$asset/bin/nvim"
  chmod +x "$SANDBOX/release/nvim-linux-$asset/bin/nvim"
  tar -czf "$SANDBOX/nvim.tar.gz" -C "$SANDBOX/release" "nvim-linux-$asset"
  stub curl "while [ \$# -gt 0 ]; do [ \"\$1\" = -o ] && out=\$2; shift; done; cp '$SANDBOX/nvim.tar.gz' \"\$out\""
  # The Neovim already on PATH is too old, and earlier installs exist.
  mkdir -p "$HOME/.local/bin" "$HOME/.local/opt/nvim"
  printf 'old install\n' >"$HOME/.local/opt/nvim/marker"
  printf '#!/bin/sh\necho "NVIM v0.9.5"\n' >"$HOME/.local/bin/nvim"
  chmod +x "$HOME/.local/bin/nvim"

  run_linux --nvim-only
  assert_status 0
  assert_output_contains "Installed the official Neovim release"
  [ -x "$HOME/.local/opt/nvim/bin/nvim" ]
  [ ! -e "$HOME/.local/opt/nvim/marker" ]
  old_opt=( "$HOME"/.local/opt/nvim.backup-* )
  [ "$(cat "${old_opt[0]}/marker")" = "old install" ]
  old_bin=( "$HOME"/.local/bin/nvim.backup-* )
  grep -q 'v0.9.5' "${old_bin[0]}"
  run env -i HOME="$HOME" PATH="$BASE_PATH" "$HOME/.local/bin/nvim" --version
  assert_output_contains "NVIM v0.12.0"
  # No download leftovers
  [ -z "$(find "$HOME/.local" -name 'nvim-download.*' -o -name '.nvim-wrapper.*')" ]
}

@test "a failed Neovim download fails clearly and leaves nothing behind" {
  require_normal_user
  [ -n "$(nvim_asset)" ] || skip "no Neovim release mapped for $(uname -m)"
  stub nvim 'echo "NVIM v0.9.5"'
  stub curl 'exit 22'
  mkdir -p "$HOME/.local/opt/nvim"
  printf 'old install\n' >"$HOME/.local/opt/nvim/marker"

  run_linux --nvim-only
  [ "$status" -ne 0 ]
  [ "$(cat "$HOME/.local/opt/nvim/marker")" = "old install" ]
  leftovers="$(find "$HOME" -name 'nvim-download.*')"
  [ -z "$leftovers" ] || { echo "left behind: $leftovers" >&2; return 1; }
}

@test "more than one option is rejected instead of silently ignored" {
  run_linux --dry-run --nvim-only
  assert_status 2
  assert_output_contains "Usage:"
}

@test "a failed font or Minikube download is reported, cleaned up, and does not stop setup" {
  require_normal_user
  stub fc-list 'exit 0'   # font not installed yet
  rm "$STUB_BIN/minikube" # Minikube not installed yet
  stub curl 'exit 22'

  run_linux
  # Like the npm and Cargo tools, these are extras: setup goes on without
  # them, says so, and still links every config.
  assert_status 0
  assert_output_contains "JetBrainsMono Nerd Font could not be downloaded"
  assert_output_contains "Minikube could not be downloaded"
  assert_link_to "$HOME/.zshrc" "$REPO_ROOT/stow/linux-zsh/.zshrc"
  [ -z "$(ls -A "$SANDBOX/tmp")" ] || { ls -la "$SANDBOX/tmp" >&2; return 1; }
  [ -z "$(find "$HOME" -name '.minikube.*')" ]
  [ ! -e "$HOME/.local/bin/minikube" ]
}

@test "--check reports missing links read-only and fails" {
  require_normal_user
  before="$(home_snapshot)"
  run_linux --check
  assert_status 1
  assert_output_contains "MISSING .zshrc"
  [ "$(home_snapshot)" = "$before" ]
  run grep -E '^(sudo|git|curl|npm|cargo) ' "$CALLS"
  [ "$status" -ne 0 ]
}

@test "--check passes after an install and flags a replaced config" {
  require_normal_user
  for tool in zsh tmux fzf; do stub "$tool"; done
  run_linux
  assert_status 0

  run_linux --check
  assert_status 0
  assert_output_contains "Check complete"

  rm "$HOME/.tmux.conf"
  printf 'hand edited\n' >"$HOME/.tmux.conf"
  run_linux --check
  assert_status 1
  assert_output_contains "MISMATCH .tmux.conf"
  [ "$(cat "$HOME/.tmux.conf")" = "hand edited" ]
}

@test "an installed Nerd Font is recognised even when fc-list prints many fonts" {
  require_normal_user
  # grep -q stops at the first match; fc-list keeps writing and, with
  # pipefail, its broken pipe used to make the font look missing.
  stub fc-list 'echo "JetBrainsMono Nerd Font"; i=0; while [ $i -lt 200000 ]; do echo "Some Other Font $i"; i=$((i+1)); done'
  run_linux
  assert_status 0
  assert_output_contains "JetBrainsMono Nerd Font is already installed."
  run grep -F 'nerd-fonts' "$CALLS"
  [ "$status" -ne 0 ]
}

@test "Linux family fixtures preserve Code paths, conflicts and all 17 links through install.sh" {
  require_normal_user
  local repo="$SANDBOX/repo with spaces" distro code before
  mkdir "$repo"
  cp "$REPO_ROOT/install.sh" "$repo/"
  ln -s "$REPO_ROOT/stow" "$repo/stow"
  ln -s "$REPO_ROOT/packages" "$repo/packages"
  # Redirect only the OS identity input in this disposable copy.
  sed 's|/etc/os-release|"$repo_root/os-release"|g' "$REPO_ROOT/install_linux.sh" > "$repo/install_linux.sh"
  chmod +x "$repo/install_linux.sh"
  for distro in ubuntu debian fedora arch; do
    HOME="$SANDBOX/$distro home"
    mkdir "$HOME"
    echo keep > "$HOME/.bashrc"
    echo "ID=$distro" > "$repo/os-release"
    code=.config/Code/User
    if [[ "$distro" == arch ]]; then code=".config/Code - OSS/User"; fi
    for pass in first second; do
      run env -i HOME="$HOME" USER=test CALLS="$CALLS" PATH="$STUB_BIN:$BASE_PATH" "$repo/install.sh"
      assert_status 0
      assert_link_to "$HOME/$code/settings.json" "$repo/stow/vscode/Library/Application Support/Code/User/settings.json"
      assert_link_to "$HOME/.config/nvim" "$repo/stow/nvim/.config/nvim"
      [ "$(find "$HOME" -type l | wc -l)" -eq 17 ]
      [ "$(cat "$HOME"/.bashrc.dotfiles-backup-*)" = keep ]
      if [[ "$pass" == first ]]; then before=$(home_snapshot); else [ "$before" = "$(home_snapshot)" ]; fi
    done
  done
}
