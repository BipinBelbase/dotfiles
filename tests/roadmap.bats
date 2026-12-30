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
  while IFS='|' read -r platform dest src; do
    [[ "$platform" == both || "$platform" == "$system" ]] || continue
    mkdir -p "$HOME/$(dirname "$dest")"
    ln -s "$REPO_ROOT/./$src" "$HOME/$dest"
  done < "$REPO_ROOT/packages/links.txt"
  unlink "$STUB_BIN/code"
  run env PATH="$STUB_BIN:$PATH" "$REPO_ROOT/install.sh" --doctor
  assert_status 0
  assert_output_contains "OPTIONAL code"
  [ ! -s "$CALLS" ]
}
