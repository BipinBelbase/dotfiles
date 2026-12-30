#!/usr/bin/env bats

@test "prefix keeps normal status in real clients and preserves bindings" {
  command -v tmux >/dev/null || skip "tmux missing"
  run python3 "$BATS_TEST_DIRNAME/prefix_menu.py"
  [ "$status" -ne 77 ] || skip "private Unix socket blocked by environment"
  [ "$status" -eq 0 ] || { printf '%s\n' "$output"; return 1; }
}

@test "both profiles keep clock and both guide bindings without prefix interception" {
  for profile in tmux linux-tmux; do
    config="$BATS_TEST_DIRNAME/../stow/$profile/.tmux.conf"
    if grep -Eq 'client_prefix|PREFIX / keys' "$config"; then return 1; fi
    grep -Fq '%Y-%m-%d %H:%M' "$config"
    grep -Eq '^set(-option)? -g prefix C-Space$' "$config"
    grep -Fq 'bind-key C-Space send-prefix' "$config"
    grep -Eq '^bind(-key)? Tab switch-client -l$' "$config"
    grep -Eq '^bind / .*--keys' "$config"
    grep -Eq '^bind \? .*--keys' "$config"
    if grep -Eq '^set(-option)? .*prefix-timeout|^bind(-key)? -n C-Space' "$config"; then return 1; fi
  done
}
