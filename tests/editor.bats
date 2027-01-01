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

# review_keys KEYS: run Git's difftool on every changed file and press KEYS in each.
review_keys() {
  rm -f "$SANDBOX/open" "$SANDBOX/errors" "$SANDBOX/seen"
  REVIEW_KEYS=$1 git -C "$project" -c diff.tool=t -c difftool.prompt=false -c difftool.trustExitCode=true \
    -c "difftool.t.cmd=nvim --headless -u NONE -i NONE -n -d \"\$LOCAL\" \"\$REMOTE\" -S '$REPO_ROOT/stow/nvim/.config/nvim/review.vim' -S '$REPO_ROOT/tests/nvim_review.vim'" \
    difftool --diff-filter=M </dev/null >/dev/null 2>&1 || true
  [[ ! -e $SANDBOX/errors ]] || { cat "$SANDBOX/errors"; return 1; }
}

@test "Neovim side-by-side check answers changes and lines, undoes, closes itself and never stages" {
  command -v nvim >/dev/null || skip "Neovim missing"
  load helpers/common
  setup_sandbox
  nvim --headless -u NONE -i NONE -c 'if !has("nvim-0.10") | cquit | endif' -c qa || skip "needs Neovim 0.10"
  project="$SANDBOX/my project"
  mkdir -p "$project/sub dir"
  file="$project/sub dir/a.txt"
  git -C "$project" init -q
  printf '%s\n' 1 2 3 4 5 6 7 8 >"$file"
  cp "$file" "$SANDBOX/old"
  git -C "$project" add .
  git -C "$project" -c user.name=T -c user.email=t@example.invalid commit -qm base

  # No to everything restores the file, for edits, removals and additions anywhere.
  for new in "X 2 3 4 5 6 7 8" "3 4 5 6 7 8" "1 2 3 4 5 6" "1 2 7 8" "0 1 2 3 4 5 6 7 8" \
    "1 2 3 4 5 6 7 8 9" "1 2 3 x 4 5 6 7 8" "X 2 3 5 6 7 y 8 9"; do
    tr ' ' '\n' <<<"$new" >"$file"
    review_keys nnnn
    cmp "$file" "$SANDBOX/old" || { echo "not restored: $new"; return 1; }
    [[ ! -e $SANDBOX/open ]] || { echo "stayed open after no: $new"; return 1; }
    tr ' ' '\n' <<<"$new" >"$file"
    cp "$file" "$SANDBOX/new"
    review_keys yyyy
    cmp "$file" "$SANDBOX/new" || { echo "yes changed the file: $new"; return 1; }
    [[ ! -e $SANDBOX/open ]] || { echo "stayed open after yes: $new"; return 1; }
  done

  check() { # NEW KEYS EXPECTED open|closed
    tr ' ' '\n' <<<"$1" >"$file"
    review_keys "$2"
    [[ $(paste -sd' ' "$file") == "$3" ]] || { echo "$1 + $2 gave: $(paste -sd' ' "$file")"; return 1; }
    if [[ $4 == open ]]; then [[ -e $SANDBOX/open ]]; else [[ ! -e $SANDBOX/open ]]; fi || { echo "$1 + $2 not $4"; return 1; }
  }
  check "A 2 3 4 B 6 7 C" yny "A 2 3 4 5 6 7 C" closed
  check "1 A B C 5 6 7 8" '3G\<Esc>Vn' "1 A 3 C 5 6 7 8" open
  check "1 A B C 5 6 7 8" '3G\<Esc>Vny2Gyy' "1 A 3 C 5 6 7 8" closed
  check "A 2 3 4 B 6 7 8" nu "A 2 3 4 B 6 7 8" open
  check "A 2 3 4 B 6 7 8" yuuu "A 2 3 4 B 6 7 8" open
  check "A 2 3 4 B 6 7 8" 'AZ\<Esc>u' "A 2 3 4 B 6 7 8" open
  check "A 2 3 4 B 6 7 8" 'AZ\<Esc>yy' "AZ 2 3 4 B 6 7 8" closed
  # A skipped change above comes back after the last one.
  check "A 2 3 4 B 6 7 8" 'Gkkknn' "1 2 3 4 5 6 7 8" closed

  # Each changed file opens in turn. Q stops and keeps the rest untouched.
  printf 'one\n' >"$project/b.txt"
  git -C "$project" add b.txt
  printf 'ONE\n' >"$project/b.txt"
  printf '%s\n' A 2 3 4 5 6 7 8 >"$file"
  staged=$(git -C "$project" ls-files -s)
  review_keys Q
  [[ $(cat "$project/b.txt") == ONE && $(head -1 "$file") == A && ! -e $SANDBOX/open ]] || return 1
  [[ $(wc -l <"$SANDBOX/seen") -eq 1 ]] || { echo "Q opened the next file"; return 1; }
  review_keys n
  [[ $(wc -l <"$SANDBOX/seen") -eq 2 ]] || { echo "the next file did not open"; return 1; }
  [[ $(cat "$project/b.txt") == one && $(head -1 "$file") == 1 ]] || return 1
  [[ $(git -C "$project" ls-files -s) == "$staged" ]] || return 1
}
