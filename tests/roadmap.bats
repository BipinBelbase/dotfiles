#!/usr/bin/env bats

setup() {
  load helpers/common
  setup_sandbox
  HOME="$SANDBOX/home with spaces"
  mkdir -p "$HOME/.config"
  for name in git curl tmux zsh fzf nvim brew sudo apt-get dnf pacman code ghostty; do
    stub "$name" 'exit 9'
  done
}

@test "doctor distinguishes correct, broken, wrong, directory, file and missing without calls or writes" {
  ln -s "$REPO_ROOT/stow/nvim/.config/nvim" "$HOME/.config/nvim"
  ln -s nowhere "$HOME/.ideavimrc"
  ln -s .config "$HOME/.tmux.conf"
  mkdir "$HOME/.bashrc"
  touch "$HOME/.zshrc"
  before=$(home_snapshot)
  run env PATH="$STUB_BIN:$PATH" "$REPO_ROOT/install.sh" --doctor
  assert_status 1
  for expected in 'OK ~/.config/nvim -> stow/nvim/.config/nvim' 'BROKEN ~/.ideavimrc -> stow/ideavim/.ideavimrc' 'WRONG ~/.tmux.conf' 'DIRECTORY ~/.bashrc' 'FILE ~/.zshrc' 'MISSING ~/.p10k.zsh'; do
    assert_output_contains "$expected"
  done
  [ ! -s "$CALLS" ]
  [ "$before" = "$(home_snapshot)" ]
}

