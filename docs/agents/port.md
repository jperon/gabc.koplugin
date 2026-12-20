# Porting exsurge to gabc.koplugin

Working document for agents: settled decisions, tools, and module plan.
Nothing here should be reopened unless explicitly asked.

## Decisions

- **SVG + MuPDF strategy.** The MoonScript/LuaJIT port stops at the SVG string
  produced by exsurge. KOReader opens it with
  `require("ffi/mupdf").openDocumentFromText(svg, "svg")`; verified on the
  emulator: neumes, staff and text are drawn. No Lua drawing of neumes, no
  intermediate PNG.
- **Oracle.** The SVG produced by exsurge under Node (no browser, through the
  already-compiled and committed upstream `dist/esm`) is compared
  **character-exactly** with the port's. `test/reference/<name>.svg` holds the
  expected outputs, generated at width 400. Every node run on the corpus is
  bounded by `timeout 30` per file.
- **Fake font contract.** Text measurement is replaced, in the oracle as in
  the port, by:
  `unitsPerEm = 1000`; `layout(text).advanceWidth = 500 * text.length` where
  `text.length` is in UTF-16 units (an astral character counts as 2; the Lua
  port must count the same way); `bbox = { minX = 0, maxY = 700, height = 900 }`;
  registration `setFont('Fake', 16, {}, { Regular = font })`.
- **Pinned reference.** `https://github.com/bbloomf/exsurge.git`, commit
  `40a2f0188c3fcec956c5e74916899068df1b0f35` (v2.8.7). Only MIT code enters
  the repository. `LICENSE` keeps the original notice and adds the
  contributors and this port.
- **NABC and OFL.** `src/Exsurge.Nabc.ts` and `src/nabc/*` are ported:
  `exsurge/nabc.moon` for parsing and layout, and the data of
  `src/nabc/*` converted into `exsurge/nabc/<font>.lua` by
  `tools/ref/gen-nabc.mjs`. These data are under SIL OFL 1.1 (full text in
  `LICENSE-OFL.txt`, font copyrights at the head of each file); the rest of
  the repository remains MIT. The font names are Gregorio's:
  the generated files are not renamed.
- **Out of scope.** DOM/Canvas measurement strategies (real fontkit,
  opentype.js, DOM `getBBox`, canvas); particular rendering options (canvas,
  svg-measured, opentype, tree, editable, insertion-cursor, async, paginated,
  id-prefix, scoped, zoom, edits, context/score hooks). The corpus only carries
  the options the port implements: width, drop cap, relayout, NABC, optimal
  line breaking, context settings used by the cases.
- **Style: never `class`.** TypeScript classes become metatable tables built by
  `exsurge/oop.moon`: `extend(base, methods)` → class table with `__index`,
  `new` calling `init`, and `super` accessible explicitly via
  `Base.method(self, …)` (no implicit sugar). Two cases are tested in
  `test/oop_spec`.

## Commands

```
tools/fetch-exsurge.sh                  # idempotent, pinned clone into tmp/exsurge
tools/ref/svg.mjs in.gabc width out.svg [options] # Node oracle (options JSON)
tools/ref/svg.sh in.gabc width out.svg [options]  # nix-shell launcher, silent
tools/ref/extract-corpus.mjs            # regenerate test/corpus and options.{lua,tsv}
tools/ref/refresh.sh [names…]           # regenerate test/reference/*.svg
tools/ref/gen-glyphs.mjs                # regenerate exsurge/glyphs.lua (82 glyphs)
tools/ref/gen-nabc.mjs                 # regenerate exsurge/nabc/<font>.lua (OFL)
moonc <file>.moon                      # produces the .lua next to it (like score.koplugin)
test/run.sh                            # all test/*_spec.lua under luajit
test/perf.lua 800 1100 60 <file...>     # render_svg + MuPDF page 1, in ms (from the emulator root)
```

`tools/fetch-exsurge.sh` downloads nothing again if `tmp/exsurge` is already at
the right commit. Relative inputs/outputs are resolved from the current
directory; tool paths are computed from the script.

## Corpus

