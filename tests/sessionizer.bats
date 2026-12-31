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
@test "switcher: x deletes only after a separate y" { press_keys tmux delete; }
@test "switcher: deleting the session you are in moves you on" { press_keys tmux delete_here; }
@test "switcher: Enter right after Ctrl+F never reaches the shell" { press_keys_with_fzf tmux type_ahead; }
@test "switcher: odd session names stay inside their blocks" { press_keys tmux odd_names; }
@test "switcher: fifteen sessions scroll" { press_keys tmux many; }
@test "switcher: a narrow window gets fewer columns" { press_keys tmux narrow; }
@test "switcher: only the terminal that opened it switches" { press_keys_with_fzf tmux two_windows; }
@test "switcher: opens in a plain terminal and attaches" { press_keys tmux outside; }
@test "switcher: ends when its terminal goes away" { press_keys tmux hang_up; }
@test "switcher: works in a window where tmux has no popups" { press_keys tmux new_window; }
@test "switcher: without fzf the blocks still work" { press_keys tmux no_fzf; }

@test "switcher: Ctrl+F searches at once and one Esc closes" { press_keys_with_fzf tmux typing; }
@test "switcher: the view follows the highlighted row without wrapping" { press_keys_with_fzf tmux preview; }
@test "switcher: Enter typed together with a query is preserved" { press_keys_with_fzf tmux burst; }
@test "switcher: Enter during folder discovery waits for the matching project" {
  command -v fzf >/dev/null || skip "fzf not installed"
  fzf --bind=enter:wait+accept --filter=x <<<x >/dev/null 2>&1 || skip "needs fzf 0.74 or newer"
  press_keys tmux early_enter
}
@test "switcher: Enter opens a match when fzf is too old to wait" {
  local real
  real=$(command -v fzf) || skip "fzf not installed"
  # Refuse the action the way fzf before 0.74 does.
  printf '#!/bin/bash\n[[ "$*" != *wait+accept* ]] || { echo "unknown action: wait" >&2; exit 2; }\nexec %q "$@"\n' "$real" >"$STUB_BIN/fzf"
  chmod +x "$STUB_BIN/fzf"
  PATH="$STUB_BIN:$PATH" press_keys tmux typing
}
@test "switcher: Shift+HJKL moves over session cards and into the folders" { press_keys_with_fzf tmux cards; }
@test "switcher: Shift+X closes a session card only after y" { press_keys_with_fzf tmux close_card; }
@test "switcher: quitting the terminal keeps every session" { press_keys_with_fzf tmux terminal_quits; }
@test "switcher: a matching open session comes before folders" { press_keys_with_fzf tmux session_first; }
@test "switcher: with one session the search opens at once" { press_keys_with_fzf tmux only_session; }
@test "switcher: folders with the same name get their own sessions" { press_keys_with_fzf tmux same_name; }
@test "switcher: reopening a folder respects session renames" { press_keys_with_fzf tmux renamed; }
@test "switcher: a tiny window gets the search" { press_keys_with_fzf tmux tiny; }

@test "switcher: the search lists used folders first, then shallow ones, each once" {
  stub fzf 'cat >"$CALLS.list"; exit 130'
  export PATH="$STUB_BIN:$PATH"
  mkdir -p "$HOME/a/b/c/d/deep" "$HOME/z/used" "$HOME/a/node_modules/x" "$HOME/Library/x" "$HOME/Music" "$SANDBOX/external"
  stub zoxide "echo $HOME/z/used; echo $HOME/z/used/; echo $SANDBOX/external; echo $SANDBOX/missing; echo $HOME/Library/x; echo $HOME/Music; echo $HOME/a/node_modules/x"

  # bash takes OSTYPE from the environment, so this checks the Mac's list too.
  OSTYPE=darwin25 "$PICKER" --print
  [ "$(head -3 "$CALLS.list" | tr '\n' ' ')" = "$TILDE/z/used $SANDBOX/external $TILDE " ]
  [ "$(tail -2 "$CALLS.list" | tr '\n' ' ')" = "$TILDE/a/b/c/d $TILDE/a/b/c/d/deep " ]
  [ -z "$(sort "$CALLS.list" | uniq -d)" ]
  run grep -E 'node_modules|Library|Music|/missing$' "$CALLS.list"
  assert_status 1
  assert_status 1

  OSTYPE=linux-gnu "$PICKER" --print
  grep -Fx "$TILDE/Music" "$CALLS.list"
}

