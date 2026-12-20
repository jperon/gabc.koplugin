# Public API and use outside KOReader

Modules intended for other KOReader plugins and for non-KOReader hosts
(redbean, EPUB generator, web service, CLI). The dependency injection contract
is described in `purity.md`; psalmody decisions in `office.md`.

## Loading

Explicitly add the plugin directory to `package.path` before the `require`
(this depends neither on plugin order nor on a `ui.gabc` instance):

```lua
local dir = "/path/to/gabc.koplugin"
package.path = dir .. "/?.lua;" .. dir .. "/?/init.lua;" .. package.path
local api = require "gabc_api"
assert(api.available())
local path, err = api.render_png(gabc_source, { width_px = 600 })
```

## Modules and functions

| module | API | role |
| --- | --- | --- |
| `gabc_norm` | `normalize_text(text)`, `text_key(normalized)`, `key_for(text)` | DO normalisation and sha1/16-hex key |
| `gabc_lookup` | `open(db_path)`, `handle\lookup(text, genre, prefs, context)`, `handle\lookup_responsory(text, prefs, context)`, `handle\list_invitatorium_tones(mode, opts)`, `handle\lookup_invitatorium(chant_id_or_criteria)`, `handle\lookup_invitatorium_reprise(text, opts)`, `handle\lookup_invitatorium_indication(code)` (alias `handle\invitatorium_indication`), `handle\lookup_incipit(chant_id, kind)`, `handle\versions!`, `handle\meta!`, `handle\close!` | text search, responsory in parts, invitatory tones, Incipit variants |
| `gabc_api` | `render_png(gabc, opts)`, `path_for(gabc, opts)`, `available()` | PNG engraving and disk cache |
| `gabc_latin` | `hyphenate`, `syllables`, `consonantal_j`, `add_implicit_accents`, `mark`, `segments` | Latin syllabification and accents |
| `gabc_tones` | `psalm_verse(text, tone_name, opts)`, `pointed_text(text, tone_name, opts)`, `parse_verse`, `resolve`, `fixed(key, opts)`, `incipit_ending(text)`, `incipit_variant(gabc, ending)`, `indication_of(gabc)`, `TONES` | generic psalmody, text + tone → GABC |

## `gabc_api.render_png`

`render_png` returns a **file path**, never a widget: usable in
`Trapper:dismissableRunInSubprocess(...)`. The subprocess must receive
`FONTDIR` (KOReader directory containing `urw/`).

`opts` accepts:

- `width_px` (mandatory);
- `note_scale`, `text_scale`, `nabc_scale`;
- `text_size_px`: lyric text size in screen px (that of the running office
  text). The three scales are multiplied by the same factor to reach it,
  without changing the notes/text ratio;
- `cache_dir`;
- `split_lines`;
- `mode`;
- `staff_line_red` (boolean, default true);
- `staff_line_color` (hex, default `#ff0000`);
- `rubric_alt_scale` (number): size of `<alt>` annotations above the staff,
  as a multiple of the lyric size (default 1 = same size); the setting
  `gabc_rubric_alt_scale` (percent) is used when the option is absent;
- `orthography_1962` (boolean): display the lyrics in 1962 book spelling
  (`gabc_ortho`); defaults to the `gabc_orthography_1962` setting, itself on
  by default;
- `text_font`: family name, or
  `{ family, faces = { Regular = { path, index }, … }, key }`. This is the
  lyric text font, outlined as paths since MuPDF ignores named fonts in an
  SVG.

Without `split_lines`, one image for the whole score; with
`split_lines = true`, an ordered list of images, one per system. The PNG is
grayscale on a white background when the lines are black, RGB(A) otherwise
(the red of the lines must survive rasterisation); it is named after
`sha1(gabc, width, scales, mode, split, line colour, text font, orthography,
rubric annotation size, engine version)`: an identical second call engraves
nothing again.
`path_for` computes this path without engraving; `available()` checks that
the engine and rasterisation are available.

## Chant database (`gabc_lookup`)

