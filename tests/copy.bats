#!/usr/bin/env bats

@test "real tmux passes Escape through and copies a vi selection with Prefix [" {
  command -v tmux >/dev/null || skip "tmux missing"
  python3 -B "$BATS_TEST_DIRNAME/copy_keys.py"
}
