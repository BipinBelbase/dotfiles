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
  run env -i HOME="$HOME" USER="$(id -un)" CALLS="$CALLS" \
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
.local/bin/tmux-sessionizer|stow/linux-tmux/.local/bin/tmux-sessionizer
.local/bin/dotfiles-copy|stow/linux-tmux/.local/bin/dotfiles-copy
.local/bin/dotfiles-open|stow/linux-tmux/.local/bin/dotfiles-open
.local/bin/open|stow/linux-tmux/.local/bin/open
.config/nvim|stow/nvim/.config/nvim
.ideavimrc|stow/ideavim/.ideavimrc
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
