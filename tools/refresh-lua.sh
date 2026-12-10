#!/bin/sh
# Recompile every runtime MoonScript module and refresh its fingerprint
# sidecar. Run this after editing any .moon under the plugin root, including
# subdirectories (test/, tools/, moonscript/, tmp/ and the engine/ submodule,
# which has its own script, are deliberately untouched): moonc produces the
# .lua, the sidecar stores the sha256 of the .moon without a trailing newline,
# as the loader expects.
set -eu

cd "$(dirname "$0")/.."

find . -type f -name '*.moon' \
    ! -path './test/*' ! -path './tools/*' \
    ! -path './moonscript/*' ! -path './tmp/*' ! -path './engine/*' \
    | LC_ALL=C sort | while IFS= read -r moon; do
    lua=${moon%.moon}.lua
    hash=$lua.sha256
    # `moonc -p` is the same compiler output as `moonc <file>`, on stdout.
    moonc -p "$moon" > "$lua"
    printf '%s' "$(sha256sum "$moon" | cut -d ' ' -f 1)" > "$hash"
    echo "refreshed $lua + $hash"
done
