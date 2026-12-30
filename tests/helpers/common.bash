# shellcheck shell=bash
# `status` and `output` are set by bats' `run`.
# shellcheck disable=SC2154
# Shared helpers for the bats suites. Every test runs against a throwaway
# HOME and a PATH whose first entry holds logging stubs, so no test can touch
# the real home directory, install packages, or reach the network.

REPO_ROOT="$(cd -- "$BATS_TEST_DIRNAME/.." && pwd -P)"
export REPO_ROOT
# Imported test helpers must not leave bytecode in the checkout.
export PYTHONDONTWRITEBYTECODE=1

# System directories only; Homebrew and user tool paths are left out on
# purpose so real package managers can never be reached by accident.
# shellcheck disable=SC2034 # used by the .bats files that load this
BASE_PATH="/usr/bin:/bin:/usr/sbin:/sbin"

setup_sandbox() {
  SANDBOX="$(mktemp -d "${BATS_TEST_TMPDIR:-${TMPDIR:-/tmp}}/sandbox.XXXXXX")"
  SANDBOX="$(cd -- "$SANDBOX" && pwd -P)"
  HOME="$SANDBOX/home"
  STUB_BIN="$SANDBOX/bin"
  CALLS="$SANDBOX/calls"
  mkdir -p "$HOME" "$STUB_BIN"
  : >"$CALLS"
  export HOME STUB_BIN CALLS SANDBOX
  # A different HOME is not enough when the calling shell exports these.
  unset XDG_CONFIG_HOME XDG_DATA_HOME XDG_STATE_HOME XDG_CACHE_HOME
  unset NVIM NVIM_APPNAME
  export ZDOTDIR="$HOME" NVIM_LOG_FILE="$SANDBOX/nvim.log"
  export XDG_RUNTIME_DIR="$SANDBOX/runtime" PYTHONDONTWRITEBYTECODE=1
  mkdir -m 700 "$XDG_RUNTIME_DIR"
}

# stub NAME [SHELL-BODY]
# Creates an executable that records "NAME args" in $CALLS and then runs
# SHELL-BODY (default: exit 0).
stub() {
  local name=$1 body=${2:-exit 0}
  {
    printf '#!/bin/sh\n'
    printf 'printf "%%s\\n" "%s $*" >> "$CALLS"\n' "$name"
    printf '%s\n' "$body"
  } >"$STUB_BIN/$name"
  chmod +x "$STUB_BIN/$name"
}

# Makes uname report a given kernel and machine, e.g. stub_uname Darwin arm64.
stub_uname() {
  local kernel=$1 machine=$2
  cat >"$STUB_BIN/uname" <<EOF
#!/bin/sh
case "\${1:-}" in
  -m) echo "$machine" ;;
  *) echo "$kernel" ;;
esac
EOF
  chmod +x "$STUB_BIN/uname"
}

# Prints every path under HOME, with link targets, in a stable order.
home_snapshot() {
  (
    cd -- "$HOME" || exit 1
    find . -print | LC_ALL=C sort | while IFS= read -r path; do
      if [ -L "$path" ]; then
        printf '%s -> %s\n' "$path" "$(readlink "$path")"
      else
        printf '%s\n' "$path"
      fi
    done
  )
}

# Fails unless PATH_ARG is a symlink that resolves to EXPECTED_TARGET.
assert_link_to() {
  local path=$1 expected=$2
  if [ ! -L "$path" ]; then
    printf 'expected a symlink: %s\n' "$path" >&2
    return 1
  fi
  if [ "$(resolve "$path")" != "$(resolve "$expected")" ]; then
    printf 'link %s resolves to %s, expected %s\n' "$path" "$(resolve "$path")" "$(resolve "$expected")" >&2
    return 1
  fi
}

# Portable realpath (macOS 12 has no `realpath`; python3 is on both runners).
resolve() {
  python3 -c 'import os, sys; print(os.path.realpath(sys.argv[1]))' "$1"
}

assert_output_contains() {
  case "$output" in
    *"$1"*) ;;
    *)
      printf 'expected output to contain: %s\n--- output ---\n%s\n' "$1" "$output" >&2
      return 1
      ;;
  esac
}

refute_output_contains() {
  case "$output" in
    *"$1"*)
      printf 'expected output NOT to contain: %s\n--- output ---\n%s\n' "$1" "$output" >&2
      return 1
      ;;
  esac
}

assert_status() {
  if [ "$status" -ne "$1" ]; then
    printf 'expected exit %s, got %s\n--- output ---\n%s\n' "$1" "$status" "$output" >&2
    return 1
  fi
}