@test "switcher: a large tree returns every allowed deep project once with spaces preserved" {
  stub fzf 'cat >"$CALLS.list"; exit 130'
  stub zoxide 'exit 0'
  export PATH="$STUB_BIN:$PATH"
  for i in $(seq 1 70); do
    mkdir -p "$HOME/a/b/project $i/deep/actual"
  done
  mkdir -p "$HOME/a/b/project 1/node_modules/x" "$HOME/a/b/project 2/Library/x"
  mkdir -p "$HOME/a/b/project 3/.cache/x" "$HOME/a/b/.git/no"
  OSTYPE=darwin25 "$PICKER" --print
  [ "$(grep -Ec '/deep/actual$' "$CALLS.list")" = 70 ]
  [ -z "$(sort "$CALLS.list" | uniq -d)" ]
  run grep -E 'node_modules|Library|/\.cache|/\.git' "$CALLS.list"
  assert_status 1
  assert_status 1
}

@test "switcher: hidden tool folders are listed without their contents" {
  mkdir -p "$HOME/.vscode/extensions/ms-python" "$HOME/.config/nvim/lua" "$HOME/work/.github/flows" "$HOME/.used/deep"
  stub fzf 'cat >"$CALLS.list"; exit 130'
  stub zoxide 'echo "$HOME/.used/deep"'
  export PATH="$STUB_BIN:$PATH"
  run "$PICKER" --print
  grep -Fx "$TILDE/.vscode" "$CALLS.list"
  grep -Fx "$TILDE/.config/nvim/lua" "$CALLS.list"
  grep -Fx "$TILDE/work/.github/flows" "$CALLS.list"
  grep -Fx "$TILDE/.used/deep" "$CALLS.list"
  run grep -F extensions "$CALLS.list"
  assert_status 1
}

@test "switcher: path prefixes outrank words inside longer folder names" {
  command -v fzf >/dev/null || skip "fzf not installed"
  REAL_FZF="$(command -v fzf)"
  export REAL_FZF
  help_text="$("$REAL_FZF" --help)"
  [[ $help_text == *--scheme* ]] || skip "fzf lacks path scoring"
  stub fzf 'if [ "$1" = --help ]; then exec "$REAL_FZF" "$@"; fi; "$REAL_FZF" "$@" | head -n 1'
  mkdir -p "$HOME/Notes/File Provider" "$HOME/programming" "$HOME/projects"
  stub zoxide 'echo "$HOME/Notes/File Provider"; echo "$HOME/programming"; echo "$HOME/projects"'
  export PATH="$STUB_BIN:$PATH"
  for ostype in darwin25 linux-gnu; do
    run env OSTYPE="$ostype" FZF_DEFAULT_OPTS="--filter=pro" "$PICKER" --print
    assert_status 0
    [ "$output" = "$HOME/programming" ]
    run env OSTYPE="$ostype" FZF_DEFAULT_OPTS="--filter=programming" "$PICKER" --print
    assert_status 0
    [ "$output" = "$HOME/programming" ]
  done
}

