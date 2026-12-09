# Officium cum cantu — non-notated elements (J1 + J2 prototype + J3)

Study milestone: identify, in the Office, everything that is sung but that the
current "Officium cum cantu" leaves as text, and give the melodic source of
each element. No integration into breviarium in this worktree.

Sources checked (read-only):

- real text of 2026-12-06 (Second Sunday of Advent, I class), all hours,
  generated exactly like `plugin.moon:showOfficeForDate` by
  `dev-tools/cantus_probe.moon`, a tool not present in this repository
  (`breviarium.office_hours.office`, database
  `~/programmes/liturgia/verif-office/brevdata/data/current.sqlite3`, version
  `Rubrics 1960 - 1960`): `tmp/recit-office-2026-12-06.txt`, 1,441 lines;
- `Liber Usualis` 1961/1962, local text
  `~/Musique/Gregorien/liber-usualis-1961.pdf` (pages cited below);
- GregoBase: `~/Musique/Gregorien/gabc/data/gregobase.sqlite` (21,086 chants,
  table `gabc_files`) and Office export
  `data/export/gregobase-office.sqlite` (4,555 chants);
- `breviarium.koplugin/lib/breviarium/render/cantus.moon`: currently only
  splits antiphon, hymn, responsory, invitatory, final antiphon B.M.V.

## J1 — measured inventory of 2026-12-06

### Singable elements already notated (out of scope)

63 `Ant.` lines (38 distinct texts), 8 hymn markers and 5 responsories go
through `gabc_lookup` and are engraved when a score exists. The
`cantus_probe.moon --dates 2026-12-06` probe (tool not present in this
repository) gives the coverage: see
`tmp/recit-j1-probe.log`.

### Sung but non-notated elements — frequencies

Reproducible measurements: `tmp/recit-j1-summary.py`, `tmp/recit-j1-versets.py`,
`tmp/recit-j1-count.py` (temporary `tmp/recit-*` files of the worktree).

| element | occurrences | distribution by hour | melodic source |
| --- | ---: | --- | --- |
| psalm verses | 420 (29 psalms/divisions) | Mat 9, Laud 4, Prime 3, Terce 3, Sext 3, None 3, Vesp 5, Compline 3 | generative: tone = mode + difference of the paired antiphon; LU pp. 112–117 |
| canticle verses | 46 | Benedictus 12, Magnificat 10, Nunc dimittis 4, Three Children 20 | idem, with intonation repeated at each verse (LU p. 113) |
| `Glória Patri…` (verse) | 52 (`V.` 45, `v.` 7) + 1 bare line | Mat 12, Laud 6, Prime 6, Terce 5, Sext 5, None 5, Vesp 7, Compline 6 | tone of the psalm/canticle, or fixed `Gloria Patri I…VIII` formulas (GregoBase 8199, 8200, 4318, 4536, 4500, 4332, 4652, 4624; LU pp. 113–117, 124) |
| `Sicut erat…` (response) | 47 | — | same tone as the `Glória Patri` |
| `V. Deus in adjutórium…` + `R. Dómine, ad adjuvándum…` | 11 `V.` (8 with `+`, 3 at Prime without sign) | 1 per hour, 4 at Prime | fixed: festive GregoBase **7417** (LU p. 250); simple **8235** (LU p. 263); solemn **7402** (LU pp. 112, 250) |
| `V. Dómine, lábia ++ mea apéries.` + `R.` | 1 | Matins | fixed: GregoBase **9173** (LU p. 368) |
| `V. [I\|J]ube, Dómine, benedícere.` | 5 | Matins 3, Prime 1, Compline 1 | tonus lectionum / blessing formula: GregoBase **20919** (ferial tone of the lessons, reference page Ant. Rom. II 2009 p. 756); LU p. 124 "Tones for the Prayers" |
| `V. Convérte nos +++ Deus…` + `R.` | 1 | Compline | fixed: GregoBase **8208** (Sandhofe) / SOLESMES formulary; LU p. 263 (simple tone) |
| `V. Adjutórium nostrum +…` + `R.` | 2 | Prime, Compline | fixed: GregoBase **2426** / **12339** (LU p. 285) |
| `V. Benedicámus Dómino.` + `R. Deo grátias.` | 8 | 1 per hour | fixed according to rank/season: **9841** "Sundays of Advent And Lent" (LU p. 127); **9847** "Minor Hours" (LU p. 240); I class **4567**/**4568** (LU pp. 124–125), II class **7866**/**8245** (p. 125), III class **15698** (p. 126), Paschal time **8121** (p. 127) |
| `V. Fidélium ánimæ…` + `R. Amen.` | 6 | Lauds, Matins, None, Sext, Terce, Vesp | fixed: **9847** (same GABC as the Benedicamus of the minor hours, LU p. 240); Compline replaces it with |
| `V. Divínum auxílium + máneat…` | 1 | Compline | same tonus benedictionis, LU p. 124 |
| `V. Dómine, exáudi oratiónem meam.` + `R. Et clamor meus…` | 16 (8 pairs) | 2 per hour | tonus orationum: festive **4487** (LU p. 98); ferial A/B, ancient solemn/simple **4488**, **4489** (LU pp. 99–101) |
| `v. Allelúja.` (or `Laus tibi…`) | 8 | 1 per hour | fixed: GregoBase **16062–16065**; LU p. 112 (formula of "Deus in adjutorium") |
| `v. Orémus.` | 8 | 1 per hour (2 at Compline) | tonus orationum, LU p. 124 |
| proper `V./R.` versicles of the day | 29 | Mat 8, Prime 8, Compline 5, Terce/Sext/None 2 each, Lauds/Vesp 1 | generative: versicle tone = intonation, recitation, mediation, ending; LU pp. 117–124 (`Toni communes`, "Tones for the Prayers"), GregoBase **20918** (`De Cantus Versus Ad Horas Minores`) |
| `V. Dóminus vobíscum.` | 0 | — | fixed: **4487**, **4488**, **4489**, **4490–4492** (LU pp. 98–101); absent from the Rubrics 1960 rendering for this date |

