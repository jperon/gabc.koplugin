# `<e>` elision: giant vowel in the SVG

## Symptom

Hymn "Jesu Redemptor omnium" (Christmas Vespers): the elided vowels came out in
italic at drop-cap size and overlapped the text ("ant[e] originem",
"Sacrát[a] ab", "Patr[e] et"). Reference screenshot: a local KOReader
capture of the hymn page (`vesperae-hymnus-91.png`, not included in this
repository).

## Chant and GABC

The screenshot corresponds to `chants.id = 3001` (version `Solesmes 1961`,
`Liber Usualis` 1961, p. 365). There the elisions are written `<e>…</e>` inside
braces:

```
(c4) JE(c)su(d) Red(eg)ém(gf)ptor(ede) ó(f')mni(e)um,(d.) (;)
Quem(ce) lu(g')cis(h) an(h)t{<e>e</e>}(g) o(g)rí(h!iwj)gi(ivHG)nem,(h.) (:)
...
Sa(hi)rá(g)t{<e>a</e>}(g) ab(fg) al(e)vo(dc) Vír(d)gi(de)nis(e.) (;)
...
Cum(hi) Pa(g)tr{<e>e</e>}(g) et(fg) al(e)mo(dc) Spí(d)ri(de)tu,(e.) (;)
```

Two other versions of the same hymn exist: `id = 12894` (`<i>e</i>`,
`italicMeansElision`) and `id = 16510` (`<e>` with NABC).

## Cause

Exsurge renders `<e>` as `font-style: italic; font-size: 90%` (the same
`fontStyleDictionary` table in `src/Exsurge.Drawing.ts` and
`dist/exsurge.min.js`): the percentage is relative to the size of the parent
`<text>`, so the vowel stays at lyric size. That is correct in a browser and in
the oracle's reference SVG.

MuPDF, however, parses an inline `style` value with `fz_strtof` without
handling the `%` (`source/svg/svg-parse.c`, `svg_parse_number_from_style`):
`90%` becomes **90 absolute units**, i.e. ≈ 4 × the lyric size (21.6 in the
viewer) and the order of magnitude of the drop cap (96). The `%` is only
interpreted correctly in the `font-size` attribute, through `svg_parse_length`
— a path the port does not take for `<tspan>`.

The `gabc_engine.inline_text_styles` shim only copied the class size onto
`<text>`; it left the `<tspan>` `style` as is.

## Fix

`inline_text_styles` now resolves the percentages of inline `<tspan>` styles to
an absolute size (`90%` of 21.6 → `19.44px`), after copying the parent `<text>`
size. The oracle SVG is untouched: the shim is only used by the viewer.

## Neighbouring tags in the database (4,361 chants)

| tag | chants | occurrences | remark |
| --- | ---: | ---: | --- |
| `<e>` | 96 | 275 | fixed here (italic 90 %, MuPDF read 90 absolute) |
| `<i>` | 126 | 298 | italic without `%`, already correct |
| `<sp>` | 486 | 603 | small caps / rubrication, out of scope |
| `<v>` | 216 | 227 | translation, out of scope |
| `<c>` | 45 | 59 | rubric, out of scope |
| `<sc>` | 5 | 23 | `font-variant` not handled by MuPDF |
| `<b>` | 1 | 1 | bold, out of scope |
| `<alt>` | 5 | 5 | alternative text |
| `<nlba>` | 13 | 22 | NABC |
| `<eu>` | 1,346 | 1,346 | NABC |
| `<tt>`, `<u>`, `<ul>`, `<font>` | 0 | 0 | — |

Only `<e>` combines a percentage with MuPDF's style parsing; it is the only
case of this defect.

## Visual check

`gabc_api.render_png` renderings of chant 3001 at 772 px wide (same settings,
same font):

- `tmp/elision-avant.png` (master): the three elisions (`ante`, `Sacráta`,
  `Patre`) are giant italics as tall as the drop cap, sitting on the staff and
  the neighbouring text.
- `tmp/elision-apres.png` (this fix): `ante`, `Sacráta`, `Patre` keep a small
  italic at lyric size, aligned with the syllable; the drop cap `J` stays
  unique and at its size. The staves, line breaks and the rest of the text are
  identical.

The `test/elision_spec` spec checks on the SVG: a single drop cap, a single
italic elision, size = 90 % of the lyric (12.96 px for a 14.4 px lyric), no `%`
left in a style, x/y positions and number of `<text>`/`<tspan>` unchanged.
`svg_spec` stays 117/117 identical to the oracle (the exsurge SVG is not
modified).

Counter-check: the reference SVG produced by exsurge under Node for the same
chant (`tmp/elision-ref.svg`, same `style="font-size: 90%"`) rendered by the
same MuPDF (`tmp/elision-ref-mupdf.png`) shows exactly the same giant elisions.
The defect is therefore MuPDF's interpretation of the `%`, not a divergence of
the port.