@test "switcher: basename ties beat an incidental ancestor and preserve history" {
  command -v fzf >/dev/null || skip "fzf not installed"
  REAL_FZF="$(command -v fzf)"
  export REAL_FZF
  help_text="$("$REAL_FZF" --help)"
  [[ $help_text == *'|pathname|'* ]] || skip "fzf lacks pathname tie-break"
  stub fzf 'if [ "$1" = --help ]; then exec "$REAL_FZF" "$@"; fi; "$REAL_FZF" "$@" | head -n 1'
  mkdir -p "$HOME/file/apiold" "$HOME/Notes/api/src" "$HOME/deep/a/api" "$HOME/alpha/api"
  stub zoxide 'echo "$HOME/Notes/api/src"; echo "$HOME/deep/a/api"; echo "$HOME/alpha/api"; echo "$HOME/file/apiold"'
  export PATH="$STUB_BIN:$PATH"
  run env OSTYPE=darwin25 FZF_DEFAULT_OPTS="--filter=api" "$PICKER" --print
  assert_status 0
  [ "$output" = "$HOME/deep/a/api" ]
  # Fzf's native suffix operator makes an exact terminal folder name explicit.
  run env OSTYPE=darwin25 FZF_DEFAULT_OPTS="--filter=api$" "$PICKER" --print
  assert_status 0
  [ "$output" = "$HOME/deep/a/api" ]
}

@test "switcher: older fzf builds fall back without unknown ranking options" {
  stub zoxide 'exit 0'
  stub fzf 'if [ "$1" = --help ]; then echo "${HELP:-Usage}"; else cat >/dev/null; exit 130; fi'
  export PATH="$STUB_BIN:$PATH"
  HELP='Usage --scheme=SCHEME' OSTYPE=linux-gnu "$PICKER" --print
  grep -F 'fzf --scheme=path --layout=reverse --no-multi --tiebreak=index' "$CALLS"
  : >"$CALLS"
  HELP='Usage' OSTYPE=linux-gnu "$PICKER" --print
  grep -F 'fzf --layout=reverse --no-multi --tiebreak=index' "$CALLS"
  ! grep -F -- '--scheme=path' "$CALLS"
}

@test "zsh: Ctrl+R loads fzf's keys on the Mac, and a missing file changes nothing" {
  command -v zsh >/dev/null || skip "zsh not installed"
  stub fzf
  export PATH="$STUB_BIN:$PATH"
  mkdir -p "$SANDBOX/brew/opt/fzf/shell"
  echo "zle -N found; bindkey '^R' found" >"$SANDBOX/brew/opt/fzf/shell/key-bindings.zsh"
  sed -n '/^zvm_after_init() {/,/^}/p' stow/zsh/.zshrc >"$SANDBOX/hook"
  for brew in "$SANDBOX/brew" /nowhere; do
    HOMEBREW_PREFIX=$brew run zsh -fic 'bindkey -e; source "$SANDBOX/hook"; zvm_after_init; bindkey "^R"; bindkey "^F"'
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

@test "zsh: both profiles preserve global fzf preferences, not uppercase navigation" {
  command -v zsh >/dev/null || skip "zsh not installed"
  for rc in stow/zsh/.zshrc stow/linux-zsh/.zshrc; do
    run env skip_global_compinit=1 NO_TMUX=1 HOMEBREW_PREFIX="$HOME" FZF_DEFAULT_OPTS='--bind=J:down,K:up --cycle' zsh -dfic '
      source "$1"; source "$1"
      print -r -- "$FZF_DEFAULT_OPTS"
    ' zsh "$rc"
    assert_status 0
    [ "$output" = "--cycle" ]
  done
  grep -F -- "J:down,K:up" stow/tmux/.local/bin/tmux-sessionizer
  cmp stow/tmux/.local/bin/tmux-sessionizer stow/linux-tmux/.local/bin/tmux-sessionizer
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

@test "switcher: spaced search terms match one hyphenated project" {
  command -v fzf >/dev/null || skip "fzf not installed"
  REAL_FZF="$(command -v fzf)"
  export REAL_FZF
  stub fzf 'if [ "$1" = --help ]; then exec "$REAL_FZF" "$@"; fi; "$REAL_FZF" "$@" | head -n 1'
  stub zoxide 'exit 0'
  mkdir -p "$HOME/xxx-yyy-mmm" "$HOME/yyy" "$HOME/xxx-yyy"
  export PATH="$STUB_BIN:$PATH"
  run env FZF_DEFAULT_OPTS='--filter="x y m"' "$PICKER" --print
  assert_status 0
  [ "$output" = "$HOME/xxx-yyy-mmm" ]
}

@test "switcher: pinning, pins-only view, unpinning, and normal search are separate" {
  mkdir -p "$HOME/work/one" "$SANDBOX/external project"
  export XDG_STATE_HOME="$SANDBOX/state"
  export PIN_TARGET="$SANDBOX/external project"
  stub tmux 'exit 1'
  stub zoxide 'printf "%s\n" "$PIN_TARGET"'
  # The three lines are fzf --print-query + --expect + selected row.
  stub fzf '
    if [ "$1" = --help ]; then echo "--expect --print-query"; exit 0; fi
    n=0; [ ! -f "$SANDBOX/n" ] || n=$(cat "$SANDBOX/n")
    n=$((n+1)); echo "$n" >"$SANDBOX/n"
    cat >"$SANDBOX/list$n"
    case "$n" in
      1) printf "\nctrl-g\n%s\n" "$PIN_TARGET" ;;
      2) printf "\nctrl-p\n%s\n" "$PIN_TARGET" ;;
      3) printf "\nctrl-g\n%s\n" "$PIN_TARGET" ;;
      4) printf "\nctrl-p\n"; exit 1 ;;
      5) exit 130 ;;
    esac
  '
  export PATH="$STUB_BIN:$PATH"
  run "$PICKER" anything
  assert_status 0
  cmp "$SANDBOX/list1" "$SANDBOX/list2"
  [ "$(cat "$SANDBOX/list3")" = "$PIN_TARGET" ]
  [ ! -s "$SANDBOX/list4" ]
  cmp "$SANDBOX/list1" "$SANDBOX/list5"
  [ ! -s "$XDG_STATE_HOME/tmux-sessionizer/pins" ]
  [ ! -e "$XDG_STATE_HOME/tmux-sessionizer/.lock" ]
  run grep -F 'kill-session' "$CALLS"
  assert_status 1
}