Remain as text, as requested: prayers (`v. Orémus` + collect + conclusion),
lessons/chapters (including `V. Iube…`, `Benedictio.`) and martyrology. They are
not psalmody elements and receive no tone here (except the ferial tone of the
lessons, cited above as an optional reference).

### How to know the tone and difference of a psalm

The tone is not deduced from the psalm text but from the antiphon framing it.
In the antiphon's GABC (GregoBase Office export database):

1. `mode:` of the first header block gives mode 1–8 (4257/4361 chants; values
   also `p`, `e`, `d`, not singable here);
2. `annotation:` (almost absent from the export: 0 in the first block, 2 after
   a `%%`) gives, in the Solesmes editions, the form `8g`, `1d`, `4e`…;
3. failing that, the **final note** of the GABC — last note before `(::)`, or
   last note of the `<eu>…</eu>` block — gives the difference (pitch letter).
   It is this measurement that is used below.

Ten real examples from 2026-12-06 (id of the exported database, text, header,
final measured in the GABC):

| id | antiphon | `mode:` | GABC final | deduced tone | psalm ruled |
| ---: | --- | ---: | --- | --- | --- |
| 8225 | Regem ventúrum Dóminum (invitatory) | 5 | `d` (`mus.(ed..)`) | 5d | Ps. 94 |
| 7476 | Véniet ecce Rex | 1 | `d` (`gentes,(ec)`) | **1d** | Ps. 1 |
| 8168 | Confortáte manus dissolútas | 2 | `f` (`álle(f)lú(f)ja.(f)`) | 2f | Ps. 2 |
| 14185 | Gaudéte omnes | 3 | `h` (`<eu>…E.(ih)</eu>`) | 3.der. (h) | Ps. 3 |
| 14188 | Gaude et lætáre, fília Jerúsalem | 4 | `e` (`tu(e)a.(e)`) | **4e** | Ps. 8 |
| 7477 | In advéntu summi Regis | 4 | `e` (`tá(e.)bit.(e.)`) | 4e | Ps. 9 (div.) |
| 14190 | Rex noster advéniet | 5 | `f` (`<eu>…E.(f)</eu>`) | 5f | Ps. 109–113 |
| 1896 | Miserére mihi, Dómine | 8 | `g` (`<eu>…e.(g.)</eu>`) | **8g** | Ps. 4, 90, 133 (Compline) |
| 2504 | Tu es, qui ventúrus es | 8 | `g` (`<eu>…e.(g.)</eu>`) | 8g | Ps. 148 (Vesp) |
| 14194 | María dixit | 8 | `e` (`<eu>…E.(e)</eu>`) | 8e (outside the demonstration table) | Ps. 62 (Lauds) |