`test/corpus` contains 113 files: 84 cases from `test/golden/cases.ts` in
default GABC, the two GABC of `test/fixtures`, the 10 NABC cases and the 17
`*-optimal` cases the port can render. Out of 219 upstream cases, the others
are excluded for an unported option (strategy, hooks, outputs, pagination,
zoom, etc.) or because their `setupContext`/`setupScore` asks for something
other than the known settings; `tools/ref/extract-corpus.mjs` prints the
detail of the reasons and removes files that have become obsolete. The GABC
headers before `%%` are kept as is. Each case has a line in
`test/corpus/options.lua` and `options.tsv` (width 400 and no option by
default); `svg.mjs` receives the JSON of the `options.tsv` line as 4th
argument.

## Planned TS → Moon modules

Sizes: `wc -l src/*.ts` at `40a2f01` (excluding `index.ts`, entry point).

| TypeScript | MoonScript | Lines |
| --- | --- | ---: |
| `Exsurge.Core.ts` | `exsurge/core.moon` | 375 |
| `Exsurge.Glyphs.ts` | `exsurge/glyphs.lua` (generated data + functions ported by hand) | 1362 |
| `Exsurge.Gabc.ts` | `exsurge/gabc.moon` | 4598 |
| `Exsurge.Chant.ts` | `exsurge/chant.moon` | 2309 |
| `Exsurge.Chant.Neumes.ts` | `exsurge/neumes.moon` | 2034 |
| `Exsurge.Chant.Markings.ts` | `exsurge/markings.moon` | 922 |
| `Exsurge.Chant.Signs.ts` | `exsurge/signs.moon` | 523 |
| `Exsurge.Chant.ChantLine.ts` | `exsurge/chantline.moon` | 3179 |
| `Exsurge.Chant.LineBreaking.ts` | `exsurge/linebreaking.moon` | 1306 |
| `Exsurge.Drawing.ts` (ChantContext, QuickSvg, Lyric…) | `exsurge/drawing.moon` | 6126 |
| `Exsurge.Text.ts` | `exsurge/text.moon` | 902 |
| `Exsurge.Titles.ts` | `exsurge/titles.moon` | 229 |
| `ledgerLines.ts` | `exsurge/ledgerlines.moon` | 271 |
| `texLengths.ts` | `exsurge/texlengths.moon` | 39 |
| `gabcEscapes.ts` | `exsurge/gabcescapes.moon` | 31 |
| `addAccent.ts` | `exsurge/addaccent.moon` | 20 |
| `makeLigature.ts` | `exsurge/makeligature.moon` | 10 |
| `greextraGlyphs.ts` | `exsurge/greextraglyphs.moon` | 82 |

`exsurge/oop.moon` is the inheritance utility (no corresponding TS).
`exsurge/glyphs.lua` is generated: it contains `svgSrc`, `paths`, `bounds`,
`origin` and `align` for the 82 glyphs; functions such as
`porrectusSwash`/`porrectusSwashWidth` will be added by hand, not generated.

## Status

The port is complete for rendering: `sh test/run.sh` passes, and `test/svg_spec`
compares the 113 corpus SVGs character-exactly — **113/113 identical**.
The API `gabc.render_svg(source, width, opts)` is exposed by
`exsurge/init.moon`; `opts` takes the options of `svg.mjs` (NABC font,
`lineBreaking = "optimal"`, width, drop cap, relayout, context settings).
NABC, its three fonts and the optimal line breaking of `LineBreaking.ts` are
ported. `updateMappingsFromSource` and serialisation are not ported
(out of rendering).

### Viewer integration

- **Real measurement.** `gabc_font.moon` loads the four faces
  `fonts/urw/NimbusRomNo9L-Reg/RegIta/Med/MedIta.cff` with `ffi/freetype` and
  queries FreeType with `FT_LOAD_NO_SCALE + FT_LOAD_NO_HINTING`: the metrics
  are in font units, without pixel rounding. `layout(text)` returns
  `advanceWidth` (sum of advances, without kerning) and
  `bbox = { minX, maxY, height }` (union of ink boxes), the same contract
  as the fake font. The `FT_Face` stays referenced by its `FT_Size`: without
  that, the garbage collector frees the face and FreeType segfaults.
- **Why Nimbus Roman and not Noto Serif.** `source/svg/svg-run.c`
  (`svg_load_font`) does not use the `font-family` name: it only tests
  `monospace`/`Courier`, `sans-serif`/`Arial`/`Helvetica`, and takes
  `Times-Roman` by default. KOReader builds MuPDF with `NOBUILTINFONT` and
  `fz_lookup_base14_font_from_file` resolves `Times-Roman` to
  `fonts/urw/NimbusRomNo9L-Reg.cff` (`Times-Italic` → `RegIta`, bold → `Med`,
  bold italic → `MedIta`). It is therefore this file that must be measured; the
  SVG receives `font-family: serif`. MuPDF cannot load an arbitrary named font
  in SVG: Noto Serif would require embedding the font, which is not the
  retained path.