@test "switcher: persistent pins are visible after a session closes and do not enter normal search" {
  mkdir -p "$SANDBOX/pin with spaces" "$HOME/work"
  export XDG_STATE_HOME="$SANDBOX/state"
  mkdir -p "$XDG_STATE_HOME/tmux-sessionizer"
  printf '%s\n%s\n%s\n' "$SANDBOX/pin with spaces" "$SANDBOX/pin with spaces" "$SANDBOX/missing" >"$XDG_STATE_HOME/tmux-sessionizer/pins"
  stub tmux 'exit 1'
  stub zoxide 'exit 0'
  stub fzf 'if [ "$1" = --help ]; then echo "Usage"; exit; fi; cat >"$CALLS.list"; exit 130'
  export PATH="$STUB_BIN:$PATH"
  run "$PICKER" --pins
  assert_status 0
  [ "$(cat "$CALLS.list")" = "$SANDBOX/pin with spaces" ]
  run "$PICKER" --print
  assert_status 0
  run grep -F "$SANDBOX/pin with spaces" "$CALLS.list"
  assert_status 1
  grep -Fx "$TILDE/work" "$CALLS.list"
  run grep -F 'new-session' "$CALLS"
  assert_status 1
}

@test "switcher: files are scoped to a Git root, do not list ignored/dependency files" {
  command -v git >/dev/null || skip "git missing"
  project="$HOME/a project"
  mkdir -p "$project/sub" "$project/node_modules" "$project/.venv" "$HOME/other"
  git -C "$project" init -q
  printf 'ignore-me.txt\n' >"$project/.gitignore"
  touch "$project/sub/normal file.py" "$project/ignore-me.txt" "$project/node_modules/oops.js" "$project/.venv/oops.py" "$HOME/other/unrelated.py"
  ln -s "$HOME/other/unrelated.py" "$project/sub/linked.py"
  git -C "$project" add .gitignore sub
  stub fzf 'cat >"$CALLS.list"; exit 130'
  export PATH="$STUB_BIN:$PATH"
  run "$PICKER" --files "$project/sub"
  assert_status 0
  grep -Fx 'sub/normal file.py' "$CALLS.list"
  run grep -E 'ignore-me|node_modules|\.venv|linked|unrelated' "$CALLS.list"
  assert_status 1
}

