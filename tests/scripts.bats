#!/usr/bin/env bats
# The helper commands that get linked into ~/.local/bin.

setup() {
  load helpers/common
  setup_sandbox
  LINUX_BIN="$REPO_ROOT/stow/linux-tmux/.local/bin"
  MAC_SESSIONIZER="$REPO_ROOT/stow/tmux/.local/bin/tmux-sessionizer"
  mkdir -p "$HOME/code/my.project:v2"
  # A PATH with only the stubs and bash, so no real helper can be picked up.
  ln -s "$(command -v bash)" "$STUB_BIN/bash"
  for tool in find basename tr cat; do
    ln -s "$(command -v "$tool")" "$STUB_BIN/$tool"
  done
}

run_isolated() {
  run env -i HOME="$HOME" CALLS="$CALLS" PATH="$STUB_BIN" "$@"
}

@test "Linux sessionizer: needs fzf" {
  stub tmux
  run_isolated "$LINUX_BIN/tmux-sessionizer"
  assert_status 1
  assert_output_contains "requires fzf"
}

@test "Linux sessionizer: cancelling the picker does nothing" {
  stub fzf 'cat >/dev/null; exit 130'
  stub tmux
  run_isolated "$LINUX_BIN/tmux-sessionizer"
  assert_status 0
  # Looking at the open sessions is fine; changing anything is not.
  run grep '^tmux' "$CALLS"
  [ "$(grep -vc '^tmux list-sessions ' <<<"$output")" -eq 0 ]
}

@test "Linux sessionizer: outside tmux it attaches to a safely named session" {
  stub fzf "cat >/dev/null; echo '$HOME/code/my.project:v2'"
  stub tmux
  run_isolated "$LINUX_BIN/tmux-sessionizer"
  assert_status 0
  grep -Fx "tmux new-session -A -s my_project_v2 -c $HOME/code/my.project:v2" "$CALLS"
}

@test "Linux sessionizer: inside tmux it creates the session if needed and switches" {
  stub fzf "cat >/dev/null; echo '$HOME/code/my.project:v2'"
  stub tmux 'case "$1" in has-session) exit 1 ;; esac'
  run env -i HOME="$HOME" CALLS="$CALLS" TMUX=/tmp/fake,1,0 PATH="$STUB_BIN" "$LINUX_BIN/tmux-sessionizer"
  assert_status 0
  grep -Fx "tmux new-session -ds my_project_v2 -c $HOME/code/my.project:v2" "$CALLS"
  grep -Fx "tmux switch-client -t =my_project_v2" "$CALLS"
}

@test "Linux sessionizer: a pick made before the directory scan finishes still opens" {
  # fzf answers as soon as the user picks, often while find is still
  # listing directories. find is then cut off with SIGPIPE; that must not
  # throw the user's choice away.
  for i in $(seq 1 3000); do mkdir -p "$HOME/many/directory-number-$i"; done
  stub fzf "echo '$HOME/code/my.project:v2'"
  stub tmux
  run_isolated "$LINUX_BIN/tmux-sessionizer"
  assert_status 0
  grep -Fx "tmux new-session -A -s my_project_v2 -c $HOME/code/my.project:v2" "$CALLS"
}

@test "Mac sessionizer: outside tmux it attaches, inside it switches (colons made safe)" {
  stub fzf "cat >/dev/null; echo '$HOME/code/my.project:v2'"
  stub tmux 'case "$1" in has-session) exit 1 ;; esac'
  run_isolated "$MAC_SESSIONIZER"
  assert_status 0
  grep -Fx "tmux new-session -A -s my_project_v2 -c $HOME/code/my.project:v2" "$CALLS"

  : >"$CALLS"
  run env -i HOME="$HOME" CALLS="$CALLS" TMUX=/tmp/fake,1,0 PATH="$STUB_BIN" "$MAC_SESSIONIZER"
  assert_status 0
  grep -Fx "tmux new-session -ds my_project_v2 -c $HOME/code/my.project:v2" "$CALLS"
  grep -Fx "tmux switch-client -t =my_project_v2" "$CALLS"
}

@test "Mac sessionizer: cancelling the picker does nothing" {
  stub fzf 'cat >/dev/null; exit 130'
  stub tmux
  run_isolated "$MAC_SESSIONIZER"
  assert_status 0
  # Looking at the open sessions is fine; changing anything is not.
  run grep '^tmux' "$CALLS"
  [ "$(grep -vc '^tmux list-sessions ' <<<"$output")" -eq 0 ]
}

@test "dotfiles-copy uses wl-copy on Wayland and xclip on X11" {
  stub wl-copy 'cat >"$CALLS.clip"'
  run env -i CALLS="$CALLS" WAYLAND_DISPLAY=wayland-0 PATH="$STUB_BIN" /bin/sh -c "printf hello | '$LINUX_BIN/dotfiles-copy'"
  assert_status 0
  [ "$(cat "$CALLS.clip")" = hello ]

  rm "$STUB_BIN/wl-copy"
  stub xclip 'cat >"$CALLS.clip"'
  run env -i CALLS="$CALLS" DISPLAY=:0 PATH="$STUB_BIN" /bin/sh -c "printf world | '$LINUX_BIN/dotfiles-copy'"
  assert_status 0
  grep -Fx "xclip -selection clipboard -in" "$CALLS"
  [ "$(cat "$CALLS.clip")" = world ]
}

@test "dotfiles-copy fails clearly when no clipboard is available" {
  stub wl-copy
  run_isolated "$LINUX_BIN/dotfiles-copy"
  assert_status 1
  assert_output_contains "No Linux clipboard helper"
}

@test "dotfiles-open and open hand their arguments to xdg-open" {
  stub xdg-open
  for helper in dotfiles-open open; do
    : >"$CALLS"
    run_isolated "$LINUX_BIN/$helper" "/some path/file.txt"
    assert_status 0
    grep -Fx "xdg-open /some path/file.txt" "$CALLS"
  done
}

@test "dotfiles-open falls back to gio, then fails clearly" {
  stub gio
  run_isolated "$LINUX_BIN/dotfiles-open" file.txt
  assert_status 0
  grep -Fx "gio open file.txt" "$CALLS"

  rm "$STUB_BIN/gio"
  run_isolated "$LINUX_BIN/dotfiles-open" file.txt
  assert_status 1
  assert_output_contains "Neither xdg-open nor gio"
}
