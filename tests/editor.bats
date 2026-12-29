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