@test "switcher: file mode opens a literal filename in a new window of the matching session" {
  project="$HOME/a project"
  mkdir -p "$project/sub" "$project/node_modules"
  export PROJECT="$project"
  export FILE='sub/odd $(touch SHOULD_NOT_RUN); name.py'
  touch "$project/$FILE" "$project/node_modules/ignored.js"
  stub tmux '
    case "$1" in
      list-sessions) printf "\$42:%s\n" "$PROJECT" ;;
      new-window)
        printf "%s\n" "$@" >"$SANDBOX/tmux.args"
        echo "@99" ;;
      select-window|attach-session) exit 0 ;;
      *) exit 1 ;;
    esac'
  stub nvim 'exit 99'
  stub zoxide 'exit 0'
  stub fzf 'cat >"$CALLS.list"; printf "%s\n" "$FILE"'
  unset TMUX
  export PATH="$STUB_BIN:$PATH"
  run "$PICKER" --files "$project"
  assert_status 0
  grep -Fx "$FILE" "$CALLS.list"
  run grep -F node_modules "$CALLS.list"
  assert_status 1
  grep -Fx '$42:' "$SANDBOX/tmux.args"
  grep -Fx "$STUB_BIN/nvim" "$SANDBOX/tmux.args"
  grep -Fx -- '--' "$SANDBOX/tmux.args"
  grep -Fx "$PROJECT/$FILE" "$SANDBOX/tmux.args"
  grep -F 'tmux select-window -t @99' "$CALLS"
  grep -F 'tmux attach-session -t $42' "$CALLS"
  run grep -E 'new-session|send-keys|kill-session' "$CALLS"
  assert_status 1
  [ ! -e SHOULD_NOT_RUN ]
}

@test "switcher: real fzf control keys pin, open pins-only, and open a file" {
  command -v fzf >/dev/null || skip "fzf not installed"
  help_text="$(fzf --help)"
  [[ $help_text == *--expect* && $help_text == *--print-query* ]] || skip "fzf lacks picker control keys"
  run python3 tests/sessionizer_modes.py
  assert_status 0
  assert_output_contains 'real fzf PTY'
}

@test "switcher: shallow Git markers rank after history and before ordinary shallow folders" {
  stub fzf 'if [ "$1" = --help ]; then echo "Usage"; exit; fi; cat >"$CALLS.list"; exit 130'
  stub zoxide 'printf "%s\n" "$HOME/history"'
  mkdir -p "$HOME/history" "$HOME/ordinary" "$HOME/projects/repo/.git/objects" "$HOME/worktree"
  printf 'gitdir: /elsewhere\n' >"$HOME/worktree/.git"
  export PATH="$STUB_BIN:$PATH"
  run "$PICKER" --print
  assert_status 0
  [ "$(head -1 "$CALLS.list")" = "$TILDE/history" ]
  [ "$(head -3 "$CALLS.list" | tail -2 | sort)" = "$(printf '%s\n%s\n' "$TILDE/projects/repo" "$TILDE/worktree")" ]
  [ -z "$(sort "$CALLS.list" | uniq -d)" ]
  run grep -F '/.git' "$CALLS.list"
  assert_status 1
}

@test "switcher: file mode refuses a trailing semicolon instead of passing tmux syntax" {
  mkdir -p "$HOME/project"
  touch "$HOME/project/unsafe;"
  stub tmux 'exit 1'
  stub nvim 'exit 1'
  stub fzf 'cat >/dev/null; printf "unsafe;\n"'
  export PATH="$STUB_BIN:$PATH"
  run "$PICKER" --files "$HOME/project"
  assert_status 1
  assert_output_contains 'Trailing semicolon paths'
  run grep -E 'tmux (new-window|new-session|send-keys)' "$CALLS"
  assert_status 1
}

