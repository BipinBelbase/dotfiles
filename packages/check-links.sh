# Shared by Bash and Zsh. Pin the reviewed map without duplicating its rows.
# After reviewing an intentional mapping change, run cksum < packages/links.txt.
check_links_inventory() {
    local root="$1" inventory="$1/packages/links.txt" platform dest src
    [[ -f "$inventory" && ! -L "$inventory" ]] || return 1
    [[ "$(cksum < "$inventory" | awk '{print $1, $2}')" == "1420530766 1642" ]] || return 1
    while IFS='|' read -r platform dest src; do
        [[ -n "$platform" && -n "$dest" && -e "$root/$src" ]] || return 1
        case "$src" in
            stow/skhd/.skhdrc) [[ "$(readlink "$root/$src")" == .config/skhd/skhdrc ]] || return 1 ;;
            stow/yabai/.yabairc) [[ "$(readlink "$root/$src")" == .config/yabai/yabairc ]] || return 1 ;;
            *) [[ ! -L "$root/$src" ]] || return 1 ;;
        esac
    done < "$inventory"
}
