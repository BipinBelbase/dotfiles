#!/usr/bin/env bats
# The `apps` command: list, status, update and install across Homebrew,
# the App Store, npm and VS Code, with every tool stubbed.

setup() {
  load helpers/common
  setup_sandbox
  APPS="$REPO_ROOT/stow/zsh/.local/bin/apps"
  mkdir -p "$HOME/dotfiles/packages"
  : >"$HOME/dotfiles/packages/Brewfile"
  stub_uname Darwin arm64
  stub softwareupdate 'echo "No new software available."'
  stub sudo 'case "$1" in -v | -n) exit 0 ;; esac; exec "$@"'
}

run_apps() {
  run env -i HOME="$HOME" CALLS="$CALLS" PATH="$STUB_BIN:$BASE_PATH" "$APPS" "$@"
}

# Stubs that report one outdated item per source. Set BUNDLE_MISSING=1 to
# make `brew bundle check` report a missing Brewfile entry.
stub_outdated() {
  stub brew 'case "$*" in
    "outdated --formula --verbose") echo "curl (8.23.0) < 8.24.0" ;;
    "outdated --cask --greedy --verbose") echo "visual-studio-code (1.148.0) != 1.151.0" ;;
    "upgrade --cask --greedy --yes") if [ "${CASK_FAIL:-0}" = 1 ]; then echo "Error: password refused"; exit 1; fi ;;
  esac'
  stub mas 'case "$1" in outdated) echo "1575542220  Pets Therapy  (4.4.0 -> 4.5.0)" ;; esac'
  stub npm 'case "$*" in
    "outdated -g --parseable") echo "/x/typescript:typescript@7.0.2:typescript@5.8.3:typescript@7.0.2:global"; exit 1 ;;
  esac'
  stub code
}

stub_current() {
  stub brew
  stub mas
  stub npm
  stub code
}

@test "help lists every command" {
  run_apps help
  assert_status 0
  for cmd in list status update install save; do
    assert_output_contains "  $cmd"
  done
}

@test "no command prints help" {
  run_apps
  assert_status 0
  assert_output_contains "Usage: apps"
}

@test "unknown command fails with help" {
  run_apps frobnicate
  assert_status 1
  assert_output_contains "Usage: apps"
}

@test "on Linux it says macOS only and exits 1" {
  stub_uname Linux x86_64
  run_apps status
  assert_status 1
  assert_output_contains "macOS only for now"
}

@test "status shows every outdated source and changes nothing" {
  stub_outdated
  run_apps status
  assert_status 0
  assert_output_contains "curl"
  assert_output_contains "8.23.0 → 8.24.0"
  assert_output_contains "Homebrew app"
  assert_output_contains "App Store"
  assert_output_contains "visual-studio-code"
  assert_output_contains "Pets Therapy"
  assert_output_contains "typescript"
  run grep -E '^(brew upgrade|brew cleanup|sudo|npm update|code --update)' "$CALLS"
  [ "$status" -ne 0 ]
}

@test "status shows Brewfile entries this Mac is missing" {
  stub_current
  # brew bundle prints the missing entries on stderr.
  stub brew 'case "$1" in bundle) echo "→ Formula wget needs to be installed or updated." >&2; exit 1 ;; esac'
  run_apps status
  assert_status 0
  assert_output_contains "wget"
  assert_output_contains "not installed"
}

@test "update with nothing outdated says so and upgrades nothing" {
  stub_current
  run_apps update </dev/null
  assert_status 0
  assert_output_contains "Everything is up to date."
  run grep -E '^brew upgrade' "$CALLS"
  [ "$status" -ne 0 ]
}

@test "update answered no changes nothing" {
  stub_outdated
  run_apps update <<<"n"
  assert_status 0
  assert_output_contains "Nothing changed."
  run grep -E '^(brew upgrade|brew cleanup|sudo|npm update|code --update)' "$CALLS"
  [ "$status" -ne 0 ]
}

@test "update with no answer (not a terminal) changes nothing" {
  stub_outdated
  run_apps update </dev/null
  assert_status 0
  assert_output_contains "Nothing changed."
  run grep -E '^(brew upgrade|brew cleanup|sudo|npm update|code --update)' "$CALLS"
  [ "$status" -ne 0 ]
}