- **Sizes.** `gabc_font.BASE_STAFF_INTERVAL = 12` and
  `BASE_TEXT_SIZE = 18` are sizes in dp: `gabc_engine` passes them through
  `Device.screen:scaleBySize` (≈ 16 and 24 px at 800×1100 in the emulator, 12
  and 18 at 600×800; the factor follows the smaller side). The lyric is
  0.9 × the base size, i.e. ≈ 1.35 times the staff spacing. Careful: exsurge
  calls `staffInterval` half the gap between two lines; the engine therefore
  divides `staff_interval` by two before `setGlyphScaling`, otherwise the
  neumes are twice too big relative to the text.
  `render_svg` applies `setFont(family, text_size * text_scale, …)` then
  `setGlyphScaling(staff_interval * note_scale / (2 * glyphPunctumWidth))`; the
  two dialog settings are therefore passed to the engine. Without these
  options, the default rendering is unchanged (oracle contract).
- **Margins and width.** The viewer reserves `MARGIN_DP = 15` dp on each side
  (≈ 20 px in the emulator, i.e. ≈ 3 mm); `gabc_engine.open` engraves at
  `w − 2 × margin` and the viewer blits the page buffer at `(margin, margin)`,
  the pagination capacity being reduced by as much at the top and bottom. Zoom
  stays 1: SVG units are screen pixels.
- **CSS ignored by MuPDF.** MuPDF does not read the `<style>` sheet produced
  by exsurge: each `<text>` comes out at the default size, hence tiny syllables
  offset relative to the FreeType measurement. `gabc_engine` therefore copies
  `font-size` and `font-family` of each CSS class onto the `<text>` elements
  (`inline_text_styles`); the oracle SVG is not modified.
- **Staff line colour.** Local extension: `render_svg` accepts
  `staff_line_color`, applied to `ctxt.staffLineColor` (staff and ledger
  lines; neumes and clefs keep `neumeLineColor`). The same colour is the single
  source of the red accents: `ctxt\setAccentColor` colours the `<c>` rubrics
  (and special characters), the choir asterisks `*`/`**` and the mode
  annotation. In black these accents become black; without the option they
  keep the oracle defaults (`#d00` for rubrics, black elsewhere). The context
  default remains `#000`, so without the option the oracle SVG is unchanged.
  PNG rasterisation requires `setColorRendering true` (MuPDF, BlitBuffer RGB32
  → PNG RGB) when the colour is not black, and keeps 8 bpp grey otherwise: red
  therefore survives into the PNG, whereas in grey it would only be light
  grey. In grayscale (luminance), `#ff0000` remains a visible medium grey on
  white, never black (measured: line pixels 154–213, notes at 0). `gabc_api`
  puts the effective colour and the format (`/rgb` or `/gray`) into the cache
  fingerprint.
- **Space before bars.** Local extension (`minimumDividerSpace`, enabled by
  `gabc_engine` in `exsurge/chantline.moon`): a division bar keeps at least
  the space of a large neumatic break "//" (2 `intraNeumeSpacing` = half a
  staff interline) after the preceding notation, justification included. The
  final double bar additionally keeps Gregorio's divisio finalis space,
  `bar@finalfinalis` = 0.29169 cm (`gregoriotex-gsp-default.tex`), i.e.
  1.0157 staff interlines (`interstafflinedistance` = 0.28718 cm at factor
  17, `gregoriotex-spaces.tex`) = 2.0314 × "//". Measured at `staffInterval`
  6: 7.5 px before, 12.19 px after (0.625 → 1.016 interline); simple bars and
  half-bars keep their space. Checked by `test/divider_spacing_spec.lua`.