@test "doctor accepts resolved links and missing optional executables" {
  system=linux
  if [[ $(uname -s) == Darwin ]]; then system=mac; fi
  if [[ "$system" == linux ]] && grep -Eq '^ID=(arch|manjaro|endeavouros|artix)$|^ID_LIKE=.*arch' /etc/os-release; then system=arch; fi
  while IFS='|' read -r platform dest src; do
    [[ "$platform" == both || "$platform" == "${system/arch/linux}" ]] || continue
    if [[ "$system" == arch ]]; then dest=${dest/.config\/Code\//.config\/Code - OSS\/}; fi
    mkdir -p "$HOME/$(dirname "$dest")"
    ln -s "$REPO_ROOT/./$src" "$HOME/$dest"
  done < "$REPO_ROOT/packages/links.txt"
  for tool in bash python3 dirname; do
    ln -s "$(command -v "$tool")" "$STUB_BIN/$tool"
  done
  unlink "$STUB_BIN/code"
  run env PATH="$STUB_BIN:$PATH" "$REPO_ROOT/install.sh" --doctor
  assert_status 0
  run env PATH="$STUB_BIN" "$REPO_ROOT/install.sh" --doctor
  assert_status 0
  assert_output_contains "OPTIONAL code absent"
  unlink "$STUB_BIN/git"
  run env PATH="$STUB_BIN" "$REPO_ROOT/install.sh" --doctor
  assert_status 1
  assert_output_contains "REQUIRED git absent"
  [ ! -s "$CALLS" ]
}

@test "ideavim plan, apply, verified rerun and guarded recovery" {
  entry="$REPO_ROOT/install.sh"
  echo original > "$HOME/.ideavimrc"
  before=$(home_snapshot)
  "$entry" --ideavim plan
  [ "$before" = "$(home_snapshot)" ]
  "$entry" --ideavim apply
  assert_link_to "$HOME/.ideavimrc" "$REPO_ROOT/stow/ideavim/.ideavimrc"
  before=$(home_snapshot)
  "$entry" --ideavim apply
  [ "$before" = "$(home_snapshot)" ]
  "$entry" --ideavim restore
  [ "$(cat "$HOME/.ideavimrc")" = original ]
  [ ! -e "$HOME/.dotfiles-ideavim/original" ]
  "$entry" --ideavim resume
  unlink "$HOME/.ideavimrc"
  echo newer > "$HOME/.ideavimrc"
  run "$entry" --ideavim restore
  assert_status 1
  [ "$(cat "$HOME/.ideavimrc")" = newer ]
  [ "$(cat "$HOME/.dotfiles-ideavim/original")" = original ]
}

@test "ideavim interruption before backup, after backup and after link" {
  for point in link symlink_to samefile; do
    export HOME="$SANDBOX/$point"
    mkdir "$HOME"
    echo original > "$HOME/.ideavimrc"
    run python3 -ISB - "$REPO_ROOT/tools/ideavim.py" "$point" <<'PY'
import pathlib, os, runpy, sys
from unittest.mock import patch
_, script, point = sys.argv
sys.argv = [script, "apply"]
with patch.object(os if point == "link" else pathlib.Path, point, side_effect=OSError("injected")):
    runpy.run_path(script, run_name="__main__")
PY
    assert_status 1
    assert_output_contains injected
    if [[ "$point" == symlink_to ]]; then
      [ ! -e "$HOME/.ideavimrc" ]
      "$REPO_ROOT/install.sh" --ideavim restore
      [ "$(cat "$HOME/.ideavimrc")" = original ]
    fi
    "$REPO_ROOT/install.sh" --ideavim resume
    assert_link_to "$HOME/.ideavimrc" "$REPO_ROOT/stow/ideavim/.ideavimrc"
    [ "$(cat "$HOME/.dotfiles-ideavim/original")" = original ]
  done
}

@test "ideavim refuses contention, stale backups and unrelated symlinks" {
  entry="$REPO_ROOT/install.sh"
  ln -s nowhere "$HOME/.ideavimrc"
  run "$entry" --ideavim apply
  assert_status 1
  [ "$(readlink "$HOME/.ideavimrc")" = nowhere ]
  unlink "$HOME/.ideavimrc"
  echo original > "$HOME/.ideavimrc"
  run python3 -ISB - "$entry" <<'PY'
import os, fcntl, subprocess, sys
fd = os.open(os.environ["HOME"], os.O_RDONLY)
fcntl.flock(fd, fcntl.LOCK_EX)
sys.exit(subprocess.call([sys.argv[1], "--ideavim", "apply"]))
PY
  assert_status 1
  [ ! -e "$HOME/.dotfiles-ideavim" ]
  "$entry" --ideavim apply
  echo newer > "$HOME/.dotfiles-ideavim/original"
  run "$entry" --ideavim restore
  assert_status 1
  assert_output_contains 'backup changed'
  assert_link_to "$HOME/.ideavimrc" "$REPO_ROOT/stow/ideavim/.ideavimrc"
}

@test "ideavim leaves no config after restoring an initially empty home" {
  "$REPO_ROOT/install.sh" --ideavim apply
  assert_link_to "$HOME/.ideavimrc" "$REPO_ROOT/stow/ideavim/.ideavimrc"
  "$REPO_ROOT/install.sh" --ideavim restore
  [ ! -L "$HOME/.ideavimrc" ]
  [ ! -e "$HOME/.ideavimrc" ]
}

@test "doctor refuses empty link or command inventories" {
  local repo="$SANDBOX/empty inventory"
  mkdir -p "$repo/tools" "$repo/packages"
  cp "$REPO_ROOT/install.sh" "$repo/"
  cp "$REPO_ROOT/tools/doctor.py" "$repo/tools/"
  cp "$REPO_ROOT/packages/core.txt" "$repo/packages/"
  : > "$repo/packages/links.txt"
  run env PATH="$STUB_BIN:$PATH" "$repo/install.sh" --doctor
  assert_status 1
  assert_output_contains "Missing managed links or core commands"
  cp "$REPO_ROOT/packages/links.txt" "$repo/packages/"
  : > "$repo/packages/core.txt"
  run env PATH="$STUB_BIN:$PATH" "$repo/install.sh" --doctor
  assert_status 1
  assert_output_contains "Missing managed links or core commands"
  [ ! -s "$CALLS" ]
}

@test "ideavim refuses a shared original and detects edits through the managed link" {
  local repo="$SANDBOX/review" source
  mkdir -p "$repo/tools" "$repo/packages" "$repo/stow/ideavim"
  cp "$REPO_ROOT/install.sh" "$repo/"
  cp "$REPO_ROOT/tools/ideavim.py" "$repo/tools/"
  cp "$REPO_ROOT/packages/links.txt" "$repo/packages/"
  source="$repo/stow/ideavim/.ideavimrc"
  echo source > "$source"
  ln "$source" "$HOME/.ideavimrc"
  run "$repo/install.sh" --ideavim apply
  assert_status 1
  assert_output_contains 'other hard links'
  [ ! -e "$HOME/.dotfiles-ideavim" ]
  unlink "$HOME/.ideavimrc"
  echo original > "$HOME/.ideavimrc"
  "$repo/install.sh" --ideavim apply
  echo edited > "$HOME/.ideavimrc"
  for action in apply resume restore; do
    run "$repo/install.sh" --ideavim "$action"
    assert_status 1
    assert_output_contains "plan changed"
    assert_link_to "$HOME/.ideavimrc" "$source"
    [ "$(cat "$source")" = edited ]
    [ "$(cat "$HOME/.dotfiles-ideavim/original")" = original ]
  done
}

@test "ideavim refuses a malformed original identity before unlinking" {
  "$REPO_ROOT/install.sh" --ideavim apply
  local record="$HOME/.dotfiles-ideavim/plan.json"
  sed 's/, null]$/, []]/' "$record" > "$record.bad"
  mv "$record.bad" "$record"
  run "$REPO_ROOT/install.sh" --ideavim restore
  assert_status 1
  assert_output_contains "invalid original identity"
  assert_link_to "$HOME/.ideavimrc" "$REPO_ROOT/stow/ideavim/.ideavimrc"
}

@test "ideavim accepts both transfer names but stops on an extra backup alias" {
  local backup="$HOME/.dotfiles-ideavim/original"
  echo original > "$HOME/.ideavimrc"
  "$REPO_ROOT/install.sh" --ideavim apply
  ln "$backup" "$HOME/extra"
  run "$REPO_ROOT/install.sh" --ideavim restore
  assert_status 1
  assert_output_contains "other hard links"
  assert_link_to "$HOME/.ideavimrc" "$REPO_ROOT/stow/ideavim/.ideavimrc"
  unlink "$HOME/extra"
  unlink "$HOME/.ideavimrc"
  ln "$backup" "$HOME/.ideavimrc"
  "$REPO_ROOT/install.sh" --ideavim resume
  "$REPO_ROOT/install.sh" --ideavim restore
  [ "$(cat "$HOME/.ideavimrc")" = original ]
  [ ! -e "$backup" ]
}
