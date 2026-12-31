# macOS login environment. Interactive aliases, functions and plugins are in .zshrc.
typeset -gU path fpath
if [[ -x /opt/homebrew/bin/brew ]]; then
  eval "$(/opt/homebrew/bin/brew shellenv)"
elif [[ -x /usr/local/bin/brew ]]; then
  eval "$(/usr/local/bin/brew shellenv)"
fi

VIM="nvim"

# Auto-attach only at a real prompt. Ghostty owns the tmux client lifetime.
if [[ -t 0 && -t 1 && -o interactive &&
      $ZSH_EVAL_CONTEXT != toplevel:* && -z ${ZSH_EXECUTION_STRING:-} &&
      -z ${TMUX:-} && -z ${NO_TMUX:-} ]] && command -v tmux >/dev/null 2>&1; then
  # No waiting outer shell in Ghostty: a detach or server exit closes
  # the terminal even when tmux exits with a nonzero status.
  if [[ -z ${SSH_CONNECTION:-} &&
        ( ${TERM_PROGRAM:-} == ghostty || -n ${GHOSTTY_RESOURCES_DIR:-} ) ]]; then
    exec tmux new-session -A -s "$USER"
  fi
  # Other terminals retain the recovery shell if startup fails.
  if tmux new-session -A -s "$USER"; then
    exit 0
  fi
  print -u2 'tmux failed. Continuing in zsh.'
fi
