#!/usr/bin/env bats

setup() {
  load helpers/common
  setup_sandbox
  cd "$REPO_ROOT" || return 1
  command -v zsh >/dev/null || skip "zsh missing"
  ZSH_BIN="$(command -v zsh)"
  export ZSH_BIN
  export PATH="$STUB_BIN:$PATH" NO_TMUX=1 HOMEBREW_PREFIX="$HOME"
}

@test "Mac and Linux reload preserve PATH and private settings, initialize plugins only once" {
  mkdir -p "$HOME"/{.local/bin,.cargo/bin,.docker/completions,.oh-my-zsh}
  printf 'print -r -- plugin >>"$CALLS"\n' >"$HOME/.oh-my-zsh/oh-my-zsh.sh"
  stub zoxide 'if [ "$1" = init ]; then echo ":"; fi'
  for profile in zsh linux-zsh; do
    cp "stow/$profile/.zshrc" "$HOME/.zshrc"
    : >"$CALLS"
    run env PATH="$STUB_BIN:/usr/bin:/bin:$STUB_BIN" FZF_DEFAULT_OPTS='--cycle' "$ZSH_BIN" -dfic '
      source "$ZDOTDIR/.zshrc" || exit 1
      before=$PATH
      before_fpath="${(j.:.)fpath}"
      eval reload && eval reload || exit 2
      [[ $PATH == "$before" && "${(j.:.)fpath}" == "$before_fpath" && $FZF_DEFAULT_OPTS == --cycle ]] || exit 3
      print -r -- READY
    '
    assert_status 0
    assert_output_contains READY
    [ "$(grep -c '^plugin$' "$CALLS")" -eq 1 ]
    [ "$(grep -c '^zoxide init zsh$' "$CALLS")" -eq 1 ]
  done
}

@test "reload refuses invalid syntax without executing partial configuration" {
  for profile in zsh linux-zsh; do
    cp "stow/$profile/.zshrc" "$HOME/.zshrc"
    run "$ZSH_BIN" -dfic '
      source "$ZDOTDIR/.zshrc"
      printf "print unsafe >%s\nif\n" "$HOME/touched" >"$ZDOTDIR/.zshrc"
      eval reload && exit 1
      [[ ! -e "$HOME/touched" ]]
    '
    assert_status 0
  done
}

@test "optional tools absent leave ordinary aliases and standard commands usable" {
  run env PATH="$STUB_BIN" "$ZSH_BIN" -dfic '
    source stow/zsh/.zshrc || exit 1
    for name in vim ai lg app apple help tma tls ls cat find poweroff reboot; do
      alias "$name" >/dev/null 2>&1 && exit 2
    done
    [[ "${aliases[ll]}" == "ls -lah" && "${aliases[q]}" == exit ]] || exit 3
    [[ "${aliases[c]}" == clear ]] || exit 4
  '
  assert_status 0
}

@test "both profiles retire obsolete aliases and remove only the former global fzf prefix" {
  for profile in zsh linux-zsh; do
    run env FZF_DEFAULT_OPTS='--bind=J:down,K:up --cycle' "$ZSH_BIN" -dfic '
      alias cat=bat find=fd reloadtm=old tas=old trs=old
      tks() { :; }; tksa() { :; }
      source "$1" || exit 1
      for name in cat find reloadtm tas trs; do
        alias "$name" >/dev/null 2>&1 && exit 2
      done
      (( ! $+functions[tks] && ! $+functions[tksa] )) || exit 3
      [[ $FZF_DEFAULT_OPTS == --cycle ]]
    ' zsh "stow/$profile/.zshrc"
    assert_status 0
  done
}

@test "Mac mkdir failure does not change cwd or open a file" {
  stub mkdir 'exit 9'
  stub editor
  touch "$HOME/file"
  run env EDITOR="$STUB_BIN/editor" "$ZSH_BIN" -dfic '
    source stow/zsh/.zshrc
    here=$PWD
    mkd "$HOME/file" && exit 1
    [[ $PWD == "$here" ]] || exit 2
    mkd && exit 3
    exit 0
  '
  assert_status 0
  ! grep '^editor ' "$CALLS"
}

@test "Mac brew behaves normally and package snapshot is explicit" {
  stub brew 'if [ "$1" = bundle ]; then echo "brew \"example\""; fi'
  mkdir -p "$HOME/dotfiles/packages"
  printf 'desired\n' >"$HOME/dotfiles/packages/Brewfile"
  run "$ZSH_BIN" -dfic '
    brew() { print OLD; }
    alias poweroff=old reboot=old
    source stow/zsh/.zshrc
    (( ! $+functions[brew] )) || exit 1
    alias poweroff >/dev/null 2>&1 && exit 2
    alias reboot >/dev/null 2>&1 && exit 3
    brew install example || exit 4
    brew-snapshot || exit 5
  '
  assert_status 0
  [ "$output" = 'brew "example"' ]
  [ "$(cat "$HOME/dotfiles/packages/Brewfile")" = desired ]
  [ "$(cat "$CALLS")" = "$(printf 'brew install example\nbrew bundle dump --file=-')" ]
}

@test "real fzf accepts uppercase J and K after sourcing either profile" {
  command -v fzf >/dev/null || skip "fzf missing"
  run python3 tests/zsh_fzf_uppercase.py
  assert_status 0
}

@test "Mac login profile deduplicates PATH and never attaches on re-source or command login" {
  stub tmux
  cp stow/zsh/.zprofile "$HOME/.zprofile"
  run env PATH="$STUB_BIN:/usr/bin:/bin:$STUB_BIN" "$ZSH_BIN" -dlic '
    unset NO_TMUX
    source "$HOME/.zprofile" || exit 1
    before=$PATH
    TMUX=nested source "$HOME/.zprofile" || exit 2
    [[ $PATH == "$before" && "${(j.:.)path}" == "$PATH" ]] || exit 3
    integer count=0
    for entry in "${path[@]}"; do
      [[ $entry == "$STUB_BIN" ]] && (( count++ ))
    done
    [[ $count == 1 ]]
  '
  assert_status 0
  [ ! -s "$CALLS" ]
}
