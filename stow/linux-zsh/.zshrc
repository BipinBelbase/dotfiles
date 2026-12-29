# Linux Zsh profile. The macOS .zshrc remains separate and unchanged.

[[ -r /etc/zshrc ]] && source /etc/zshrc
[[ -r /etc/zsh/zshrc ]] && source /etc/zsh/zshrc

export PATH="$HOME/.local/bin:$HOME/.cargo/bin:$HOME/.local/opt/nvim/bin:$PATH"
# Auto-attach only at a real prompt. Leave a usable shell on startup failure.
if [[ -t 0 && -t 1 && -o interactive &&
      $ZSH_EVAL_CONTEXT != toplevel:* && -z ${ZSH_EXECUTION_STRING:-} &&
      -z ${TMUX:-} && -z ${NO_TMUX:-} ]] && command -v tmux >/dev/null 2>&1; then
  if tmux new-session -A -s "$USER"; then
    exit 0
  fi
  print -u2 'tmux failed. Continuing in zsh.'
fi

export EDITOR="${DOTFILES_EDITOR:-$(command -v nvim || command -v vim || command -v nano || printf vi)}"
export VISUAL="$EDITOR"

setopt AUTO_CD INTERACTIVE_COMMENTS
bindkey -v

if [[ -r "$HOME/.oh-my-zsh/oh-my-zsh.sh" ]]; then
  export ZSH="$HOME/.oh-my-zsh"
  ZSH_THEME="powerlevel10k/powerlevel10k"
  plugins=(git python sudo)
  source "$ZSH/oh-my-zsh.sh"
fi

for plugin in \
  /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh \
  /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh \
  /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh \
  /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh; do
  [[ -r "$plugin" ]] && source "$plugin"
done

[[ -r "$HOME/.p10k.zsh" ]] && source "$HOME/.p10k.zsh"

alias ..='cd ..'
alias ...='cd ../..'
alias c='clear'
alias q='exit'
alias python='python3'
alias reload='source ~/.zshrc'

if command -v dnf >/dev/null 2>&1; then
  alias update='sudo dnf upgrade --refresh'
elif command -v pacman >/dev/null 2>&1; then
  alias update='sudo pacman -Syu'
elif command -v apt-get >/dev/null 2>&1; then
  alias update='sudo apt-get update && sudo apt-get upgrade'
fi

if command -v eza >/dev/null 2>&1; then
  alias ls='eza --icons=auto'
  alias ll='eza -lah --icons=auto'
else
  alias ll='ls -lah'
fi

if command -v bat >/dev/null 2>&1; then
  alias cat='bat'
elif command -v batcat >/dev/null 2>&1; then
  alias cat='batcat'
fi

if command -v fd >/dev/null 2>&1; then
  alias find='fd'
elif command -v fdfind >/dev/null 2>&1; then
  alias find='fdfind'
fi

if command -v nvim >/dev/null 2>&1; then
  alias vim='nvim'
fi
if command -v tmux >/dev/null 2>&1; then
  alias reloadtm='tmux source-file ~/.tmux.conf'
  alias tma='tmux attach'
  alias tls='tmux ls'
  alias tas='tmux attach -t'
  unalias tks 2>/dev/null
  function tks() {
    # tmux normally accepts abbreviations, even for destructive commands.
    if (( $# != 1 )) || [[ -z $1 || $1 == *:* ]]; then
      print -u2 'Usage: tks FULL_SESSION_NAME'
      return 2
    fi
    tmux kill-session -t "=$1"
  }
  alias trs='tmux rename-session -t'
  tm() {
    local session_name=${1:-bipinbelbase}
    if [[ -n "$TMUX" ]]; then
      if tmux has-session -t="$session_name" 2>/dev/null; then
        tmux switch-client -t "$session_name"
      else
        tmux new-session -d -s "$session_name" && tmux switch-client -t "$session_name"
      fi
    else
      tmux new-session -A -s "$session_name"
    fi
  }
fi

if command -v zoxide >/dev/null 2>&1; then
  eval "$(zoxide init zsh)"
fi

# Shift+J and Shift+K move down and up in every fuzzy list. Lower case still types,
# and a lower-case search also finds capitals.
[[ ${FZF_DEFAULT_OPTS:-} == *J:down* ]] ||
  export FZF_DEFAULT_OPTS="--bind=J:down,K:up${FZF_DEFAULT_OPTS:+ $FZF_DEFAULT_OPTS}"

if command -v fzf >/dev/null 2>&1; then
  for fzf_init in /usr/share/fzf/key-bindings.zsh /usr/share/fzf/shell/key-bindings.zsh /usr/share/doc/fzf/examples/key-bindings.zsh; do
    [[ -r "$fzf_init" ]] && source "$fzf_init" && break
  done
fi

# Change this shell's directory. An empty selection must never become "cd".
fzd() {
  local dir
  dir=$("$HOME/.local/bin/tmux-sessionizer" --print "$*") || return 1
  [[ -n $dir && -d $dir ]] || return 0
  cd "$dir"
}

j() {
  local dir
  if (( $# )) && command -v zoxide >/dev/null &&
     dir=$(zoxide query -- "$@" 2>/dev/null) && [[ -d $dir ]]; then
    cd "$dir"
  else
    fzd "$@"
  fi
}

# Pass the query as a separate argument, never as shell code.
ff() {
  local picker="$HOME/.local/bin/tmux-sessionizer"
  local -a args
  if [[ ${1:-} == --keys ]]; then
    shift
    args=(--keys)
    (($#)) && args+=("$*")
  else
    args=("$*")
  fi
  if [[ -n $TMUX ]]; then
    tmux new-window "$picker" "${args[@]}"
  else
    "$picker" "${args[@]}"
  fi
}

tmux_sessionizer_widget() {
  # Restore an unfinished command when the picker returns.
  if [[ -n $PREBUFFER ]]; then
    zle -M 'Finish the multiline command before opening projects.'
    return 0
  fi
  if [[ -n $BUFFER ]]; then
    zle push-line || return 1
  fi
  BUFFER='ff'
  zle accept-line
}
zle -N tmux_sessionizer_widget
bindkey '^F' tmux_sessionizer_widget
