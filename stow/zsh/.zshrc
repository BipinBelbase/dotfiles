#############################
# Powerlevel10k Instant Prompt
#############################
# Suppress warnings by setting instant prompt to quiet (this avoids early console output issues):
# this below is for the remembering 
# j [query] changes directory here. ff [query] opens a project session.
# jo <CR> find fild and open in the vim

typeset -g POWERLEVEL9K_INSTANT_PROMPT=quiet
# Set VI mode (this must be early)
set -o vi

# Load Powerlevel10k instant prompt if the file exists.
if [[ -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
  source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
fi

#############################
# Oh My Zsh Configuration
#############################
# Set the path to your Oh My Zsh installation.
export ZSH="$HOME/.oh-my-zsh"

# Homebrew prefix from .zprofile's `brew shellenv`; avoids running `brew --prefix`
# (slow) on every new shell.
: ${HOMEBREW_PREFIX:=$([[ -d /opt/homebrew ]] && echo /opt/homebrew || echo /usr/local)}

# Extra completions go on fpath before Oh My Zsh runs compinit, so compinit
# runs once instead of twice.
[[ -d "$HOME/.docker/completions" ]] && fpath=("$HOME/.docker/completions" $fpath)


# Declare plugins to load. (This must come before sourcing Oh My Zsh.)
plugins=(
  zsh-vi-mode
  git
  macos
  python
)

# Source Oh My Zsh (this will load plugins, themes, etc.)
[[ -r $ZSH/oh-my-zsh.sh ]] && source "$ZSH/oh-my-zsh.sh"

# Wrapper function to update Brewfile after brew install/uninstall
function brew() {
  # Run the real brew command with all arguments
  command brew "$@"
  local brew_status=$?

  # Check if the command was install, uninstall, or remove, and only after it worked
  if (( brew_status == 0 )) && [[ "$1" == "install" || "$1" == "uninstall" || "$1" == "remove" ]]; then
    echo "Updating Brewfile..."
    # Homebrew 7 removed --describe; passing it made every dump fail.
    command brew bundle dump --file="$HOME/dotfiles/packages/Brewfile" --force || return $?
  fi
  return $brew_status
}
#############################
# User Customizations & Aliases
#############################
# quick directory jumping
# ——————————————————————————————


# Use PATH so both Homebrew and version managers work. Keep system vim
# available when Neovim is missing.
if (( $+commands[nvim] )); then
  alias vim='nvim'
  export EDITOR="${EDITOR:-nvim}"
  export VISUAL="${VISUAL:-$EDITOR}"
fi
alias ..='cd ..'
alias python='python3'
alias ai='claude'
alias reloadtm='tmux source-file ~/.tmux.conf'
unalias gl 2>/dev/null
alias lg='lazygit'
alias c='clear'
alias app='apps'
alias poweroff='sudo shutdown -h now'       
alias reboot='sudo shutdown -r now'         
alias sleepnow='pmset sleepnow'
alias battery='pmset -g batt'                  
alias ls='eza --icons'
alias ll='eza -lah --icons && eza -ldh . ..'
alias cat='bat'
alias find='fd'
alias apple='fastfetch'
alias help='navi'
# This alias lets you SSH to your "fareast" server (ensure SSH keys are set up for passwordless login if desired)
alias linux="ssh fareast"
alias reload="source ~/.zshrc"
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
alias back='cd -'
unalias fzd 2>/dev/null
alias  q="exit"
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

#make the directory then cd into it 
function mkd() {
	mkdir -p "$1"
	cd "$1"
}
function cd() {
  if builtin cd "$@" 2>/dev/null; then
    # A listing is optional. Its exit status must not decide whether cd worked.
    if [[ -t 1 ]]; then ls; fi
    return 0
  fi
  if (( $# == 1 )) && [[ -f $1 ]]; then
    command "${EDITOR:-nvim}" -- "$1"
  else
    print -u2 -r -- "Can't cd to $*"
  fi
  # Even a successful editor visit must stop 'cd target && run' here.
  return 1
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
  dir=$(
    fd --type f --hidden --exclude .git --exclude .tmux --exclude .local --exclude .oh-my-zsh --exclude .Trash --exclude Applications --exclude Library --exclude .cache --exclude  .npm --exclude  Movies --exclude  Music '' "$HOME" 2> /dev/null \
    | fzf --height 60% --layout=reverse --border
  ) && vim "$dir"
}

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

alias tma='tmux a'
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
unalias tksa 2>/dev/null
function tksa() {
  local answer
  if (( $# != 0 )) || [[ ! -t 0 || ! -t 1 ]]; then
    print -u2 'Run tksa without arguments in an interactive terminal.'
    return 2
  fi
  print -u2 'This ends ALL sessions and their running programs. Save your work first.'
  read -r "answer?End all tmux sessions? [y/N] " || return 1
  [[ $answer == [yY] ]] || return 1
  tmux kill-server
}
alias trs='tmux rename-session -t'
alias tls='tmux ls'
#############################
# Additional Tools: Powerlevel10k & Plugins
#############################
# Load Powerlevel10k theme (installed via Homebrew)
for plugin in powerlevel10k/powerlevel10k.zsh-theme \
              zsh-autosuggestions/zsh-autosuggestions.zsh \
              zsh-syntax-highlighting/zsh-syntax-highlighting.zsh; do
  [[ -r "$HOMEBREW_PREFIX/share/$plugin" ]] && source "$HOMEBREW_PREFIX/share/$plugin"
done
unset plugin
# #############################
# Load Powerlevel10k Custom Config (if available)
#############################
[[ -f ~/.p10k.zsh ]] && source ~/.p10k.zsh
#just for fun
#
# Add personal bin to PATH if it exists
if [[ -d "$HOME/.local/bin" ]]; then
  export PATH="$HOME/.local/bin:$PATH"
fi

if [[ -d "$HOME/.cargo/bin" ]]; then
  export PATH="$HOME/.cargo/bin:$PATH"
fi

# Homebrew rustup is keg-only: its cargo/rustc proxies live here.
if [[ -d "$HOMEBREW_PREFIX/opt/rustup/bin" ]]; then
  export PATH="$HOMEBREW_PREFIX/opt/rustup/bin:$PATH"
fi

# Shift+J and Shift+K move down and up in every fuzzy list. Lower case still types,
# and a lower-case search also finds capitals.
[[ ${FZF_DEFAULT_OPTS:-} == *J:down* ]] ||
  export FZF_DEFAULT_OPTS="--bind=J:down,K:up${FZF_DEFAULT_OPTS:+ $FZF_DEFAULT_OPTS}"

# Bind Ctrl+F to your tmux‑sessionizer script via a ZLE widget
# ───────────────────────────────────────────────────────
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
# 2) Register it as a ZLE widget
zle -N tmux_sessionizer_widget
# 3) Bind Ctrl+F (ASCII ^F) and Ctrl+Y after zsh-vi-mode starts. zsh-vi-mode
#    resets key bindings at the first prompt, so bindings made directly here
#    were lost (Ctrl+F moved the cursor and Ctrl+Y yanked instead).
zvm_after_init() {
  # Ctrl+R searches old commands, Ctrl+T files and Alt+C folders. Tab stays as it was.
  local fzf_keys="$HOMEBREW_PREFIX/opt/fzf/shell/key-bindings.zsh"
  # zsh-vi-mode declares a local "commands" array while running this hook.
  if [[ -r $fzf_keys ]] && command -v fzf >/dev/null 2>&1; then
    source "$fzf_keys"
  fi
  bindkey '^F' tmux_sessionizer_widget
  if (( $+widgets[autosuggest-accept] || $+functions[_zsh_autosuggest_start] )); then
    bindkey '^Y' autosuggest-accept
  fi
}
# Bare vi mode never calls the plugin hook. Bind the same keys immediately.
(( $+functions[zvm_init] )) || zvm_after_init

# Enable menu-style completions
zstyle ':completion:*' menu select
if command -v zoxide >/dev/null; then
  eval "$(zoxide init zsh)"
fi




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
# openjdk's stable opt path; `brew --prefix openjdk` took about half a second per shell.
if [[ -d "$HOMEBREW_PREFIX/opt/openjdk/bin" ]]; then
  export PATH="$HOMEBREW_PREFIX/opt/openjdk/bin:$PATH"
fi
# Docker CLI completions are added to fpath near the top, before Oh My Zsh's compinit.
