#!/bin/sh
# nix-shell launcher: same arguments as svg.mjs, with Node warnings silenced.
set -eu

REF=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
export SVG_SCRIPT="$REF/svg.mjs" SVG_IN="$1" SVG_WIDTH="$2" SVG_OUT="$3"
export SVG_OPTIONS="${4-}"
NODE_NO_WARNINGS=1 exec nix-shell -p nodejs --run 'node "$SVG_SCRIPT" "$SVG_IN" "$SVG_WIDTH" "$SVG_OUT" "$SVG_OPTIONS"'
