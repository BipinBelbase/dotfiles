#!/usr/bin/env bats

setup() {
  private_socket=''
}

teardown() {
  [[ -n $private_socket ]] || return 0
  tmux -S "$private_socket" kill-server 2>/dev/null || true
  rm -f "$private_socket"
  rmdir "${private_socket%/*}"
}

@test "real tmux tks rejects an abbreviated name and kills only an exact match" {
  command -v tmux >/dev/null || skip "tmux missing"
  command -v zsh >/dev/null || skip "zsh missing"
  load helpers/common
  setup_sandbox
  unset TMUX TMUX_PANE
  dir=$(mktemp -d /tmp/tks.XXXXXX)
  private_socket="$dir/server"
  tmux -S "$private_socket" -f /dev/null new-session -ds keep 'sleep 60'
  for rc in "$REPO_ROOT"/stow/{zsh,linux-zsh}/.zshrc; do
    tmux -S "$private_socket" new-session -ds api-server 'sleep 60'
    run env TMUX="$private_socket,0,0" HOMEBREW_PREFIX="$HOME" zsh -fic '
      source "$1"
      tks api && exit 1
      tks && exit 2
      tks api-server || exit 3
    ' zsh "$rc"
    assert_status 0
    [ "$(tmux -S "$private_socket" list-sessions -F '#S')" = keep ]
  done
}
