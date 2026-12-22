#!/usr/bin/env bats
# The `apps` command on macOS and Linux, with every tool stubbed.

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
    "upgrade --cask --greedy --yes visual-studio-code") if [ "${CASK_FAIL:-0}" = 1 ]; then echo "Error: password refused"; exit 1; fi ;;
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

@test "other systems are refused, and install and save are macOS only" {
  stub_uname FreeBSD amd64
  run_apps status
  assert_status 1
  assert_output_contains "macOS and Linux only"
  stub_uname Linux x86_64
  run_apps install
  assert_status 1
  assert_output_contains "install_linux.sh"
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
  grep -Fx "brew upgrade --formula --yes curl" "$CALLS"
  grep -Fx "brew upgrade --cask --greedy --yes visual-studio-code" "$CALLS"
  grep -Fx "sudo env MAS_NO_AUTO_INDEX=1 mas upgrade 1575542220" "$CALLS"
  grep -Fx "npm update -g --loglevel=error typescript" "$CALLS"
  grep -Fx "code --update-extensions" "$CALLS"
  grep -Fx "brew cleanup" "$CALLS"
}

@test "update installs missing Brewfile entries without upgrading them" {
  stub_current
  stub brew 'case "$1" in bundle) if [ "$2" = check ]; then echo "→ Formula wget needs to be installed or updated."; exit 1; fi ;; esac'
  run_apps update <<<"yes"
  assert_status 0
  assert_output_contains "Installing wget"
  grep -E "^brew bundle install --quiet --no-upgrade --file .*/Brewfile.one$" "$CALLS"
}

@test "a failed step still runs the rest and the exit code reports it" {
  CASK_FAIL=1 stub_outdated
  run env -i HOME="$HOME" CALLS="$CALLS" CASK_FAIL=1 PATH="$STUB_BIN:$BASE_PATH" "$APPS" update <<<"y"
  assert_status 1
  assert_output_contains "Updating visual-studio-code failed"
  # The tool's own error and where the full log is.
  assert_output_contains "Error: password refused"
  assert_output_contains "$HOME/.local/state/apps/update-"
  grep -q "Error: password refused" "$HOME"/.local/state/apps/update-*.log
  grep -Fx "npm update -g --loglevel=error typescript" "$CALLS"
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
# Each argument is sent on its own, in expect's notation (\r is Enter);
# "wait:TEXT" waits until TEXT shows instead.
run_picker() { run_terminal update "q quit" "$@"; }

# run_terminal COMMAND WAIT-FOR KEYS...
run_terminal() {
  local cmd=$1 ready=$2; shift 2
  command -v expect >/dev/null || skip "expect is not installed"
  local key script='set timeout 20; set stty_init "rows 24 columns 80"
    spawn -noecho env -i HOME=$env(HOME) CALLS=$env(CALLS) APPS_DIR=$env(HOME)/Applications TERM=xterm LANG=en_US.UTF-8 PATH=$env(PICKER_PATH) $env(APPS) $env(APPS_CMD)
    expect $env(READY)'
  for key in "$@"; do
    case "$key" in
      wait:*) script="$script; expect \"${key#wait:}\"" ;;
      *) script="$script; send \"$key\"; after 150" ;;
    esac
  done
  # A picker that never exits fails the test instead of hanging the suite.
  script="$script; expect eof {} timeout { exec kill -9 [exp_pid]; exit 124 }; exit [lindex [wait] 3]"
  export APPS APPS_CMD=$cmd READY=$ready PICKER_PATH="$STUB_BIN:$BASE_PATH"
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

@test "picker s skips an app for good and unskip brings it back" {
  stub_outdated
  run_picker s q
  assert_status 0
  run_apps update <<<"y"
  assert_output_contains "Skipped: curl"
  run grep -E '^brew upgrade --formula' "$CALLS"
  [ "$status" -ne 0 ]
  run_apps unskip curl
  assert_status 0
  run_apps update <<<"y"
  grep -Fx "brew upgrade --formula --yes curl" "$CALLS"
  run_apps unskip curl
  assert_status 1
}

@test "picker a leaves skipped apps alone, and i shows details" {
  stub_outdated
  run_picker s a i x u
  assert_status 0
  grep -Fx "brew info --formula curl" "$CALLS"
  grep -Fx "npm update -g --loglevel=error typescript" "$CALLS"
  run grep -E '^brew upgrade --formula' "$CALLS"
  [ "$status" -ne 0 ]
}

@test "history shows what worked and what failed" {
  stub_outdated
  run_apps history
  assert_output_contains "No updates recorded yet"
  run env -i HOME="$HOME" CALLS="$CALLS" CASK_FAIL=1 PATH="$STUB_BIN:$BASE_PATH" "$APPS" update <<<"y"
  run_apps history
  assert_status 0
  assert_output_contains "✓ curl  Homebrew  8.23.0 → 8.24.0"
  assert_output_contains "✗ visual-studio-code"
}

# ---- apps list in a terminal

stub_installed() {
  stub brew 'case "$*" in
    leaves) printf "%s\n" curl wget ;;
    "list --versions curl wget") printf "%s\n" "curl 8.23.0" "wget 1.25" ;;
    "outdated --formula --verbose") echo "curl (8.23.0) < 8.24.0" ;;
  esac'
  stub mas 'case "$1" in list) echo " 409183694  Keynote  (14.5)" ;; esac'
  stub npm 'case "$*" in
    "ls -g --depth=0 --parseable --long") echo "/x/typescript:typescript@7.1.2:undefined" ;;
    "view typescript versions --json") printf "%s\n" "[" "\"7.0.2\"," "\"7.1.0-beta\"," "\"7.1.2\"," "\"7.2.0\"" "]" ;;
  esac'
}

