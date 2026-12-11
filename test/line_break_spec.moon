-- Coupures de ligne dans une syllabe (gregorio#1504, \gresetunisonbreakbehavior
-- et \gresetunbreakablesyllablenotes) : cas synthétiques et introït réel
-- « Ad te levavi » (Gregobase 132, Graduale Romanum 1961, p. 1) à la largeur
-- utile de la Kobo.
--
-- Largeur : écran 800x1100, l'échelle de taille suit le plus petit côté
-- (600 px = 100 %), marge 15 dp, portée 12 dp, texte 18 dp. exsurge reçoit la
-- moitié de l'intervalle de portée (voir docs/agents/port.md, « Tailles »).

ex = require("exsurge")
Drawing = require("exsurge.drawing")
Gabc = require("exsurge.gabc")
Chant = require("exsurge.chant")
CL = require("exsurge.chantline")
NoteShape = require("exsurge.chantconst").NoteShape

SCREEN_W, SCREEN_H = 800, 1100
scale = math.min(SCREEN_W, SCREEN_H) / 600
MARGIN = math.ceil 15 * scale
KOBO_WIDTH = SCREEN_W - 2 * MARGIN
KOBO_STAFF = math.ceil(12 * scale) / 2
KOBO_TEXT = math.ceil 18 * scale

-- Score mis en page comme le moteur, avec la police factice du contrat
-- (test/reference) par défaut : les largeurs restent déterministes. `font`
-- permet de reprendre la mesure FreeType réelle du moteur (gabc_font).
layout = (source, width = KOBO_WIDTH, opts = {}, font = nil) ->
  ctxt = Drawing.ChantContext.new!
  if font
    ctxt\setFont font.family, KOBO_TEXT, {}, font.dictionary
  else
    ctxt\setFont "Fake", KOBO_TEXT, {}, { Regular: ex.fakeFont }
  ctxt\setGlyphScaling KOBO_STAFF / ctxt.glyphPunctumWidth
  for key, value in pairs opts
    ctxt[key] = value
  mappings = Gabc.createMappingsFromSource ctxt, source
  score = Chant.ChantScore.new ctxt, mappings, false
  score\performLayout ctxt
  score\layoutChantLines ctxt, width
  score, ctxt

one_syllable = (notes, width = KOBO_WIDTH, opts = {}) ->
  layout "name: Test;\n%%\n(" .. notes .. ") Test (::)", width, opts

