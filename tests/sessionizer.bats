#!/usr/bin/env bats
# The project switcher (Ctrl+F). The key tests press real keys in a real tmux
# client; see sessionizer_client.py for what each scenario expects.

setup() {
  load helpers/common
  setup_sandbox
  cd "$REPO_ROOT" || return 1
  TILDE='~' # what the search prints for HOME
  PICKER="$REPO_ROOT/stow/tmux/.local/bin/tmux-sessionizer"
}

press_keys() {
  command -v tmux >/dev/null || skip "tmux not installed"
  python3 tests/sessionizer_client.py "$@"
}

press_keys_with_fzf() {
  command -v fzf >/dev/null || skip "fzf not installed"
  press_keys "$@"
}

@test "switcher: macOS and Linux run the same file" {
  cmp stow/tmux/.local/bin/tmux-sessionizer stow/linux-tmux/.local/bin/tmux-sessionizer
}

@test "switcher: blocks open with the last session selected, and Enter goes there and back" {
  press_keys tmux layout
}
@test "switcher: the Linux profile opens the same blocks" { press_keys linux-tmux layout; }
@test "switcher: hjkl, Shift and arrows move, and edges hold still" { press_keys tmux moving; }
@test "switcher: a digit opens its block" { press_keys tmux numbers; }
@test "switcher: X deletes only after a separate y" { press_keys tmux delete; }
@test "switcher: deleting the session you are in moves you on" { press_keys tmux delete_here; }
@test "switcher: Enter right after Ctrl+F never reaches the shell" { press_keys tmux type_ahead; }
@test "switcher: odd session names stay inside their blocks" { press_keys tmux odd_names; }
@test "switcher: fifteen sessions scroll" { press_keys tmux many; }
@test "switcher: a narrow window gets fewer columns" { press_keys tmux narrow; }
@test "switcher: only the terminal that opened it switches" { press_keys tmux two_windows; }
@test "switcher: opens in a plain terminal and attaches" { press_keys tmux outside; }
@test "switcher: ends when its terminal goes away" { press_keys tmux hang_up; }
@test "switcher: works in a window where tmux has no popups" { press_keys tmux new_window; }
@test "switcher: without fzf the blocks still work" { press_keys tmux no_fzf; }

@test "switcher: typing searches and Esc returns to the blocks" { press_keys_with_fzf tmux typing; }
@test "switcher: Enter typed together with a query is preserved" { press_keys_with_fzf tmux burst; }
@test "switcher: Shift+J and Shift+K move in the search" { press_keys_with_fzf tmux search_moves; }
@test "switcher: with one session the search opens at once" { press_keys_with_fzf tmux only_session; }
@test "switcher: folders with the same name get their own sessions" { press_keys_with_fzf tmux same_name; }
@test "switcher: reopening a folder respects session renames" { press_keys_with_fzf tmux renamed; }
@test "switcher: a tiny window gets the search" { press_keys_with_fzf tmux tiny; }

@test "switcher: the search lists used folders first, then shallow ones, each once" {
  stub fzf 'cat >"$CALLS.list"; exit 130'
  export PATH="$STUB_BIN:$PATH"
  mkdir -p "$HOME/a/b/c/d/deep" "$HOME/z/used" "$HOME/a/node_modules/x" "$HOME/Library/x" "$HOME/Music"
  stub zoxide "echo $HOME/z/used; echo /elsewhere; echo $HOME/Library/x; echo $HOME/Music; echo $HOME/a/node_modules/x"

  # bash takes OSTYPE from the environment, so this checks the Mac's list too.
  OSTYPE=darwin25 "$PICKER" --print
  [ "$(head -3 "$CALLS.list" | tr '\n' ' ')" = "$TILDE/z/used /elsewhere $TILDE " ]
  [ "$(tail -2 "$CALLS.list" | tr '\n' ' ')" = "$TILDE/a/b/c/d $TILDE/a/b/c/d/deep " ]
  [ -z "$(sort "$CALLS.list" | uniq -d)" ]
  run grep -E 'node_modules|Library|Music' "$CALLS.list"
  assert_status 1

  OSTYPE=linux-gnu "$PICKER" --print
  grep -Fx "$TILDE/Music" "$CALLS.list"
}

