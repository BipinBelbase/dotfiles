#!/usr/bin/env bats
# The two checks that existed before this suite, run through bats so one
# command covers everything.

setup() {
  load helpers/common
  setup_sandbox
  cd "$REPO_ROOT" || return 1
}

@test "window manager shortcuts (tests/test_window_manager.py)" {
  run python3 tests/test_window_manager.py
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
}

@test "debugger key mappings (tests/test_debugging.lua)" {
  lua=
  for candidate in lua lua5.4 lua5.3 lua5.1 luajit; do
    if command -v "$candidate" >/dev/null; then lua=$candidate; break; fi
  done
  if [ -n "$lua" ]; then
    run "$lua" tests/test_debugging.lua
  elif command -v nvim >/dev/null; then
    run nvim --headless -u NONE -i NONE --noplugin -c 'luafile tests/test_debugging.lua' -c qa
  else
    skip "no Lua interpreter or Neovim available"
  fi
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
  [[ "$output" == *PASS* ]]
}