@test "update answered yes updates every source and cleans up" {
  stub_outdated
  run_apps update <<<"y"
  assert_status 0
  grep -Fx "brew update --quiet" "$CALLS"
  grep -Fx "brew upgrade --formula --yes" "$CALLS"
  grep -Fx "brew upgrade --cask --greedy --yes" "$CALLS"
  grep -Fx "sudo env MAS_NO_AUTO_INDEX=1 mas upgrade" "$CALLS"
  grep -Fx "npm update -g --loglevel=error" "$CALLS"
  grep -Fx "code --update-extensions" "$CALLS"
  grep -Fx "brew cleanup" "$CALLS"
}

@test "update installs missing Brewfile entries without upgrading them" {
  stub_current
  stub brew 'case "$1" in bundle) if [ "$2" = check ]; then echo "→ Formula wget needs to be installed or updated."; exit 1; fi ;; esac'
  run_apps update <<<"yes"
  assert_status 0
  grep -Fx "brew bundle install --quiet --no-upgrade --file $HOME/dotfiles/packages/Brewfile" "$CALLS"
}

@test "a failed step still runs the rest and the exit code reports it" {
  CASK_FAIL=1 stub_outdated
  run env -i HOME="$HOME" CALLS="$CALLS" CASK_FAIL=1 PATH="$STUB_BIN:$BASE_PATH" "$APPS" update <<<"y"
  assert_status 1
  assert_output_contains "Updating Homebrew apps failed"
  # The tool's own error and where the full log is.
  assert_output_contains "Error: password refused"
  assert_output_contains "$HOME/.local/state/apps/update-"
  grep -q "Error: password refused" "$HOME"/.local/state/apps/update-*.log
  grep -Fx "npm update -g --loglevel=error" "$CALLS"
  grep -Fx "brew cleanup" "$CALLS"
}

@test "missing tools are skipped" {
  stub brew
  run_apps status
  assert_status 0
  assert_output_contains "Everything is up to date."
}

@test "install installs only what the Brewfile lists" {
  stub brew
  run_apps install
  assert_status 0
  grep -Fx "brew bundle install --quiet --no-upgrade --file $HOME/dotfiles/packages/Brewfile" "$CALLS"
  run grep -E '^brew upgrade' "$CALLS"
  [ "$status" -ne 0 ]
}

@test "list shows each source with its version and whether it is current" {
  stub brew 'case "$*" in
    leaves) printf "%s\n" curl someone/tap/tool ;;
    "list --versions curl tool") printf "%s\n" "curl 8.23.0" "tool 1.0" ;;
    "list --cask --versions") echo "chatgpt 26.1" ;;
    "outdated --formula --verbose") echo "curl (8.23.0) < 8.24.0" ;;
    "info --cask --installed --json=v2") printf "%s\n" "{" "  \"app\": [" "    \"Cask App.app\"" "  ]," "}" ;;
  esac'
  stub mas 'case "$1" in list) echo " 409183694  Keynote               (14.5)" ;; esac'
  stub npm
  stub code 'echo "vscodevim.vim@1.2.3"'
  APPS_DIR="$SANDBOX/Applications"
  mkdir -p "$APPS_DIR/My Tool.app/Contents" "$APPS_DIR/Cask App.app/Contents" "$SANDBOX/Builtin.app"
  ln -s "$SANDBOX/Builtin.app" "$APPS_DIR/Builtin.app"
  run env -i HOME="$HOME" CALLS="$CALLS" APPS_DIR="$APPS_DIR" PATH="$STUB_BIN:$BASE_PATH" "$APPS" list
  assert_status 0
  assert_output_contains "8.24.0 available"
  assert_output_contains "tool"
  assert_output_contains "chatgpt"
  assert_output_contains "Keynote"
  assert_output_contains "vscodevim.vim"
  assert_output_contains "My Tool"
  assert_output_contains "Installed by hand"
  refute_output_contains "Cask App"
  refute_output_contains "Builtin"
}

