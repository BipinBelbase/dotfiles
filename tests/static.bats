#!/usr/bin/env bats
# Static checks: every script and config parses, lints cleanly, and the
# repository carries no obvious secrets.

setup() {
  load helpers/common
  cd "$REPO_ROOT" || return 1
}

# Tracked shell scripts, grouped by the shell that runs them. Generated or
# frozen reference copies under archive/ are deliberately left out.
bash_scripts() {
  printf '%s\n' install.sh install_fedora.sh install_linux.sh \
    stow/linux-tmux/.local/bin/tmux-sessionizer \
    stow/linux-tmux/.local/bin/dotfiles-copy \
    stow/linux-tmux/.local/bin/dotfiles-open \
    stow/linux-tmux/.local/bin/open \
    stow/tmux/.local/bin/tmux-sessionizer \
    stow/zsh/.local/bin/apps \
    tools/launcher/install.sh tests/helpers/common.bash tests/run.sh
}
bash_rc_files() { printf '%s\n' stow/bash/.bashrc stow/fedora-bash/.bashrc; }
posix_scripts() { printf '%s\n' stow/yabai/.config/yabai/wm-doctor.sh; }
zsh_files() {
  printf '%s\n' install_mac.sh stow/zsh/.zshrc stow/zsh/.zprofile stow/zsh/.p10k.zsh \
    stow/linux-zsh/.zshrc stow/yabai/.config/yabai/yabairc
}

@test "every shell script listed here is tracked and executable where it should be" {
  for f in $(bash_scripts) $(posix_scripts) install_mac.sh; do
    git ls-files --error-unmatch "$f" >/dev/null
  done
  for f in install.sh install_fedora.sh install_linux.sh install_mac.sh \
    stow/linux-tmux/.local/bin/* stow/tmux/.local/bin/* stow/zsh/.local/bin/* \
    stow/yabai/.config/yabai/wm-doctor.sh tools/launcher/install.sh; do
    [ -x "$f" ] || { echo "not executable: $f" >&2; return 1; }
  done
}

@test "bash scripts and rc files parse" {
  for f in $(bash_scripts) $(bash_rc_files); do
    bash -n "$f" || { echo "bash -n failed: $f" >&2; return 1; }
  done
}

@test "POSIX sh scripts parse" {
  for f in $(posix_scripts); do
    sh -n "$f" || { echo "sh -n failed: $f" >&2; return 1; }
  done
}

@test "zsh scripts and rc files parse" {
  command -v zsh >/dev/null || skip "zsh not installed"
  for f in $(zsh_files); do
    zsh -n "$f" || { echo "zsh -n failed: $f" >&2; return 1; }
  done
}

@test "shellcheck finds no warnings" {
  command -v shellcheck >/dev/null || skip "shellcheck not installed"
  # shellcheck disable=SC2046
  shellcheck --severity=warning --shell=bash $(bash_scripts)
  # Interactive rc files source optional files that only exist at runtime.
  # shellcheck disable=SC2046
  shellcheck --severity=warning --shell=bash --exclude=SC1090,SC1091 $(bash_rc_files)
  # shellcheck disable=SC2046
  shellcheck --severity=warning --shell=sh $(posix_scripts)
  shellcheck --severity=warning tests/*.bats
}

@test "both tmux configs load in an isolated tmux server" {
  command -v tmux >/dev/null || skip "tmux not installed"
  setup_sandbox
  # The Mac config runs TPM unconditionally; give it a harmless stand-in.
  mkdir -p "$HOME/.tmux/plugins/tpm"
  printf '#!/bin/sh\nexit 0\n' >"$HOME/.tmux/plugins/tpm/tpm"
  chmod +x "$HOME/.tmux/plugins/tpm/tpm"
  unset TMUX TMUX_TMPDIR
  # Run from the sandbox: with -v, tmux writes its client and server logs
  # to the current folder, and they are printed if anything goes wrong.
  cd "$SANDBOX" || return 1
  for conf in stow/tmux/.tmux.conf stow/linux-tmux/.tmux.conf; do
    # One server per config: a new client on a socket whose server is still
    # shutting down after kill-server fails with "server exited unexpectedly".
    socket="dotfiles-check-$$-$BATS_TEST_NUMBER-${conf%%/.tmux.conf}"
    socket=${socket//\//-}
    if ! tmux -v -L "$socket" -f /dev/null new-session -d 'sleep 30'; then
      cat tmux-*.log >&2 || true
      return 1
    fi
    run tmux -L "$socket" source-file "$REPO_ROOT/$conf"
    tmux -L "$socket" kill-server || true
    [ "$status" -eq 0 ] || { echo "$conf: $output" >&2; return 1; }
  done
}

@test "Lua configs and tests compile" {
  luac=
  for candidate in luac luac5.4 luac5.3 luac5.1; do
    if command -v "$candidate" >/dev/null; then luac=$candidate; break; fi
  done
  [ -n "$luac" ] || skip "no luac available"
  while IFS= read -r f; do
    "$luac" -p "$f" || { echo "luac failed: $f" >&2; return 1; }
  done < <(git ls-files 'stow/*.lua' 'tests/*.lua')
}

@test "VS Code JSON settings parse (keybindings allow // comments)" {
  dir="stow/vscode/Library/Application Support/Code/User"
  python3 - "$dir" <<'PY'
import json, re, sys, pathlib
d = pathlib.Path(sys.argv[1])
for name in ("settings.json", "tasks.json"):
    json.loads((d / name).read_text())
text = (d / "keybindings.json").read_text()
json.loads(re.sub(r"^\s*//.*$", "", text, flags=re.M))
PY
}

