# AGENTS — gabc.koplugin

## Role and scope

KOReader plugin that engraves Gregorian chant from GABC into SVG, displayed by
MuPDF. The core is reusable outside KOReader: pure modules, dependencies
injected through `gabc_env`. KOReader is only a thin layer (`gabc_main`,
`gabc_viewer`, `gabc_settings`, `gabc_font`, `gabc_koreader`). Never
reintroduce a KOReader `require` into the core (`gabc_norm`, `gabc_lookup`,
`gabc_engine`, `gabc_api`, `gabc_tones`, `gabc_latin`, `exsurge/`) or into a
pure adapter (`gabc_pure`, `gabc_sha1`, `gabc_sqlite_cli`, `gabc_fake`).

The core and `exsurge/` live in the `engine/` submodule
(https://github.com/jperon/gabc-engine) and are maintained there; this
repository only carries the KOReader layer.

## Commands

```
git submodule update --init               # engine/ : cœur GABC (dépôt séparé)
tools/refresh-lua.sh                      # recompile .moon -> .lua + .lua.sha256
KOREADER_DIR=<checkout> GABC_LUA=<luajit> sh test/run.sh [spec…]
                                          # targeted specs (never the full suite in a loop)
GABC_DB=<office.sqlite> GABC_LUA=<luajit> sh test/cli_smoke.sh
                                          # CLI proof outside KOReader
GABC_DB=<office.sqlite> luajit dev-tools/differences.lua
                                          # measure antiphon differences (read-only database)
```

Environment variables, instead of any hard-coded path:

- `KOREADER_DIR` (or `KOROOT`) — KOReader checkout; `EMU` overrides the
  emulator directory itself. Required by `test/run.sh`,
  `test/loader_fallback.sh`, `test/smoke_emulateur.sh`, `tools/svg-diff.sh`
  and `test/cache_spec.lua`.
- `GABC_LUA` — LuaJIT interpreter for the specs and the CLI smoke test.
- `GABC_DB` (or the first CLI argument) — office chant database for
  `dev-tools/differences.lua` and `dev-tools/gabc_cli.lua`; required.
- `GABC_INVITATORIUM_DB` — office database for `test/invitatorium_spec.lua`
  (required) and `test/pure_spec.lua` (optional, skipped when absent).
- `GABC_ORTHO_DB` — `office-var.sqlite` database for `test/indication_spec.lua`
  and `test/ortho_spec.lua`; required.

For a modified `.moon`:

```
moonc -p X.moon > X.lua
printf %s "$(sha256sum X.moon | cut -c1-64)" > X.lua.sha256
```

`GABC_LUA` points at a compatible LuaJIT when the emulator ELF no longer
starts. Use `nice` and `timeout` for every test command.

## Code rules

- MoonScript: never an explicit `end`, never `class`; `(a\match "x") or b`
  (parenthesize expressions); `\` for method calls, not `:`.
- Every runtime `.moon` ships with its compiled `.lua` and `.lua.sha256`
  (sha256 of the `.moon`, 64 hex, no trailing newline). Commit the three
  together; `test/cache_spec.lua` checks it.
- `exsurge/` is a pinned port of exsurge `40a2f01`: the contract is the SVG
  oracle (`test/reference/`, character-exact comparison). Do not "improve"
  the port without regenerating the oracle.
- Never write to external databases: `gregobase*.sqlite` and the breviarium
  database are read in `mode=ro`.
- Public API unchanged for breviarium: `gabc_api`, `gabc_lookup`,
  `gabc_tones`. Check `cantus_support.moon` read-only.
- No generated data (sqlite, exported GABC, HTML) edited by hand: a rendering
  rule goes in the code, generated from the sources.
- Never invent a liturgical or musical rule: cite the source (LU page,
  file:line); without proof, report it instead of coding it.

## Documentation

Stories, measurements and procedures go in `docs/agents/`, never in this
file or in `README.md` (meant for humans). One line per document:

- `docs/agents/port.md` — exsurge port: decisions, corpus, oracle, viewer integration, settings, specs, pitfalls. Read before touching `exsurge/` or the rendering.
- `docs/agents/purity.md` — dependency audit, plugin layers, `gabc_env` injection contract. Read before adding a `require` or a dependency to the core.
- `docs/agents/api.md` — public API (`gabc_api`, `gabc_lookup`, `gabc_tones`, `gabc_latin`), `render_png` options, chant database, CLI, non-KOReader hosts. Read before changing a public signature.
- `docs/agents/office.md` — Office with chant: non-notated elements, fixed formulas, tone tables, psalmody API, display decisions. Read before touching `gabc_tones` or the psalmody.
- `docs/agents/tone-endings.md` — antiphon differences: measurement, printed sources, missing values. Read before changing a tone ending.
- `docs/agents/elision.md` — `<e>` elision rendering (giant vowel). Read before touching elision handling.
- `docs/agents/mode-annotation.md` — mode annotation above the drop cap. Read before touching `annotation:` or the rubric colour.
- `docs/agents/fonts.md` — OTF/TTF font metrics, text size, bold fallback, ℣/℟ signs. Read before touching `gabc_font` or text measurement.
- `docs/agents/line-breaks.md` — line breaks inside a syllable (unison, note thresholds). Read before touching `chantline`/`linebreaking`.
- `docs/agents/orthography.md` — 1962 book spelling at display time (`gabc_ortho`), setting and measured corpus impact. Read before touching lyric text conversion.