@test "switcher: file picker distinguishes cancellation from real fzf failure" {
  mkdir -p "$HOME/project"
  stub fzf 'cat >/dev/null; exit "${FILE_FZF_STATUS:-0}"'
  export PATH="$STUB_BIN:$PATH"
  run env FILE_FZF_STATUS=130 "$PICKER" --files "$HOME/project"
  assert_status 0
  run env FILE_FZF_STATUS=2 "$PICKER" --files "$HOME/project"
  assert_status 2
  assert_output_contains 'File search failed (fzf status 2)'
  run "$PICKER" --files "$HOME"
  assert_status 1
  assert_output_contains 'Choose a project folder'
}

@test "switcher: file mode refuses HOME even when it is a symlink" {
  real_home="$HOME"
  ln -s "$real_home" "$SANDBOX/home-alias"
  stub fzf 'printf "unexpected fzf invocation\n" >&2; exit 2'
  export PATH="$STUB_BIN:$PATH"
  run env HOME="$SANDBOX/home-alias" "$PICKER" --files "$real_home"
  assert_status 1
  assert_output_contains 'Choose a project folder'
  run grep -F 'fzf ' "$CALLS"
  assert_status 1
}

@test "switcher: pinning refuses a directory at the pins-file path" {
  mkdir -p "$HOME/project"
  export XDG_STATE_HOME="$SANDBOX/state"
  mkdir -p "$XDG_STATE_HOME/tmux-sessionizer/pins"
  stub tmux 'exit 1'
  stub zoxide 'exit 0'
  stub fzf '
    if [ "$1" = --help ]; then echo "--expect --print-query"; exit 0; fi
    cat >/dev/null
    if [ ! -f "$SANDBOX/attempt" ]; then
      touch "$SANDBOX/attempt"
      printf "\nctrl-g\n%s\n" "$HOME/project"
    else exit 130
    fi
  '
  export PATH="$STUB_BIN:$PATH"
  run "$PICKER" project
  assert_output_contains 'Could not update pin.'
  [ -z "$(find "$XDG_STATE_HOME/tmux-sessionizer/pins" -type f -print)" ]
  [ ! -e "$XDG_STATE_HOME/tmux-sessionizer/.lock" ]
}

@test "switcher: pin store refuses an unexpected linked application directory" {
  mkdir -p "$HOME/project" "$SANDBOX/unrelated" "$SANDBOX/state"
  export XDG_STATE_HOME="$SANDBOX/state"
  printf '%s\n' "$HOME/project" >"$SANDBOX/unrelated/pins"
  cp "$SANDBOX/unrelated/pins" "$SANDBOX/original"
  ln -s "$SANDBOX/unrelated" "$XDG_STATE_HOME/tmux-sessionizer"
  stub tmux 'exit 1'
  stub zoxide 'exit 0'
  stub fzf '
    if [ "$1" = --help ]; then echo "--expect --print-query"; exit 0; fi
    cat >"$SANDBOX/list"
    if [ ! -f "$SANDBOX/attempt" ]; then
      touch "$SANDBOX/attempt"
      printf "\nctrl-g\n%s\n" "$HOME/project"
    else exit 130
    fi
  '
  export PATH="$STUB_BIN:$PATH"
  run "$PICKER" project
  assert_output_contains 'Could not update pin.'
  cmp "$SANDBOX/original" "$SANDBOX/unrelated/pins"
  [ ! -e "$SANDBOX/unrelated/.lock" ]
  run "$PICKER" --pins
  [ ! -s "$SANDBOX/list" ]
}

@test "switcher: explicitly selected XDG state root may be linked" {
  mkdir -p "$HOME/project" "$SANDBOX/real-state"
  ln -s "$SANDBOX/real-state" "$SANDBOX/state"
  export XDG_STATE_HOME="$SANDBOX/state"
  stub tmux 'exit 1'
  stub zoxide 'exit 0'
  stub fzf '
    if [ "$1" = --help ]; then echo "--expect --print-query"; exit 0; fi
    cat >/dev/null
    if [ ! -f "$SANDBOX/attempt" ]; then
      touch "$SANDBOX/attempt"
      printf "\nctrl-g\n%s\n" "$HOME/project"
    else exit 130
    fi
  '
  export PATH="$STUB_BIN:$PATH"
  run "$PICKER" project
  assert_status 0
  grep -Fx "$HOME/project" "$SANDBOX/real-state/tmux-sessionizer/pins"
}