-- Bornes de lignes en nombre de notations : la ligne suivante commence après.
boundaries = (score) ->
  out = {}
  for line in *score.lines
    out[#out + 1] = line.notationsStartIndex + line.numNotationsOnLine
  out

between = (score, a, b) ->
  for k in *boundaries score
    return true if k >= a and k < b
  false

assert_same_line = (score, a, b, label) ->
  assert not between(score, a, b),
    "#{label} : coupure entre les notations #{a} et #{b} alors qu'elles sont insécables"

assert_split = (score, a, b, label) ->
  assert between(score, a, b),
    "#{label} : aucune coupure entre les notations #{a} et #{b}"

-- Vérification indépendante : aucune borne de ligne ne sépare deux notes de
-- même hauteur d'une même syllabe (le pressus de gregorio#1504), sauf strophæ.
assert_no_pressus_cut = (score, label) ->
  for k in *boundaries score
    prev, next = score.notations[k], score.notations[k + 1]
    if prev and next and prev.notes and next.notes and prev.mapping == next.mapping
      lastNote, firstNote = prev.notes[#prev.notes], next.notes[1]
      if lastNote.staffPosition == firstNote.staffPosition and
          lastNote.shape != NoteShape.Stropha and firstNote.shape != NoteShape.Stropha
        error "#{label} : pressus coupé entre les notations #{k} et #{k + 1}"

-- Vérification indépendante de \gresetunbreakablesyllablenotes (défauts
-- 10/4/4) : une syllabe de moins de 10 notes ne se coupe pas ; au début et à
-- la fin, 4 notes restent ensemble.
assert_no_count_cut = (score, label, total = 10, initial = 4, final = 4) ->
  notations = score.notations
  cuts = {}
  for k in *boundaries score
    cuts[k] = true
  starts = {}
  for k = 1, #notations
    starts[#starts + 1] = k if notations[k].firstOfParentheses
  for si, s in ipairs starts
    e = (starts[si + 1] or #notations + 1) - 1
    count = 0
    for k = s, e
      count += #(notations[k].notes or {})
    before = 0
    for k = s, e - 1
      before += #(notations[k].notes or {})
      continue unless cuts[k]
      next = notations[k + 1]
      continue if notations[k].isDivider or next.isClef or next.isDivider or next.firstOfParentheses
      if count < total or before < initial or count - before < final
        error "#{label} : syllabe coupée après #{before}/#{count} notes (borne #{k})"

-- Vérification indépendante de la géométrie d'une ligne : rien au-delà de la
-- largeur, aucune notation ni parole superposée, toutes les barres présentes.
assert_line_geometry = (score, label) ->
  dividers = 0
  for li, line in ipairs score.lines
    prevNotation = nil
    prevLyric = nil
    for k = line.notationsStartIndex + 1, line.notationsStartIndex + line.numNotationsOnLine
      n = score.notations[k]
      if n.isDivider
        dividers += 1
        assert n.bounds\right! <= line.staffRight + 0.01,
          "#{label} : barre hors largeur ligne #{li}"
      if prevNotation
        assert n.bounds.x >= prevNotation.bounds\right! - 0.01,
          "#{label} : notations superposées ligne #{li} (#{prevNotation.className}/#{n.className})"
      prevNotation = n
      for lyric in *(n.lyrics or {})
        if prevLyric and lyric.bounds.y == prevLyric.bounds.y
          assert lyric\getLeft! >= prevLyric\getRight! - 0.01,
            "#{label} : paroles superposées ligne #{li} (#{prevLyric.text}/#{lyric.text})"
        prevLyric = lyric
    last = score.notations[line.notationsStartIndex + line.numNotationsOnLine]
    if last
      if last.isDivider
        -- L'espace après une barre finale n'est pas dessiné : ne pas le compter.
        assert last.bounds\right! <= line.staffRight + 0.01,
          "#{label} : barre finale hors largeur ligne #{li}"
      else
        assert last.bounds\right! + (last.calculatedTrailingSpace or 0) <= line.staffRight + 0.01,
          "#{label} : ligne #{li} au-delà de la largeur"
  assert dividers > 0, "#{label} : aucune barre"

-- (1) Unisson dans un melisma : le gg reste ensemble ; quand la paire ne
--     tient pas sur la ligne, elle passe entière à la suivante ; si la paire
--     est plus large que la ligne, repli sur l'ancien comportement.
noCounts = { unbreakableSyllableNotes: 0, unbreakableInitialNotes: 0, unbreakableFinalNotes: 0 }
assert_same_line one_syllable("ghggf", 80, noCounts), 1, 2, "ghggf à 80 px"
pair = layout "name: Test;\n%%\n(g) A (ghggf) Test (::)", 80, noCounts
assert_same_line pair, 2, 3, "paire déplacée d'un bloc à 80 px"
assert_split one_syllable("ghggf", 40, noCounts), 1, 2, "ghggf à 40 px (repli)"

-- (2) Autres exemples de l'issue : ghhg, jvIHhg, ghh.
for notes in *{ "ghhg", "jvIHhg", "ghh" }
  score, ctxt = one_syllable notes, KOBO_WIDTH, noCounts
  checked = 0
  for k = 1, #score.notations - 1
    prev, next = score.notations[k], score.notations[k + 1]
    continue unless prev.notes and next.notes and prev.mapping == next.mapping
    continue unless prev.notes[#prev.notes].staffPosition == next.notes[1].staffPosition
    checked += 1
    assert CL.isUnbreakableBefore(ctxt, score, k), "#{notes} : unisson coupable en #{k}"
  assert checked > 0, "#{notes} : aucun unisson trouvé"

-- (3) Ictus : hgg'f reste insécable (l'ictus ne change pas la hauteur).
score, ctxt = one_syllable "hgg'f", KOBO_WIDTH, noCounts
assert CL.isUnbreakableBefore(ctxt, score, 1), "hgg'f : unisson coupé malgré l'ictus"

-- (4) Strophæ : sans espace explicite, le groupe à même hauteur reste
--     insécable ; « / » le rend sécable, « !/ » non.
score, ctxt = one_syllable "gssss", KOBO_WIDTH, noCounts
assert CL.isUnbreakableBefore(ctxt, score, 1), "strophæ sans espace : coupure permise à tort"
score, ctxt = one_syllable "gs/gs/gs/gs", KOBO_WIDTH, noCounts
assert not CL.isUnbreakableBefore(ctxt, score, 1), "strophæ avec / : coupure interdite à tort"
score, ctxt = one_syllable "gs!/gs", KOBO_WIDTH, noCounts
assert CL.isUnbreakableBefore(ctxt, score, 1), "strophæ avec !/ : coupure permise à tort"
-- Même règle pour deux notes ordinaires à l'unisson.
score, ctxt = one_syllable "g/g", KOBO_WIDTH, noCounts
assert not CL.isUnbreakableBefore(ctxt, score, 1), "g/g : coupure interdite à tort"
score, ctxt = one_syllable "g!/g", KOBO_WIDTH, noCounts
assert CL.isUnbreakableBefore(ctxt, score, 1), "g!/g : coupure permise à tort"
for notes in *{ "g//g", "g/[2]g" }
  score, ctxt = one_syllable notes, KOBO_WIDTH, noCounts
  assert not CL.isUnbreakableBefore(ctxt, score, 1), "#{notes} : coupure interdite à tort"
for notes in *{ "g/[0]g", "g/!g" }
  score, ctxt = one_syllable notes, KOBO_WIDTH, noCounts
  assert CL.isUnbreakableBefore(ctxt, score, 1), "#{notes} : coupure permise à tort"

-- (5) Option inverse : avec unisonBreakBehavior = "breakable", le gg de ghggf
--     peut de nouveau être coupé (comportement de gregorio actuel).
opts = { unisonBreakBehavior: "breakable" }
for key, value in pairs noCounts
  opts[key] = value
assert_split one_syllable("ghggf", 60, opts), 1, 2, "ghggf breakable à 60 px"

-- (5b) L'option passe par l'API publique render_svg (2e valeur : lignes) et
--      par gabc_engine.render (clé snake_case).
gabc_source = "name: Test;\n%%\n(g) A (ghggf) Test (::)"
default_svg = ex.render_svg gabc_source, 60, noCounts
breakable_svg = ex.render_svg gabc_source, 60, opts
assert default_svg != breakable_svg, "render_svg : l'option ne change pas les coupures"
require("gabc_env").set require("gabc_pure")
Engine = require "gabc_engine"
Engine.set_base_sizes 12, 18
engine_source = "name: Test;\n%%\n(g) A (h) B (ghghghhhghghgh) Long (::)"
engine_svg = Engine.render engine_source, 100, { unison_break_behavior: "breakable" }
engine_default = Engine.render engine_source, 100
assert engine_svg and engine_default and engine_svg != engine_default,
  "gabc_engine : option non transmise"

-- (6) \gresetunbreakablesyllablenotes : une syllabe de 12 notes ne se coupe
--     qu'entre la 4e et la 9e note.
score, ctxt = one_syllable "ghghghghghgh"
before = 0
for k = 1, #score.notations - 1
  prev, next = score.notations[k], score.notations[k + 1]
  before += #(prev.notes or {})
  count = before
  for j = k + 1, #score.notations
    count += #(score.notations[j].notes or {})
  continue if prev.isDivider or next.isClef or next.isDivider or next.firstOfParentheses
  blocked = count < 10 or before < 4 or count - before < 4
  assert CL.isUnbreakableBefore(ctxt, score, k) == blocked,
    "12 notes : borne #{k} (#{before}/#{count}) #{if blocked then 'doit être' else 'ne doit pas être'} bloquée"
-- Les valeurs sont paramétrables (notes séparées : une notation par note).
score, ctxt = one_syllable "g h g h g h g h g h g h"
ctxt.unbreakableSyllableNotes = 0
ctxt.unbreakableInitialNotes = 2
ctxt.unbreakableFinalNotes = 2
assert CL.isUnbreakableBefore(ctxt, score, 1), "initial=2 : borne 1 bloquée"
assert not CL.isUnbreakableBefore(ctxt, score, 2), "initial=2 : borne 2 libre"

-- (7) Cas réel : l'introït « Ad te levavi » à la largeur de la Kobo ne coupe
--     ni pressus ni syllabe, ne déborde pas, ne superpose ni notes ni paroles
--     et garde toutes ses barres, avec la police factice puis avec la mesure
--     FreeType réelle du moteur.
f = assert io.open "test/fixtures/ad-te-levavi.gabc", "rb"
source = f\read "*a"
f\close!
require "ffi/loadlib"
Font = require "gabc_font"
real = Font.load!
for font in *{ nil, real }
  label = if font then "Ad te levavi (police réelle)" else "Ad te levavi"
  score = layout source, KOBO_WIDTH, {}, font
  assert #score.lines > 3, "#{label} : une seule ligne ?"
  assert_no_pressus_cut score, label
  assert_no_count_cut score, label
  assert_line_geometry score, label

print "line_break_spec : ok"