@test "package lists have no duplicates and each Linux family has both lists" {
  for family in debian fedora arch; do
    for kind in required optional; do
      f="packages/linux/$family-$kind.txt"
      [ -s "$f" ] || { echo "missing or empty: $f" >&2; return 1; }
    done
  done
  for f in packages/linux/*.txt packages/npm-global.txt; do
    dups="$(sed '/^[[:space:]]*#/d; /^[[:space:]]*$/d' "$f" | sort | uniq -d)"
    [ -z "$dups" ] || { echo "duplicates in $f: $dups" >&2; return 1; }
    bad="$(sed '/^[[:space:]]*#/d; /^[[:space:]]*$/d' "$f" | grep -E '[[:space:]]' || true)"
    [ -z "$bad" ] || { echo "entries with spaces in $f: $bad" >&2; return 1; }
  done
  bad="$(grep -vE '^[[:space:]]*(#|$|(tap|brew|cask|mas|vscode|npm|cargo|go|whalebrew|uv) )' packages/Brewfile || true)"
  [ -z "$bad" ] || { echo "unexpected Brewfile lines: $bad" >&2; return 1; }
  dups="$(grep -vE '^[[:space:]]*(#|$)' packages/Brewfile | sort | uniq -d)"
  [ -z "$dups" ] || { echo "duplicate Brewfile lines: $dups" >&2; return 1; }
}

@test "every config the installers link actually exists in the repo" {
  while IFS='|' read -r platform dest src; do
    [[ "$platform" =~ ^(mac|linux|both)$ && "$dest" != /* && "$dest" != *..* ]]
    [[ "$src" == stow/* && -e "$src" ]]
  done < packages/links.txt
  for platform in mac linux; do
    count=15
    if [[ "$platform" == mac ]]; then count=17; fi
    [ "$(grep -E "^($platform|both)[|]" packages/links.txt | cut -d'|' -f2 | sort -u | wc -l)" -eq "$count" ]
  done
}

@test "core commands have providers on every package map" {
  while read -r tool; do
    package=$tool
    if [[ "$tool" == nvim ]]; then package=neovim; fi
    grep -Fx "brew \"$package\"" packages/Brewfile
    for family in arch debian fedora; do
      if [[ "$family" == debian && "$tool" == nvim ]]; then
        grep -F 'github.com/neovim/neovim/releases/latest/download/' install_linux.sh
      else
        grep -Fx "$package" "packages/linux/$family-required.txt"
      fi
    done
  done < packages/core.txt
}

@test "tracked files contain no private keys or common API tokens" {
  patterns='-----BEGIN [A-Z ]*PRIVATE KEY-----|ghp_[A-Za-z0-9]{36}|github_pat_[A-Za-z0-9_]{20,}|gh[ousr]_[A-Za-z0-9]{36}|AKIA[0-9A-Z]{16}|xox[abposr]-[A-Za-z0-9-]{10,}|sk-[A-Za-z0-9_-]{32,}|AIza[0-9A-Za-z_-]{35}|"(access)?token"[[:space:]]*:[[:space:]]*"[A-Za-z0-9_-]{20,}"'
  run git grep -nIE "$patterns" -- . ':!tests/static.bats'
  [ "$status" -ne 0 ] || { echo "possible secret committed:" >&2; echo "$output" | cut -c1-120 >&2; return 1; }
}
