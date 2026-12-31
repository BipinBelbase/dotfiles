# macOS interactive Zsh configuration.
# Login environment and Ghostty/tmux lifecycle live in .zprofile.
# Keep the matching shortcuts.txt updated when a user command changes.

# 1. Instant prompt (before anything that can print).
typeset -g POWERLEVEL9K_INSTANT_PROMPT=quiet
set -o vi
if [[ ${_dotfiles_startup_done:-0} != 1 && -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
  source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
fi

# 2. Environment and search paths.
# Unique arrays retain their first occurrence on repeated sourcing/reload.
typeset -gU path fpath
if [[ -z ${HOMEBREW_PREFIX:-} ]]; then
  if [[ -d /opt/homebrew ]]; then
    HOMEBREW_PREFIX=/opt/homebrew
  else
    HOMEBREW_PREFIX=/usr/local
  fi
fi
for directory in "$HOME/.local/bin" "$HOME/.cargo/bin" \
                 "$HOMEBREW_PREFIX/opt/rustup/bin" "$HOMEBREW_PREFIX/opt/openjdk/bin"; do
  [[ -d $directory ]] || continue
  if [[ ${_dotfiles_startup_done:-0} == 1 ]]; then
    # An activated venv or other explicit prefix stays ahead of managed paths.
    path+=("$directory")
  else
    path=("$directory" "${path[@]}")
  fi
done
unset directory
export PATH
# Completion paths must arrive before Oh My Zsh runs compinit.
[[ -d "$HOME/.docker/completions" ]] && fpath=("$HOME/.docker/completions" "${fpath[@]}")

# 3. Plugins and completion. Load expensive plugins only once in a shell.
export ZSH="$HOME/.oh-my-zsh"
plugins=(zsh-vi-mode git macos python)
if [[ ${_dotfiles_startup_done:-0} != 1 ]]; then
  [[ -r $ZSH/oh-my-zsh.sh ]] && source "$ZSH/oh-my-zsh.sh"
  for plugin in powerlevel10k/powerlevel10k.zsh-theme \
                zsh-autosuggestions/zsh-autosuggestions.zsh \
                zsh-syntax-highlighting/zsh-syntax-highlighting.zsh; do
    [[ -r "$HOMEBREW_PREFIX/share/$plugin" ]] && source "$HOMEBREW_PREFIX/share/$plugin"
  done
  unset plugin
  [[ -r "$HOME/.p10k.zsh" ]] && source "$HOME/.p10k.zsh"
  if command -v zoxide >/dev/null; then
    eval "$(zoxide init zsh)"
  fi
fi
zstyle ':completion:*' menu select
# Ctrl+R can only find what is kept. Oh My Zsh drops everything past 10,000 commands.
HISTSIZE=100000 SAVEHIST=100000

# 4. User aliases. Personal shortcuts are optional when their tools are absent.
# Clear retired definitions from shells that previously sourced the old file.
for old in poweroff reboot reloadtm tas trs tks tksa gl; do
  unalias "$old" 2>/dev/null
done
unset old
unfunction brew tks tksa 2>/dev/null
# Remove exactly the former dotfiles prefix; retain other fzf preferences.
case ${FZF_DEFAULT_OPTS:-} in
  '--bind=J:down,K:up') unset FZF_DEFAULT_OPTS ;;
  '--bind=J:down,K:up '*) export FZF_DEFAULT_OPTS="${FZF_DEFAULT_OPTS#--bind=J:down,K:up }" ;;
esac

alias ..='cd ..'
alias back='cd -'
alias c='clear'
alias q='exit'
if command -v nvim >/dev/null; then
  alias vim='nvim'
  export EDITOR="${EDITOR:-nvim}"
else
  unalias vim 2>/dev/null
  export EDITOR="${EDITOR:-vi}"
fi
export VISUAL="${VISUAL:-$EDITOR}"
if command -v python3 >/dev/null; then
  alias python='python3'
else
  unalias python 2>/dev/null
fi
if command -v claude >/dev/null; then
  alias ai='claude'
else
  unalias ai 2>/dev/null
fi
if command -v lazygit >/dev/null; then
  alias lg='lazygit'
