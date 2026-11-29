-- Pagination du visualiseur : découpes entre lignes de chant et repli.
-- Aucun FFI n'est nécessaire ici : gabc_engine charge MuPDF à l'ouverture.

Engine = require "gabc_engine"
Exsurge = require "exsurge"

ROOT = "."
here = debug.getinfo(1, "S").source
here = here\sub 2 if here\sub(1, 1) == "@"
found = here\match "^(.*)/test/[^/]+$"
ROOT = found if found

read = (name) ->
  f = assert io.open ROOT .. "/test/reference/" .. name .. ".svg", "r"
  svg = f\read "*a"
  f\close!
  svg

-- (1) Vrai SVG du corpus : frontières au milieu des lignes, pages étanches.
svg = read "fixture-ad-te-domine-verse-1"
w, h = Engine.parse_size svg
assert w == 400 and h > 700, "dimensions SVG inattendues: #{w}x#{h}"
ys = Engine.line_positions svg
assert #ys == 8, "attendu 8 lignes de chant, obtenu #{#ys}"
bounds = Engine.page_bounds svg, 800, 1100, 60
assert #bounds >= 2, "attendu au moins 2 pages, obtenu #{#bounds}"
capacity = 1040 / (800 / w)
prev = 0
for i, b in ipairs bounds
  assert b[1] == prev, "page #{i} ne commence pas où la précédente finit"
  assert b[2] > b[1], "page #{i} vide"
  assert b[2] - b[1] <= capacity + 0.001,
    "page #{i} trop haute: #{b[2] - b[1]} > #{capacity}"
  -- Une frontière ne doit pas passer au milieu d'une portée (à +/- 8 unités).
  for y in *ys
    assert math.abs(b[1] - y) > 8 or b[1] == 0,
      "frontière sur la ligne de chant #{y}"
  prev = b[2]
assert prev == h, "la dernière page ne couvre pas la fin du SVG"
piece = Engine.svg_for_page svg, bounds[1][1], bounds[1][2]
assert (piece\find('height="' .. bounds[1][2] .. '"', 1, true)),
  "hauteur de page non réécrite"
assert (piece\find('viewBox="0 0 400 ' .. bounds[1][2] .. '"', 1, true)),
  "viewBox non réécrit"
assert (piece\match "<defs"), "defs perdus"
assert #Engine.line_positions(piece) == #ys, "contenu des lignes altéré"

-- (2) Sans lignes, découpe à la hauteur d'écran ; un trou trop grand est
--     aussi subdivisé (aucune page ne peut dépasser la capacité).
plain = '<svg xmlns="http://www.w3.org/2000/svg" width="400" height="1000" ' ..
  'viewBox="0 0 400 1000"><g><g class="Titles"></g></g></svg>'
b2 = Engine.page_bounds plain, 400, 400, 0
assert #b2 == 3, "attendu 3 pages sans lignes, obtenu #{#b2}"
assert ((b2[1][1] == 0 and b2[1][2] == 400 and b2[2][2] == 800 and b2[3][2] == 1000)), "découpe de repli incorrecte"
one = '<svg width="400" height="1000"><g class="chantLine" ' ..
  'transform="translate(0,500)"></g></svg>'
b3 = Engine.page_bounds one, 400, 400, 0
assert (#b3 == 3 and b3[1][2] == 400 and b3[2][1] == 400),
  "une ligne isolée doit encore être découpée"

-- (3) Le shim provisoire renvoie l'oracle du corpus, et refuse un autre nom.
f = assert io.open ROOT .. "/test/corpus/fixture-ad-te-domine-verse-1.gabc", "r"
source = f\read "*a"
f\close!
got = Exsurge.render_svg source, 400,
  {path: ROOT .. "/test/corpus/fixture-ad-te-domine-verse-1.gabc"}
assert got == svg, "le shim ne renvoie pas le SVG de référence"
ok, err = pcall Exsurge.render_svg, source, 400, {path: "/tmp/inconnu.gabc"}
assert not ok and (tostring(err)\match "moteur non port"),
  "un fichier hors corpus doit être refusé: #{tostring err}"

print "viewer_spec: OK"