`gabc_lookup.open` reads the database **read-only**
(`meta.schema_version = 1`, tables `chants`, `texts`, `matches`, `segments`, `response_parts`,
`match_conditions`, plus `segment_matches` and `segment_texts` for
responsories). `lookup` chooses the first candidate whose version is in
`prefs`, then `proofread=1`, then the smallest `id`. The fourth argument
`context` is a set of true conditions supplied by the caller
(`{dominica = true}`): with `match_conditions`, use rank comes before the
other criteria.

`lookup_responsory` returns the singable parts of a responsory (`corpus`,
`versus`, `repetitio`, `gloria`) of one and the same chant.

The three invitatory functions read the additional tables read-only:

- `list_invitatorium_tones(mode, opts)` filters by mode and, in `opts`, by
  `label`/`difference` and `prefs` (ordered versions);
- `lookup_invitatorium` returns the ordered segments of a tone (`idx` 0–4
  strophes, 5 Gloria, 6 Sicut), with its metadata in `tone`;
- `lookup_invitatorium_reprise(text, opts)` returns the partial repeat of an
  antiphon (`opts.chant_id` breaks ties between identical texts);
- `lookup_invitatorium_indication(code)` returns
  `{chant_id, source_book, source_page, note}` for a resolved `H###`/`W###`
  code, `nil` otherwise (table absent or code unresolved).

`tones.indication_of(gabc)` reads this code in the `commentary:` header field
(e.g. `H450` for antiphon 16902), without inferring anything from the mode. No
Office rule is inferred: the choice of tone according to the day's antiphon
belongs to the caller. Without these tables (v1 database), these functions
return empty without error.

## Psalmody (`gabc_tones`)

Display decision: **never a fully notated psalm**. The first verse carries the
intonation and the tone formula; the following ones stay as text, with the
option of accent syllables in bold and preparatory ones in italic
(`pointed_text`). Gospel canticles use the solemn mediation. Details and
sources: `office.md`.

```lua
local tones = require "gabc_tones"
local gabc, err = tones.psalm_verse(texte_DO, "8G", { intone = true })
-- opts: intone (default true), difference (e.g. "8e"), solemn, mediant_alt
local segments = assert(tones.pointed_text(texte_DO, "8G"))
-- segments[i] = { text = "...", role = "accent" | "prep" | nil }
```

`TONES` covers tones 1–8, `per`, `in_dir`, the usual variants and the historical
aliases (`1D`, `4E`, `8G`, `8e`, `7c`, `4f`…). The differences absent from the
demonstration tables were measured on the Office database, each with its
source; see `tone-endings.md`.

## Command line

The CLI `dev-tools/gabc_cli.moon` (compiled to `.lua`) runs under bare LuaJIT:
pure SHA1, SQLite in a `sqlite3` subprocess, fake exsurge font, no FFI or
MuPDF. It performs a lookup, writes the GABC and SVG of a piece, then the
pointing, GABC and SVG of a psalm verse:

```
luajit dev-tools/gabc_cli.lua --db BASE.sqlite \
    --texte "Prope est iam Dominus, * Veníte, adorémus." \
    --verset "Sed in lege Dómini volúntas eius, * ..." --ton 8G \
    --sortie tmp/cli
```

Outputs: `piece.gabc`, `piece.svg`, `verset.gabc`, `verset.svg`. Replayable
proof: `sh test/cli_smoke.sh` (with `GABC_LUA` if necessary).

## Other hosts

For another host (redbean, EPUB, web service), inject the adapter before any
call, then use the API unchanged:

```lua
package.path = dir .. "/?.lua;" .. dir .. "/?/init.lua;" .. package.path
require("gabc_env").set(require "gabc_pure")
local tones = require "gabc_tones"   -- pure
local norm = require "gabc_norm"     -- sha1 injected
local lookup = require "gabc_lookup" -- sqlite injected
local svg = require("gabc_engine").render(tones.psalm_verse(texte, "8G"), 600)
```

The adapter can also be replaced piece by piece (own `sha1`, `open_db`,
`load_font`, `rasterize`, `log`), for example to use another SVG engine or a
real font on the server side.