- **Space after the clef under justification.** When a line overflows by
  more than the sum of its condensable spaces, `justifyElements` used a
  multiplier below −1 and removed more space than each space had to give:
  the first note could pass under the opening clef (visible on the reader
  with a drop cap and large text). The multiplier is now clamped to −1
  (`exsurge/chantline.moon`, local extension): a space never shrinks below
  `total × (1 − condensingTolerance)`. Measured on `deus_festal` at width
  1036, staff interval 14.65: clef→first note −5.80 px before, 12.82 px
  after at text 60 (real font); −7.42 → 12.82 at text 44 (fake font).
  `test/clef_spacing_spec.lua` pins it. Gregorio's own `spaceafterlineclef`
  (0.23 cm, shrink 0.01367 cm, `gregoriotex-gsp-default.tex:137-140`) is
  larger than exsurge's nominal 1.25 staff interval: raising the nominal
  space would change every reference SVG, so the clamp only removes the
  over-compression and keeps the oracle's spacing.
- **NABC.** `gabc_engine.render` reads the `nabc-lines` header and passes
  `nabcFont = "gregall"` to `render_svg`: exsurge only draws NABC if a font is
  supplied, and the GABC does not name its own (Gregorio chooses it with
  `\gresetnabcfont`). The `exsurge/nabc/*` data are under SIL OFL 1.1.
  The viewer therefore displays NABC, and `viewer_spec` checks the SVG and the
  absence of `ERR`; the smoke opens `nabc-st-gall-basic.gabc` and checks that the
  rendered SVG really contains an `nabc` group.
- **Pagination.** `render_svg` returns as second value a list
  `{top, bottom}` per ChantLine, in SVG units: `top = line.bounds.y +
  notationBounds.y`, `bottom = top + notationBounds.height`.
  `gabc_engine.line_page_bounds` fills the pages with these bounds and places
  the boundary in the blank between two lines (at the earliest at the end of the
  last retained line, at the latest at the capacity); a line taller than a page
  overflows alone rather than being cut. The fallback through
  `line_positions` (analysis of `chantLine` groups) is now only used for SVGs
  without bounds.
- **Errors.** `gabc_engine.readable_error` strips the `file:line:` prefixes
  and turns a runtime error into a short message; the viewer clears the screen
  and displays the message over several lines. NABC is no longer an error: it
  is rendered.
- **Header bug fixed.** `GabcHeader.init` did `continue unless cm`
  in a `while` loop with `i += 1` after the `continue`: an empty line (end of
  header) looped forever. The body is now an ordinary `if` and `i` always
  advances. The 113 reference SVGs remain unchanged (the NABC cases, which
  have a `nabc-lines` header and `%%`, depend on it).
- **Performance measurements** (emulator LuaJIT, 800×1100 screen, 60 px
  reserve, 20 px margin hence 760 px engraving, staff 16 / text 24,
  `test/perf.lua`):
  - `fixture-ad-te-domine-verse-1.gabc` (1,080 bytes, the longest in the
    corpus): font 6.5 ms, `render_svg` 137.5 ms, total opening 155.4 ms,
    MuPDF page 1 10.3 ms, SVG 760×710, 1 page;
  - `fixture-dextera-domini-verse-1.gabc`: `render_svg` 112.0 ms, opening
    112.1 ms, MuPDF page 1 8.1 ms, SVG 760×621, 1 page.
  No hot spot beyond the 2 s budget; nothing was optimised.
- **Line layout cache (memory).** `ChantScore.lineLayoutInputs`, which lets a
  relayout reuse lines inside one render, is now per score. It used to be
  module-level, so every rendered `ChantLine` stayed reachable with its whole
  notation graph. On 50 corpus pieces, heap after a full collection
  (emulator LuaJIT): 15.2 MB before, 2.5 MB after. A weak table would not have
  sufficed: a notation points back at its line (`notation.line = self`), so
  the cache value would keep its own key alive. `test/line_layout_cache_spec`
  checks with a weak witness that no `ChantLine` survives a render.


### Persisted settings and navigation

`G_reader_settings` keys (integer percentages, bounded):

- `gabc_note_scale` (10–400), `gabc_text_scale` (10–300),
  `gabc_nabc_scale` (50–200): note/text/NABC sizes, step 10 (1 for NABC),
  default 100; the "Reset" button sets them back to 100;
- `gabc_bar_break_preference` (0–3): bar-break preference, default 1;
- `gabc_rubric_alt_scale` (50–200): size of `<alt>` rubric annotations in
  percent of the lyric size, default 100; the menu offers 60/80/100/120/150;