@test "status shows apps that are installed but not saved in the Brewfile" {
  stub_current
  printf '%s\n' 'brew "curl"' >"$HOME/dotfiles/packages/Brewfile"
  # A fresh dump has curl (saved, with extra options) plus two unsaved apps.
  stub brew 'case "$1 $2" in "bundle dump")
    f=$(printf "%s" "$*" | sed "s/.*--file //")
    printf "%s\n" "brew \"curl\", args: [\"HEAD\"]" "cask \"ollama-app\"" "mas \"Pets Therapy\", id: 1575542220" >"$f" ;;
  esac'
  run_apps status
  assert_status 0
  assert_output_contains "not saved in your Brewfile (2)"
  assert_output_contains "ollama-app"
  assert_output_contains "Pets Therapy"
  assert_output_contains "apps save"
  assert_output_contains "Last apps update: never"
}

@test "save writes the Brewfile and lists apps installed by hand" {
  stub brew
  APPS_DIR="$SANDBOX/Applications"
  mkdir -p "$APPS_DIR/My Tool.app/Contents"
  run env -i HOME="$HOME" CALLS="$CALLS" APPS_DIR="$APPS_DIR" PATH="$STUB_BIN:$BASE_PATH" "$APPS" save
  assert_status 0
  grep -Fx "brew bundle dump --force --file $HOME/dotfiles/packages/Brewfile" "$CALLS"
  grep -q "^My Tool" "$HOME/dotfiles/packages/manual-apps.txt"
}

@test "install lists hand-installed apps that this Mac is missing" {
  stub brew
  APPS_DIR="$SANDBOX/Applications"
  mkdir -p "$APPS_DIR/Have It.app"
  printf '# header\nHave It\t1.0\nGet Me\t2.0\n' >"$HOME/dotfiles/packages/manual-apps.txt"
  run env -i HOME="$HOME" CALLS="$CALLS" APPS_DIR="$APPS_DIR" PATH="$STUB_BIN:$BASE_PATH" "$APPS" install
  assert_status 0
  assert_output_contains "Install these yourself"
  assert_output_contains "Get Me"
  refute_output_contains "Have It"
}

@test "update adds newly installed apps to the Brewfile and keeps the rest" {
  stub_outdated
  printf '%s\n' 'brew "curl"' 'brew "only-on-old-mac"' >"$HOME/dotfiles/packages/Brewfile"
  stub brew 'case "$1 $2" in
    "outdated --formula") echo "curl (8.23.0) < 8.24.0" ;;
    "bundle dump") f=$(printf "%s" "$*" | sed "s/.*--file //"); printf "%s\n" "brew \"curl\"" "cask \"new-app\"" >"$f" ;;
  esac'
  run_apps update <<<"y"
  assert_status 0
  assert_output_contains "Saved 1 new apps"
  grep -Fx 'cask "new-app"' "$HOME/dotfiles/packages/Brewfile"
  grep -Fx 'brew "only-on-old-mac"' "$HOME/dotfiles/packages/Brewfile"
  [ "$(grep -c '^brew "curl"' "$HOME/dotfiles/packages/Brewfile")" -eq 1 ]
}

@test "install on a new Mac never drops apps it could not install from the lists" {
  stub brew
  APPS_DIR="$SANDBOX/Applications"
  mkdir -p "$APPS_DIR/New Here.app"
  printf '%s\n' 'mas "Xcode", id: 497799835' >"$HOME/dotfiles/packages/Brewfile"
  printf '# header\nGet Me\t2.0\n' >"$HOME/dotfiles/packages/manual-apps.txt"
  run env -i HOME="$HOME" CALLS="$CALLS" APPS_DIR="$APPS_DIR" PATH="$STUB_BIN:$BASE_PATH" "$APPS" install
  assert_status 0
  grep -Fx 'mas "Xcode", id: 497799835' "$HOME/dotfiles/packages/Brewfile"
  grep -q "^Get Me" "$HOME/dotfiles/packages/manual-apps.txt"
  grep -q "^New Here" "$HOME/dotfiles/packages/manual-apps.txt"
}

