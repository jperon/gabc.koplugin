#!/bin/sh
# Regenerates the expected SVG for every corpus case at width 400.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
CORPUS="$ROOT/test/corpus"
REFERENCE="$ROOT/test/reference"
mkdir -p "$REFERENCE"

for old in "$REFERENCE"/*.svg; do
    [ -e "$old" ] || continue
    name=$(basename "$old" .svg)
    [ -e "$CORPUS/$name.gabc" ] || rm -f "$old"
done

count=0
for input in "$CORPUS"/*.gabc; do
    [ -e "$input" ] || continue
    name=$(basename "$input" .gabc)
    echo "reference: $name"
    timeout 30 "$ROOT/tools/ref/svg.sh" "$input" 400 "$REFERENCE/$name.svg"
    count=$((count + 1))
done
echo "regenerated $count reference SVGs"
