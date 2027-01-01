#!/usr/bin/env bats

@test "vim and nvim reach the same editor with spaces and flags intact" {
  command -v zsh >/dev/null || skip "zsh missing"
  load helpers/common
  setup_sandbox
  stub nvim 'printf "%s\n" "$#" >> "$CALLS"'
  for rc in "$REPO_ROOT"/stow/{zsh,linux-zsh}/.zshrc; do
    : > "$CALLS"
    # Source the profile with no user plugins or external configuration.
    run env PATH="$STUB_BIN:$PATH" NO_TMUX=1 HOMEBREW_PREFIX="$HOME" zsh -fic '
      source "$1" 2>/dev/null
      ! alias v >/dev/null 2>&1 || exit 3
      eval "vim -- \"two words\"; vim -r file; nvim --version"
    ' zsh "$rc"
    assert_status 0
    [ "$(cat "$CALLS")" = "$(printf 'nvim -- two words\n2\nnvim -r file\n2\nnvim --version\n1')" ]
  done
}

@test "Neovim accepts Space q q with pauses without starting a macro" {
  command -v nvim >/dev/null || skip "Neovim missing"
  load helpers/common
  setup_sandbox
  nvim --headless -u NONE -i NONE -c 'if !has("nvim-0.11") | cquit | endif' -c qa || skip "needs Neovim 0.11"
  # Exercise the actual options without installing LazyVim or relying on which-key.
  command -v tmux >/dev/null || skip "tmux missing"
  PYTHONPATH="$BATS_TEST_DIRNAME" python3 - <<'PYTHON'
import tempfile, time
from sessionizer_client import Lab, REPO

with tempfile.TemporaryDirectory(dir="/tmp") as directory:
    lab = Lab("tmux", directory)
    try:
        lab.inner("-f", "/dev/null", "new-session", "-ds", "keep", "sleep 30")
        lab.inner("new-session", "-ds", "editor", "-c", str(lab.home),
                  "nvim", "-i", "NONE", "--noplugin", "-u",
                  str(REPO / "stow/nvim/.config/nvim/lua/config/options.lua"),
                  "-c", "let mapleader = ' '", "-c", "nnoremap <leader>qq <Cmd>qa<CR>",
                  "-c", "autocmd RecordingEnter * call writefile(['recording'], 'macro')",
                  "-c", "autocmd VimEnter * call writefile(['ready'], 'ready')")
        deadline = time.monotonic() + 5
        while not (lab.home / "ready").exists():
            assert time.monotonic() < deadline, "editor startup"
            time.sleep(.02)
        lab.inner("send-keys", "-t", "=editor:", "Space")
        for _ in range(2):
            time.sleep(.35)
            lab.inner("send-keys", "-t", "=editor:", "q")
        deadline = time.monotonic() + 5
        while lab.sessions() != {"keep"}:
            assert not (lab.home / "macro").exists(), "quit keys started macro recording"
            assert time.monotonic() < deadline, "editor did not quit"
            time.sleep(.02)
    finally:
        lab.stop()
PYTHON
}

@test "Neovim Space rr treats apostrophes and shell syntax in filenames literally" {
  command -v nvim >/dev/null || skip "Neovim missing"
  command -v python3 >/dev/null || skip "Python missing"
  load helpers/common
  setup_sandbox
  nvim --headless -u NONE -i NONE -c 'if !has("nvim-0.10") | cquit | endif' -c qa || skip "needs Neovim 0.10"
  run env RUNNER_REPO="$REPO_ROOT" RUNNER_TEST_DIR="$SANDBOX" RUNNER_SCENARIO=quoted \
    nvim --headless -u NONE -i NONE --noplugin -l "$REPO_ROOT/tests/nvim_runner.lua"
  assert_status 0
}

@test "Neovim Space rr normal-mode q closes the floating terminal" {
  command -v nvim >/dev/null || skip "Neovim missing"
  command -v python3 >/dev/null || skip "Python missing"
  load helpers/common
  setup_sandbox
  nvim --headless -u NONE -i NONE -c 'if !has("nvim-0.10") | cquit | endif' -c qa || skip "needs Neovim 0.10"
  run env RUNNER_REPO="$REPO_ROOT" RUNNER_TEST_DIR="$SANDBOX" RUNNER_SCENARIO=close \
    nvim --headless -u NONE -i NONE --noplugin -l "$REPO_ROOT/tests/nvim_runner.lua"
  assert_status 0
}

