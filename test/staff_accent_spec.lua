-- Couleur des accents : annotation du mode, <c>…</c> et astérisques de chœur
-- suivent la couleur des lignes de portée (même source, staff_line_color) ;
-- en noir ils deviennent noirs, et sans option rien ne change.
--   sh test/run.sh test/staff_accent_spec.lua

local ffi = require "ffi"
require "ffi/loadlib"
local X = require "exsurge"
local api = require "gabc_api"
local Png = require "ffi/png"

local root = (debug.getinfo(1, "S").source:match("@(.*/)") or "./"):gsub("test/$", "")
if root == "" then root = "./" end

local src = [==[
name:Accents;
mode:8;
%%
(c4) Al(c) ** le(f) <c>lú</c>(fg) * ia.(g.) (::)
]==]

local opts = {useDropCap = true, dropCapLines = 2, mode = "8"}
local function render(color)
    local o = {}
    for k, v in pairs(opts) do o[k] = v end
    if color then o.staff_line_color = color end
    return assert(X.render_svg(src, 400, o))
end

local plain = render(nil)
local red = render("#ff0000")
local black = render("#000000")
assert(red ~= plain and black ~= plain, "la couleur doit changer le rendu")
assert(render("#ff0000") == red, "rendu instable")

-- Annotation : la couleur de la portée est posée sur les spans de l'annotation
-- (MuPDF ne lit que ceux-là ; le style de l'oracle n'a aucune propriété).
local function annotation(svg)
    return svg:match('<text[^>]*class="annotation"[^>]*>.-</text>')
end
assert(annotation(plain), "annotation absente")
assert(not annotation(plain):find("fill", 1, true),
    "sans option, l'annotation garde le style de l'oracle")
assert(annotation(red):find("fill: #ff0000", 1, true),
    "annotation non rouge : " .. annotation(red))
assert(annotation(black):find("fill: #000000", 1, true),
    "annotation non noire : " .. annotation(black))
assert(not black:find("#ff0000", 1, true), "du rouge survit en noir")

