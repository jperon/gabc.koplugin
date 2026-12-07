-- La taille du texte gravé est celle demandée, quelle que soit la police :
-- une police personnalisée porte son gabarit de style « {} » dans la famille
-- CSS, et la hauteur de son « em » varie (1000 pour les OTF/CFF Libertine,
-- 2048 pour les TTF). Ces mesures viennent de gabc_font, comparées à FreeType.
require "ffi/loadlib"
local ffi = require "ffi"
local FT = require "ffi/freetype"
require "ffi/freetype_h"
local Font = require "gabc_font"
local env = require "gabc_env"
local pure = require "gabc_pure"
local engine = require "gabc_engine"

local root = arg[0]:match("^(.*)/[^/]+$") or "."
root = root:match("^(.*)/test$") or "."
local fontdir = assert(os.getenv("FONTDIR"), "FONTDIR absent")

-- Polices : les Libertine OTF/TTF quand l'environnement les fournit (même
-- dessin, deux hauteurs d'em), sinon les polices CFF et TTF de KOReader.
local function first_existing(...)
    for i = 1, select("#", ...) do
        local path = select(i, ...)
        if path then
            local f = io.open(path, "rb")
            if f then f:close() return path end
        end
    end
end
local otf = assert(first_existing(
    os.getenv("GABC_PROBE_OTF"),
    fontdir .. "/urw/NimbusRomNo9L-Reg.cff"), "aucune police OTF/CFF pour la spec")
local ttf = assert(first_existing(
    os.getenv("GABC_PROBE_TTF"),
    fontdir .. "/noto/NotoSerif-Regular.ttf"), "aucune police TTF pour la spec")

local TEXT = "Dóminus"