The three tones retained for the J2 prototype are therefore real cases of the
day: **8g** (id 1896), **1d** (id 7476), **4e** (id 14188).

### Melodic references of the formulas (not to be generated)

| formula | GregoBase id | LU page cited by the GABC / the LU |
| --- | --- | --- |
| Deus in adjutorium, festive tone | 7417 | LU p. 250 |
| Deus in adjutorium, simple tone | 8235 | LU p. 263 |
| Deus in adjutorium, solemn tone | 7402 | LU pp. 112, 250 |
| Domine labia mea aperies | 9173 | LU p. 368 |
| Adjutorium nostrum | 2426, 12339 | LU p. 285 |
| Gloria Patri I / III / IV / V / VI / VII / VIII | 8199, 8200, 4318, 4332, 4500, 4652, 4624 | corresponding 1961 Gradual pages; LU pp. 113–117 |
| Dominus vobiscum (festive / solemn / simple / gospel) | 4487, 4488, 4489, 4490, 4491, 4492 | LU pp. 98–101 |
| Benedicamus Domino, Sunday of Advent/Lent | 9841 | LU p. 127 |
| Benedicamus Domino, minor hours + Fidelium animae | 9847 | LU p. 240 |
| Benedicamus Domino, I / II / III class | 4567/4568, 7866/8245, 15698 | LU pp. 124–126 |
| Versicles of the minor hours | 20918 | Ant. monasticum I, 2005, p. 532 |
| Ferial tone of the lessons | 20919 | Ant. Romanum II, 2009, p. 756 |
| Psalm tones I–VIII, C, D, E, Peregrinus | 18352–18366 | Ant. Romanum II 2009 pp. 738–740 (same melodies as LU pp. 112–117) |

## J2 — `gabc_tones.moon` prototype

Pure module (no KOReader `require`, no database) shipped with
`gabc_tones.lua` and its sidecar. API:

- `ton, err = tones.psalm_verse(texte_DO, "8G"|"1D"|"4E", { intone = false })`
  — the text keeps `†`, `*` and the acute accents of the DO; the reference
  `/:ps:vers:/` and the rubrics `/:(…):/` are removed; `intone = false`
  removes the Cantor's intonation (following verses, LU p. 112);
- `parsed = tones.parse_verse(texte_DO)` — `{syllables, flex_at, med_at}`,
  each syllable carrying `text` and `accent` (accent read, never guessed);
- `gabc, gregobase_id, page = tones.fixed(key)` — fixed formulas;
- `tones.TONES[t]` — pitches and page citation for each tone.

### Comparison with the printed tables (LU, "The Tones of the Psalms")

The pitches are those of the GregoBase GABC 18352 (Tonus I), 18357 (Tonus IV)
and 18362 (Tonus VIII), which transcribe the LU printed tables on the pages
below. Real verses of 2026-12-06, with the antiphon that rules the tone:

| tone | antiphon (id) | DO verse | LU page | intonation / recitation | flex | final cadence |
| --- | --- | --- | --- | --- | --- | --- |
| **1D** | 7476 *Veniet ecce Rex* | `/:1:2:/ Sed in lege Dómini volúntas eius, * …` | **p. 113** | `Sed(f) in(gh) lege(h)`; then `Sed(h)` | — | `eius(f hr) meditábitur(hg) … nocte.(d)` |
| **4E** | 14188 *Gaude et lætáre* | `/:8:5:/ Quid est homo quod memor es eius? * …` | **p. 115** | `Quid(h) est(gh) homo(h)`; then `Quid(h)` | — | `quóniam(ih gr) vísitas(gf) eum?(e)` |
| **8G** | 1896 *Miserére mihi* | `/:4:5:/ Irascímini… peccáre: † … * …` | **p. 117** | `Irascímini,(g) et(h) nolíte(j)`; then `Irascímini,(j)` | `peccáre:(hr) (,)` | `cubílibus(i) vestris(j) compungímini.(h gr g)` |

