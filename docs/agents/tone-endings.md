# Tone tables — antiphon differences (J3, corrected)

## Where the difference is stored

An antiphon's difference is **not** its last note: it is the label printed
next to the psalm, stored in the **`annotation:` key of the GABC header**
(`chants.gabc`), usually in the second header block, after the first `%%`. The
mode comes from the `chants.mode` column. Examples found in
`gregobase-office.sqlite` (read-only):

| id | mode | header | difference |
| ---: | ---: | :--- | :--- |
| 10704 | 7 | `annotation: 7c;` | `7c` |
| 14387 | 1 | `annotation: 1g2;` | `1g2` |
| 10703 | 8 | `annotation: 8g;` | `8g` |
| 10752 | 2 | `annotation: 2*a;` | `2a` (Tonus II*) |

There is no dedicated column for the difference. `office-part`
(e.g. `office-part: Laudes Ant 3`) numbers the antiphon within the Office; it
is not a difference. Bare numerals (`annotation: 8;`), `Ant`, `Resp`,
`Psall.` and Roman numerals are rubrics, not differences.

## Measurement

`luajit dev-tools/differences.lua [base.sqlite] [sortie.tsv]` (compiled MoonScript,
`gabc_sqlite_cli` in `mode=ro`, `hex(gabc)` to avoid the `unistr` wrapping of
`sqlite3 -quote` on non-ASCII names). Result versioned in
`test/fixtures/differences.tsv`: `mode`, difference, occurrences, example id,
raw annotation, presence in `gabc_tones`.

- 6,243 chants in total, 6,030 in mode 1–8, **520 carrying an `annotation:`**;
- **481** annotated with a canonical difference (`mode + letter + suffix`);
- **28 distinct values**, of which **25 already covered** by `gabc_tones`
  (case-insensitive comparison: `8g` = `8G`, `4e` = `4E`);
- **3 values absent**, over 4 chants: `1g4`, `6c`, `7at`;
- 39 non-canonical annotations: 15 `2*-4a` (13) and `2*-4d` (2) combinations,
  24 rubrics or bare mode numbers, without a corresponding printed formula.

The complete table of the 28 values read by `test/differences_spec.lua`:

| mode | differences (occurrences) |
| ---: | :--- |
| 1 | a (6), a2 (7), d (5), d2 (13), f (43), g (48), g2 (2), g3 (2), **g4 (1)** |
| 2 | **a (25)**, **c (1)**, d (33) |
| 3 | a (17), a2 (3), b (1), g (3) |
| 4 | e (25) |
| 5 | a (16) |
| 6 | **c (2)**, f (13) |
| 7 | **at (1)**, a (31), c (12), c2 (7), d (9) |
| 8 | c (20), g (123), **g2 (12)** |

## Additions (formula printed in a cited source)

Only three were added; each `source` of `gabc_tones.moon` carries the id or the
page of the printed source.

| difference | occ. | annotation | formula | printed source |
| :--- | ---: | :--- | :--- | :--- |
| `2a` | 25 | `2*a` | `ir h i j 'h fr f.` | GregoBase **18355**, *Tonus II\**, alt **a [d]** (Antiphonale Romanum II, 2009, p. 739) |
| `2c` | 1 | `2*c` | `i i i 'ihr h.` | GregoBase **18354**, *Tonus II\**, alt **c [f]** (Antiphonale Romanum II, 2009, p. 739) |
| `8g2` | 12 | `8g2` | `jr i j 'h gr ghg.` | GregoBase **18362**, *Tonus VIII*, alt **g2** (ending `ghg`); LU p. 117 |

`2a`, `2c` and `2d*` are the endings of **Tonus II\***, another position of
the 2nd tone published in `TONES["2*"]` (tenor `i`, intonation `i hi`, mediation
`i hi hr h i 'j ir i.` transcribed from the GABC of GregoBase 18354/18355); the
ordinary 2 keeps its tenor `h`, its intonation `e f` and its jgabc mediation
`'2.'`. `2d*` is the `d [g]` of II*, renamed so as not to mask the ordinary
`d` (`h g e f`). `8g2` transcribes the `g2` alternative of GregoBase 18362;
`--monasticus` (`hr g er 'ef f.`) and `G*` (`jr i j 'h gr gh..`) remain the
distinct jgabc formulas. The names `2a`, `2c`, `2d*`, `8g2` are accepted by
`gabc_tones.resolve` and `psalm_verse` (numeric suffix included).

## Not found — current fallback, without formula

These values remain **absent** from `gabc_tones`: no printed formula was found
under this name in the sources consulted. A call with one of these differences
returns `différence inconnue` (explicit fallback, the message returned by the
code), not an invented cadence.