-- <c>…</c> : la balise couleur de Gregorio est une rubrique ; elle prend la
-- même couleur que les lignes. Par défaut elle garde le rouge de l'oracle.
local function rubric(svg)
    local out = {}
    for open in svg:gmatch("(<tspan[^>]*)>") do
        if open:find('class="rubric"', 1, true) then out[#out + 1] = open end
    end
    return out
end
assert(#rubric(plain) > 0, "<c> non rendu")
for _, span in ipairs(rubric(plain)) do
    assert(span:find("fill: #d00", 1, true), "rubrique par défaut : " .. span)
end
for _, span in ipairs(rubric(red)) do
    assert(span:find("fill: #ff0000", 1, true), "rubrique non rouge : " .. span)
end
for _, span in ipairs(rubric(black)) do
    assert(span:find("fill: #000000", 1, true), "rubrique non noire : " .. span)
end
assert(not black:find("#d00", 1, true), "le rouge de rubrique survit en noir")

-- Astérisques * et ** (changement de chœur) : spans de texte ordinaires,
-- colorés par la même source. Sans option, ils restent sans fill (noirs).
local function asterisks(svg)
    local out = {}
    for open, body in svg:gmatch("(<tspan[^>]*)>([^<]*)</tspan>") do
        if body == "*" then out[#out + 1] = open end
    end
    return out
end
assert(#asterisks(plain) == 3, "astérisques attendus: " .. #asterisks(plain))
for _, span in ipairs(asterisks(plain)) do
    assert(not span:find("fill", 1, true), "astérisque coloré sans option : " .. span)
end
for _, span in ipairs(asterisks(red)) do
    assert(span:find("fill: #ff0000", 1, true), "astérisque non rouge : " .. span)
end
for _, span in ipairs(asterisks(black)) do
    assert(span:find("fill: #000000", 1, true), "astérisque non noir : " .. span)
end

-- Rien d'autre en rouge : hors annotation, tout span rouge est une rubrique
-- ou un astérisque ; lettrine, texte ordinaire et notes restent noirs.
local rest = red:gsub('<text[^>]*class="annotation"[^>]*>.-</text>', "")
local accents = 0
for open, body in rest:gmatch("(<tspan[^>]*)>([^<]*)</tspan>") do
    if open:find("#ff0000", 1, true) then
        accents = accents + 1
        assert(body == "*" or open:find('class="rubric"', 1, true),
            "span rouge inattendu : " .. open .. body)
    end
end
assert(accents == 4, "spans rouges attendus: " .. accents)
local dropCap = assert(red:match('<text[^>]*class="dropCap"[^>]*>.-</text>'))
assert(not dropCap:find("fill", 1, true), "lettrine colorée : " .. dropCap)
local ordinary = assert(red:match("<tspan[^>]*> le</tspan>"))
assert(not ordinary:find("fill", 1, true), "texte ordinaire coloré : " .. ordinary)
for tag in red:gmatch("<use[^>]*>") do
    assert(not tag:find("fill", 1, true), "note colorée : " .. tag)
end

-- Les lignes noires restent exactement celles du défaut (attribut inchangé).
local function staff_strokes(svg)
    local out = {}
    for tag in svg:gmatch("<line[^>]*>") do
        if tag:find('class="staffLine"', 1, true)
            or tag:find('class="ledgerLine"', 1, true) then
            out[#out + 1] = assert(tag:match('stroke="([^"]+)"'))
        end
    end
    return out
end
for _, stroke in ipairs(staff_strokes(black)) do
    assert(stroke == "#000", "ligne noire réécrite : " .. stroke)
end
assert(#staff_strokes(red) > 0 and staff_strokes(red)[1] == "#ff0000",
    "les lignes ne portent pas la couleur")

-- PNG réel après MuPDF : rouge → RGB, noir → gris 8 bpp. Toute teinte non
-- grise est rouge ; l'annotation et le <c> sont isolés par différence avec le
-- même rendu privé de l'élément. Les images vont dans tmp/rouge-report/.
local report = root .. "tmp/rouge-report"
local cache = root .. "tmp/staff-accent-cache"
os.execute("rm -rf '" .. cache .. "'; mkdir -p '" .. cache .. "' '" .. report .. "'")

local function pixels(source, extra, components)
    local o = {width_px = 772, cache_dir = cache}
    for k, v in pairs(extra or {}) do o[k] = v end
    local path = assert(api.render_png(source, o))
    local ok, image = Png.decodeFromFile(path, components)
    assert(ok, image)
    return {path = path, w = image.width, h = image.height,
        ncomp = image.ncomp, data = ffi.cast("unsigned char*", image.data)}
end
local function rgb_at(image, x, y)
    local i = y * image.w + x
    if image.ncomp == 1 then
        local v = image.data[i]
        return v, v, v
    end
    return image.data[i * 3], image.data[i * 3 + 1], image.data[i * 3 + 2]
end

local full = pixels(src, nil, 3)
local black = pixels(src, {staff_line_red = false}, 1)
assert(full.ncomp == 3, "PNG rouge attendu en RGB")
assert(black.ncomp == 1, "PNG noir attendu en gris")
assert(full.w == black.w and full.h == black.h, "tailles PNG")
os.execute("cp '" .. full.path .. "' '" .. report .. "/accents-red.png'")
os.execute("cp '" .. black.path .. "' '" .. report .. "/accents-black.png'")

-- Différence avec un rendu qui ne change qu'un accent : chaque pixel changé
-- doit être rouge.
local function diff_red(a, b, label)
    assert(a.w == b.w and a.h == b.h, label .. " : tailles différentes")
    local diff, red = 0, 0
    for y = 0, a.h - 1 do
        for x = 0, a.w - 1 do
            local r1, g1, b1 = rgb_at(a, x, y)
            local r2, g2, b2 = rgb_at(b, x, y)
            if r1 ~= r2 or g1 ~= g2 or b1 ~= b2 then
                diff = diff + 1
                if r1 > g1 and g1 == b1 then red = red + 1 end
            end
        end
    end
    assert(diff > 0, label .. " : aucun pixel changé")
    assert(red == diff, ("%s : %d/%d pixels rouges"):format(label, red, diff))
    return diff
end
local annotation_diff = diff_red(full,
    pixels((src:gsub("mode:8;\n", "")), nil, 3), "annotation")
local c_diff = diff_red(full,
    pixels((src:gsub("<c>lú</c>", "lú")), nil, 3), "<c>")

-- Bande de portée : les rangées où le noir a une longue ligne (> moitié).
local top, bottom = black.h, -1
for y = 0, black.h - 1 do
    local dark = 0
    for x = 0, black.w - 1 do
        if black.data[y * black.w + x] < 128 then dark = dark + 1 end
    end
    if dark > black.w / 2 then
        top = math.min(top, y)
        bottom = math.max(bottom, y)
    end
end
assert(bottom > top, "portée introuvable dans le PNG")

local band, below = 0, 0
for y = 0, full.h - 1 do
    for x = 0, full.w - 1 do
        local r, g, b = rgb_at(full, x, y)
        assert(g == b and r >= g,
            ("pixel ni rouge ni gris %d,%d,%d"):format(r, g, b))
        if r > g then
            if y > bottom then below = below + 1
            elseif y >= top then band = band + 1 end
        end
    end
end
assert(band > 1000, "lignes de portée non rouges dans le PNG")
assert(below > 0, "accents du texte non rouges dans le PNG")

print(("accents: annotation, <c> et * rouges ; noir = aucun rouge ; " ..
    "PNG %dx%d, %d px rouges de portée, %d sous la portée, " ..
    "différences annotation %d et <c> %d toutes rouges")
    :format(full.w, full.h, band, below, annotation_diff, c_diff))
