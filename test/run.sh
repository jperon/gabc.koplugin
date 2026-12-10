#!/bin/sh
# Runs the compiled Lua specs with the emulator's LuaJIT interpreter.
# package.path is ASSIGNED, never extended: no system moonscript may be loaded.
# Optional arguments select spec names; GABC_LUA overrides the interpreter
# (useful when the emulator binary's ELF interpreter is no longer in the store).
# KOROOT (or KOREADER_DIR) points at the KOReader checkout; EMU overrides the
# emulator directory directly.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
KOROOT=${KOROOT:-${KOREADER_DIR:-}}
if [ -z "$KOROOT" ]; then
    echo "ÉCHEC : KOROOT ou KOREADER_DIR requis (racine de KOReader)" >&2
    exit 2
fi
EMU=${EMU:-$KOROOT/koreader-emulator-x86_64-unknown-linux-gnu-debug/koreader}
BUILD=$(CDPATH= cd -- "$EMU/../../base/build/x86_64-unknown-linux-gnu-debug" && pwd)
LUA="${GABC_LUA:-$EMU/luajit}"
PATHS="$ROOT/?.lua;$ROOT/?/init.lua;$ROOT/engine/?.lua;$ROOT/engine/?/init.lua;$ROOT/test/?.lua;$EMU/frontend/?.lua;$EMU/ffi/?.lua;$EMU/?.lua;$EMU/?/init.lua;$BUILD/common/?.lua;$BUILD/common/?/init.lua"
CPATHS="$BUILD/?.so;$BUILD/libs/?.so;$BUILD/common/?.so;./?.so;/usr/local/lib/lua/5.1/?.so;/usr/local/lib/lua/5.1/loadall.so"
export LD_LIBRARY_PATH="$BUILD/libs${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export FONTDIR="${FONTDIR:-$EMU/../../resources/fonts}"

if [ "$#" -eq 0 ]; then
    set -- "$ROOT"/test/*_spec.lua
fi
status=0
for spec in "$@"; do
    [ -e "$spec" ] || spec="$ROOT/test/$spec"
    [ -e "$spec" ] || continue
    echo "spec: $(basename "$spec")"
    "$LUA" -e "package.path = '$PATHS'; package.cpath = '$CPATHS'" "$spec" || status=1
done
exit "$status"
