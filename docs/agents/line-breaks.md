# Line breaks inside a syllable

Rules that prevent a line break in the middle of a note group, and their
options. Implemented in `exsurge/chantline.moon` (`isUnbreakableBefore`,
`noteCounts`), used by the greedy breaker (`buildFromChantNotationIndex`) and by
the optimal breaker (`exsurge/linebreaking.moon`, `isBlocked`).

## Unbreakable unison (gregorio#1504)

Proposal by fiat96, accepted by henryso: forbid a break between two consecutive
notes that are

- at the same pitch,
- in the same syllable,
- with no bar between them.

Reason cited: according to the Solesmes method, two notes meeting at the same
pitch form a *pressus* (or an oriscus) and are sung tied; a line break between
them makes the singer lose the pressus. Examples from the issue: `ghhg`,
`jvIHhg`, `ghh`; `ghggf` keeps the `gg`.

Exception cited in the issue: distropha and tristropha (notes in strophæ, `s`
in GABC, e.g. `gssss`) do not form a pressus and could be broken (`ggggh`,
`fggg`). The ictus, for its part, does not change the pitch: `hgg'f` stays
unbreakable.

Project clarification (it takes precedence over that exception): strophæ are
not an exception in themselves. An explicit neumatic space (`/`, `//`, a blank,
`/[n]` with `n > 0`) remains an allowed break point, unless preceded by `!`
(`!/`, `!//`, `! `): in GABC, `!` before a space makes that space unbreakable.
Without an explicit space, two notes at the same pitch stay unbreakable,
strophæ included. `/!`, `/0` and `/[n <= 0]` also stick together.
`unisonBreakBehavior = "breakable"` restores the old behaviour (break
allowed); that is gregorio's default, whereas this port decides the opposite by
default (`"unbreakable"`).

## Number of notes in a syllable (\gresetunbreakablesyllablenotes)

Gregorio documentation (`doc/Command_Index_User.tex`, macro described with
three arguments): "The minimum number of notes in the syllable before the
syllable may be broken across lines" (#1), "the minimum number of notes at
the start of a syllable that must be kept together" (#2), "at the end"
(#3). `tex/gregoriotex-syllable.tex` defines
`\gresetunbreakablesyllablenotes#1#2#3` and initialises it to `{10}{4}{4}`;
`\GreEndOfElement` blocks the break if the syllable total is less than
#1, if the number of notes already emitted is less than #2, or if fewer
than #3 remain.

The issue text speaks of `\gresetunbreakablesyllablenotes{4}`: that is the
`4` for syllable starts and ends. This port exposes the three values
(`unbreakableSyllableNotes`, `unbreakableInitialNotes`,
`unbreakableFinalNotes`), with gregorio's defaults 10/4/4. The same exclusions
as the upstream port apply: next clef, bar before or after, first notation of
the next syllable.

## Division bars: never at the start of a system

Gregorio never breaks before a bar: `\GreNoBreak` (penalty
`nobreakpenalty` = 10001) is placed before the bar, and the favourable penalty
(`endafterbarpenalty` = -200) only after it
(`tex/gregoriotex-syllable.tex:1385-1390` and `1477-1478`,
`tex/gregoriotex-spaces.tex:34`, `tex/gregoriotex-gsp-default.tex:31` and `38`).
The port's optimal breaker already applies this (`getPenalty` returns
`infinitePenalty` when the next notation is a bar); the greedy breaker now
keeps a bar that does not fit on the current line, compressing the space
before it down to the "//" minimum when `minimumDividerSpace` is active,
instead of opening a system with no note. The final divisio space (final
double bar) makes the case more frequent at narrow widths. Verified by
`test/divider_line_spec` on the real GABC 14104, 14105 and 14106 from the
office database.

## Behaviour of the breakers

- Greedy: at an unbreakable bound, the break moves back to the previous
  breakable bound (the group goes to the next line); the bar fallback loop does
  not cross an unbreakable bound and the overflow heuristic
  (`maxNumNotationsOnLine`) does not restore it. If the whole group is wider
  than the line, fall back to the old behaviour (the syllable is broken), as
  TeX does with an over-wide box.
- Optimal: `isBlocked` rejects the bound. If no break point is feasible, the
  plan falls back to greedy.

## Oracle

The `test/reference` corpus is the SVG of exsurge 40a2f01, which does not have
these rules (it only has the note thresholds, hard-coded, in the optimal
breaker). `test/svg_spec` and `test/viewer_spec` therefore explicitly pin the
old behaviour (`unisonBreakBehavior = "breakable"`, thresholds at 0 in greedy
mode) to keep comparing the port with the original character for character.
The new defaults are covered by `test/line_break_spec`.
