# Changelog

All notable changes to gabc.koplugin. The format is inspired by
[Keep a Changelog](https://keepachangelog.com/); entries are grouped by theme.

## [Unreleased] — first public release

Initial public state of the plugin, 92 commits ahead of the previously
published `master`.

### Rendering

- Division bars never start a system; a final division keeps its space before
  the closing double bar.
- Optional minimum space before dividers (`ctxt.minimumDividerSpace`), with a
  floor for large breaks.
- Staff lines are breviary red by default and their colour is configurable;
  rubrics, mode annotations and choir asterisks follow the staff-line colour.
- PNG output switches to RGB when the staff lines are not black.
- NABC glyphs come from Gregorio's fonts (SIL OFL 1.1, see
  `LICENSE-OFL.txt`).

### Fonts and text

- `gabc_font` metrics match FreeType for OTF/CFF and TTF; SVG attributes are
  read by full name; face kerning is applied; the requested size is kept for
  custom families.
- Bold fallback (sister face or synthetic emboldening) when the family has no
  Bold face.
- Office signs ℣/℟ use the real glyph when the font has it, otherwise the
  fallback office font, without a synthetic bar.
- Lyrics can be engraved with a chosen font (`text_font`) and scale
  (`text_size_px`).
- Lyrics are displayed in the 1962 book spelling (`gabc_ortho`: `ejus` ->
  `eius`, `cœna` -> `cena`…), on by default and switchable from the GABC
  menu; the GABC source and the database keys are untouched.

### Line breaking

- Unbreakable unison (gregorio#1504) is the default, with a configurable
  behaviour; strophæ are unbreakable without an explicit neumatic space, and
  `!` glues the following space.
- The three `\gresetunbreakablesyllablenotes` counts (10/4/4 defaults) are
  configurable and exposed in the API.
- Greedy and optimal breakers backtrack to the last breakable bound instead of
  overflowing an unbreakable one.

### Office and psalmody

- Tone endings are read from the antiphon's EUOUAE and cadence notes are placed
  on the pointing roles; a repeated EUOUAE recitation is not a neume and the
  final EUOUAE neume is not counted twice.
- Tone corrections for 1, 2\*, 3 (Roman and monastic), 4alt, 6, 7, in directum
  and deus_festal.
- Invitatory indication H###/W###, pure extraction and lookup API; incipit
  Alleluia/Laus variant per chant with local fallback.
- GABC syntax accepts a starting clef without index and reports localized
  errors; `gabc_norm` handles DO orthography equivalences.

### API

- `render_png` gains `text_font` and `text_size_px`.

### Documentation

- README rewritten in English; `AGENTS.md` reduced to a short core with a
  one-line index of `docs/agents/`.
- Port, purity, API, Office, tone-ending, font, line-break, elision and
  mode-annotation notes translated into English and reorganized under
  `docs/agents/`.

### Tests

- New specs for line breaking, divider spacing, EUOUAE, font metrics, bold
  fallback, text outline, staff colour and accents, incipits, invitatory
  segments, orthography, syntax errors, office signs and real GABC fixtures.
