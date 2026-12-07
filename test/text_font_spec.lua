-- Texte de partition gravé avec la police demandée (office cum cantu) :
-- gabc_font mesure et dessine le même fichier, gabc_api la transmet au moteur
-- et l'ajoute à l'empreinte du cache. MuPDF ne sait dessiner que les familles
-- génériques d'un SVG : le texte doit donc sortir en tracés <path>.
require "ffi/loadlib"
local api = require "gabc_api"
local Font = require "gabc_font"

local root = arg[0]:match("^(.*)/[^/]+$") or "."
root = root:match("^(.*)/test$") or "."
local fontdir = assert(os.getenv("FONTDIR"), "FONTDIR absent")
local noto = fontdir .. "/noto/NotoSerif-Regular.ttf"
assert(io.open(noto, "rb"), "police de test absente: " .. noto)

-- Identité de la police : famille + fichier de chaque variante.
local text_font = {
    family = "Noto Serif",
    faces = { Regular = { path = noto, index = 0 } },
    key = "Noto Serif|Regular=" .. noto .. "#0",
}
local font = Font.load(text_font)
assert(font.outline, "la police chargée doit savoir convertir le texte en tracés")
assert(font.family == "Noto Serif{}", "famille exsurge inattendue: " .. tostring(font.family))

-- La mesure de la police demandée diffère de celle de MuPDF (Times/Nimbus).
local times = Font.load()
assert(font.dictionary.Regular.unitsPerEm > 0)
assert(times.dictionary.Regular.unitsPerEm > 0)
local text = "Kyrie"
local noto_width = font.dictionary.Regular.layout(text).advanceWidth
local times_width = times.dictionary.Regular.layout(text).advanceWidth
assert(noto_width ~= times_width, "la largeur doit venir de la police demandée")

-- Le contour couvre la même avance que la mesure (la justification en dépend).
local size = 20
local d, width = font.dictionary.Regular.outline(text, size / font.dictionary.Regular.unitsPerEm, 0, 0, 0)
assert(type(d) == "string" and d ~= "", "tracé vide")
assert(math.abs(width - noto_width * size / font.dictionary.Regular.unitsPerEm) < 1e-6,
    "avance du tracé différente de la mesure")

-- Le SVG ne garde aucun <text> : MuPDF ne verrait que Times de toute façon.
local svg = '<svg><text x="10" y="20" font-size="20"><tspan style="font-style: italic;">ABC</tspan></text></svg>'
local outlined = font.outline(svg)
assert(outlined:find("<path", 1, true), "aucun tracé produit")
assert(not outlined:find("<text", 1, true), "texte non converti")
assert(outlined:find('<g style="font-style: italic;">', 1, true), "style de texte perdu")

-- L'ancrage du SVG est respecté : le milieu du mot est centré sur x.
local middle = font.outline('<svg><text x="100" y="20" font-size="20" text-anchor="middle"><tspan>Kyrie</tspan></text></svg>')
local x0 = tonumber(middle:match('d="M%s*([%-%d%.]+)'))
local expected_width = noto_width * size / font.dictionary.Regular.unitsPerEm
assert(math.abs(x0 - (100 - expected_width / 2)) < 1,
    string.format("ancre milieu: x=%s au lieu de %s", tostring(x0), tostring(100 - expected_width / 2)))

-- Police introuvable : repli sur la police actuelle, sans erreur.
local fallback = Font.load({ family = "Police Inexistante",
    faces = { Regular = { path = "/nonexistent/police.ttf", index = 0 } },
    key = "Police Inexistante|absent" })
assert(fallback.family == "serif", "le repli doit être la police MuPDF")
assert(fallback.outline == nil, "aucun texte à convertir avec la police par défaut")

-- API : la police entre dans l'empreinte et ne change pas l'appel suivant.
local cache = root .. "/tmp/text-font-cache"
os.execute("rm -rf '" .. cache .. "'; mkdir -p '" .. cache .. "'")
local gabc = "(c4) Al(f)le(f)lu(fg)ia.(g.) (::)\n"
local opts = { width_px = 640, cache_dir = cache, staff_line_red = false }
local plain = assert(api.render_png(gabc, opts))
local engraved = assert(api.render_png(gabc, {
    width_px = 640, cache_dir = cache, staff_line_red = false, text_font = text_font,
}))
assert(plain ~= engraved, "la police doit entrer dans l'empreinte du cache")
assert(api.path_for(gabc, {
    width_px = 640, cache_dir = cache, staff_line_red = false, text_font = text_font,
}) == engraved, "path_for doit nommer comme render_png")
local again = assert(api.render_png(gabc, {
    width_px = 640, cache_dir = cache, staff_line_red = false, text_font = text_font,
}))
assert(again == engraved, "nom de cache instable pour la même police")
print("text_font: métriques, tracés, ancrage, repli et empreinte OK")
