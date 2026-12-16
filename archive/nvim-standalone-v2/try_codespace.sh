#!/usr/bin/env bash
set -euo pipefail

if [[ "${CODESPACES:-}" != true || "$(uname -s)" != Linux ]]; then
    printf '%s\n' 'Run this in the browser Codespaces terminal.' >&2
    exit 1
fi

config_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
case "$(uname -m)" in
    x86_64)
        asset=nvim-linux-x86_64
        digest=bce0f56eda1f1b1db6eee8f4133d7a38813ea07933837dd1777411ca384c6875
        ;;
    aarch64)
        asset=nvim-linux-arm64
        digest=1aa5ca085249580ae0f91eb14f27ec0919773ff2d99a163d03f3d6c21ac29725
        ;;
    *)
        printf '%s\n' 'This trial needs an x86-64 or ARM64 Linux Codespace.' >&2
        exit 1
        ;;
esac

missing_tools=false
for tool in curl git unzip cc make rg; do
    command -v "$tool" >/dev/null || missing_tools=true
done
command -v fd >/dev/null || command -v fdfind >/dev/null || missing_tools=true
if [[ "$missing_tools" == true ]]; then
    sudo apt-get update -qq
    sudo apt-get install -y --no-install-recommends curl git unzip build-essential ripgrep fd-find
fi

trial="$(mktemp -d)"
mkdir -p "$trial/config" "$trial/bin" "$trial/project"
cp -a "$config_dir" "$trial/config/nvim-standalone-preview"
if ! command -v fd >/dev/null; then
    ln -s "$(command -v fdfind)" "$trial/bin/fd"
fi

curl -fLsS --retry 2 --connect-timeout 15 -o "$trial/nvim.tgz" \
    "https://github.com/neovim/neovim/releases/download/v0.12.5/$asset.tar.gz"
printf '%s  %s\n' "$digest" "$trial/nvim.tgz" | sha256sum -c -
tar -xzf "$trial/nvim.tgz" -C "$trial"
printf '%s\n' 'print("Neovim trial")' > "$trial/project/demo.py"
cd "$trial/project"

XDG_CONFIG_HOME="$trial/config" XDG_DATA_HOME="$trial/data" \
XDG_STATE_HOME="$trial/state" XDG_CACHE_HOME="$trial/cache" \
PATH="$trial/bin:$PATH" NVIM_APPNAME=nvim-standalone-preview \
    "$trial/$asset/bin/nvim" -u "$trial/config/nvim-standalone-preview/init.lua" "$@"