Full outputs: `tmp/recit-j2-sorties.txt`. Each tone respects the ending
`1 accent + 2 preparatory` described in the LU for the mode considered; the 8G
case shows the flex (LU p. 113, lowering by a third) and the intonation on the
1st verse only (LU p. 112).

### Verification

`GABC_LUA=<luajit-ok> sh test/run.sh tones_spec.lua`: **33/33 OK**, including
14 GABC (6 verses × 2 intonation modes + 8 fixed formulas) engraved **without
error by `gabc_engine.render(source, 400, {})`**; `cache_spec.lua` confirms
the `.lua` and its `.sha256` up to date. No long test, no full suite.

### API proposal for breviarium (to be validated, not integrated)

The breviarium module would keep its `cantus.units(text)` and its `chant(unit)`
callback; a "tones" adapter would add, before the usual `gabc_lookup`, an
additional kind of piece:

| `unit` (or identified line) | prototype call | GABC sent to `gabc_api.render_png` |
| --- | --- | --- |
| `V. Deus in adjutórium…` | `fixed("deus_festal"/"deus_simple"/"deus_simple")` | complete formula according to hour/rank |
| `V. Dómine, lábia…` | `fixed "domine_labia"` | complete formula |
| `V. [I\|J]ube, Dómine…` | `fixed "versus_minor"` or lesson tone | formula / `tonus lectionum` |
| `V. Convérte nos…` | `fixed "adjutorium_nostrum"` (simple tone) | complete formula |
| `V. Benedicámus Dómino…` | `fixed "benedicamus_advent"` / `"benedicamus_minor"` | formula according to rank/season/hour |
| `Glória Patri` / `Sicut erat` | `fixed "gloria_patri_8"` (or tone of the psalm) | formula of the mode |
| verse `/:ps:vers:/` under an antiphon | `psalm_verse(line, tone_of_the_antiphon, { intone = i == 1 })` | one GABC per verse |
| canticle (Benedictus/Magnificat/Nunc dimittis) | `psalm_verse(line, tone, {})` | `intone` **at each** verse (LU p. 113) |
| `V./R.` without formula | `psalm_verse(line, usual_tone)` | current versicle tone |

The tone of a psalm is read in the antiphon unit already paired by
`gabc_lookup`: `mode:` of the header + last note of the GABC (or `<eu>`),
as in the 10 examples above. The choice of the `Deus in
adjutorium` / `Benedicamus` formula remains a decision of hour and rank, hence
an explicit parameter, never an inference from the text.

### Display — proposal (to be decided by the user)

- **A. Entire psalm notated.** One GABC per verse engraved with
  `split_lines: true`, hence one image per system as for hymns.
  Faithful to the score, but 420 psalm verses + 46 canticle verses on
  that single day: very high engraving cost and number of images.
- **B. First verse notated + pointed text.** The first verse carries
  the intonation and the tone; the following ones stay as text with the DO accent
  and the `*` / `†` signs, optionally a "tone 8G" caption. Light, but the
  singer must reconstruct the mediation/ending cadences.
- **C. Hybrid (recommended).** B by default, with A on request for a
  given psalm or canticle ("Notate all verses" setting), and
  indentation of the fixed formulas (Deus in adjutorium, Benedicamus) always
  notated: they are short and do not depend on the antiphon's tone.

The prototype does not choose: it provides the GABC for both A and B, with
`opts.intone` to distinguish the first verse from the following ones.

## Ambiguities to settle before integration

- **Differences**: the final of the antiphon gives the difference, but the
  GregoBase demonstration tables 18352–18366 do not exhaust all finals
  (e.g. 8e above); a complete table per mode is needed before integration.
- **Solemn / ferial**: the same text (`Deus in adjutorium`, `Benedicamus`)
  has several melodies according to rank and hour; the choice is a
  liturgical rule, not a property of the text. The prototype takes the tone as argument.
- **Intonation on the 1st verse only**: LU p. 112; exception for canticles
  (intonation at each verse, LU p. 113) and for psalms divided under the same
  antiphon with a single `Gloria Patri` (no repetition).
- **Tonus in directum**: the `Glória Patri` and the versicles that have no
  own formula are sung on the current tone; a prototype cannot
  guess which tone is "current" without hour + antiphon context.