@test "Neovim Space rr compiles and runs C files with literal shell characters" {
  command -v nvim >/dev/null || skip "Neovim missing"
  command -v gcc >/dev/null || skip "gcc missing"
  load helpers/common
  setup_sandbox
  nvim --headless -u NONE -i NONE -c 'if !has("nvim-0.10") | cquit | endif' -c qa || skip "needs Neovim 0.10"
  run env RUNNER_REPO="$REPO_ROOT" RUNNER_TEST_DIR="$SANDBOX" RUNNER_SCENARIO=compile \
    nvim --headless -u NONE -i NONE --noplugin -l "$REPO_ROOT/tests/nvim_runner.lua"
  assert_status 0
}

@test "Neovim Space rr compiles and runs C++ files with literal shell characters" {
  command -v nvim >/dev/null || skip "Neovim missing"
  command -v g++ >/dev/null || skip "g++ missing"
  load helpers/common
  setup_sandbox
  nvim --headless -u NONE -i NONE -c 'if !has("nvim-0.10") | cquit | endif' -c qa || skip "needs Neovim 0.10"
  run env RUNNER_REPO="$REPO_ROOT" RUNNER_TEST_DIR="$SANDBOX" RUNNER_SCENARIO=cpp \
    nvim --headless -u NONE -i NONE --noplugin -l "$REPO_ROOT/tests/nvim_runner.lua"
  assert_status 0
}

@test "Neovim Space rr runs Python in the uv project, then the nearest .venv" {
  command -v nvim >/dev/null || skip "Neovim missing"
  load helpers/common
  setup_sandbox
  nvim --headless -u NONE -i NONE -c 'if !has("nvim-0.10") | cquit | endif' -c qa || skip "needs Neovim 0.10"
  for scenario in uv venv; do
    mkdir -p "$SANDBOX/$scenario"
    run env RUNNER_REPO="$REPO_ROOT" RUNNER_TEST_DIR="$SANDBOX/$scenario" RUNNER_SCENARIO="$scenario" \
      nvim --headless -u NONE -i NONE --noplugin -l "$REPO_ROOT/tests/nvim_runner.lua"
    assert_status 0
  done
}

@test "Neovim Space rr builds a Dockerfile and runs a Makefile's first target" {
  command -v nvim >/dev/null || skip "Neovim missing"
  load helpers/common
  setup_sandbox
  nvim --headless -u NONE -i NONE -c 'if !has("nvim-0.10") | cquit | endif' -c qa || skip "needs Neovim 0.10"
  for scenario in dockerfile make; do
    mkdir -p "$SANDBOX/$scenario"
    run env RUNNER_REPO="$REPO_ROOT" RUNNER_TEST_DIR="$SANDBOX/$scenario" RUNNER_SCENARIO="$scenario" \
      nvim --headless -u NONE -i NONE --noplugin -l "$REPO_ROOT/tests/nvim_runner.lua"
    assert_status 0
  done
}

@test "Neovim gives Pyright the project's own .venv" {
  command -v nvim >/dev/null || skip "Neovim missing"
  load helpers/common
  setup_sandbox
  nvim --headless -u NONE -i NONE -c 'if !has("nvim-0.10") | cquit | endif' -c qa || skip "needs Neovim 0.10"
  mkdir -p "$SANDBOX/project/.venv/bin" "$SANDBOX/project/package" "$SANDBOX/plain"
  printf '#!/bin/sh\n' >"$SANDBOX/project/.venv/bin/python"
  chmod +x "$SANDBOX/project/.venv/bin/python"
  cat >"$SANDBOX/check.lua" <<'LUA'
local repo, sandbox = arg[1], arg[2]
local pyright
for _, spec in ipairs(dofile(repo .. "/stow/nvim/.config/nvim/lua/plugins/lsp_masons.lua")) do
  if spec[1] == "neovim/nvim-lspconfig" then pyright = spec.opts.servers.pyright end
end
local function python(root)
  local config = { root_dir = root, settings = {} }
  pyright.before_init({}, config)
  return config.settings.python and config.settings.python.pythonPath
end
assert(python(sandbox .. "/project/package") == sandbox .. "/project/.venv/bin/python")
assert(python(sandbox .. "/plain") == nil)
assert(python(nil) == nil)
LUA
  run nvim --headless -u NONE -i NONE -l "$SANDBOX/check.lua" "$REPO_ROOT" "$SANDBOX"
  assert_status 0
}