@test "switcher: pin feedback is visible and toggling pins restores the normal query" {
  mkdir -p "$HOME/project"
  export XDG_STATE_HOME="$SANDBOX/state"
  stub tmux 'exit 1'
  stub zoxide 'exit 0'
  stub fzf '
    if [ "$1" = --help ]; then echo "--expect --print-query"; exit 0; fi
    n=0; [ ! -f "$SANDBOX/n" ] || n=$(cat "$SANDBOX/n")
    n=$((n+1)); echo "$n" >"$SANDBOX/n"
    printf "%s\n" "$@" >"$SANDBOX/args$n"
    cat >/dev/null
    case "$n" in
      1) printf "proj\nctrl-g\n%s\n" "$HOME/project" ;;
      2) printf "proj\nctrl-p\n%s\n" "$HOME/project" ;;
      3) printf "pro\nctrl-g\n%s\n" "$HOME/project" ;;
      4) printf "pro\nctrl-p\n"; exit 1 ;;
      5) exit 130 ;;
    esac
  '
  export PATH="$STUB_BIN:$PATH"
  run "$PICKER" proj
  assert_status 0
  grep -F -- '--header=Pinned project | ' "$SANDBOX/args2"
  grep -Fx -- '--query=' "$SANDBOX/args3"
  grep -F -- '--header=Unpinned project | ' "$SANDBOX/args4"
  grep -Fx -- '--query=proj' "$SANDBOX/args5"
}

@test "switcher: folder names with control characters cannot create phantom rows" {
  stub fzf 'cat >"$CALLS.list"; exit 130'
  stub zoxide 'printf "%s\n" "$HOME/tab	project"'
  export PATH="$STUB_BIN:$PATH"
  # The suffix is a real directory outside HOME. Before the fix, find's
  # newline output made it look like an independent search result.
  mkdir -p "$SANDBOX/other" "$HOME/normal project" \
    "$HOME/line"$'\n'"$SANDBOX/other/.git" "$HOME/tab"$'\t'"project"
  for os in darwin25 linux-gnu; do
    run env OSTYPE="$os" "$PICKER" --print
    assert_status 0
    grep -Fx "$TILDE/normal project" "$CALLS.list"
    [ "$(LC_ALL=C sort "$CALLS.list" | tr '\n' '|')" = '~|~/normal project|' ]
  done
}

@test "switcher: file mode ignores Git environment from a different project" {
  command -v git >/dev/null || skip "git missing"
  local chosen="$HOME/chosen" foreign="$SANDBOX/other repository"
  mkdir -p "$chosen/sub" "$foreign"
  git -C "$chosen" init -q
  git -C "$foreign" init -q
  touch "$chosen/sub/expected.py" "$foreign/foreign.py"
  git -C "$chosen" add sub
  git -C "$foreign" add foreign.py
  stub fzf 'cat >"$CALLS.list"; exit 130'
  export PATH="$STUB_BIN:$PATH"
  run env GIT_DIR="$foreign/.git" GIT_WORK_TREE="$foreign" \
    GIT_INDEX_FILE="$foreign/.git/index" "$PICKER" --files "$chosen/sub"
  assert_status 0
  grep -Fx 'sub/expected.py' "$CALLS.list"
  run grep -F 'foreign.py' "$CALLS.list"
  assert_status 1
}

@test "switcher: file mode refuses a Git root outside the selected folder ancestry" {
  command -v git >/dev/null || skip "git missing"
  local chosen="$HOME/chosen" foreign="$SANDBOX/other"
  mkdir -p "$chosen" "$foreign"
  git -C "$chosen" init -q
  git -C "$chosen" config core.worktree "$foreign"
  touch "$foreign/not-selected.py"
  stub fzf 'cat >"$CALLS.list"; exit 130'
  export PATH="$STUB_BIN:$PATH"
  run "$PICKER" --files "$chosen"
  assert_status 1
  assert_output_contains 'Git root is outside the selected project ancestry'
  [ ! -e "$CALLS.list" ]
}

