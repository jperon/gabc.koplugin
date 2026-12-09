# Purity audit (J1) — state before the J2 decoupling

Reproducible measurement: scan of the 10 root modules and the 25 `exsurge/`
modules (`.moon`, sources only), extraction of `require`/`import … from require`
and of the global names read (`G_reader_settings`, `G_defaults`, `DataStorage`,
`Device`, `Screen`, `UIManager`, `Trapper`, `ffi`, `lfs`, `_G`). `bit` is a
standard LuaJIT library, not a KOReader dependency. Modules without an external
`require` or global are called **pure**: they know nothing about KOReader and
run under a bare LuaJIT as soon as `package.path` sees them.

| module | KOReader / global dependencies | pure? |
| --- | --- | --- |
| `gabc_main` | `datastorage`, `document/documentregistry`, `readhistory`, `ui/event`, `ui/uimanager`, `ui/widget/*`, `util`, `gettext`; `G_reader_settings`, `DataStorage`, `UIManager` | no — KOReader layer |
| `gabc_viewer` | `device`, `apps/reader/readerui`, `ffi/blitbuffer`, `ui/font`, `ui/geometry`, `ui/gesturerange`, `ui/rendertext`, `ui/uimanager`, `ui/widget/*`, `gettext`; `Device`, `Screen`, `G_defaults`, `G_reader_settings`, `UIManager` | no — KOReader layer |
| `gabc_settings` | `device`, `ffi/blitbuffer`, `ui/widget/*`, `ui/font`, `ui/geometry`, `ui/gesturerange`, `ui/size`, `ui/uimanager`, `gettext`; `Device`, `Screen`, `G_reader_settings`, `UIManager` | no — KOReader layer |
| `gabc_font` | `ffi`, `ffi/freetype`, `ffi/freetype_h`, `ffi/loadlib`, `fontlist`, `os.getenv`, `io.open`; `Device` (comment) | no — measurement adapter |
| `gabc_engine` | `gettext`, `ffi/loadlib`, `ffi/mupdf`, `ffi/drawcontext`, `gabc_font`, `pcall(require,"device")`; `Device.screen:scaleBySize`, `os.clock`, `io.open` | no — 5 hook points |
| `gabc_api` | `ffi/sha2`, `libs/libkoreader-lfs`, `ffi/loadlib`, `ffi/mupdf`, `ffi/drawcontext`, `datastorage`, `G_reader_settings`, `_G`, `io.open` | no — 4 hook points |
| `gabc_lookup` | `ffi/loadlib`, `lua-ljsqlite3/init`, `gabc_norm`; `io` absent | no — 1 hook point (SQLite) |
| `gabc_norm` | `ffi/sha2` (sha1) | no — 1 hook point |
| `gabc_tones` | `gabc_latin` | **yes** |
| `gabc_latin` | none | **yes** |
| `exsurge/*` (29 modules) | only `exsurge.*`, `bit` and `math` | **yes**, including `exsurge/init` and the SVG rendering |

Figures: 35 modules in total; 27 pure (2 root + 25 `exsurge/`), 8 depending on
KOReader (3 UI, 1 font, 4 core). The core still to be made pure is therefore
`gabc_engine`, `gabc_api`, `gabc_lookup`, `gabc_norm`; `gabc_font` remains a
FreeType measurement adapter and the three UI modules form the KOReader layer.

Hook points to inject (J2): `sha1`, `open_db`, `fs` (attributes and `mkdir`),
`data_dir`, `read_setting`, `load_font` + base sizes + `scale`,
`rasterize`/`load_mupdf`, `tr`, `log`. The `gabc_koreader.moon` adapter provides
them all through deferred loading; the pure adapter `gabc_pure.moon` replaces
them outside KOReader (Lua sha1, SQLite in a subprocess, fake font, `io`/`os`
paths, log on standard output).

## State after J2 — measurement

42 runtime modules `.moon` + `.lua` + `.sha256` (35 initial + 6
adapters/registry + the CLI). The 4 core modules no longer have any KOReader
`require`: the only remaining `require`s are `gabc_env`, `exsurge.*`,
`gabc_norm`/`gabc_latin` and the LuaJIT `bit` library. `gabc_koreader` is the
only place where `ffi/sha2`, `libs/libkoreader-lfs`, `lua-ljsqlite3/init`,
`ffi/freetype`, `ffi/mupdf` and `G_reader_settings` are loaded.

Proof outside KOReader: `test/pure_spec.lua` loads the core with `gabc_pure`
(497/497 normalisation keys, lookup through `sqlite3`, SVG with a fake font,
pointed verse) and checks that no KOReader module enters `package.loaded`.
`test/cli_smoke.sh` runs `dev-tools/gabc_cli.lua` under a bare LuaJIT and checks
the four outputs.

breviarium compatibility (`cantus_support.moon`, read-only): the calls
`gabc_api.available/render_png`, `gabc_lookup.open/lookup/
lookup_responsory/versions/meta/close` and `gabc_tones.psalm_verse/
pointed_text/fixed` keep their signatures. None of these callers was modified;
the specs `api_spec`, `lookup_spec`, `response_spec`, `tones_spec`,
`pointing_spec` exercise these same paths under the KOReader adapter.

## Plugin layers and injection contract

| layer | modules | dependencies |
| --- | --- | --- |
| pure core | `gabc_latin`, `gabc_tones`, `gabc_norm`, `gabc_lookup`, `gabc_engine`, `gabc_api`, `exsurge/` | injected; no UI |
| registry | `gabc_env` | no KOReader `require` |
| KOReader adapter | `gabc_koreader`, `gabc_font` | `ffi`, `lfs`, SQLite, FreeType, MuPDF, settings |
| pure adapter | `gabc_pure`, `gabc_sha1`, `gabc_sqlite_cli`, `gabc_fake` | LuaJIT + `bit`, `sqlite3` in a subprocess |
| KOReader UI | `main.lua`, `gabc_main`, `gabc_viewer`, `gabc_settings` | widgets, `UIManager`, `Device` |

`gabc_env.get!` provides the dependencies at call time. By default it loads
`gabc_koreader`; a caller outside KOReader does
`require("gabc_env").set(require "gabc_pure")`. Contract: `sha1`, `open_db`,
`fs`, `read_setting`, `data_dir`, `load_font`, `font_sizes`, `scale`,
`rasterize`, `can_rasterize`, `load_mupdf`, `tr`, `log`. The public API
(`gabc_api`, `gabc_lookup`, `gabc_tones`) is unchanged for existing plugins.
