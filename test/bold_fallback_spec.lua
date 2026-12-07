-- Gras absent d'une famille : le <b> des intonations doit rester gras.
-- 1. Famille sans gras ni sœur : gras synthétique (contour + trait), et
--    l'avance mesurée suit le dessin (sinon la syllabe suivante est mangée).
-- 2. Famille à variante optique (« X Display O ») dont la famille de base
--    (« X O ») a un Bold : c'est cette face sœur qui mesure et dessine.
require "ffi/loadlib"
local Font = require "gabc_font"

local fontdir = assert(os.getenv("FONTDIR"), "FONTDIR absent")
local regular = fontdir .. "/noto/NotoSerif-Regular.ttf"
local bold = fontdir .. "/noto/NotoSerif-Bold.ttf"
for _, path in ipairs { regular, bold } do
    local f = io.open(path, "rb")
    assert(f, "police de test absente: " .. path)
    f:close()
end

local TEXT = "Dómi"

-- 1. Gras synthétique.
local synthetic = Font.load {
    family = "Spec Sans Gras",
    faces = { Regular = { path = regular, index = 0 } },
    key = "Spec Sans Gras|" .. regular,
}
local roman = synthetic.dictionary.Regular
local bold_measure = synthetic.dictionary.Bold
assert(bold_measure.synthetic_bold, "la famille sans Bold doit avoir un gras synthétique")
local roman_width = roman.layout(TEXT).advanceWidth
local bold_width = bold_measure.layout(TEXT).advanceWidth
local glyphs = #Font.codepoints(TEXT)
assert(math.abs((bold_width - roman_width) - Font.SYNTHETIC_BOLD * roman.unitsPerEm * glyphs) < 1e-6,
    "l'avance du gras doit ajouter une épaisseur de trait par glyphe")
assert(bold_width > roman_width, "le gras synthétique doit mesurer plus large que le romain")

-- Le tracé suit la mesure : même largeur, plus l'épaisseur du trait, et le
-- SVG porte le trait de la même couleur que le remplissage.
local size = 20
local d, width = bold_measure.outline(TEXT, size / bold_measure.unitsPerEm, 0, 0)
assert(d ~= "", "tracé gras vide")
assert(math.abs(width - bold_width * size / bold_measure.unitsPerEm) < 1e-6,
    "largeur du tracé différente de la mesure")
local svg = synthetic.outline(
    '<svg><text x="0" y="20" font-size="20"><tspan style="font-weight: bold;">' .. TEXT .. '</tspan></text></svg>')
assert(svg:find('stroke-width="0.4"', 1, true), "le SVG gras doit porter un trait de 2 % de l'em")
assert(svg:find('stroke="#000"', 1, true), "le trait doit reprendre la couleur du texte")

-- 2. Face sœur : FontList factice, « Spec Display O » n'a que la romaine,
-- « Spec O » a le Bold.
local fake = {
    fontdir = fontdir,
    fontinfo = {
        [regular] = {
            { name = "Spec Display O", bold = false, italic = false, index = 0 },
            { name = "Spec Text O", bold = false, italic = false, index = 0 },
        },
        [bold] = {
            { name = "Spec O", bold = true, italic = false, index = 0 },
        },
    },
    getFontList = function() end,
}
package.loaded.fontlist = fake
local sister = Font.load {
    family = "Spec Display O",
    faces = { Regular = { path = regular, index = 0 } },
}
assert(sister.dictionary.Bold.path == bold,
    "Bold attendu de la famille de base, obtenu: " .. tostring(sister.dictionary.Bold.path))
assert(not sister.dictionary.Bold.synthetic_bold, "la face sœur ne doit pas être synthétique")
assert(sister.dictionary.Bold.layout(TEXT).advanceWidth
    > sister.dictionary.Regular.layout(TEXT).advanceWidth,
    "la face sœur doit mesurer plus large que la romaine")
-- Le SVG est gravé avec la face sœur, pas avec un trait synthétique.
local sister_svg = sister.outline(
    '<svg><text x="0" y="20" font-size="20"><tspan style="font-weight: bold;">' .. TEXT .. '</tspan></text></svg>')
assert(not sister_svg:find("stroke-width", 1, true), "la face sœur ne doit pas être synthétique")
local sister_d = sister.dictionary.Bold.outline(
    TEXT, 20 / sister.dictionary.Bold.unitsPerEm, 0, 20)
assert(sister_svg:find('d="' .. sister_d .. '"', 1, true),
    "le tracé du SVG doit être celui de la face sœur")
local text_variant = Font.load {
    family = "Spec Text O",
    faces = { Regular = { path = regular, index = 0 } },
}
assert(text_variant.dictionary.Bold.path == bold, "« Text » doit aussi mener à la famille de base")
package.loaded.fontlist = nil

print("bold_fallback: gras synthétique et face sœur OK")