| difference | occ. | id | annotation | negative search |
| :--- | ---: | ---: | :--- | :--- |
| `1g4` | 1 | 11681 | `1g4` | GregoBase 18352 and LU p. 113 publish `g`, `g2`, `g3` (jgabc `1.g`, `1.g2`, `1.g3`); no `g4` |
| `6c` | 2 | 14679 | `6c` | GregoBase 18360 and LU p. 116 only publish `f [c]`, where `[c]` is the pitch, not a `c` difference |
| `7at` | 1 | 11482 | `7at` | GregoBase 18361 and LU p. 116 publish `a`, `b`, `c`, `c2`, `d`; no `at` |
| `2*-4a` | 13 | 11415 | `2*-4a` | tone combination, not an isolated difference label; no printed formula under this name |
| `2*-4d` | 2 | — | `2*-4d` | idem |

## Sources

- *Liber Usualis*, 1961/1962, "The Eight Tones of the Psalms", pp. 112–117,
  `~/Musique/Gregorien/liber-usualis-1961.pdf` (text layer, read-only): PDF
  pages 224–229 checked for the rubrics "First Tone" to "Eighth Tone"; the note
  pitches are not extractable from the text layer.
- GregoBase, *Toni Communes* 18352–18366
  (`~/Musique/Gregorien/gabc/data/gregobase.sqlite`, read-only): the
  `<alt><c><b>…</b>` of chants 18352–18362 carry the printed names of the
  differences and their GABC notes; `sources` gives the pages of the
  *Antiphonale Romanum II* (p. 738–740) and of the *Antiphonale monasticum I*
  (p. 510–511).
- [bbloomf/jgabc](https://github.com/bbloomf/jgabc), `psalmtone.js`, table
  `g_tones` l. 100–240 (Unlicense): `1.g2`, `2. monasticus`, `8.G*`, `7.c`
  etc.
- *Antiphonale Monasticum*, `~/Musique/Gregorien/AntiphonaleMonasticum.pdf`:
  the toni communes are printed there p. 510–511 (mention taken up by
  GregoBase 18352–18353); no additional difference could be read there.

**Rule retained**: the last note of an antiphon is not the psalm's final
cadence. Only a printed formula, cited with an id or a page, may enter
`gabc_tones`; otherwise the difference stays absent and is listed here.

## EUOUAE: measurement of `difference_of`

`gabc_tones.difference_of` reads the ending notated in the antiphon's EUOUAE
and compares it with the outline of the `TONES[mode]` endings (and of the other
`4alt` position for the 4th tone). On `gregobase-office.sqlite` (7,722 chants,
**3,178 carrying an EUOUAE**):

| state | matched | unmatched |
| :--- | ---: | ---: |
| before (4A/A\*/c/d under internal keys `--alt*`) | 2,804 | 374 |
| `4alt` published | 2,947 | 231 |
| + `2a`, `8g2` and flat clefs `cb3`/`cb4` | 3,080 | 98 |
| + `2*` (Tonus II\*) | **3,087** | **91** |

91 remain: 28 modes outside 1–8 (empty mode, `E`, `e`, `p`), 57 whose EUOUAE has
the outline of another tone's formula (doubtful antiphon mode or ambiguous
short formula), 5 with no known formula (8194, 16888, 17089, 20706, 20946) and
1 GABC without a clef number (20825).

## Engraved ending = EUOUAE ending

**Rule**: the EUOUAE printed at the end of the antiphon *is* the psalm's
ending; the verse must sing it with the same notes, at the same pitch, hence in
the clef of the tone (LU pp. 112–117, "The Eight Tones of the Psalms": each tone
prints its differentiæ, and the antiphon takes them up in the EUOUAE,
E-u-o-u-a-e = vowels of "sæculórum amen").