local function codepoints(text)
    local out, i = {}, 1
    while i <= #text do
        local b = text:byte(i)
        local cp, len
        if b < 0x80 then
            cp, len = b, 1
        elseif b >= 0xF0 then
            cp = (b - 0xF0) * 0x40000 + (text:byte(i + 1) - 0x80) * 0x1000
                + (text:byte(i + 2) - 0x80) * 0x40 + (text:byte(i + 3) - 0x80)
            len = 4
        elseif b >= 0xE0 then
            cp = (b - 0xE0) * 0x1000 + (text:byte(i + 1) - 0x80) * 0x40
                + (text:byte(i + 2) - 0x80)
            len = 3
        elseif b >= 0xC0 then
            cp, len = (b - 0xC0) * 0x40 + (text:byte(i + 1) - 0x80), 2
        else
            cp, len = 0, 1
        end
        out[#out + 1] = cp
        i = i + len
    end
    return out
end

local function utf8_char(cp)
    if cp < 0x80 then
        return string.char(cp)
    elseif cp < 0x800 then
        return string.char(0xC0 + math.floor(cp / 0x40), 0x80 + cp % 0x40)
    elseif cp < 0x10000 then
        return string.char(0xE0 + math.floor(cp / 0x1000),
            0x80 + math.floor(cp / 0x40) % 0x40, 0x80 + cp % 0x40)
    end
    return string.char(0xF0 + math.floor(cp / 0x40000),
        0x80 + math.floor(cp / 0x1000) % 0x40,
        0x80 + math.floor(cp / 0x40) % 0x40, 0x80 + cp % 0x40)
end

local loaded = {}
local function load(path)
    if loaded[path] then return loaded[path] end
    local font = Font.load {
        family = "Spec",
        faces = { Regular = { path = path, index = 0 } },
        key = "Spec|" .. path,
    }
    local measure = assert(font.dictionary and font.dictionary.Regular,
        "police illisible : " .. path)
    loaded[path] = { font = font, measure = measure }
    return loaded[path]
end

-- Extrêmes d'un chemin SVG (les points de contrôle comptent : majorants).
local function path_extents(d)
    local min_x, max_x, min_y, max_y = math.huge, -math.huge, math.huge, -math.huge
    local numbers = {}
    for n in d:gmatch "([%-%d%.]+)" do numbers[#numbers + 1] = tonumber(n) end
    local i = 1
    while i + 1 <= #numbers do
        local x, y = numbers[i], numbers[i + 1]
        min_x, max_x = math.min(min_x, x), math.max(max_x, x)
        min_y, max_y = math.min(min_y, y), math.max(max_y, y)
        i = i + 2
    end
    return min_x, max_x, min_y, max_y
end

-- Référence FreeType : avance par FT_Get_Advance et bbox des métriques,
-- chargées sans échelle (unités de la police).
ffi.cdef "FT_Error FT_Get_Advance(FT_Face, FT_UInt, FT_Int32, FT_Fixed *);"
local ft = ffi.loadlib("freetype", "6")
local function freetype_reference(path)
    local size = FT.newFaceSize(path, 16, 0)
    local face = size.face
    local flags = bit.bor(ft.FT_LOAD_NO_SCALE, ft.FT_LOAD_NO_HINTING)
    local pen, min_x, max_y, min_y = 0, math.huge, -math.huge, math.huge
    local advance = ffi.new("FT_Fixed[1]")
    for _, cp in ipairs(codepoints(TEXT)) do
        local index = ft.FT_Get_Char_Index(face, cp)
        assert(ft.FT_Get_Advance(face, index, flags, advance) == 0, "FT_Get_Advance a échoué")
        assert(ft.FT_Load_Glyph(face, index, flags) == 0, "FT_Load_Glyph a échoué")
        local metrics = face.glyph.metrics
        local width, height = tonumber(metrics.width), tonumber(metrics.height)
        if width > 0 and height > 0 then
            min_x = math.min(min_x, pen + tonumber(metrics.horiBearingX))
            max_y = math.max(max_y, tonumber(metrics.horiBearingY))
            min_y = math.min(min_y, tonumber(metrics.horiBearingY) - height)
        end
        pen = pen + tonumber(advance[0])
    end
    return {
        unitsPerEm = tonumber(face.units_per_EM),
        advance = pen,
        bbox = { minX = min_x, maxY = max_y, height = max_y - min_y },
    }
end

-- 1. gabc_font lit la même chose que FreeType, pour CFF comme pour TTF.
local widths = {}
for _, path in ipairs { otf, ttf } do
    local measure = load(path).measure
    local ref = freetype_reference(path)
    assert(measure.unitsPerEm == ref.unitsPerEm,
        string.format("%s : unitsPerEm %s au lieu de %s", path,
            tostring(measure.unitsPerEm), tostring(ref.unitsPerEm)))
    local layout = measure.layout(TEXT)
    assert(layout.advanceWidth == ref.advance,
        string.format("%s : avance %d au lieu de %d", path,
            layout.advanceWidth, ref.advance))
    assert(layout.bbox.minX == ref.bbox.minX and layout.bbox.maxY == ref.bbox.maxY
        and layout.bbox.height == ref.bbox.height,
        path .. " : bbox différente de FreeType")
    widths[path] = layout.advanceWidth * 20 / measure.unitsPerEm
end

-- 2. Même dessin en OTF et TTF (Libertine) : même largeur en px au même corps.
local function is_libertine(path)
    return path:match "LinLibertine" ~= nil
end
local same_design = is_libertine(otf) and is_libertine(ttf)
if same_design then
    local ratio = math.abs(widths[otf] - widths[ttf]) / math.max(widths[otf], widths[ttf])
    assert(ratio <= 0.05, string.format(
        "largeur de « %s » incohérente entre OTF et TTF : %.2f px contre %.2f px (%.1f %%)",
        TEXT, widths[otf], widths[ttf], ratio * 100))
else
    print(string.format("font_scale: OTF/TTF de dessin différent (%s, %s) : contrôle de largeur croisée ignoré",
        otf:match "[^/]+$", ttf:match "[^/]+$"))
end

-- 3. Avances strictement croissantes et aucun recouvrement entre glyphes.
for _, path in ipairs { otf, ttf } do
    local measure = load(path).measure
    local pen = 0
    local previous_right = nil
    for _, cp in ipairs(codepoints(TEXT)) do
        local char = utf8_char(cp)
        local d = measure.outline(char, 1 / measure.unitsPerEm, 0, 0)
        local min_x, max_x = path_extents(d)
        local advance = measure.layout(char).advanceWidth
        assert(advance > 0, path .. " : avance nulle")
        if previous_right then
            assert(pen + min_x >= previous_right - 0.001 * measure.unitsPerEm,
                string.format("%s : recouvrement à « %s » (%.2f < %.2f)",
                    path, char, pen + min_x, previous_right))
        end
        previous_right = pen + max_x
        pen = pen + advance
    end
    assert(pen == measure.layout(TEXT).advanceWidth,
        path .. " : avances de préfixe incohérentes")
end

-- 4. Le texte gravé garde la taille demandée : la famille personnalisée porte
-- « {} » et les tailles viennent des classes CSS (inline_text_styles), pas
-- d'un attribut font-size sur chaque <text>.
local injected = engine.inline_text_styles(
    '<svg><style>.lyric{font-family:Spec{};font-size:16.2px}.dropCap{font-family:Spec{};font-size:72px}</style>'
    .. '<text class="lyric"><tspan>x</tspan></text><text class="dropCap"><tspan>D</tspan></text></svg>',
    "Spec{}")
assert(injected:find('class="lyric" font-family="Spec{}" font-size="16.2"', 1, true),
    "inline_text_styles perd la taille quand la famille contient « {} »")
assert(injected:find('class="dropCap" font-family="Spec{}" font-size="72"', 1, true),
    "inline_text_styles perd la taille de la lettrine")

-- 5. Le style inline prime sur l'attribut et « px » est absolu.
local function outline_height(font, fragment)
    local d = assert(font.outline("<svg>" .. fragment .. "</svg>"):match 'd="([^"]*)"',
        "aucun tracé pour " .. fragment)
    local _, _, y0, y1 = path_extents(d)
    return y1 - y0
end
local outline_font = load(otf).font
local outline_measure = load(otf).measure
local expected_40 = outline_measure.layout("D").bbox.height * 40 / outline_measure.unitsPerEm
local by_attribute = outline_height(outline_font, '<text x="0" y="0" font-size="40"><tspan>D</tspan></text>')
local by_style = outline_height(outline_font, '<text x="0" y="0" style="font-size: 40px;"><tspan>D</tspan></text>')
assert(math.abs(by_attribute - expected_40) < 0.5, "taille par attribut inattendue")
assert(math.abs(by_style - expected_40) < 0.5, string.format(
    "style font-size: 40px dessiné à %.1f px au lieu de %.1f", by_style, expected_40))

-- 6. Rendu complet : la lettrine est présente et le lyrique garde sa taille.
local deps = setmetatable({}, { __index = pure })
deps.load_font = function(text_font) return Font.load(text_font) end
deps.font_sizes = function() return 12, 60 end
deps.scale = function(n) return n end
env.set(deps)

local source = "initial-style: 2;\n%%\n(c4) Dó(f)mi(g)nus(h) (::)\n"
local function render(path, family)
    local svg = assert(engine.render(source, 400, {
        text_font = { family = family, path = path, index = 0 },
    }), "rendu vide pour " .. path)
    local body = assert(svg:match("</defs>(.*)$"), "SVG sans contenu")
    -- La lettrine porte un groupe de style avec la taille ajustée aux lignes,
    -- puis son tracé.
    local drop_size, drop = body:match '<g style="font%-size: ([-%d%.]+)px;">%s*<path d="([^"]*)"'
    assert(drop, "lettrine absente du SVG")
    local _, _, drop_y0, drop_y1 = path_extents(drop)
    -- Première syllabe lyrique : premier tracé du premier élément Punctum.
    local lyric = assert(body:match '<g class="ChantNotationElement Punctum"[^>]*>%s*<path d="([^"]*)"',
        "première syllabe absente du SVG")
    local _, _, lyric_y0, lyric_y1 = path_extents(lyric)
    return tonumber(drop_size), drop_y1 - drop_y0, lyric_y1 - lyric_y0
end
local drop_size_otf, drop_otf, lyric_otf = render(otf, "Spec OTF")
local drop_size_ttf, drop_ttf, lyric_ttf = render(ttf, "Spec TTF")
-- 60 px de base : lyrique 54 px (x-height ≈ 23 px), lettrine ajustée aux
-- lignes (≥ 40 px). À 16 px imposés on mesurerait ≈ 7 px et ≈ 11 px.
assert(drop_size_otf > 60, string.format("taille de lettrine OTF non appliquée : %.1f px", drop_size_otf))
assert(drop_size_ttf > 60, string.format("taille de lettrine TTF non appliquée : %.1f px", drop_size_ttf))
assert(lyric_otf > 15, string.format("lyrique OTF trop petit : %.1f px (attendu ≈ 23)", lyric_otf))
assert(lyric_ttf > 15, string.format("lyrique TTF trop petit : %.1f px (attendu ≈ 23)", lyric_ttf))
assert(drop_otf > 40, string.format("lettrine OTF trop petite : %.1f px", drop_otf))
assert(drop_ttf > 40, string.format("lettrine TTF trop petite : %.1f px", drop_ttf))
local drop_ratio = math.abs(drop_otf - drop_ttf) / math.max(drop_otf, drop_ttf)
if same_design then
    assert(drop_ratio <= 0.05, string.format(
        "lettrine incohérente entre OTF et TTF : %.1f px contre %.1f px", drop_otf, drop_ttf))
end

print(string.format("font_scale: upem %d/%d, « %s » %.2f/%.2f px, lettrine %.1f/%.1f px (style %.1f/%.1f), lyrique %.1f/%.1f px OK",
    load(otf).measure.unitsPerEm, load(ttf).measure.unitsPerEm, TEXT,
    widths[otf], widths[ttf], drop_otf, drop_ttf, drop_size_otf, drop_size_ttf, lyric_otf, lyric_ttf))
