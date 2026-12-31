#!/usr/bin/env bash
# Runs the whole test suite. Every test uses a throwaway HOME and stubbed
# package managers, so this is safe to run on your own machine.
#
# Needs: bats, python3. Optional (tests skip without them): zsh, shellcheck,
# tmux, lua/luac.
#   macOS:  brew install bats-core shellcheck tmux lua
#   Ubuntu: sudo apt-get install bats shellcheck zsh tmux lua5.4
set -euo pipefail

repo_root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)

if ! command -v bats >/dev/null 2>&1; then
  printf '%s\n' 'bats is not installed. See the top of tests/run.sh for how to install it.' >&2
  exit 1
fi

# macOS's per-user temp path can push nested Bats tmux sockets past 104 bytes.
if [[ $OSTYPE == darwin* ]]; then
  export TMPDIR=/tmp
fi

# Imported Python helpers must not leave bytecode in a review checkout.
export PYTHONDONTWRITEBYTECODE=1
exec bats "$@" "$repo_root/tests"