- The DO accents (`†`, `*`, acute accents) are already in the text of
  `office_hours`: the prototype consumes them, it does not invent them.

## J3 — complete tables, syllabification, pointed-text API

User decision applied: **never a fully notated psalm**. A single GABC per psalm
carries the intonation and the tone formula (1st verse); the other verses are
displayed as text, with optional accent syllables in bold and preparatory ones
in italic.

### Done

1. **Complete tables** (`gabc_tones.moon`, `TONES`, 24 entries with aliases):
   tones 1–8, `per`, `in_dir`, plus 2*, 3 antiquo, 4 "another position",
   6 alt, per alt and the four `in directum`. 39 endings/differences
   are recorded with their `source`: LU pp. 112–117, 213–218, 124;
   GregoBase 18352–18366 (id kept on each tone); jgabc `g_tones`
   (lines 101–241). The missing J2 case is handled: `8e` is taken from
   antiphon 14194 (GregoBase) and transposed from the 8.G cadence to 1 accent +
   2 preparatory notes, with an explicit mention of the inference in its `source`.
   The eight tones carry `solemn` (mediation of the Gospel canticles,
   LU pp. 213–218; ornate intonation of the canticles p. 113).
2. **Latin syllabification** (`gabc_latin.moon`): port of the "Psalm Tone
   Tool" of Source & Summit, [bbloomf/jgabc](https://github.com/bbloomf/jgabc),
   URL checked with `git ls-remote` (`ae42fa8`) and **Unlicense** licence
   (`LICENSE`, public domain), cached once in
   `tmp/recit-src/jgabc`. Files ported and cited at the head of the module:
   `jquery.hypher.js` + `patterns/la-hypher.js` (`la_VA` model, trie and odd
   points), `gabc-latin-syllables.js` (`removeAcuteAccents`,
   `consonantalJ`), `gabc-latin-accents.js`, `psalmtone.js` (`getWords`,
   `_getSyllables` l. 1203–1214, `addBoldItalic` l. 1257–1352,
   `g_tones` l. 100–276). Implicit accents (every two syllables),
   monosyllables, Hebrew words with a single vowel in the last
   three syllables and cadences with 1 or 2 accents are ported.
3. **API**: `psalm_verse(text, tone_name, opts)` keeps `intone` and adds
   `difference` and `solemn`; `pointed_text(text, tone_name, opts) -> {text, role}`
   marks the accents (`"accent"`) and the preparatory notes (`"prep"`) of
   each member of the verse; `parse_verse` exposes the syllables, `flex_at` and
   `med_at`. No rank/day rule is inferred.
4. **Targeted specs**: `test/latin_spec.lua` **43/43** (including 30 Hypher
   `la_VA` vectors taken from the jgabc repository); `test/tones_spec.lua`
   **166/166**, with a real verse per tone 1–8 and peregrinus compared with the
   LU pages and the jgabc formulas; **27 GABC** (9 intoned verses, 9
   following verses, tonus in directum, 8 fixed formulas) engraved without
   error by `gabc_engine.render`. `test/cache_spec.lua` confirms 35
   `.lua` + `.sha256` modules up to date.

Replayable commands: `GABC_LUA=<luajit-ok> sh test/run.sh tones_spec.lua
latin_spec.lua cache_spec.lua`.

### Not done (out of J3 scope)

- Integration into `breviarium.koplugin`: choosing the formula according to
  hour and rank (`Deus in adjutorium`, `Benedicamus`) remains to be done
  on the Office side; here these formulas are simple keys of `fixed()`.
- Actual engraving of the first verse in an Office rendering, "pointed text"
  setting and bold/italic formatting in crengine.
- Verification of the 30 differences against physically printed scores:
  the pitches come from the GregoBase GABC and the jgabc formulas, the LU
  pages cited describe the cadences (1/2 accents, preparatory notes), but the
  notes there are in image notation.

### J4 fix — pointing conforming to jgabc (2026-12-07)