@test "Neovim on-demand AI uses explicit scopes, guarded review and isolated native terminals" {
  command -v nvim >/dev/null || skip "Neovim missing"
  load helpers/common
  setup_sandbox
  nvim --headless -u NONE -i NONE -c 'if !has("nvim-0.12") | cquit | endif' -c qa || skip "needs Neovim 0.12"
  run env -u CODEX_HOME -u CLAUDE_CONFIG_DIR nvim --headless -u NONE -i NONE --noplugin -l "$REPO_ROOT/tests/nvim_ai.lua"
  assert_status 0
}

@test "Neovim Space tt ends idle shells and checks before stopping active jobs" {
  command -v nvim >/dev/null || skip "Neovim missing"
  load helpers/common
  setup_sandbox
  nvim --headless -u NONE -i NONE -c 'if !has("nvim-0.10") | cquit | endif' -c qa || skip "needs Neovim 0.10"
  printf '%s\n' '#!/bin/sh' 'exec /bin/bash --noprofile --norc -i' > "$STUB_BIN/bash"
  chmod +x "$STUB_BIN/bash"
  run env SHELL="$STUB_BIN/bash" BASH_ENV= nvim --headless -u NONE -i NONE --noplugin -l "$REPO_ROOT/tests/nvim_shell.lua"
  assert_status 0
  [ -f "$HOME/checked" ]
  if [[ -x /bin/zsh ]]; then
    mv "$HOME/checked" "$HOME/bash-checked"
    printf '%s\n' '#!/bin/sh' 'exec /bin/zsh -f -i' > "$STUB_BIN/zsh"
    chmod +x "$STUB_BIN/zsh"
    run env SHELL="$STUB_BIN/zsh" nvim --headless -u NONE -i NONE --noplugin -l "$REPO_ROOT/tests/nvim_shell.lua"
    assert_status 0
    [ -f "$HOME/checked" ]
  fi
}

@test "Neovim Harpoon preserves separately saved pins across directories and restarts" {
  command -v nvim >/dev/null || skip "Neovim missing"
  [[ -d ${NVIM_TEST_PLUGINS:-}/harpoon && -d ${NVIM_TEST_PLUGINS:-}/plenary.nvim ]] || skip "provide NVIM_TEST_PLUGINS with pinned Harpoon and Plenary"
  load helpers/common
  setup_sandbox
  for folder in A B; do
    mkdir "$SANDBOX/$folder"
    touch "$SANDBOX/$folder/one.lua" "$SANDBOX/$folder/two.lua"
    run nvim --headless -u NONE -i NONE --noplugin -l "$REPO_ROOT/tests/nvim_pins.lua" "$folder"
    assert_status 0
  done
  for order in AB BA; do
    run nvim --headless -u NONE -i NONE --noplugin -l "$REPO_ROOT/tests/nvim_pins.lua" "$order"
    assert_status 0
  done
}

@test "Neovim exit cancels a resistant AI request and its child" {
  command -v nvim >/dev/null || skip "Neovim missing"
  load helpers/common
  setup_sandbox
  nvim --headless -u NONE -i NONE -c 'if !has("nvim-0.12") | cquit | endif' -c qa || skip "needs Neovim 0.12"
  run env -u CODEX_HOME -u CLAUDE_CONFIG_DIR AI_SHUTDOWN=1 nvim --headless -u NONE -i NONE --noplugin -l "$REPO_ROOT/tests/nvim_ai.lua"
  assert_status 0
  read -r parent child < "$HOME/pair"
  for pid in "$parent" "$child"; do
    for ((attempt = 0; attempt < 40; attempt++)); do
      state=$(ps -p "$pid" -o state= 2>/dev/null || true)
      [[ -z $state || $state = Z* ]] && break
      sleep 0.05
    done
    [[ -z $state || $state = Z* ]]
  done
}

@test "Neovim Ctrl+n prefers Blink in both LSP attachment orders" {
  command -v nvim >/dev/null || skip "Neovim missing"
  [[ -d ${NVIM_TEST_PLUGINS:-}/blink.cmp ]] || skip "provide NVIM_TEST_PLUGINS with pinned Blink"
  load helpers/common
  setup_sandbox
  nvim --headless -u NONE -i NONE -c 'if !has("nvim-0.11") | cquit | endif' -c qa || skip "needs Neovim 0.11"
  run nvim --headless -u NONE -i NONE --noplugin -l "$REPO_ROOT/tests/nvim_completion.lua"
  assert_status 0
}
