# Linux interactive Zsh configuration. Keep platform specifics here.

# 1. Environment and search paths.

if [[ ${_dotfiles_startup_done:-0} != 1 ]]; then
  [[ -r /etc/zshrc ]] && source /etc/zshrc
  [[ -r /etc/zsh/zshrc ]] && source /etc/zsh/zshrc
fi
typeset -gU path fpath

if [[ ${_dotfiles_startup_done:-0} == 1 ]]; then
  # Preserve the order of active environments; unique path adds only missing entries.
  path+=("$HOME/.local/bin" "$HOME/.cargo/bin" "$HOME/.local/opt/nvim/bin")
else
  path=("$HOME/.local/bin" "$HOME/.cargo/bin" "$HOME/.local/opt/nvim/bin" "${path[@]}")
fi
export PATH
# Auto-attach only at a real prompt. Leave a usable shell on startup failure.
if [[ ${_dotfiles_startup_done:-0} != 1 && -t 0 && -t 1 && -o interactive &&
      $ZSH_EVAL_CONTEXT != toplevel:* && -z ${ZSH_EXECUTION_STRING:-} &&
      -z ${TMUX:-} && -z ${NO_TMUX:-} ]] && command -v tmux >/dev/null 2>&1; then
  if tmux new-session -A -s "$USER"; then
    exit 0
  fi
  print -u2 'tmux failed. Continuing in zsh.'
fi

export EDITOR="${DOTFILES_EDITOR:-$(command -v nvim || command -v vim || command -v nano || printf vi)}"
export VISUAL="$EDITOR"


# 2. Plugins and completion.
setopt AUTO_CD INTERACTIVE_COMMENTS
bindkey -v

if [[ ${_dotfiles_startup_done:-0} != 1 ]]; then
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
fi

# Ctrl+R can only find what is kept. Oh My Zsh drops everything past 10,000 commands.
HISTSIZE=100000 SAVEHIST=100000

# 3. User aliases. Preserve personal shortcuts when their tools exist.
unalias reloadtm tas trs tks tksa 2>/dev/null
unfunction tks tksa 2>/dev/null

alias ..='cd ..'
alias ...='cd ../..'
alias c='clear'
alias q='exit'
if command -v python3 >/dev/null; then
  alias python='python3'
else
  unalias python 2>/dev/null
fi
unalias reload 2>/dev/null
function reload() {
  local rc="${ZDOTDIR:-$HOME}/.zshrc"
  local NO_TMUX=1
  command zsh -fn "$rc" && source "$rc"
}

if command -v dnf >/dev/null 2>&1; then
  alias update='sudo dnf upgrade --refresh'
elif command -v pacman >/dev/null 2>&1; then
  alias update='sudo pacman -Syu'
elif command -v apt-get >/dev/null 2>&1; then
  alias update='sudo apt-get update && sudo apt-get upgrade'
else
  unalias update 2>/dev/null
fi

if command -v eza >/dev/null 2>&1; then
  alias ls='eza --icons=auto'
  alias ll='eza -lah --icons=auto'
else
  unalias ls 2>/dev/null
  alias ll='ls -lah'
fi

# Personal interactive shortcuts; use 'command cat/find' for standard syntax.
if command -v bat >/dev/null 2>&1; then
  alias cat='bat'
elif command -v batcat >/dev/null 2>&1; then
  alias cat='batcat'
else
  unalias cat 2>/dev/null
fi
if command -v fd >/dev/null 2>&1; then
  alias find='fd'
elif command -v fdfind >/dev/null 2>&1; then
  alias find='fdfind'
else
  unalias find 2>/dev/null
fi
if command -v nvim >/dev/null 2>&1; then
  alias vim='nvim'
else
  unalias vim 2>/dev/null
fi
if command -v tmux >/dev/null 2>&1; then
  alias tma='tmux attach'
  alias tls='tmux ls'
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
else
  unalias tma tls 2>/dev/null
  unfunction tm 2>/dev/null
fi

if [[ ${_dotfiles_startup_done:-0} != 1 ]] && command -v zoxide >/dev/null 2>&1; then
  eval "$(zoxide init zsh)"
fi

# Preserve user preferences while retiring the former global J/K binding.
case ${FZF_DEFAULT_OPTS:-} in
  '--bind=J:down,K:up') unset FZF_DEFAULT_OPTS ;;
  '--bind=J:down,K:up '*) export FZF_DEFAULT_OPTS="${FZF_DEFAULT_OPTS#--bind=J:down,K:up }" ;;
esac

if [[ ${_dotfiles_startup_done:-0} != 1 ]] && command -v fzf >/dev/null 2>&1; then
  for fzf_init in /usr/share/fzf/key-bindings.zsh /usr/share/fzf/shell/key-bindings.zsh /usr/share/doc/fzf/examples/key-bindings.zsh; do
    [[ -r "$fzf_init" ]] && source "$fzf_init" && break
  done
fi

# 4. Project navigation and tmux.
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

# 5. Interactive keyboard bindings.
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

# Shell-local marker; child shells initialize independently.
typeset -g _dotfiles_startup_done=1
