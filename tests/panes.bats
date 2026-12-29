#!/usr/bin/env bats

@test "real tmux windows and splits start beside the active pane, even with spaces" {
  command -v tmux >/dev/null || skip "tmux missing"
  for profile in tmux linux-tmux; do
    python3 -B "$BATS_TEST_DIRNAME/panes.py" "$profile"
  done
}