@test "switcher: pro prefers a project path over words inside longer folder names" {
  command -v fzf >/dev/null || skip "fzf not installed"
  export REAL_FZF="$(command -v fzf)"
  stub fzf '"$REAL_FZF" "$@" | head -n 1'
  mkdir -p "$HOME/Notes/File Provider" "$HOME/programming" "$HOME/projects"
  stub zoxide 'echo "$HOME/Notes/File Provider"; echo "$HOME/programming"; echo "$HOME/projects"'
  export PATH="$STUB_BIN:$PATH"
  for query in pro programming; do
    run env OSTYPE=darwin25 FZF_DEFAULT_OPTS="--filter=$query" "$PICKER" --print
    assert_status 0
    [ "$output" = "$HOME/programming" ]
  done
}

@test "zsh: Ctrl+R loads fzf's keys on the Mac, and a missing file changes nothing" {
  command -v zsh >/dev/null || skip "zsh not installed"
  stub fzf
  export PATH="$STUB_BIN:$PATH"
  mkdir -p "$SANDBOX/brew/opt/fzf/shell"
  echo "zle -N found; bindkey '^R' found" >"$SANDBOX/brew/opt/fzf/shell/key-bindings.zsh"
  sed -n '/^zvm_after_init() {/,/^}/p' stow/zsh/.zshrc >"$SANDBOX/hook"
  for brew in "$SANDBOX/brew" /nowhere; do
    HOMEBREW_PREFIX=$brew run zsh -fic 'source "$SANDBOX/hook"; zvm_after_init; bindkey "^R"; bindkey "^F"'
    assert_status 0
    assert_output_contains '"^F" tmux_sessionizer_widget'
    if [ "$brew" = /nowhere ]; then
      assert_output_contains '"^R" history-incremental-search-backward'
    else
      assert_output_contains '"^R" found'
    fi
  done
}

@test "zsh: Ctrl+R loads fzf when zsh-vi-mode dispatches the startup hook" {
  command -v zsh >/dev/null || skip "zsh not installed"
  stub fzf
  export PATH="$STUB_BIN:$PATH"
  mkdir -p "$HOME/opt/fzf/shell"
  echo "zle -N fzf-history-widget; bindkey '^R' fzf-history-widget" >"$HOME/opt/fzf/shell/key-bindings.zsh"
  run env HOMEBREW_PREFIX="$HOME" zsh -fic '
    # The plugin defers the hook and shadows the special commands table.
    zvm_init() { :; }
    zvm_exec_commands() { local commands=(); zvm_after_init; }
    source stow/zsh/.zshrc
    zvm_exec_commands
    bindkey -M viins "^R"
    bindkey -M viins "^F"
  '
  assert_status 0
  assert_output_contains '"^R" fzf-history-widget'
  assert_output_contains '"^F" tmux_sessionizer_widget'
}

@test "zsh: both profiles move with Shift+J and Shift+K in every fuzzy list" {
  command -v zsh >/dev/null || skip "zsh not installed"
  for rc in stow/zsh/.zshrc stow/linux-zsh/.zshrc; do
    grep -A1 -F '[[ ${FZF_DEFAULT_OPTS:-} == *J:down* ]] ||' "$rc" >"$SANDBOX/opts"
    # Twice, because the reload alias sources the file again.
    run env FZF_DEFAULT_OPTS=--cycle zsh -fc 'source "$SANDBOX/opts"; source "$SANDBOX/opts"; print -r -- $FZF_DEFAULT_OPTS'
    assert_status 0
    [ "$output" = "--bind=J:down,K:up --cycle" ]
  done
}

@test "bare vi zsh keeps Ctrl+F without plugins and ignores orphaned fzf keys" {
  command -v zsh >/dev/null || skip "zsh missing"
  mkdir -p "$HOME/opt/fzf/shell"
  echo "bindkey '^R' broken" >"$HOME/opt/fzf/shell/key-bindings.zsh"
  run env PATH="$STUB_BIN" HOMEBREW_PREFIX="$HOME" "$(command -v zsh)" -fic '
    source stow/zsh/.zshrc
    bindkey -M viins "^F"
    bindkey -M viins "^R"
  '
  assert_status 0
  assert_output_contains '"^F" tmux_sessionizer_widget'
  refute_output_contains 'broken'
  refute_output_contains 'no such file'
}

@test "sessions-only picker opens one, two and six sessions; x confirms; Tab stays previous" {
  press_keys_with_fzf tmux sessions_only
}

@test "both shortcut bindings open the read-only searchable category menu" {
  press_keys_with_fzf tmux shortcut_menu
}