@test "list still shows every app when nothing is outdated" {
  stub brew 'case "$*" in
    leaves) echo curl ;;
    "list --versions curl") echo "curl 8.24.0" ;;
  esac'
  stub mas
  stub npm
  stub code
  APPS_DIR="$SANDBOX/Applications"
  mkdir -p "$APPS_DIR"
  run env -i HOME="$HOME" CALLS="$CALLS" APPS_DIR="$APPS_DIR" PATH="$STUB_BIN:$BASE_PATH" "$APPS" list
  assert_status 0
  assert_output_contains "curl"
  assert_output_contains "8.24.0"
  assert_output_contains "Everything is up to date."
}

# Runs `apps update` in a real terminal and types KEYS once the list shows.
# Each argument is sent on its own, in expect's notation (\r is Enter).
run_picker() {
  command -v expect >/dev/null || skip "expect is not installed"
  local key script='set timeout 20; set stty_init "rows 24 columns 80"
    spawn -noecho env -i HOME=$env(HOME) CALLS=$env(CALLS) TERM=xterm LANG=en_US.UTF-8 PATH=$env(PICKER_PATH) $env(APPS) update
    expect "q quit"'
  for key in "$@"; do script="$script; send \"$key\"; after 150"; done
  # A picker that never exits fails the test instead of hanging the suite.
  script="$script; expect eof {} timeout { exec kill -9 [exp_pid]; exit 124 }; exit [lindex [wait] 3]"
  export APPS PICKER_PATH="$STUB_BIN:$BASE_PATH"
  run expect -c "$script"
}

@test "picker updates only the checked app" {
  stub_outdated
  run_picker '\r' u
  assert_status 0
  assert_output_contains "Updating curl"
  assert_output_contains "All done"
  grep -Fx "brew upgrade --formula --yes curl" "$CALLS"
  run grep -E '^(brew upgrade --cask|sudo|npm update|code --update)' "$CALLS"
  [ "$status" -ne 0 ]
}

@test "picker moves with j, k and the arrows, and Enter on the button updates" {
  stub_outdated
  # Down to typescript, one too far, back up; check it; down to the button.
  run_picker j '\033\[B' j j k '\r' j j '\r'
  assert_status 0
  grep -Fx "npm update -g --loglevel=error typescript" "$CALLS"
  run grep -E '^(brew upgrade|sudo|code --update)' "$CALLS"
  [ "$status" -ne 0 ]
}

@test "picker a selects everything, one step per app" {
  stub_outdated
  run_picker a u
  assert_status 0
  grep -Fx "brew upgrade --formula --yes curl" "$CALLS"
  grep -Fx "brew upgrade --cask --greedy --yes visual-studio-code" "$CALLS"
  grep -Fx "sudo env MAS_NO_AUTO_INDEX=1 mas upgrade 1575542220" "$CALLS"
  grep -Fx "npm update -g --loglevel=error typescript" "$CALLS"
  grep -Fx "code --update-extensions" "$CALLS"
}

@test "picker changes nothing on q, Ctrl-C, or update with nothing checked" {
  stub_outdated
  run_picker u q
  assert_status 0
  assert_output_contains "Nothing changed."
  run_picker '\r' '\003'
  assert_status 130
  # The cursor is switched back on.
  assert_output_contains $'\033[?25h'
  run grep -E '^(brew upgrade|brew cleanup|sudo|npm update|code --update)' "$CALLS"
  [ "$status" -ne 0 ]
}

@test "picker installs one missing Brewfile entry" {
  stub_current
  printf '%s\n' 'tap "a/tap"' 'brew "curl"' 'brew "wget"' >"$HOME/dotfiles/packages/Brewfile"
  stub brew 'case "$1 $2" in
    "bundle check") echo "→ Formula wget needs to be installed."; exit 1 ;;
    "bundle install") sed "s/^/entry: /" "$6" >>"$CALLS" ;;
  esac'
  run_picker '\r' u
  assert_status 0
  grep -Fx 'entry: tap "a/tap"' "$CALLS"
  grep -Fx 'entry: brew "wget"' "$CALLS"
  run grep -F 'entry: brew "curl"' "$CALLS"
  [ "$status" -ne 0 ]
}
