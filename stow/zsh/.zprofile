if [[ -x /opt/homebrew/bin/brew ]]; then
  eval "$(/opt/homebrew/bin/brew shellenv)"
elif [[ -x /usr/local/bin/brew ]]; then
  eval "$(/usr/local/bin/brew shellenv)"
fi

VIM="nvim"

# Auto-attach only at a real prompt. Leave a usable shell on startup failure.
if [[ -t 0 && -t 1 && -o interactive &&
      $ZSH_EVAL_CONTEXT != toplevel:* && -z ${ZSH_EXECUTION_STRING:-} &&
      -z ${TMUX:-} && -z ${NO_TMUX:-} ]] && command -v tmux >/dev/null 2>&1; then
  if tmux new-session -A -s "$USER"; then
    exit 0
  fi
  print -u2 'tmux failed. Continuing in zsh.'
fi
