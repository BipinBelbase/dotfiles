#!/usr/bin/env bats

@test "prefix status hint appears in real clients without intercepting bindings" {
  command -v tmux >/dev/null || skip "tmux missing"
  run python3 "$BATS_TEST_DIRNAME/prefix_hints.py"
  [ "$status" -ne 77 ] || skip "private Unix socket blocked by environment"
  [ "$status" -eq 0 ] || { printf '%s\n' "$output"; return 1; }
}

@test "both profiles use the same hint without adding prefix timing or interception" {
  for profile in tmux linux-tmux; do
    config="$BATS_TEST_DIRNAME/../stow/$profile/.tmux.conf"
    grep -Fq '#{?client_prefix,#[fg=yellow]PREFIX / keys  f find  d sessions#[default],' "$config"
    grep -Eq '^set(-option)? -g prefix C-Space$' "$config"
    grep -Fq 'bind-key C-Space send-prefix' "$config"
    grep -Eq '^bind(-key)? Tab switch-client -l$' "$config"
    grep -Eq '^bind / .*--keys' "$config"
    ! grep -Eq '^set(-option)? .*prefix-timeout|^bind(-key)? -n C-Space' "$config"
  done
}
