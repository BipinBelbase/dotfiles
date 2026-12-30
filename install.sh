#!/usr/bin/env bash
set -euo pipefail

repo_root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
if [[ ${1:-} == --doctor ]]; then
  shift
  exec python3 -ISB "$repo_root/tools/doctor.py" "$@"
fi
if [[ ${1:-} == --ideavim ]]; then
  shift
  exec python3 -ISB "$repo_root/tools/ideavim.py" "$@"
fi
case "$(uname -s)" in
  Darwin) exec "$repo_root/install_mac.sh" "$@" ;;
  Linux) exec "$repo_root/install_linux.sh" "$@" ;;
  *)
    printf 'Unsupported operating system: %s\n' "$(uname -s)" >&2
    exit 1
    ;;
esac
