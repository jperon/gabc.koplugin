#!/bin/sh
# Runs every compiled Lua spec with the emulator's LuaJIT interpreter.
# package.path is ASSIGNED, never extended: no system moonscript may be loaded.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
EMU=/home/jacques/programmes/liseuse/koreader/koreader-emulator-x86_64-unknown-linux-gnu-debug/koreader
LUA="$EMU/luajit"
PATHS="$ROOT/?.lua;$ROOT/?/init.lua;$ROOT/test/?.lua;$EMU/frontend/?.lua;$EMU/ffi/?.lua;$EMU/?.lua;$EMU/?/init.lua"

status=0
for spec in "$ROOT"/test/*_spec.lua; do
    [ -e "$spec" ] || continue
    echo "spec: $(basename "$spec")"
    "$LUA" -e "package.path = '$PATHS'" "$spec" || status=1
done
exit "$status"
