#!/usr/bin/env bash
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd -P)
sim=${WOW_SIM_BIN:-${XDG_DATA_HOME:-$HOME/.local/share}/wow-ui-sim/forever-v0.1.42/wow-sim}
if [[ ! -x "$sim" ]]; then
    echo "Install wow-ui-sim Forever or set WOW_SIM_BIN (see DEVELOPMENT.md)." >&2
    exit 1
fi

# Isolate addon discovery and session state from the real client.
session=$(mktemp -d)
trap 'rm -rf "$session"' EXIT
mkdir -p "$session/AddOns" "$session/WTF"
ln -s "$root" "$session/AddOns/BetterPallyPower"
if [[ -n ${BPP_PALLYPOWER_DIR:-} ]]; then
    if [[ ! -f "$BPP_PALLYPOWER_DIR/PallyPower_Camelot.toc" ]]; then
        echo "BPP_PALLYPOWER_DIR must point to a PallyPower Forever addon folder." >&2
        exit 1
    fi
    ln -s "$(realpath "$BPP_PALLYPOWER_DIR")" "$session/AddOns/PallyPower"
fi

args=(--addons-path "$session/AddOns" --session-wtf-path "$session/WTF"
      --no-saved-vars --class PALADIN --allow-ui-version-mismatch)
if [[ -n ${BPP_LUA:-} ]]; then
    args+=(--exec-lua "$BPP_LUA")
fi

"$sim" "${args[@]}" "$@"
