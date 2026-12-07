#!/bin/sh
# Preuve CLI hors KOReader : LuaJIT nu + adaptateur pur, ni FFI ni MuPDF.
# GABC_LUA peut remplacer l'interpréteur (ELF de l'émulateur incompatible).
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
LUA="${GABC_LUA:-luajit}"
OUT="$ROOT/tmp/cli-smoke"
rm -rf "$OUT"
mkdir -p "$OUT"
cd "$ROOT"
nice -n 10 timeout 180 "$LUA" dev-tools/gabc_cli.lua --sortie "$OUT" > "$OUT/log" 2>&1
cat "$OUT/log"
grep -q 'recherche: chant #[0-9]' "$OUT/log"
grep -q 'SVG pièce:' "$OUT/log"
grep -q 'verset pointé:' "$OUT/log"
grep -q 'SVG verset:' "$OUT/log"
grep -q 'OK (recherche + GABC + SVG' "$OUT/log"
for name in piece.gabc piece.svg verset.gabc verset.svg; do
    test -s "$OUT/$name" || { echo "fichier vide ou absent: $name" >&2; exit 1; }
done
head -c 5 "$OUT/piece.svg" | grep -q '^<svg'
echo "cli_smoke: OK (4 fichiers non vides, SVG valides, hors KOReader)"
