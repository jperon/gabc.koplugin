-- Gras et italique des syllabes : la mesure du texte doit employer le dessin
-- du style (Bold/Italic/BoldItalic), pas le romain. Sinon le texte gras,
-- dessiné plus large, chevauche la syllabe suivante. Les propriétés d'un span
-- sont une liste ordonnée {clé, valeur} (TextSpan\mergedProperties) : c'est
-- cette forme que la mesure doit savoir lire.
local E = require "exsurge.init"
local Drawing, Chant = E.Drawing, E.Chant
local Gabc = require "exsurge.gabc"
local Font = require "gabc_font"
local tones = require "gabc_tones"

local pass, total = 0, 0
local function check(ok, label)
    total = total + 1
    if ok then
        pass = pass + 1
    else
        io.write("FAIL " .. tostring(label) .. "\n")
    end
end

-- 1. Propriétés ordonnées lues comme un dictionnaire.
local A = Drawing.A
check(Drawing.getFontFilenameForProperties(A("font-weight", "bold"), "F{}") == "FBold",
    "gras : dessin Bold demandé")
check(Drawing.getFontFilenameForProperties(A("font-style", "italic"), "F{}") == "FItalic",
    "italique : dessin Italic demandé")
check(Drawing.getFontFilenameForProperties(A("font-weight", "bold", "font-style", "italic"), "F{}") == "FBoldItalic",
    "gras italique : dessin BoldItalic demandé")
check(Drawing.getFontFilenameForProperties(A("font-weight", "bold"), "serif") == "serif",
    "famille sans {} : url inchangée")

-- 2. Mise en page du Ps 109 v. 1, ton 1g, EUOUAE de « Tota pulchra » (2922),
-- avec un gras volontairement très large : la largeur mesurée doit être celle
-- du gras et aucune syllabe ne doit chevaucher la suivante.
local G2922 = [[(c4) TO(f')ta(f) pul(h)chra(h) es(ixi') Ma(g)rí(g)a,(f_h) *(;) et(hf~) má(g)cu(f)la(d) o(f)ri(e')gi(f)ná(gh)lis(ghg___) (,) non(fe) est(fg) in(ef~) te.(d.) (::) <eu>E(h) u(h) o(g) u(f) a(g) e.</eu>(ghg.) (::)]]
local gabc = assert(tones.psalm_verse(
    "Dixit Dóminus Dómino meo * Sede a dextris meis", "1",
    { intone = true, difference = "g", euouae = G2922 }))

local font = Font.load()
local wide_units = 1400
local wide = {
    unitsPerEm = 1000,
    layout = function(text)
        return {
            advanceWidth = wide_units * E.js.length16(text),
            bbox = { minX = 0, maxY = 700, height = 900 },
        }
    end,
}
font.dictionary.Bold = wide

local fontSize = 18
local ctxt = Drawing.ChantContext.new()
ctxt:setFont("serif", fontSize, {}, font.dictionary)
ctxt:setGlyphScaling(6.25 / ctxt.glyphPunctumWidth)
local mappings = Gabc.createMappingsFromSource(ctxt, gabc)
local score = Chant.ChantScore.new(ctxt, mappings, false)
score:performLayout(ctxt)
score:layoutChantLines(ctxt, 400)

local lyrics = {}
for _, line in ipairs(score.lines) do
    for idx = line.notationsStartIndex, line.notationsStartIndex + line.numNotationsOnLine - 1 do
        local n = score.notations[idx + 1]
        local lyr = n.lyrics and n.lyrics[1]
        if lyr then
            lyrics[#lyrics + 1] = { notation = n, lyric = lyr, class = n.cssClass or n.className, line = line }
        end
    end
end
check(#lyrics > 10, "Ps 109 : syllabes gravées (" .. #lyrics .. ")")

-- Aucune syllabe ne chevauche la suivante, à l'intérieur d'une ligne.
local worst = -math.huge
for i = 1, #lyrics - 1 do
    if lyrics[i].line == lyrics[i + 1].line then
        local right = lyrics[i].notation.bounds.x + lyrics[i].lyric.bounds.x + lyrics[i].lyric.bounds.width
        local left = lyrics[i + 1].notation.bounds.x + lyrics[i + 1].lyric.bounds.x
        worst = math.max(worst, right - left)
    end
end
check(worst <= 0.01, string.format("Ps 109 : aucune syllabe ne chevauche la suivante (max %.2f)", worst))

-- Aucune syllabe sur une barre (le texte d'après notes deviendrait la
-- syllabe de la barre, avec un tiret de liaison parasite).
local on_bar = false
for _, entry in ipairs(lyrics) do
    if entry.class:find("Bar") ~= nil then on_bar = true end
end
check(not on_bar, "Ps 109 : aucune syllabe portée par une barre")

-- La largeur d'un Dó gras est celle du gras synthétique, pas du romain.
local lyricSize = ctxt.textStyles.lyric.size
local bold = Drawing.Lyric.new(ctxt, "<b>Dó</b>", Drawing.LyricType.SingleSyllable)
local expected = wide_units * E.js.length16("Dó") * lyricSize / 1000
check(math.abs(bold.widthWithoutConnector - expected) < 0.5,
    string.format("Dó gras mesuré en gras (%.2f au lieu de %.2f)", bold.widthWithoutConnector, expected))
local roman = Drawing.Lyric.new(ctxt, "Dó", Drawing.LyricType.SingleSyllable)
check(math.abs(roman.widthWithoutConnector - font.dictionary.Regular.layout("Dó").advanceWidth * lyricSize / 1000) < 0.5,
    "Dó romain mesuré en romain")
check(bold.widthWithoutConnector > roman.widthWithoutConnector + 1, "le gras est plus large que le romain")
check(lyrics[#lyrics].lyric.needsConnector == false,
    "Ps 109 : pas de tiret après la dernière syllabe")

print(string.format("lyric_spacing_spec: %d/%d OK", pass, total))
return assert(pass == total, tostring(total - pass) .. " échecs")
