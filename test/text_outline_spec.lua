-- Le texte gravé (gabc_font.outline) doit rester là où la mise en page l'a
-- mesuré : les attributs x/y des <text>/<tspan> ne doivent pas être confondus
-- avec le suffixe de source-index="…". Sinon toutes les syllabes sont gravées
-- au même x (chevauchement) et la lettrine centrée déborde à gauche du cadre.
--
-- Polices : Libertine OTF (GABC_PROBE_OTF) et Noto Serif TTF (FONTDIR), deux
-- formats et deux hauteurs d'em différents.
require "ffi/loadlib"
local Font = require "gabc_font"

local root = arg[0]:match("^(.*)/[^/]+$") or "."
root = root:match("^(.*)/test$") or "."
local fontdir = assert(os.getenv("FONTDIR"), "FONTDIR absent")

local function first_existing(...)
    for i = 1, select("#", ...) do
        local path = select(i, ...)
        if path then
            local f = io.open(path, "rb")
            if f then
                f:close()
                return path
            end
        end
    end
end

local FONTS = {
    {
        name = "Libertine OTF",
        path = assert(first_existing(
            os.getenv("GABC_PROBE_OTF"),
            fontdir .. "/urw/NimbusRomNo9L-Reg.cff"), "aucune police OTF/CFF"),
    },
    {
        name = "Noto Serif TTF",
        path = assert(first_existing(
            fontdir .. "/noto/NotoSerif-Regular.ttf"), "NotoSerif-Regular.ttf absent"),
    },
}

local SIZE = 43

local function load(path)
    local font = Font.load {
        family = "Spec",
        faces = { Regular = { path = path, index = 0 } },
        key = "Spec|" .. path,
    }
    return font, assert(font.dictionary and font.dictionary.Regular,
        "police illisible : " .. path)
end

-- BBox d'un chemin SVG en coordonnées absolues (contour_path n'émet que des
-- paires x y après M/L/Q/C/Z).
local function path_bbox(d)
    local min_x, max_x = math.huge, -math.huge
    local numbers = {}
    for n in d:gmatch "([%-%d%.]+)" do numbers[#numbers + 1] = tonumber(n) end
    local i = 1
    while i + 1 <= #numbers do
        local x = numbers[i]
        min_x, max_x = math.min(min_x, x), math.max(max_x, x)
        i = i + 2
    end
    return min_x, max_x
end

-- BBox de chaque <path> produit, dans l'ordre du document.
local function outlined_bboxes(font, svg)
    local out = assert(font.outline(svg), "aucun tracé produit")
    local boxes = {}
    for d in out:gmatch '<path d="([^"]*)"' do
        local min_x, max_x = path_bbox(d)
        boxes[#boxes + 1] = { min_x = min_x, max_x = max_x }
    end
    return boxes
end

local function text_element(x, anchor, size, index, content)
    return string.format(
        '<text source-index="%d" x="%s" y="60" class="lyric" text-anchor="%s" ' ..
        'font-size="%d"><tspan source-index="0">%s</tspan></text>',
        index, x, anchor, size, content)
end

for _, font_spec in ipairs(FONTS) do
    local font, measure = load(font_spec.path)
    local scale = SIZE / measure.unitsPerEm

    -- Deux syllabes successives : la seconde commence après la largeur
    -- mesurée de la première, plus une espace. Leurs contours ne doivent
    -- pas se recouvrir.
    local first = "Dómi"
    local second = "ne,"
    local width = measure.layout(first).advanceWidth * scale
    local x1, x2 = 40, 40 + width + 5
    local boxes = outlined_bboxes(font,
        '<svg xmlns="http://www.w3.org/2000/svg">' ..
        text_element(x1, "start", SIZE, 6, first) ..
        text_element(x2, "start", SIZE, 10, second) .. "</svg>")
    assert(#boxes == 2, font_spec.name .. " : deux syllabes attendues, " .. #boxes .. " tracées")
    assert(boxes[2].min_x >= boxes[1].max_x,
        string.format("%s : syllabes superposées (fin %.2f > début %.2f)",
            font_spec.name, boxes[1].max_x, boxes[2].min_x))

    -- Lettrine centrée en x=60 dans un cadre de 120 px : entièrement visible.
    boxes = outlined_bboxes(font,
        '<svg xmlns="http://www.w3.org/2000/svg">' ..
        '<text source-index="5" x="60" y="60" class="dropCap" text-anchor="middle" ' ..
        'font-size="100"><tspan source-index="0">D</tspan></text></svg>')
    assert(#boxes == 1, font_spec.name .. " : une lettrine attendue")
    assert(boxes[1].min_x >= 0 and boxes[1].max_x <= 120,
        string.format("%s : lettrine hors cadre (x %.2f..%.2f)",
            font_spec.name, boxes[1].min_x, boxes[1].max_x))
end

print "text_outline_spec : ok"
