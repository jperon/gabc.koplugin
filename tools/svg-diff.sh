#!/bin/sh
# Render one corpus case with the port and show a readable diff against the
# reference: one SVG attribute per line.
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
case=${1:?usage: tools/svg-diff.sh <case>}
KOROOT=${KOROOT:-${KOREADER_DIR:-}}
EMU=${EMU:-${KOROOT:+$KOROOT/koreader-emulator-x86_64-unknown-linux-gnu-debug/koreader}}
[ -n "$EMU" ] || { echo "EMU ou KOROOT/KOREADER_DIR requis" >&2; exit 2; }
tmp="$ROOT/tmp/svg-diff-$$"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp"
"$EMU/luajit" -e "package.path='$ROOT/?.lua;$ROOT/?/init.lua;$ROOT/engine/?.lua;$ROOT/engine/?/init.lua;'..package.path
local g=require('exsurge')
local f=io.open('$ROOT/test/corpus/$case.gabc','rb'); local s=f:read('*a'); f:close()
io.open('$tmp/actual.svg','w'):write(g.render_svg(s,400))"
sed 's/></>\n</g' "$ROOT/test/reference/$case.svg" > "$tmp/ref.svg"
sed 's/></>\n</g' "$tmp/actual.svg" > "$tmp/actual2.svg"
diff -u "$tmp/ref.svg" "$tmp/actual2.svg" || true
