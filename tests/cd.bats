#!/usr/bin/env bats

@test "Mac cd never runs a chained command in the wrong directory" {
  command -v zsh >/dev/null || skip "zsh missing"
  load helpers/common
  setup_sandbox
  stub editor
  sed -n '/^function cd() {/,/^}/p' "$REPO_ROOT/stow/zsh/.zshrc" >"$HOME/cd"
  run env EDITOR="$STUB_BIN/editor" zsh -fc '
    source "$HOME/cd"
    cd "$HOME" || exit 1
    touch ./-notes
    cd missing && exit 2
    cd -notes && exit 3
    [[ $PWD == "$HOME" ]]
  '
  assert_status 0
  grep -Fx 'editor -- -notes' "$CALLS"
}