The discrepancy measured in
`/tmp/breviarium-worktrees/psalmi/docs/agents/cantus.md` ("Pointage des
versets", 10 out of 10 verses diverging) is corrected in gabc.koplugin.
Each cause was rechecked in jgabc (commit `ae42fa8`):

- default accents: `psalmtone.js:493–504` gives an accent only to two-syllable
  words (first syllable) and, beyond that, to the only one of the last
  three syllables containing `[AEIOUYÆŒæœ]`; the monosyllables `et`, `ex`,
  `A`, `te` remain Roman. The port accented these monosyllables and took
  the first vowel of the word;
- implicit accents: `psalmtone.js:505–514` places the accent every two
  syllables counting back from the end, **per verse member**: jgabc calls
  `addBoldItalic` separately on the two halves (`propers.js:2785–2786`).
  The port computed this pass on the whole verse;
- `mark`: `psalmtone.js:1289–1348` only reads `s.accent`, applies
  `sylsAfterBold` (from `getGabcTones`) and does not require `accent == false`
  to put a syllable in italic. The port read `accent or implicit`,
  ignored `sylsAfterBold` and left an accented syllable Roman instead of
  putting it in italic;
- cadences: `getGabcTones` (`psalmtone.js:1079–1172`) reads `prep=0` at
  mediations 1, 2, 3, 5, 6, 7, 8, `prep=3` at peregrinus, and a non-zero
  `after` at mediation 3 and ending 4. The port had collected these
  numbers by hand;
- `segments`: `*` is a single separator (`* `), not two spaces after
  the mark.

Done: `test/pointing_spec.lua` compares 34 real verses (eight from Ps. 109,
Gloria Patri, Sicut erat, Magnificat, at least three verses for each of the
eight tones and peregrinus), i.e. 862 segments, with the vectors generated by
running `psalmtone.js` under Node (harness `tmp/pointage-oracle/`). Result
**0 discrepancy**, 1,831 assertions including 35 GABC engraved without error.
`psalm_verse` produces a **byte-for-byte identical** output on these 34 verses
before and after the fix; `latin_spec` 43/43, `tones_spec` 166/166, `cache_spec`
35 `.lua`/`.sha256` modules up to date.

### J5 fix — bold/italic in the first notated verse (2026-12-07)

In the verse engraved by `psalm_verse`, accent and preparation syllables came
out Roman. `pointed_text` computed the roles correctly, but `psalm_verse`
built the GABC with the raw text of the syllables: jgabc, for its part,
wraps the syllable in `<b>`/`</b>` (accent) or `<i>`/`</i>` (preparation)
before the note (`addBoldItalic`, `psalmtone.js` l. 1257–1352, formats of
`bi_formats.gabc` l. 50–52; `formatPsalmSyllable` l. 672–675).
The cause was therefore in `gabc_tones.psalm_verse`, not in the engine: the
exsurge parser accepts `<b>`/`<i>` in the lyrics and `drawing.moon` translates
them into `font-weight: bold` / `font-style: italic` in the SVG.

Done: `mark_roles` (gabc_tones.moon) is now the single computation of
roles, called by `pointed_text` and by `psalm_verse`; the GABC of the notated
verse carries the same tags, on the same syllables. No note moves
(`translate(x,0)` positions identical with and without tags, with the fake
font as with the real FreeType font). `test/tones_spec.lua` goes to
**182/182**: tag-by-tag comparison with the roles of `pointed_text` for
the nine verses of the table, 8G case "Dixit Dóminus…", presence of
`font-weight: bold` and `font-style: italic` in the SVG, alignment unchanged.
Control PNG: `tmp/intgras-avant.png`, `tmp/intgras-apres.png` (700×77).

### Incipit "Deus in adjutorium": variant of the day (2026-12-07)

Defect reported at Matins: the Incipit rendered **both endings** (Alleluia and
Laus tibi) with the seasonal rubric. The chant is carried by
`gabc_tones.FIXED.deus_festal` (#7417, LU p. 250) or `deus_simple` (#8235,
LU p. 263); breviarium chooses the key in `psalmodia.fixedKey` (rank,
season) then engraves `psalmodia.fixed → tones.fixed`.

DO text available: the line `V. Deus in adjutorium…` is followed, in the
same block, by `R. Dómine…`, `v. Glória Patri…`, `Sicut erat…` and
`v. Allelúja.` (Advent, ordinary time) or `v. Laus tibi, Dómine, Rex
ætérnæ glóriæ.` (Septuagesima–Lent). The `fixed` unit only carries the
first line; the ending is on the line already removed as `extra`
(`psalmodia.moon`, loop over `i+2..i+4`).

API added (no existing API changed):

- `gabc_lookup.handle\lookup_incipit(chant_id, kind)`: segment of the same
  chant (`kind` = `alleluia`/`laus`, or `incipit_alleluia`/`incipit_laus`),
  `nil` on a v1 database without these tables;
- `gabc_tones.incipit_ending(text)`: "alleluia" or "laus" read in the
  DO text (nil otherwise);
- `gabc_tones.incipit_variant(gabc, ending)`: removes the rubric and the other
  ending; nil if the GABC does not carry both endings;
- `gabc_tones.fixed(key, opts)`: `opts.ending` applies the variant
  (nil if it cannot be split, to leave the piece as text).

Measurements (`test/incipit_spec.lua`, fixture `test/fixtures/incipit_mini.sql`
copied from the `office-deusin.sqlite` export, do_commit `d1daf59`): both
variants exist for #7417 and #8235 (segments 640/687 and 579/630 bytes);
Advent = Alleluia alone, Lent = Laus alone, never a rubric;
v1 database = local split fallback. 772 px PNG: `tmp/incipitlec-avent.png`
(772×163, 20,537 dark pixels), `tmp/incipitlec-careme.png` (772×248,
25,256 dark pixels), three systems each.

Exact modification to make in breviarium (not done here):

1. `lib/breviarium/render/psalmodia.moon`, `units`: in the loop
   `for j = i + 2, …` that removes the Incipit lines, set
   `incipit_ending = "alleluia"` if `nxt\match "^[vr]%. Allelúja"`, `"laus"`
   if `nxt\match "^[vr]%. Laus tibi"`, and add `:incipit_ending` to the
   table of the `fixed` unit.
2. `cantus_support.moon`, `makePsalmChant`, `fixed` branch: after
   `gabc = psalmodia.fixed u.key, tones`,
   `if gabc and u.incipit_ending and type(db.lookup_incipit) == "function"`
   → `entry = tones.FIXED[u.key]`,
   `seg = entry and db\lookup_incipit entry.id, u.incipit_ending`,
   `gabc = (seg and seg.gabc) or tones.fixed u.key, { ending: u.incipit_ending }`.
   A nil `tones.fixed` leaves the piece as text, as today.

### J6 fix — hollow notes of psalm verses (2026-12-07)

In the GABC of `psalm_verse`, `r` (punctum cavum) came out on all
occurrences of the open tokens of the mediation and the ending, including
the obligatory note and the repeated tenor: Ps 14 v. 1 in 4E gave
`quis(hr) ha(hr)… ná(hr)` and `mon(hr)`, in 8G `quis(jr)… mon(jr)`.
`apply_cadence` only keeps `r` on a cadence syllable that is not a
fixed preparation of the formula: the flexible note next to the accent
(accent role) or the extra post-accent syllable of a proparoxytone
(dactyl), according to the convention of the Solesmes books where the added
syllable is the hollow one (jgabc marks likewise `[ocba]` on `pár(gr)` of
`párvulis` 4E, `psalmtone.js` l. 833/905). Recitation (tenor role), fixed
preparations, intonation, flex and final note remain full (`note_of`,
`in_cadence`). Specs in `test/euouae_spec.lua`: spondaic (no hollow note),
Ps 112 v. 1 in 8G (`Dóminum` mediation → `mi(jr)`, `Dómini` ending →
`mi(gr)`), `párvulis` 4E (`pár(gr)`), `fília Dóminus` 4g (one hollow note, on Dó,
not on the preparations), Ps 14 v. 1 in 4E and 8G (no hollow note).
`euouae_spec` 64/64, `tones_spec` 182/182.

### Compline of 2026-12-08, Ps 90 v. 1 and Ps 133 v. 1: the missing gr came from a cached office

Real context of the office of the Immaculate Conception: the Compline antiphon
is "Miserére mihi", GregoBase **1896** (mode 8, clef c4, EUOUAE
`j j i j h g`, difference `G`, ending `jr i j 'h gr g.`, LU 1961 p. 264 &
266, Lib. ant. 1960 p. 56 & 58). `gabc_lookup` pairs it on
`gregobase-office.sqlite`; `psalmodia.tone` derives `8G` from it (difference `G`,
matched EUOUAE) and `cantus_support.makePsalmChant` calls
`psalm_verse(text, "8G", { intone, difference = "G", euouae = GABC of
the antiphon })`.

Measurement of the real chain (`psalmodia.cleanVerse`, `psalmodia.tone`,
`gabc_tones`, texts of the day's office):

| verse | before (954bdee) | after (e8db317) |
| --- | --- | --- |
| Ps 90 v. 1, "commorábitur" | `com(i) mo(j) rá(h) bi(j) tur.(g)` | `com(i) mo(j) rá(h) bi(gr) tur.(g)` |
| Ps 133 v. 1, "Dómini" | `ser(i) vi(j) Dó(h) mi(j) ni.(g)` | `ser(i) vi(j) Dó(h) mi(gr) ni.(g)` |

The e-reader screenshot is exactly the "before" column. No persistent tone cache
exists in breviarium (`tones_cache` is local to one rendering) and the only
path of psalm verses does go through `psalm_verse` with
`euouae`: the `gr` comes out of `euouae_termination` as soon as the code of
gabc.koplugin is that of e8db317. If the display stays old, it is the already
generated HTML office that is reused: the cache key of
`cantus_support.cacheKey` contains the gabc database meta, the settings and the
font, but not the identity of the gabc.koplugin code, and
`office_cache.pluginFingerprint` only fingerprints the breviarium sources.
Regenerating the office (or deleting `breviarium/office/<date>-cantus.html`
then reopening it) is enough; a durable fix would be to add a gabc.koplugin
fingerprint to that key, on the breviarium side. Also check the deployed copy of
gabc.koplugin: a version earlier than e8db317 gives the same symptom without a
cache.

### J7 fix — two-accent cadences (2026-12-08)

`psalm_audit.moon` audit (10 dates, 364 verses): the mediation of tone 7
lost its first accent (`Dó(i)mi(i)no(i)` instead of `Dó(k)mi(jr)no(j)`)
and ending 5a lost the `gr` token (`né(i) runt(h) nos(h)` instead of
`né(i) runt(gr) nos(g)`). Common cause in `apply_cadence`: the backward
distribution anchored only the **last** accent of the formula; the
intermediate tokens of a two-accent cadence looked for non-existent
"preparatory" roles and crossed the first accent, an open token between two
accents was not repeated, and an open token could take the syllable of the
first accent.

Fix: between two accents, the tokens spread over the intermediate
syllables (bound = nearest accent on the left), an open token there absorbs
the surplus notes (hollow only on the neighbour of the previous accent), a
token without preparation consumes the current syllable, and an open token
without room consumes none (jgabc, `++si`).

Measurement before (e8ab09b) / after, same 10 dates: (a) 305 ok / 19 discrepancies →
**321 / 3**; (b) 328 / 11 → **328 / 11** (unchanged: 1 shorter last, 10
longer); (c) 285 / 79 → **353 / 11**; unmatched EUOUAE 40 and
fallback tones 22 unchanged. No new case. In (a) remain two un-sung prefixes
and one missing note (1D2); in (c) mediations of canticles
whose member is shorter than the formula (Magnificat, Benedictus).

### Ornate intonation of the canticles (2026-12-09)

`psalm_verse` with `opts.solemn` applied the ornate mediation but kept
`tone.intonation`: the ornate prefix of `tone.solemn` was discarded by
`intro = #(parse_notes tone.intonation)`. From now on, when the solemn formula
is used, the intonation/mediation cut is read from `tone.solemn` itself: no
open token in the intonation, the first open token is the recitation note
that opens the mediation. Measurement on the eight tones: **2 3 2 2 2 2 2 3**
tokens, identical to the `intonation` count of jgabc `getGabcTones` (checked
under Node). Magnificat 8 solemn:
`Ma(g) gní(hg) fi(gj) cat(j)` (intonation `g hg gj`, like GregoBase 20651 and
8149), ornate mediation starting from the recitation `jr`; the intonation
repeats at each verse (`Et(g) ex(hg) sul(gj) tá(j)`), and `intone = false`
starts on the recitation. `tones_spec` **225/225** (cut checked for the eight
tones), `euouae_spec` **94/94**, `cache_spec` 43 `.lua`/`.sha256` modules up
to date.
