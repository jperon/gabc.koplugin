# Lyric text font: measurements and size defect

Concerns `gabc_font.moon` (text measurement and outlining) and
`inline_text_styles` in `gabc_engine.moon`.

## Symptom

On Android, with the family "Linux Libertine Display O": lyric text much
smaller than expected, syllables cramped, drop cap almost invisible.

## Measurements (2026-12-07)

The metrics of `gabc_font` are exactly those of FreeType, in font units, for
OTF/CFF as well as TTF (`test/font_probe.lua`):

| font | units_per_em | "Dóminus" advance | bbox minX/maxY/height | width at 20 px |
|---|---|---|---|---|
| LinLibertine_DR.otf (CFF) | 1000 | 3631 | 14 / 658 / 671 | 72.62 px |
| LinLibertine_DRah.ttf | 2048 | 7433 | 33 / 1348 / 1374 | 72.59 px |

Both designs give the same width to within 0.04 %: the em height
(1000 or 2048) is therefore correctly taken into account. The hypotheses
"CFF cubic outlines", "advance in 26.6", "composite glyphs" and
"FT_Set_Char_Size" are also ruled out: unscaled advances equal
`FT_Get_Advance`, and the bboxes equal FreeType metrics after
`FT_Load_Glyph` (including composite decomposition).

## Cause

The text size was not read where it is written:

1. `inline_text_styles` copies the size of the CSS classes onto each
   `<text>` with the pattern `%.([%w_%-]+)%{([^}]*)}`. The exsurge family is
   `… O{}`: the template's brace closes the rule before `font-size`, so
   no class was copied.
2. `gabc_font.font_size` only read the attribute (never `font-size:
   84.7px` from an inline style, which contains a suffix) and gave the
   attribute priority over the style, contrary to SVG/CSS.

Result: every `<text>` without a `font-size` attribute was outlined at 16 px,
the inherited default size, whatever size was requested. On a large-scale
screen (base text multiplied by `scaleBySize`) the lyric looks ~3× too small,
and the drop cap, adjusted to its line size (inline style), falls back to
16 px.

## Second cause: attributes read inside `source-index` (2026-12-07, after 1be7bce)

The size was right, but the text was still wrong (overlapping syllables, drop
cap "D" reduced to its right half ")", "R/" overlapping the next word).

`attribute(attrs, name)` searched for `name="…"` anywhere in the attribute
string. `x="…"` was therefore found inside `source-index="…"`:

1. for `<text source-index="6" x="-6.98">`, x was 6;
2. for each `<tspan source-index="0">`, x was 0, which reset the pen to zero:
   all syllables were engraved at the same x, and the centred drop cap
   (`text-anchor="middle"`) overflowed to the left of the frame.

The parser now enumerates complete name/value pairs.

In the same pass, `layout` and `outline` apply the face's kerning
(`FT_Get_Kerning`, unscaled): the width measured for the layout is that of the
engraved drawing, glyphs and kerning included.

## Before / after

Base text 60 px, `initial-style: 2`, LinLibertine_DR.otf:

| | before | after |
|---|---|---|
| drop-cap outline height | 10.48 px | 80.55 px |
| "ó" outline height | 10.69 px | 36.07 px |

## Office signs ℣/℟ (2026-12-09)

`<sp>V/</sp>.`/`<sp>R/</sp>.` (standard GABC notation) and the literal ℣/℟
(including through the `$` escape) are drawn by `gabc_font`: the text font
draws them when it has U+2123/U+211F (Noto Serif does, range 2100-215f).
Otherwise their outline comes from the office fallback font, Noto Serif
(`noto/NotoSerif-Regular.ttf`, shipped with KOReader on Kobo as on Android;
FreeSerif, NotoSans then FreeSans if it is missing), loaded through the same
FreeType mechanism as the text, scaled to the text font and placed on the
baseline like a letter. No bar is drawn by hand. The advance is that of the
fallback glyph at scale. The exsurge signs font ("Exsurge Characters"),
which is not shipped with the plugin, writes `v`/`r`: `map_office_sign` maps
them back to ℣/℟ before measuring and outlining. The sign never takes the
place of a drop cap.

Verification: `test/office_signs_spec.lua` (real glyph, fallback font,
`<sp>V/</sp>`/`<sp>R/</sp>` and `a/` unchanged).

## Verification

- `test/font_scale_spec.lua`: OTF/TTF metrics against FreeType, word width
  consistent between OTF and TTF of the same design (±5 %), increasing
  advances without overlap, inline style and "px" respected, drop cap present.
- `test/text_outline_spec.lua`: after converting the text to outlines, two
  successive syllables do not overlap and the centred drop cap stays inside
  its frame, with Libertine OTF and Noto Serif TTF.
- `test/font_probe.lua`: table of the metrics above.
  `GABC_PROBE_OTF=…/LinLibertine_DR.otf GABC_PROBE_TTF=…/LinLibertine_DRah.ttf
  sh test/run.sh test/font_probe.lua`

## Missing bold: sister face then synthetic bold (2026-12-08)

On the HiBreak, the reading family "Linux Libertine Display O" has neither
Bold nor Italic in FontList: the bold of the psalm intonations (`<b>` of the
generated GABC) fell back to roman, whereas "Linux Libertine O" (Kobo) has a
Bold.

`gabc_font.load` therefore completes Bold/BoldItalic:

1. sister face of the base family, if FontList really knows a Bold for it.
   The base family is the requested name without one optical-variant word
   ("Display", "Text", "Caption"), as a whole word:
   "X Display O" → "X O". Nothing is taken if the sister has no Bold;
2. otherwise synthetic bold: same outline, doubled with a stroke of the same
   colour, 2 % of the em thick (`SYNTHETIC_BOLD`), round joins.

Measurement follows the design: with the sister face, it is its measurement;
with synthetic bold, each glyph advance is widened by one stroke thickness
(and the bbox likewise), otherwise the bold eats the next syllable.

Verification: `test/bold_fallback_spec.lua` (synthetic bold and sister face,
fake FontList).
