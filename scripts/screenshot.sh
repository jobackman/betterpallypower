#!/usr/bin/env bash
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd -P)
mkdir -p "$root/screenshots"
exec "$root/scripts/simulate.sh" screenshot --png -o "$root/screenshots/preview.png" "$@"