else
  unalias lg 2>/dev/null
fi
if command -v apps >/dev/null; then
  alias app='apps'
else
  unalias app 2>/dev/null
fi
if command -v pmset >/dev/null; then
  alias sleepnow='pmset sleepnow'
  alias battery='pmset -g batt'
else
  unalias sleepnow battery 2>/dev/null
fi
if command -v eza >/dev/null; then
  alias ls='eza --icons'
  alias ll='eza -lah --icons && eza -ldh . ..'
else
  unalias ls 2>/dev/null
  alias ll='ls -lah'
fi
# Personal interactive shortcuts; use 'command cat/find' for standard syntax.
if command -v bat >/dev/null 2>&1; then
  alias cat='bat'
else
  unalias cat 2>/dev/null
fi
if command -v fd >/dev/null 2>&1; then
  alias find='fd'
else
  unalias find 2>/dev/null
fi
if command -v fastfetch >/dev/null; then
  alias apple='fastfetch'
else
  unalias apple 2>/dev/null
fi
if command -v navi >/dev/null; then
  alias help='navi'
else
  unalias help 2>/dev/null
fi
if command -v ssh >/dev/null; then
  alias linux='ssh fareast'
else
  unalias linux 2>/dev/null
fi
if command -v tmux >/dev/null; then
  alias tma='tmux a'
  alias tls='tmux ls'
else
  unalias tma tls 2>/dev/null
fi

# 5. Navigation and user utilities.
# Reload this shell's configuration, without running plugins twice or logging in.
unalias reload 2>/dev/null
function reload() {
  local rc="${ZDOTDIR:-$HOME}/.zshrc"
  local NO_TMUX=1
  command zsh -fn "$rc" && source "$rc"
}

function mkd() {
  (( $# == 1 )) || { print -u2 'Usage: mkd DIRECTORY'; return 2; }
  mkdir -p -- "$1" && cd -- "$1"
}

function cd() {
  if builtin cd "$@" 2>/dev/null; then
    # A listing is optional. Its exit status must not decide whether cd worked.
    if [[ -t 1 ]]; then ls; fi
    return 0
  fi
  if (( $# == 1 )) && [[ -f $1 ]]; then
    command "${EDITOR:-vi}" -- "$1"
  else
    print -u2 -r -- "Can't cd to $*"
  fi
  # Even a successful editor visit must stop 'cd target && run' here.
  return 1
}

extract () {
     if [ -f "$1" ] ; then
         case "$1" in
             *.tar.bz2)   tar xjf "$1"        ;;
             *.tar.gz)    tar xzf "$1"     ;;
             *.bz2)       bunzip2 "$1"       ;;
             *.rar)       rar x "$1"     ;;
             *.gz)        gunzip "$1"     ;;
             *.tar)       tar xf "$1"        ;;
             *.tbz2)      tar xjf "$1"      ;;
             *.tgz)       tar xzf "$1"       ;;
             *.zip)       unzip "$1"     ;;
             *.Z)         uncompress "$1"  ;;
             *.7z)        7z x "$1"    ;;
             *)           echo "'$1' cannot be extracted via extract()" ;;
         esac
     else
         echo "'$1' is not a valid file"
     fi
}

size() {
  if [[ -z "$1" ]]; then
    echo "Usage: size <file_or_directory>"
    return 1
  fi

  local target="$1"

  if [[ ! -e "$target" ]]; then
    echo "❌ '$target' does not exist"
    return 1
  fi

  du -sh -- "$target"
}

catr() {
    tail -n "+$1" "$3" | head -n "$(($2 - $1 + 1))"
}

jo() {
  local dir
  command -v fd >/dev/null && command -v fzf >/dev/null || {
    print -u2 'jo requires fd and fzf.'
    return 1
  }
  dir=$(
    fd --type f --hidden --exclude .git --exclude .tmux --exclude .local --exclude .oh-my-zsh --exclude .Trash --exclude Applications --exclude Library --exclude .cache --exclude  .npm --exclude  Movies --exclude  Music '' "$HOME" 2> /dev/null \
    | fzf --height 60% --layout=reverse --border
  ) || return
  [[ -n $dir ]] && vim -- "$dir"
}

