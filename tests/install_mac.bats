#!/usr/bin/env bats
# Behaviour of install_mac.sh. The installer only runs from ~/dotfiles, so each
# test copies this checkout into a throwaway HOME. On Linux, uname is stubbed
# to report an Apple Silicon Mac; on a real Mac the real uname is used. brew,
# curl and clear are stubbed so nothing is installed or downloaded.

setup() {
  load helpers/common
  command -v zsh >/dev/null || skip "zsh is required to run the Mac installer"
  setup_sandbox

  if [ "$(uname -s)" = Darwin ]; then
    [ "$(uname -m)" = arm64 ] || skip "the Mac installer supports Apple Silicon only"
  else
    stub_uname Darwin arm64
  fi
  stub brew 'case "$1" in bundle) exit 1 ;; list) exit 0 ;; esac'
  stub curl
  stub clear

  # Copy the working tree, not a symlink: the installer resolves its own path
  # and insists on ~/dotfiles.
  cp -R "$REPO_ROOT" "$HOME/dotfiles"
  DOTFILES="$HOME/dotfiles"
  MAC="$DOTFILES/install_mac.sh"
}

run_mac() {
  run env -i HOME="$HOME" CALLS="$CALLS" PATH="$STUB_BIN:$BASE_PATH" "$MAC" "$@"
}

# destination|source for each module, as declared in install_mac.sh
module_links() {
  case "$1" in
    zsh) printf '%s\n' '.zshrc|stow/zsh/.zshrc' '.zprofile|stow/zsh/.zprofile' '.p10k.zsh|stow/zsh/.p10k.zsh' \
      '.local/bin/apps|stow/zsh/.local/bin/apps' ;;
    nvim) printf '%s\n' '.config/nvim|stow/nvim/.config/nvim' ;;
    tmux) printf '%s\n' '.tmux.conf|stow/tmux/.tmux.conf' \
      '.local/bin/tmux-sessionizer|stow/tmux/.local/bin/tmux-sessionizer' \
      '.local/bin/tmux_sessionizer.sh|stow/tmux/.local/bin/tmux-sessionizer' ;;
    ghostty) printf '%s\n' '.config/ghostty|stow/ghostty/.config/ghostty' ;;
    yabai) printf '%s\n' '.config/yabai|stow/yabai/.config/yabai' '.yabairc|stow/yabai/.yabairc' ;;
    skhd) printf '%s\n' '.config/skhd|stow/skhd/.config/skhd' '.skhdrc|stow/skhd/.skhdrc' ;;
    wm) module_links yabai; module_links skhd ;;
    bash) printf '%s\n' '.bashrc|stow/bash/.bashrc' ;;
    ideavim) printf '%s\n' '.ideavimrc|stow/ideavim/.ideavimrc' ;;
    ai) printf '%s\n' '.claude/CLAUDE.md|stow/ai/rules.md' '.codex/AGENTS.md|stow/ai/rules.md' ;;
    vscode) printf '%s\n' \
      'Library/Application Support/Code/User/settings.json|stow/vscode/Library/Application Support/Code/User/settings.json' \
      'Library/Application Support/Code/User/keybindings.json|stow/vscode/Library/Application Support/Code/User/keybindings.json' ;;
  esac
}

@test "--help prints usage and exits 0" {
  run_mac --help
  assert_status 0
  assert_output_contains "Usage: ./install_mac.sh"
}

@test "unknown options, modules and steps are rejected" {
  run_mac --bogus
  assert_status 1
  assert_output_contains "Unknown option"

  run_mac --module=bogus
  assert_status 1
  assert_output_contains "Unknown module"

  run_mac --from=bogus
  assert_status 1
  assert_output_contains "Unknown step"
}

@test "conflicting flags are rejected before anything runs" {
  before="$(home_snapshot)"
  for args in "--check --dry-run" "--check --from=links" "--check --update-tpm" "--module=zsh --from=links"; do
    # shellcheck disable=SC2086
    run_mac $args
    assert_status 1
  done
  [ "$(home_snapshot)" = "$before" ]
}

@test "refuses to install from a checkout outside ~/dotfiles" {
  before="$(home_snapshot)"
  run env -i HOME="$HOME" CALLS="$CALLS" PATH="$STUB_BIN:$BASE_PATH" "$REPO_ROOT/install_mac.sh" --module=zsh
  assert_status 1
  assert_output_contains "will not install from"
  [ "$(home_snapshot)" = "$before" ]
}