@test "list grid updates the app under the cursor after a yes" {
  stub_installed
  run_terminal list "q quit" '\r' 'y\r' 'wait:any key' x 'wait:q quit' q
  assert_status 0
  assert_output_contains "Update curl from 8.23.0 to 8.24.0?"
  grep -Fx "brew upgrade --formula --yes curl" "$CALLS"
}

@test "list grid uninstalls with x, and forgets the app in the Brewfile" {
  stub_installed
  printf '%s\n' '# Transfer tool' 'brew "curl"' '# Downloader' 'brew "wget"' >"$HOME/dotfiles/packages/Brewfile"
  run_terminal list "q quit" l x 'y\r' 'wait:any key' x 'wait:q quit' q
  assert_status 0
  grep -Fx "brew uninstall --formula wget" "$CALLS"
  run cat "$HOME/dotfiles/packages/Brewfile"
  [ "$output" = '# Transfer tool
brew "curl"' ]
}

@test "list grid uninstalls nothing on no, or when others need it" {
  stub_installed
  run_terminal list "q quit" x 'n\r' x q
  assert_status 0
  stub brew 'case "$*" in
    leaves) echo curl ;; "list --versions curl") echo "curl 8.23.0" ;;
    "uses --installed curl") echo git ;;
  esac'
  run_terminal list "q quit" x x q
  assert_output_contains "Other installed packages need curl"
  run grep -E 'uninstall' "$CALLS"
  [ "$status" -ne 0 ]
}

@test "list grid finds with / and goes back a version with b" {
  stub_installed
  run_terminal list "q quit" / 'types\r' b 'y\r' 'wait:any key' x 'wait:q quit' q
  assert_status 0
  grep -Fx "npm install -g --loglevel=error typescript@7.0.2" "$CALLS"
}

@test "list grid says so when a source keeps no older version" {
  stub_installed
  run_terminal list "q quit" b x q
  assert_status 0
  assert_output_contains "Homebrew has no older version of curl"
}

@test "list grid installs with n" {
  stub_installed
  run_terminal list "q quit" n 'jq\r' 'wait:any key' x 'wait:q quit' \
    n 'npm:prettier\r' 'wait:any key' x 'wait:q quit' n '--force\r' 'wait:any key' x 'wait:q quit' q
  assert_status 0
  grep -Fx "brew install jq" "$CALLS"
  grep -Fx "npm install -g --loglevel=error prettier" "$CALLS"
  run grep -Fx "brew install --force" "$CALLS"
  [ "$status" -ne 0 ]
}

# ---- Linux

stub_apt() {
  stub_uname Linux x86_64
  stub apt-get
  stub apt 'printf "%s\n" "Listing..." \
    "curl/noble-updates 8.5.0-2 amd64 [upgradable from: 8.5.0-1]" \
    "libc6/noble-updates 2.40 i386 [upgradable from: 2.39]" \
    "held/noble-updates 2 amd64 [upgradable from: 1]"'
  stub apt-mark 'case "$1" in showhold) echo held ;; showauto) echo libc6:i386 ;; esac'
  stub dpkg 'echo amd64'
}

@test "Linux with apt updates the system packages in one step, holds left out" {
  stub_apt
  run_apps update <<<"y"
  assert_status 0
  assert_output_contains "8.5.0-1 → 8.5.0-2"
  assert_output_contains "Updating system packages (2)"
  refute_output_contains "held"
  grep -E '^apt-get install -y --only-upgrade .* curl libc6:i386$' "$CALLS"
  grep -Fx "apt-mark auto libc6:i386" "$CALLS"
}

@test "Linux status never prompts for a password" {
  stub_apt
  stub sudo 'case "$1" in -n) exit 1 ;; *) echo PROMPTED ;; esac'
  run_apps status
  assert_status 0
  refute_output_contains "PROMPTED"
  assert_output_contains "Could not refresh the apt package list"
  assert_output_contains "curl"
}

@test "Arch updates the whole system, and AUR updates are only shown" {
  stub_uname Linux x86_64
  # Hide this machine's own package managers, if it is Linux.
  BASE_PATH=$SANDBOX/tools
  mkdir "$BASE_PATH"
  for tool in $(command ls /bin /usr/bin | grep -vE '^(apt|dnf|zypper|brew|snap|flatpak|npm)' ); do
    [ -e "$BASE_PATH/$tool" ] || ln -s "$(PATH=/bin:/usr/bin command -v "$tool" || echo /bin/true)" "$BASE_PATH/$tool" 2>/dev/null || true
  done
  stub pacman
  stub checkupdates 'printf "%s\n" "linux 6.1-1 -> 6.2-1" "bash 5.1-1 -> 5.2-1" "kept 1-1 -> 2-1 [ignored]"'
  stub paru 'echo "tool-bin 1-1 -> 2-1"'
  run_apps update <<<"y"
  assert_status 0
  assert_output_contains "2 to update, all together"
  assert_output_contains "tool-bin"
  grep -Fx "pacman -Syu --noconfirm" "$CALLS"
  run grep -E '^paru -S' "$CALLS"
  [ "$status" -ne 0 ]
  run_apps history
  assert_output_contains "linux"
  # A check that fails must not pass for "up to date".
  stub checkupdates 'exit 1'
  run_apps status
  assert_output_contains "Could not refresh the pacman package list"
  refute_output_contains "Everything is up to date"
}