# 6. Project navigation and tmux.
unalias fzd 2>/dev/null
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

tm() {
  local default_name="bipinbelbase"
  local session_name="${1:-$default_name}"

  if ! command -v tmux &>/dev/null; then
    echo "❌ tmux is not installed!"
    return 1
  fi

  if [ -z "$TMUX" ]; then
    # Outside tmux: Start a new tmux session (interactive)
    echo "🚀 Launching tmux session: $session_name"
    tmux new-session -A -s "$session_name"
  else
    # Inside tmux: Create a new session in background
    if tmux has-session -t="$session_name" 2>/dev/null; then
      echo "⚠️ Session '$session_name' already exists. Switching to it..."
      tmux switch-client -t "$session_name"
    else
      echo "✨ Creating new tmux session: $session_name"
      tmux new-session -d -s "$session_name" || return 1
      echo "✅ Created session: $session_name"
      tmux switch-client -t "$session_name"
    fi
  fi
}

# 7. Interactive keyboard bindings.
# Submit through zsh so tmux can attach using the interactive terminal.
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
# Register the widget.
zle -N tmux_sessionizer_widget
# Bind Ctrl+F (ASCII ^F) and Ctrl+Y after zsh-vi-mode starts. zsh-vi-mode
#    resets key bindings at the first prompt, so bindings made directly here
#    were lost (Ctrl+F moved the cursor and Ctrl+Y yanked instead).
zvm_after_init() {
  # Ctrl+R searches old commands, Ctrl+T files and Alt+C folders. Tab stays as it was.
  local fzf_keys="$HOMEBREW_PREFIX/opt/fzf/shell/key-bindings.zsh"
  # zsh-vi-mode declares a local "commands" array while running this hook.
  if [[ -r $fzf_keys && ${_dotfiles_fzf_keys_loaded:-0} != 1 ]] && command -v fzf >/dev/null 2>&1; then
    source "$fzf_keys" && typeset -g _dotfiles_fzf_keys_loaded=1
  fi
  bindkey '^F' tmux_sessionizer_widget
  if (( $+widgets[autosuggest-accept] || $+functions[_zsh_autosuggest_start] )); then
    bindkey '^Y' autosuggest-accept
  fi
}
# Bare vi mode never calls the plugin hook. Bind the same keys immediately.
if (( ! $+functions[zvm_init] )) || [[ ${_dotfiles_startup_done:-0} == 1 ]]; then
  zvm_after_init
fi

# 8. Mac-only utilities.
# Explicit snapshot to stdout: review before replacing the desired Brewfile.
function brew-snapshot() {
  command -v brew >/dev/null || { print -u2 'Homebrew is not installed.'; return 1; }
  command brew bundle dump --file=-
}

# One command for yabai/skhd checks and recovery.
unalias yabaireload 2>/dev/null
yabaireload() {
  local choice

  echo
  echo "Yabai + skhd"
  echo "  1) Check status"
  echo "  2) Reload both and check status"
  echo "  3) Repair after Homebrew upgrade, reload, and check"
  echo "  4) Open macOS permission settings"
  echo "  q) Cancel"
  read "choice?Choose [1-4/q]: "

  case "$choice" in
    1) "$HOME/.config/yabai/wm-doctor.sh" diagnose ;;
    2) "$HOME/.config/yabai/wm-doctor.sh" restart ;;
    3) "$HOME/.config/yabai/wm-doctor.sh" after-upgrade ;;
    4)
      open "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
      open "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent"
      ;;
    q|Q|"") echo "Cancelled." ;;
    *) echo "Invalid choice." ;;
  esac
}

# Apple Dock timing shortcut with parameter + feedback
appledock() {
  if [ "$1" = "0" ]; then
    defaults delete com.apple.dock autohide-delay >/dev/null 2>&1
    echo "✅ Dock delay reset to default (instant popup)."
  else
    defaults write com.apple.dock autohide-delay -float "$1"
    echo "⏱️ Dock delay set to $1 second(s)."
  fi
  killall Dock >/dev/null 2>&1
}

# Shell-local marker; never export it to child shells.
typeset -g _dotfiles_startup_done=1
