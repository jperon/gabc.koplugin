# Mode annotation above the drop cap

## J1 — `annotation:` in exsurge, Gregorio and the database

**Reference exsurge** (`tmp/exsurge`, commit `40a2f01`). The header is parsed in
`GabcHeader`: repeated fields go into `annotationArray`
(`src/Exsurge.Gabc.ts:1900`, same code in `dist/esm/Exsurge.Gabc.js` and
`exsurge.min.js`). But nothing is applied on its own: it is
`Gabc.applyHeader(score, ctxt, header, options)` that places the annotation
(`:1894-1923`):

- the first two `annotation:` lines become an `Annotation` (one line) or
  `Annotations` (two lines) above the drop cap;
- without `annotation:`, and unless `options.mode == false`, the mode is
  written by `modeText` from `mode:`, `mode-modifier:` and
  `mode-differentia:`;
- the number of a mode 1–8 follows `ctxt.modeNumberSystem`
  (`roman-majuscule` by default, `roman-minuscule` or `arabic`).

The oracle SVG (`tools/ref/svg.mjs`) does not call it: the header is read but
never applied. The port had indeed ported `applyHeader` into
`exsurge/gabc.moon`, but never called it anywhere; `gabc_engine.moon` read
neither `annotation:` nor `mode:`, hence the absence of annotation until now.

**Gregorio.** `annotation:` accepts two lines, centred above the initial
(`MAX_ANNOTATIONS`, `src/struct.h:704`; `score.y:831-839`;
`tex/gregoriotex-main.tex:451-547`). Without an annotation, `mode`,
`mode-modifier` and `mode-differentia` are composed instead; a number 1–8
becomes a Roman numeral by default, configurable with
`\gresetmodenumbersystem` (`score.y:800-814`;
`src/gregoriotex/gregoriotex-write.c:4717-4729`). Local sources:
`docs/gregorio-feature-gap.md` §1, a document not present in this repository.

**Gregobase office database** (`sqlite3 -readonly
/home/jacques/Musique/Gregorien/gabc/data/export/gregobase-office.sqlite`):

| measurement | value |
| --- | ---: |
| chants | 4361 |
| `annotation:` in the first header block (before `%%`) | 0 |
| `annotation:` in a second header block after a first `%%` | 2 (id 11421 `8g`, id 15456 `4`), both with `mode:` in the first block |
| `mode:` in the first header block | 4257 |
| `chants.mode` filled in | 4257 (104 empty) |

The `mode:` values are `1` to `8`, plus `p` (5), `e` (4), `d` (1); for the
4257 filled chants, `chants.mode` is identical to the header. Real forms:
`mode:8;`, `mode: 1;`, `mode:7;`… The two annotations found after `%%` are in
exports with two header blocks, a non-standard form that Gregorio does not read
beyond the first `%%`.

**Form retained: Arabic numerals.** In the local Gregorian corpus from the
Solesmes editions, the annotation above the initial is an Arabic numeral
followed by the differentia: `annotation: 8g` (756 times), `1g` (252),
`1f` (236), `2d` (212), `3.b`, `4e`… (files
`/home/jacques/Musique/Gregorien/gabc/arborescence_par_office/...`, e.g.
`10678_sitivit_in_te.gabc`). Gregorio can write both forms, but its default is
Roman; to resemble the Solesmes books, the port sets
`modeNumberSystem = "arabic"`.

## J2 — Rendering

- `gabc_engine`: `header_values` reads the fields of the first header block;
  `annotation_mode` only accepts a mode starting with 1–8 (`8`, `8g`,
  `1. f`) and rejects `p`, `e`, `d`, empty. `annotation_for` returns first the
  `annotation:` lines (at most two), otherwise the header mode, otherwise
  `render_opts.mode` (the fallback coming from `chants.mode`). Nothing when
  `initial-style: 0`.
- `exsurge/init.moon`: `place_annotation` creates the `Annotation` or the
  `Annotations` after `ChantScore.new` and before `performLayout`;
  `applyOptions` passes `mode_number_system`.
- `gabc_api`: `render_png(gabc, opts)` passes `opts.mode` to the engine and
  adds it to `cache_name`/`path_for`, hence to the cache fingerprint.
- The annotation is centred on the initial (`x = staffLeft / 2`) and placed
  above by the exsurge layout, without moving the drop cap or the staff: for a
  short mode, `lineExtent` keeps the width of the drop cap.
- Colour: when `render_svg` receives `staff_line_color`, the annotation takes
  that colour (same source as the staff lines); without the option it stays
  black, and in black it is black. The colour is set on each span, not on the
  outer `<text>`: MuPDF only reads the tspans.

## J3 — Verification

`test/annotation_spec.lua` checks: annotation "8" present and centred above
the drop cap, drop cap and staff motionless, no overlap; `annotation:` takes
priority over `mode:`; nothing with `initial-style: 0`; nothing for `p`, `e`,
empty; `opts.mode` fallback; distinct cache fingerprint per mode.
`test/staff_accent_spec.lua` checks that the annotation, `<c>` and `*`/`**`
follow `staff_line_color` (and turn black when it is black), with SVG and PNG
as evidence (`tmp/rouge-report/`).

`sh test/run.sh test/annotation_spec.lua svg_spec.lua viewer_spec.lua
api_spec.lua cache_spec.lua`: annotation OK, `svg_spec: 117/117 identical`,
viewer/api/cache OK.

Real rendering of the antiphon *Cum angelis* (id 173, mode 7) at 772 px:
`tmp/mode-apres.png`, 8-bit grayscale PNG 772 × 166. The drop cap `C` is on the
left, the small "7" centred just above it, then the four-line staff and the
text. Compared with the same chant without a mode (`tmp/mode-avant.png`), the
difference is only 23 pixels in the x 26–31, y 10–18 area: only the annotation
was added, the drop cap and the staff are identical pixel for pixel.