@test "switcher: file mode still uses the selected linked Git worktree" {
  command -v git >/dev/null || skip "git missing"
  local repo="$HOME/source" worktree="$HOME/linked project" other="$SANDBOX/other"
  mkdir -p "$repo/sub" "$other"
  git -C "$repo" init -q
  git -C "$other" init -q
  touch "$repo/sub/worktree.py" "$other/not-selected.py"
  git -C "$repo" add sub
  git -C "$repo" -c user.name=Test -c user.email=test@example.invalid commit -qm initial
  git -C "$repo" worktree add --detach "$worktree" HEAD
  [ -f "$worktree/.git" ]
  stub fzf 'cat >"$CALLS.list"; exit 130'
  export PATH="$STUB_BIN:$PATH"
  run env GIT_DIR="$other/.git" GIT_WORK_TREE="$other" "$PICKER" --files "$worktree/sub"
  assert_status 0
  [ "$(cat "$CALLS.list")" = 'sub/worktree.py' ]
}

@test "switcher: new tmux sessions receive literal names and working directories" {
  export PROJECT="$HOME/#(literal) #{session_name}"
  mkdir -p "$PROJECT"
  touch "$PROJECT/document.py"
  stub zoxide 'exit 0'
  stub nvim 'exit 0'
  stub tmux '
    case "$1" in
      new-session) printf "%s\n" "$@" >"$SANDBOX/session.args" ;;
      new-window) printf "%s\n" "$@" >"$SANDBOX/window.args"; echo "@1" ;;
      attach-session|select-window|switch-client) exit 0 ;;
      *) exit 1 ;;
    esac'
  stub fzf '
    if [ "$1" = --help ]; then echo "Usage"; exit; fi
    cat >/dev/null
    printf "%s\n" "${PICKED:-$PROJECT}"'
  export PATH="$STUB_BIN:$PATH"
  unset TMUX
  # Darwin preserves punctuation in session names. tmux expands -s and -c
  # as formats, so both arguments must escape literal hashes.
  local raw_name="${PROJECT##*/}"
  local escaped_name="${raw_name//#/##}" escaped_cwd="${PROJECT//#/##}"
  run env OSTYPE=darwin25 "$PICKER" query
  assert_status 0
  grep -Fx "$escaped_name" "$SANDBOX/session.args"
  grep -Fx "$escaped_cwd" "$SANDBOX/session.args"
  run env OSTYPE=darwin25 TMUX=fake "$PICKER" query
  assert_status 0
  grep -Fx "$escaped_name" "$SANDBOX/session.args"
  grep -Fx "$escaped_cwd" "$SANDBOX/session.args"
  run env OSTYPE=darwin25 PICKED=document.py "$PICKER" --files "$PROJECT"
  assert_status 0
  grep -Fx "$escaped_name" "$SANDBOX/session.args"
  grep -Fx "$escaped_cwd" "$SANDBOX/session.args"
  grep -Fx "$escaped_cwd" "$SANDBOX/window.args"
  grep -Fx "$PROJECT/document.py" "$SANDBOX/window.args"
}

@test "switcher: a trailing semicolon folder cannot become tmux syntax" {
  export PROJECT="$HOME/project;"
  mkdir -p "$PROJECT"
  stub zoxide 'exit 0'
  stub tmux 'exit 1'
  stub fzf '
    if [ "$1" = --help ]; then echo "Usage"; exit; fi
    cat >/dev/null; printf "%s\n" "$PROJECT"'
  export PATH="$STUB_BIN:$PATH"
  unset TMUX
  run env OSTYPE=darwin25 "$PICKER" query
  assert_status 1
  assert_output_contains 'Trailing semicolon'
  run grep -E 'tmux (new-session|switch-client|attach-session)' "$CALLS"
  assert_status 1
  # A plain shell cd from --print does not pass the path to tmux.
  run "$PICKER" --print
  assert_status 0
  [ "$output" = "$PROJECT" ]
}
