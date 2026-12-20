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

-- 4. PNG 772 px d'un chant réel : office-deusin.sqlite, id 16903
-- (« Regem Confessorum Dominum », antienne mode 4, version Sandhofe, 311
-- caractères, fins de ligne normalisées). Rouge → PNG RGB ; noir → gris 8 bpp.
local gabc = [==[
name:Regem Confessorum Dominum (min.);
office-part:Antiphona;
mode:4;
book:Nocturnale Romanum, 2002, p. [70];
commentary:{\bfseries Lc.18};
%%
(c4) Re(c!dwe!fv)gem(e) Con(e)fes(e)só(e)rum(fg~) Dó(ge)mi(f)num,<sp>*</sp>(deDC) (;)
Ve(CEfwg)ní(g)te(gh) ad(hvGF)o(g)ré(gvFE)mus.(e) 
(::) Ve(dh)ní(hi)te.(h) (::)
]==]
local dir = root .. "tmp/rouge-cache"
os.execute("rm -rf '" .. dir .. "'; mkdir -p '" .. dir .. "'")
local red_png = assert(api.render_png(gabc, { width_px = 772, cache_dir = dir }))
local black_png = assert(api.render_png(gabc, {
    width_px = 772, cache_dir = dir, staff_line_red = false,
}))
assert(red_png ~= black_png, "le booléen ne change pas le PNG")
assert(assert(api.path_for(gabc, { width_px = 772, cache_dir = dir })) == red_png,
    "path_for ne rend pas le même nom que render_png")

-- Type de couleur dans l'IHDR (octet 26, 1-based) : 2 = RGB, 6 = RGBA,
-- 0 = gris. Le noir doit rester exactement le PNG gris d'avant.
local function color_type(path)
    local f = assert(io.open(path, "rb"))
    local data = f:read "*a"
    f:close()
    assert(data:sub(1, 8) == "\137PNG\r\n\26\n", "pas un PNG : " .. path)
    return data:byte(25), data:byte(26) -- profondeur, type de couleur
end
local red_depth, red_type = color_type(red_png)
local black_depth, black_type = color_type(black_png)
assert(red_depth == 8 and (red_type == 2 or red_type == 6),
    "PNG rouge attendu en RGB(A), type " .. red_type)
assert(black_depth == 8 and black_type == 0,
    "PNG noir attendu en gris, type " .. black_type)

local function decode(path, components)
    local ok, image = Png.decodeFromFile(path, components)
    assert(ok, image)
    return image, ffi.cast("unsigned char*", image.data)
end
local red_image, red_data = decode(red_png, 3)
local black_image, black_data = decode(black_png, 1)
assert(red_image.ncomp == 3 and black_image.ncomp == 1, "composantes décodées")
assert(red_image.width == 772 and black_image.width == 772, "largeur PNG")
assert(red_image.height == black_image.height, "hauteur PNG")

-- Pixels de ligne : le rouge est pur (R = 255) et son canal vert égale le
-- niveau de gris de la même ligne en noir. La luminance du rouge reste un
-- gris moyen, donc la ligne reste visible sur une liseuse N&B.
local differing, red_pure, visible, dark = 0, 0, 0, 0
local black_pixels, black_pixels_ref = 0, 0
for i = 0, red_image.width * red_image.height - 1 do
    local r, g, b = red_data[i * 3], red_data[i * 3 + 1], red_data[i * 3 + 2]
    local v = black_data[i]
    -- En gris, une ligne de portée rouge est noire ; en RGB elle reste rouge
    -- (r > g = b). Elle ne compte donc pas comme note noire : la comparaison
    -- porte sur le contenu noir, identique dans les deux rastérisations.
    if v == 0 and (r == g and g == b) then black_pixels_ref = black_pixels_ref + 1 end
    if r == 0 and g == 0 and b == 0 then black_pixels = black_pixels + 1 end
    if r ~= v or g ~= v or b ~= v then
        differing = differing + 1
        assert(r >= g and g == b,
            ("pixel de ligne inattendu: rouge %d,%d,%d noir %d"):format(r, g, b, v))
        if r > g then red_pure = red_pure + 1 end
        local luma = 0.299 * r + 0.587 * g + 0.114 * b
        if luma >= 100 and luma <= 240 then visible = visible + 1 end
        if luma < 60 then dark = dark + 1 end
    end
end
assert(differing > 2000, "trop peu de pixels de lignes modifiés : " .. differing)
assert(red_pure > 2000, "les lignes ne portent pas de rouge pur : " .. red_pure)
assert(visible > differing * 0.9,
    "les lignes rouges doivent rester un gris moyen visible : " .. visible)
assert(dark < differing / 20, "des lignes rouges trop sombres : " .. dark)
assert(math.abs(black_pixels - black_pixels_ref) <= 2,
    "les notes noires doivent être identiques : " .. black_pixels .. " / " .. black_pixels_ref)
os.execute("cp '" .. red_png .. "' '" .. root .. "tmp/rouge-staff-red.png'")
os.execute("cp '" .. black_png .. "' '" .. root .. "tmp/rouge-staff-black.png'")
print(("PNG 772 px: %dx%d type %d, %d pixels de lignes rouges (gris moyen %d), notes noires %d identiques")
    :format(red_image.width, red_image.height, red_type, differing, visible, black_pixels))
print("staff_color_spec: ok")
