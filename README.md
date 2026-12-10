# GABC for KOReader

Read Gregorian chant scores on your e-reader. This plugin opens files written
in **GABC**, the plain-text notation used by Gregorio and GregoBase, and
displays them as engraved chant: square notes on a staff, lyrics under the
notes, and NABC letters when the file contains them.

Everything is drawn on the device itself; the plugin does not need an
internet connection.

The renderer is a MoonScript/LuaJIT port of
[exsurge](https://github.com/bbloomf/exsurge), the MIT-licensed JavaScript
chant renderer, pinned to exsurge commit `40a2f01` (v2.8.7).

## Installation

1. Connect your e-reader to your computer and open the KOReader folder.
2. Copy the whole `gabc.koplugin` folder into KOReader's `plugins` folder (or
   its `custom_plugins` folder), so that you get
   `koreader/plugins/gabc.koplugin/`. On a desktop installation, the usual
   place is `~/.config/koreader/plugins/`.
3. Keep every file in the folder: the `.lua` files, the `.moon` sources, the
   `.lua.sha256` files, `engine/` (the GABC engine submodule, including
   `engine/exsurge/nabc/`), `moonscript/`, `moonscript.lua` and `main.lua`. If
   you leave out the sources, the sidecars or the compiler, KOReader can no
   longer rebuild a module when a compiled file is out of date. After cloning
   the repository, run `git submodule update --init` to populate `engine/`.
4. Eject the device safely and restart KOReader.

## Opening a score

- From the file browser: tap a `.gabc` file. If KOReader asks which
  application to use, choose **Open with… → GABC viewer → Always**.
- Or use the menu: **Tools → More tools → GABC viewer**.

## Reading a score

- Tap the right side, or swipe left: next page.
- Tap the left side, or swipe right: previous page.
- Tap the top of the screen: the usual KOReader menu.
- The Back button, or the menu: leave the viewer.
- At the bottom, the viewer shows `page / pages` and a progress bar. A short
  tap on the bar jumps to that position; a long press hides the bar.

## Settings

Open the menu while a score is displayed, or use
**Tools → More tools → GABC viewer**:

- **Sizes…** — notes, text and NABC size in percent, with limits, **Reset**
  and **Apply**.
- **Reset sizes** — back to 100 %.
- **Red staff lines** — on by default.
- **Staff line color** — breviary red by default; preset tones or any
  6-digit hex colour. Only the staff and ledger lines change colour; notes,
  clefs and lyrics stay black.
- **Rotate 90°** — turn the score sideways (available while a score is open).
- **Show position bar** — show or hide the bottom bar.

Your choices are remembered for the next score.

## Known limits

- The viewer displays `.gabc` files. It does not edit, transpose or play them.
- The GABC file must already be on the device; the plugin does not look up
  chants online.
- Long scores are split into pages automatically, with page breaks between
  staves. A single staff taller than a page is allowed to overflow rather than
  be cut.
- Lyrics are drawn with the fonts installed with KOReader. If a glyph is
  missing, another font may be used instead.
- Rendering follows the exsurge features that were ported; some exsurge output
  options are not exposed.

## Credits and licences

- **exsurge** by Fr. Matthew Spencer and contributors
  ([bbloomf/exsurge](https://github.com/bbloomf/exsurge)): the original chant
  renderer, MIT licence. This plugin is a MoonScript/LuaJIT port of it,
  pinned to commit `40a2f01` (v2.8.7). The `LICENSE` file keeps the original
  copyright and adds the exsurge contributors and this port.
- **NABC font data** (`exsurge/nabc/*`): SIL Open Font License 1.1, see
  `LICENSE-OFL.txt`. The font names are Gregorio's.
- **jgabc** ([bbloomf/jgabc](https://github.com/bbloomf/jgabc)): the Latin
  syllabification and psalm-tone pointing follow this project, released under
  the Unlicense (public domain).
- **GregoBase**: the chant sources used for tone measurements come from the
  GregoBase Gregorian chant database. Printed sources (the 1961 *Liber
  Usualis*, the 2009 *Antiphonale Romanum II*) are cited alongside them in
  `docs/agents/tone-endings.md` and `docs/agents/office.md`.
- **KOReader** and the fonts bundled with it.

The plugin itself is MIT licensed; see [`LICENSE`](LICENSE). NABC data is
under SIL OFL 1.1; see [`LICENSE-OFL.txt`](LICENSE-OFL.txt). The jgabc-derived
parts are Unlicense.

## Contributing

Bug reports and patches are welcome. Keep changes small, and run the targeted
specs for what you touched. Read [`AGENTS.md`](AGENTS.md) first: it lists the
rules that apply to every change (MoonScript style, compiled Lua sidecars,
read-only databases) and indexes the detailed documents in `docs/agents/`.

### For developers

The plugin is written in MoonScript and compiled to Lua. Every `.moon` file
ships with its compiled `.lua` and a `.lua.sha256` sidecar.

```
tools/refresh-lua.sh                      # recompile Lua files and sidecars
GABC_LUA=<luajit> sh test/run.sh [spec…]  # targeted specs
GABC_LUA=<luajit> sh test/cli_smoke.sh    # command-line renderer check
```

The public API for other plugins (`gabc_api`, `gabc_lookup`, `gabc_tones`) is
documented in [`docs/agents/api.md`](docs/agents/api.md). Architecture, the
dependency-injection contract and porting decisions are in `AGENTS.md` and
`docs/agents/`.