@test "refuses to run on a non-Mac or an Intel Mac" {
  stub_uname Linux x86_64
  run_mac --module=zsh
  assert_status 1
  assert_output_contains "macOS only"

  stub_uname Darwin x86_64
  run_mac --module=zsh
  assert_status 1
  assert_output_contains "Apple Silicon"
}

@test "--module links exactly that module's configs, for every module" {
  for module in zsh nvim tmux ghostty yabai skhd wm bash ideavim vscode ai; do
    rm -rf "$HOME/.config" "$HOME/.local" "$HOME/Library"
    find "$HOME" -maxdepth 1 -name '.*' -exec rm -rf {} +

    run_mac --module="$module"
    assert_status 0
    expected=0
    while IFS='|' read -r dest src; do
      assert_link_to "$HOME/$dest" "$DOTFILES/$src"
      expected=$((expected + 1))
    done < <(module_links "$module")
    # Nothing else may appear in HOME besides the links and their parents.
    links="$(find "$HOME" -path "$DOTFILES" -prune -o -type l -print | wc -l | tr -d ' ')"
    [ "$links" -eq "$expected" ] || { echo "module $module made $links links, expected $expected" >&2; return 1; }
  done
}

@test "--module is idempotent: a second run keeps links and makes no backups" {
  run_mac --module=zsh
  assert_status 0
  first="$(home_snapshot)"
  run_mac --module=zsh
  assert_status 0
  assert_output_contains "already linked"
  [ "$(home_snapshot)" = "$first" ]
}

@test "existing files and foreign links are backed up, never overwritten" {
  printf 'my own zshrc\n' >"$HOME/.zshrc"
  printf 'elsewhere\n' >"$SANDBOX/other"
  ln -s "$SANDBOX/other" "$HOME/.zprofile"

  run_mac --module=zsh
  assert_status 0
  assert_link_to "$HOME/.zshrc" "$DOTFILES/stow/zsh/.zshrc"
  assert_link_to "$HOME/.zprofile" "$DOTFILES/stow/zsh/.zprofile"

  zshrc_backup=( "$HOME"/.zshrc.bak.* )
  zprofile_backup=( "$HOME"/.zprofile.bak.* )
  [ "$(cat "${zshrc_backup[0]}")" = "my own zshrc" ]
  [ "$(readlink "${zprofile_backup[0]}")" = "$SANDBOX/other" ]
}

@test "--dry-run --module previews links without touching HOME" {
  printf 'keep me\n' >"$HOME/.zshrc"
  before="$(home_snapshot)"
  run_mac --dry-run --module=zsh
  assert_status 0
  assert_output_contains "[Dry Run]"
  [ "$(home_snapshot)" = "$before" ]
}

@test "--check is read-only and reports missing links with a failing status" {
  before="$(home_snapshot)"
  run_mac --check --module=nvim
  assert_status 1
  assert_output_contains "MISSING .config/nvim"
  [ "$(home_snapshot)" = "$before" ]
}

@test "--check passes once a module is linked and its tools exist" {
  stub nvim
  run_mac --module=nvim
  assert_status 0
  run_mac --check --module=nvim
  assert_status 0
  assert_output_contains "Check complete"
}

@test "a full --dry-run walks every stage and changes nothing" {
  before="$(home_snapshot)"
  run env -i HOME="$HOME" CALLS="$CALLS" TERM=dumb PATH="$STUB_BIN:$BASE_PATH" "$MAC" --dry-run
  assert_status 0
  for step in homebrew git clone packages zsh tmux links; do
    assert_output_contains "STEP: $step"
  done
  assert_output_contains "Setup complete"
  [ "$(home_snapshot)" = "$before" ]
  run grep -E '^brew (bundle install|pin|install)' "$CALLS"
  [ "$status" -ne 0 ]
}

@test "a full --dry-run works on a Mac that has no Homebrew yet" {
  rm "$STUB_BIN/brew"
  before="$(home_snapshot)"
  run env -i HOME="$HOME" CALLS="$CALLS" TERM=dumb PATH="$STUB_BIN:$BASE_PATH" "$MAC" --dry-run
  assert_status 0
  assert_output_contains "STEP: packages"
  assert_output_contains "Setup complete"
  [ "$(home_snapshot)" = "$before" ]
}

@test "the installer does not stop when the terminal cannot be cleared" {
  # e.g. TERM unset over ssh or in a script: `clear` fails, setup must go on.
  rm "$STUB_BIN/clear"
  run env -i HOME="$HOME" CALLS="$CALLS" PATH="$STUB_BIN:$BASE_PATH" "$MAC" --dry-run
  assert_status 0
  assert_output_contains "Setup complete"
}
