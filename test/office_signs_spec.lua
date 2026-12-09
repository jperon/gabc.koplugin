-- Signes d'office ℣ (U+2123) / ℟ (U+211F) : la police du texte les dessine
-- quand elle les a ; sinon gabc_font trace la lettre V/R et la barre. La
-- notation GABC standard <sp>V/</sp>/<sp>R/</sp> arrive ici comme « V. »/« R. »
-- dans la police de signes d'exsurge (absente du plugin) : elle doit donner
-- exactement le même dessin que les caractères Unicode.
require "ffi/loadlib"
local Font = require "gabc_font"

local fontdir = assert(os.getenv("FONTDIR"), "FONTDIR absent")
local noto = fontdir .. "/noto/NotoSerif-Regular.ttf"
local nimbus = fontdir .. "/urw/NimbusRomNo9L-Reg.cff"
assert(io.open(noto, "rb"), "police de test absente: " .. noto)
assert(io.open(nimbus, "rb"), "police de test absente: " .. nimbus)

local function load(path, name)
    return Font.load { family = name, faces = { Regular = { path = path, index = 0 } }, key = name }
end

local function outline(font, text)
    return (font.dictionary.Regular.outline(text, 20 / font.dictionary.Regular.unitsPerEm, 0, 0, 0))
end

local function contours(d)
    local n = 0
    for _ in d:gmatch "M" do n = n + 1 end
    return n
end

-- Nimbus (police MuPDF) n'a ni ℣ ni ℟ : c'est le cas « aucune police ne les
-- a », où le signe doit rester lisible (V/R barré), à la largeur de V/R.
local nimbus_font = load(nimbus, "Nimbus")
for _, pair in ipairs { { "℣", "V" }, { "℟", "R" } } do
    local sign, letter = pair[1], pair[2]
    local measure = nimbus_font.dictionary.Regular
    assert(measure.layout(sign).advanceWidth == measure.layout(letter).advanceWidth,
        sign .. " : avance différente de " .. letter)
    local sign_d, letter_d = outline(nimbus_font, sign), outline(nimbus_font, letter)
    assert(sign_d:sub(1, #letter_d) == letter_d,
        sign .. " : la lettre " .. letter .. " n'est pas reprise telle quelle")
    assert(contours(sign_d) == contours(letter_d) + 1,
        sign .. " : barre absente (contours " .. contours(sign_d) .. ")")
end

-- Noto Serif a les vrais glyphes : ils sont dessinés tels quels, sans barre
-- ajoutée (le nombre de contours reste celui de la police).
local noto_font = load(noto, "Noto Serif")
for _, sign in ipairs { "℣", "℟" } do
    local d = outline(noto_font, sign)
    assert(d ~= "", sign .. " : tracé vide")
    assert(d ~= outline(noto_font, sign == "℣" and "V" or "R"),
        sign .. " : le glyphe de la police doit être utilisé, pas la lettre")
end

-- <sp>V/</sp> -> « V. » en Exsurge Characters : même tracé que ℣, et le point
-- reste un point.
local function span_path(font, style, text)
    local svg = '<svg><text x="0" y="0" font-size="20"><tspan' ..
        (style and (' style="' .. style .. '"') or "") .. ">" .. text ..
        "</tspan></text></svg>"
    local out = font.outline(svg)
    return out:match 'd="([^"]*)"'
end

for _, pair in ipairs({ { "v.", "℣." }, { "V.", "℣." }, { "r.", "℟." }, { "R.", "℟." } }) do
    local sign, glyph = pair[1], pair[2]
    assert(span_path(nimbus_font, [[font-family: 'Exsurge Characters';]], sign) ==
        span_path(nimbus_font, nil, glyph),
        "<sp>…</sp> " .. sign .. " : tracé différent de " .. glyph)
end
assert(span_path(nimbus_font, [[font-family: 'Exsurge Characters';]], "a.") ==
    span_path(nimbus_font, nil, "a."), "a/ ne doit pas devenir un signe d'office")

print("office_signs: glyphe réel, lettre barrée et <sp>V/</sp>/<sp>R/</sp> OK")
