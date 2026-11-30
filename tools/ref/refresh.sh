#!/bin/sh
# Regenerates the expected SVG for every corpus case (or only the names given
# on the command line), at the width and with the options of
# test/corpus/options.tsv (written by tools/ref/extract-corpus.mjs).
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
CORPUS="$ROOT/test/corpus"
REFERENCE="$ROOT/test/reference"
OPTIONS="$CORPUS/options.tsv"
mkdir -p "$REFERENCE"

if [ "$#" -eq 0 ]; then
    for old in "$REFERENCE"/*.svg; do
        [ -e "$old" ] || continue
        name=$(basename "$old" .svg)
        [ -e "$CORPUS/$name.gabc" ] || rm -f "$old"
    done
fi

count=0
for input in "$CORPUS"/*.gabc; do
    [ -e "$input" ] || continue
    name=$(basename "$input" .gabc)
    if [ "$#" -gt 0 ]; then
        case " $* " in
            *" $name "*) ;;
            *) continue ;;
        esac
    fi
    row=""
    if [ -e "$OPTIONS" ]; then
        row=$(awk -F '	' -v n="$name" '$1 == n { print; exit }' "$OPTIONS")
    fi
    width=400
    options=""
    if [ -n "$row" ]; then
        width=$(printf '%s' "$row" | cut -f2)
        options=$(printf '%s' "$row" | cut -f3)
    fi
    echo "reference: $name (width $width)"
    timeout 30 "$ROOT/tools/ref/svg.sh" "$input" "$width" "$REFERENCE/$name.svg" "$options"
    count=$((count + 1))
done
echo "regenerated $count reference SVGs"
