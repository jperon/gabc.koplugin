#!/bin/sh
# Fetches the pinned exsurge revision used as the reference implementation.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
DEST="$ROOT/tmp/exsurge"
PIN=40a2f01
URL=https://github.com/bbloomf/exsurge.git

if [ -d "$DEST/.git" ]; then
    pinned=$(git -C "$DEST" rev-parse --verify "$PIN^{commit}")
    if [ "$(git -C "$DEST" rev-parse HEAD)" = "$pinned" ]; then
        echo "exsurge already at $PIN in $DEST"
        exit 0
    fi
    echo "exsurge in $DEST is not at $PIN; checking out the pinned commit"
    git -C "$DEST" fetch --quiet origin
    git -C "$DEST" checkout --quiet --detach "$pinned"
    exit 0
fi

mkdir -p "$ROOT/tmp"
echo "cloning $URL into $DEST"
git clone --quiet "$URL" "$DEST"
git -C "$DEST" checkout --quiet --detach "$PIN"
echo "exsurge pinned at $(git -C "$DEST" rev-parse HEAD)"
