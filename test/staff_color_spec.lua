-- Couleur des lignes de portée : SVG, clé de cache et PNG 772 px.
--   timeout 60 luajit test/staff_color_spec.lua
--
-- Le rendu PNG passe par MuPDF et la police FreeType : ce spec se lance avec
-- le LuaJIT de l'émulateur (sh test/run.sh test/staff_color_spec.lua).
local ffi = require "ffi"
require "ffi/loadlib"
local api = require "gabc_api"
local engine = require "gabc_engine"
local X = require "exsurge"
local Png = require "ffi/png"

local root = (debug.getinfo(1, "S").source:match("@(.*/)") or "./"):gsub("test/$", "")
if root == "" then root = "./" end

local src = "(c4) Al(f)le(f)lu(fg)ia.(g.) (::)\n"

-- 1. SVG : seules les lignes de portée et supplémentaires portent la couleur ;
-- les neumes (paths sans fill explicite) restent noirs.
local plain = assert(X.render_svg(src, 400))
local red = assert(X.render_svg(src, 400, { staff_line_color = "#ff0000" }))
assert(red ~= plain, "la couleur des lignes ne change pas le SVG")
assert(X.render_svg(src, 400, { staff_line_color = "#000" }) == plain,
    "un noir explicite doit rendre le SVG identique au défaut")
local staff, colored = 0, 0
for tag in red:gmatch("<line[^>]*>") do
    if tag:find('class="staffLine"', 1, true)
        or tag:find('class="ledgerLine"', 1, true) then
        staff = staff + 1
        if tag:find('stroke="#ff0000"', 1, true) then colored = colored + 1 end
    end
end
assert(staff >= 4, "portée attendue dans le SVG, trouvée " .. staff .. " ligne(s)")
assert(colored == staff, colored .. "/" .. staff .. " lignes de portée colorées")
local occurrences = 0
for _ in red:gmatch("#ff0000") do occurrences = occurrences + 1 end
assert(occurrences == staff,
    "seules les lignes de portée doivent être rouges : " .. occurrences .. " occurrences")
print(("SVG: %d ligne(s) de portée rouge #ff0000, notes inchangées"):format(staff))

-- 2. Moteur : le noir est omis, donc l'option désactivée rend exactement le
-- SVG d'avant l'option ; l'état posé par le visualiseur s'applique aussi.
local default_svg = assert(engine.render(src, 400))
local disabled_svg = assert(engine.render(src, 400, { staff_line_color = "#000000" }))
assert(disabled_svg == default_svg, "l'option désactivée doit être identique à avant")
engine.set_staff_line_color("#ff0000")
local state_svg = assert(engine.render(src, 400))
engine.set_staff_line_color(nil)
assert(state_svg:find('stroke="#ff0000"', 1, true),
    "la couleur mémorisée par set_staff_line_color n'est pas transmise")
print("moteur: noir = SVG d'origine (comparaison stricte), état mémorisé transmis")

-- 3. Clé de cache : le rouge par défaut est celui du bréviaire ; couleur et
-- booléen changent l'empreinte, donc aucun PNG noir ne peut être servi.
local cache = root .. "tmp/rouge-api-cache"
local function opts(extra)
    local o = { width_px = 640, cache_dir = cache }
    for k, v in pairs(extra or {}) do o[k] = v end
    return o
end
local default_path = assert(api.path_for(src, opts()))
assert(default_path == assert(api.path_for(src, opts({ staff_line_color = "#ff0000" }))),
    "sans réglage, la couleur par défaut doit être le rouge du bréviaire")
local blue_path = assert(api.path_for(src, opts({ staff_line_color = "#0000ff" })))
local black_path = assert(api.path_for(src, opts({ staff_line_red = false })))
assert(blue_path ~= default_path and black_path ~= default_path
    and blue_path ~= black_path, "la couleur doit entrer dans la clé de cache")
print("cache: rouge par défaut, couleur et booléen dans l'empreinte")

-- 4. PNG 772 px d'un chant réel : les lignes rouges deviennent un gris moyen
-- (MuPDF rastérise en niveaux de gris), jamais du noir, et les notes gardent
-- exactement les mêmes pixels noirs.
local function read(path)
    local f = assert(io.open(path, "rb"))
    local text = f:read "*a"
    f:close()
    return text
end
local gabc = read(root .. "test/syntaxe-antiphona.gabc")
local dir = root .. "tmp/rouge-cache"
os.execute("rm -rf '" .. dir .. "'; mkdir -p '" .. dir .. "'")
local red_png = assert(api.render_png(gabc, { width_px = 772, cache_dir = dir }))
local black_png = assert(api.render_png(gabc, {
    width_px = 772, cache_dir = dir, staff_line_red = false,
}))
assert(red_png ~= black_png, "le booléen ne change pas le PNG")
assert(assert(api.path_for(gabc, { width_px = 772, cache_dir = dir })) == red_png,
    "path_for ne rend pas le même nom que render_png")

local function decode(path)
    local ok, image = Png.decodeFromFile(path, 1)
    assert(ok, image)
    assert(image.ncomp == 1, "le PNG doit être en niveaux de gris")
    return image, ffi.cast("unsigned char*", image.data)
end
local red_image, red_data = decode(red_png)
local black_image, black_data = decode(black_png)
assert(red_image.width == 772 and black_image.width == 772, "largeur PNG")
assert(red_image.height == black_image.height, "hauteur PNG")
local differing, lighter, light, dark = 0, 0, 0, 0
local red_black_pixels, black_black_pixels = 0, 0
for i = 0, red_image.width * red_image.height - 1 do
    local r, b = red_data[i], black_data[i]
    if r == 0 then red_black_pixels = red_black_pixels + 1 end
    if b == 0 then black_black_pixels = black_black_pixels + 1 end
    if r ~= b then
        differing = differing + 1
        if r > b then lighter = lighter + 1 end
        if r >= 150 then light = light + 1 end
        if r < 100 then dark = dark + 1 end
    end
end
assert(differing > 5000, "trop peu de pixels de lignes modifiés : " .. differing)
assert(lighter == differing, "un pixel de ligne doit être plus clair en rouge")
assert(light > 8000, "les lignes rouges doivent rester un gris moyen : " .. light)
assert(dark < differing / 20, "des lignes rouges trop sombres : " .. dark)
assert(red_black_pixels == black_black_pixels,
    "les notes noires doivent être identiques : " .. red_black_pixels .. " / " .. black_black_pixels)
os.execute("cp '" .. red_png .. "' '" .. root .. "tmp/rouge-staff-red.png'")
os.execute("cp '" .. black_png .. "' '" .. root .. "tmp/rouge-staff-black.png'")
print(("PNG 772 px: %dx%d, %d pixels de lignes éclaircis (gris moyen %d), notes noires %d identiques")
    :format(red_image.width, red_image.height, differing, light, red_black_pixels))
print("staff_color_spec: ok")