`gabc_tones.euouae_termination(gabc, mode)` builds this ending: the EUOUAE is
transposed into the clef of the tone (`height_of`/`letter_of`), then matched
against the tokens of the printed formula of the difference. Each token keeps
its accent and its `r`, receives the EUOUAE notes that belong to it (matched
reductions); a token with no remaining note is removed, except the accent.
`psalm_verse` uses it when given `opts.euouae` (the antiphon's GABC):

```lua
local tone = psalmodia.tone(tones, hit.gabc, hit.mode)
tones.psalm_verse(text, tone.name, { intone = true, difference = tone.difference,
                                    euouae = hit.gabc })
```

**Real case of 2026-12-07** (Immaculate Conception, first Vespers): antiphon
"Tota pulchra es María", GregoBase **2922** (mode 1, clef c4, LU 1961
p. 1320; same EUOUAE at id **9075**), then Ps 109 v. 1 "Dixit Dóminus
Dómino meo * Sede a dextris meis".

| EUOUAE syllable | E | u | o | u | a | e |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| notes | h | h | g | f | g | ghg |

`difference_of` chooses `g` (outline of `hr g f 'gh gr g.`). Before the fix,
verse 1g gave `... dex(g) tris(f) me(gh) is(g)`: the open token `gr` after the
accent was lost for lack of a syllable, i.e. **g f g h g**. After,
`dex(g) tris(f) me(ggh) is(g)`: **g f g g h g**, the exact end of the EUOUAE
(initial `h h` = recitation of the tenor).

**Measurement** on `gregobase-office.sqlite` (3,087 chants whose EUOUAE is
matched to a tone 1–8, fixed verse Ps 109 v. 1, EUOUAE transposed into the clef
of the tone, exact comparison of the end of the second half):

| mode | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | total |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| before | 639 | 66 | 0 | 119 | 0 | 122 | 444 | 909 | **2,299** |
| after | 728 | 191 | 0 | 120 | 0 | 122 | 444 | 909 | **2,514** |

452 cases have no exact alignment (the EUOUAE and the formula differ by a
non-octave transposition, modes 3 and 5 in particular): `euouae_termination`
returns nil and `psalm_verse` keeps the table formula, without invention.
Modes 3 and 5 therefore remain at 0 in this measurement: their EUOUAE is
notated in another clef than the tone, and the pitch gap is not an octave.

## Tonus III: Roman form (dominant do) and monastic variant (si)

The table of the 3rd tone mixed two transcriptions: the letters of jgabc
`g_tones['3.']` (clef **c4**) were placed under a **c3** clef, and the tenor
was fixed at `i` whereas jgabc takes the tenor from the open token `jr`, i.e.
`j`. Under c3, the same `i` is re instead of si; under c4 and with `j`, the
Roman form is obtained: intonation `g hj` = sol-la-do, tenor do, mediation
`g hj jr 'k jr jr 'ih j.` (LU p. 114; GregoBase 18356 for comparison).

- `TONES["3"]`: Roman form by default, clef c4, tenor `j`, default difference
  `a` (3a is the most frequent), `alt: "3m"`.
- `TONES["3m"]`: monastic variant with dominant si, clef c4, tenor `i`,
  intonation `g hi`, after jgabc `g_tones['3. antiquo']`. The Roman Office only
  uses it at Christmas Matins (Antiphonale de Noël): breviarium must explicitly
  pass the name `3m` (e.g. `psalm_verse(text, "3m")`) for this case; no
  liturgical selection is made here.
- jgabc's `a2` and `g` endings (`jr ji hi…`) carry one `i` too many: the
  EUOUAEs of antiphons 3a2/3g give do la si la sol la / do la si la sol, i.e.
  `jr h i 'h gr gh..` / `jr h i 'h gr g.`. With the correction, the 25
  antiphons annotated 3a/3b/3a2/3g of `gregobase-office.sqlite` are all
  matched and their exact ending is reproduced; jgabc's forms reproduce only
  19 of them.

Measurement on `gregobase-office.sqlite`, mode-3 chants carrying an EUOUAE
(210), with `alt: "3m"`:

| state | difference_of | exact euouae_termination |
| :--- | ---: | ---: |
| before (clef c3, tenor i, jgabc a2/g) | 188 | **0** |
| after (clef c4, tenor j, a2/g corrected, alt 3m) | 182 | **173** |

Mode 5, for its part, was already covered by `euouae_termination` (119 EUOUAE,
113 exact, unchanged): the 0 in the previous table for modes 3 and 5 came from
the fixed-verse comparison, not from EUOUAE matching.

## Corrections to tones 1, 2\*, 6, 7, in directum and deus_festal (2026-12-07)

Sources retained: GregoBase 18352 (tone 1), 18354 (2\*), 18360 (6),
18361 (7) and 7417 (deus_festal); Vesperale Romanum (MRoth1910) to cross-check
1, 6, 7 and in directum; jgabc `in dir. romanus` (clone 7fc73cc,
`hr f.`); LU p. 118 for the in directum tone.

| tone | correction | note-by-note check |
| :--- | :--- | :--- |
| 1 | `D` = 18352 `d3`, `D-` = `d2`, `D2` = no `d` (LU dactylic cadence); `g3` = `h g f h g g` (and not `h g f g g g`) | suffixes `h g f g h g g f e d` (d3), `h g f g g g f e d` (d2), `h g f h g g` (g3) |
| 2\* | mediation completed from the flex: `h h i i h i j i i` | 18354 |
| 6 | default mediation with 1 accent + 1 preparation (`h g h f f`), two-accent variant in `mediant_alt` | 18360 (AR II), Vaticana VI |
| 7 | `j` missing after the first `jr`: `k j j i j j` | 18361, Vesperale |
| in_dir | ending `h f` (`hr f.`), LU page 118 (and not 124) | jgabc 7fc73cc, MRoth1910, LU p. 118 |
| deus_festal | `gló(h')ri(h)ae.(g.)` (and not `ri(g)ae`) | GregoBase 7417, LU p. 250 |
| 3 | checked: mediation `k j j i h j` and ending `b` = `j h j j i` conform to the Vesperale; `a2`/`g` remain those of the antiphons (Vesperale disagrees) | Vesperale, 18356, EUOUAE 3a2/3g |

Re-measurement of EUOUAE matching per mode (`gregobase-office.sqlite`,
`difference_of` / `euouae_termination`):

| mode | EUOUAE | matched before → after | exact before → after |
| ---: | ---: | :--- | :--- |
| 1 | 749 | 739 → **738** | 735 → **734** |
| 2 | 266 | 264 → 264 | 191 → 191 |
| 3 | 210 | 182 → 182 | 173 → 173 |
| 4 | 293 | 281 → 281 | 121 → 121 |
| 5 | 119 | 113 → 113 | 113 → 113 |
| 6 | 131 | 130 → 130 | 122 → 122 |
| 7 | 454 | 450 → 450 | 444 → 444 |
| 8 | 929 | 922 → 922 | 909 → 909 |

Only mode 1 moves: the corrected `g3` matches the two antiphons annotated
`1g3`; a `1g4` antiphon (difference absent from the table) and an unannotated
antiphon become detached, hence −1 net. The mediation corrections (2\*, 6,
7) do not change the EUOUAE matching, which only reads the endings; in
directum has no mode.

## Final neume of the EUOUAE: no note counted twice (2026-12-09)

- **Tone II d** (antiphon 14199, LU p. 114): when the last group of the
  EUOUAE has the same pitch as the end of the previous one (`a(ef)` then
  `e.(f)`), the reduction of repetitions welds them together. The
  consolidation of the last neume removed the positions before the last token
  then added them back to it: "Dé-us" gave `De(e) us(ff)`. The last token now
  receives exactly the final neume: `us(f)`, and `Dó(e) mi(fr) nus(f)`
  for a dactylic (the hollow note is only sung if there is a syllable
  to carry it). Audit of the 10 dates: (b) 328/11 → **334/5**, no new case.
- The 4 other "last syllable longer" discrepancies in the audit (tones
  **1**, **1D**, **3**, **3m**) have an **unmatched** EUOUAE: `psalm_verse`
  uses the printed formula as is and its last token is itself a multi-note
  neume (`gvFED` for 1/1D, `ih` for 3/3m). This is not the open token carried
  over onto the final; nothing to correct.
- **Magnificat 7a of 2027-01-24** (antiphon 11729): the EUOUAE ends with
  `e[ll:1]d`. `[ll:1]` is a ledger-line annotation (exsurge
  `gabc.moon`, `processInstructionForNote`, cmd "ll" →
  `note.lowLedgerLine`), not two notes: the reading in `gabc_tones` is
  `e d` (2 notes), carried entirely by the final `gf`. The breviarium audit
  counts `e l l d` (its `letters_of` does not strip brackets) and wrongly
  reports "last syllable shorter".

## Repeated recitation of the EUOUAE: never a one-syllable neume (2026-12-09)

Magnificat 4c of 2026-12-09 (antiphon **2752**, EUOUAE
`E(i) u(i) o(i) u(i) a(i) e.(h)`, printed formula `ir 'i hr h.`, LU p. 115):
the series of five `i` crosses five distinct syllables of the EUOUAE and was
assigned entirely to the accented token, hence `<b>Dó</b>(iiiii) mi(hr) num.(h)`
instead of `Dó(i) mi(hr) num(h)` (and likewise `<b>me</b>(iiiii)o.(h)`).

`euouae_termination` now distributes an immediate repetition that crosses
several E-u-o-u-a-e groups among the tokens owning the formula, one EUOUAE
group per token, in order; the surplus notes are the recitation of the tenor.
The repetitions of a single group (strophæ "hh") remain whole on a single
token: the distinction is made on the EUOUAE groups (`eu_token`), not on an
invented pitch rule.

Breviarium audit of the 10 dates of the report + 2026-12-09 (400 verses),
before → after: **totals unchanged** ((a) 349 ok / 4 discrepancies, (b) 363 / 6,
(c) 388 / 12, EUOUAE unmatched 47, tones in fallback 26). 6 endings change,
all from `iiiii`/`hhhhh` to one note on the accent: 4g of 2027-01-20 (Ps 45),
2027-01-23 (Ps 144), 2027-01-24 (Ps 111) and 2026-12-09 (Ps 45); 4c of
2027-01-20 (Psalmi) and 2026-12-09 (Magnificat, 2752).