- `gabc_rotation`: one of the four rotation modes of `Screen`;
- `gabc_footer_visible`: absent = footer visible;
- `gabc_staff_lines_red`: absent = red lines; explicit `false` = black;
- `gabc_staff_line_color`: default `#ff0000` (breviary red), offered tones
  Breviary red / Dark red `#8b0000` / Sepia `#704214` / Black, or free
  6-digit hexadecimal.

The staff and ledger lines take this colour; notes and clefs keep the neume
colour, and the lyric text stays black. The accents (`<c>` rubrics, choir
asterisks `*`/`**`, mode annotation) also follow this colour (see above).

Navigation: tap right / swipe west = next page; tap left / swipe east =
previous page; the menu zones at the top open the menu; Back button. The footer
shows "page / pages" and a progress bar: short press to navigate
proportionally, long press to hide it. On key devices: `GabcClose`, `GabcPrev`,
`GabcNext`.

### Pitfalls encountered (to keep in mind)

- **JS truthiness on numbers.** `0` is false in JS but true in Lua. Every
  `if x then` where `x` can be a number (counter returned by
  `positionEpisemata`, `porrectusNoteDiff`, `leftPoint`/`rightPoint`) must go
  through `js.truthy`. Three families of bugs came from that:
  `HorizontalEpisema.performLayout` took the porrectus branch when
  `porrectusNoteDiff` was `0` (width 6.25 instead of 15), the episemas of
  clivis were placed above instead of below, and
  `centerDividers` centred a bar with `rightPoint = 0`.
- **JS arrays and `nil`.** `arr.push(undefined)` creates a slot; in Lua,
  assigning `nil` does not add it. `toJustify` must contain a slot
  (`false`) when `this.custos` is absent, otherwise justification divides
  the space by the wrong number of elements.
- **Numeric JS semantics** (`numstr`, `tofixed`, `jsmod`, `jsround`,
  `jscbrt`) and UTF-16 strings: go through `exsurge/js.moon` and
  `exsurge/regex.moon`, never through raw Lua operators when the result
  is serialised.
- **`continue` in a `while` with an increment at the end of the body.**
  MoonScript skips the rest of the body, hence also `i += 1`: the loop runs
  forever. Seen in `findHeaderEnd` (`%%`) and `fitLineEnds`; increment
  *before* the `continue`, or remove the `continue`.
- **JS `var` hoisted, MoonScript local per block.** A `var x;` in a loop
  is not reset to `nil` on each iteration, unlike an `x = nil` in the
  body; `firstOnLine` of `ChantLine.buildFromChantNotationIndex` depends on
  it (width of the additional text lines). Declare these variables before
  the loop.
- **Conditional scope of locals.** A variable assigned only in
  one branch (`badness`, `rightEdge`) is local to that branch; declare it
  before the `if`, otherwise the next read is `nil`.

## Specs and targeted proofs

`GABC_LUA=<luajit> sh test/run.sh` runs all `test/*_spec.lua`; with arguments,
only the named ones (with or without `.lua`):
`GABC_LUA=<luajit> sh test/run.sh tones_spec.lua latin_spec.lua`. Use
`nice` and `timeout`.

Notable specs (the totals printed by each spec are authoritative; these date
from 2026-12-09):

- `norm_spec`: DO normalisation, 497/497 keys (vectors `norm_vectors.tsv`);
- `latin_spec`: Latin syllabification and accents, 43/43;
- `tones_spec`: verses per tone, fixed formulas, `<b>`/`<i>` tags of the
  notated verse on the same syllables as `pointed_text` and their passage to
  the SVG; 225/225;
- `pointing_spec`: 34 jgabc verses, 862 segments, 1,831 assertions;
- `differences_spec`: antiphon differences (fixture
  `test/fixtures/differences.tsv`): 28 values, 481 annotated chants, 25
  covered; replaces the former `finales_spec`, which no longer exists;
- `invitatorium_spec`: tones, segments and reprises on the export database,
  v1 fallback;
- `svg_spec`: SVG of `test/reference/` compared character-exactly (117
  files on 2026-12-09; the GABC corpus has 115);
- `viewer_spec`: viewer opening and rendering;
- `cache_spec`: all `.lua` and `.lua.sha256` up to date (43 runtime
  modules on 2026-12-09).

Specs that engrave text (`pointing_spec`, `differences_spec`, …) load
`ffi/freetype`: run them with the emulator LuaJIT
(`test/run.sh` without `GABC_LUA`), otherwise they fail at engraving
(`loop or previous error loading module 'ffi/freetype'`), not on the logic
tested.
