-- Rendu PNG complet et cache disque, avec le luajit de l'émulateur.
-- Le PNG est décodé par ffi/png : dimensions réelles et pixels non blancs.
local ffi = require "ffi"
require "ffi/loadlib"
local api = require "gabc_api"
local Png = require "ffi/png"

local root = arg[0]:match("^(.*)/[^/]+$") or "."
root = root:match("^(.*)/test$") or "."
local cache_dir = root .. "/tmp/api-cache"
os.execute("rm -rf '" .. cache_dir .. "'")
os.execute("mkdir -p '" .. cache_dir .. "'")

local gabc = "(c4) Al(f)le(f)lu(fg)ia.(g.) (::)\n"
-- Lignes noires : ce spec teste le PNG gris 8 bpp et le cache ; la
-- rastérisation RGB des lignes colorées est couverte par staff_color_spec.
local opts = {width_px = 640, cache_dir = cache_dir, staff_line_red = false}

assert(api.available())
local missing, err = api.render_png(gabc, {cache_dir = cache_dir})
assert(missing == nil and err:match("width_px"))

local function inspect(path)
    local ok, image = Png.decodeFromFile(path, 1)
    assert(ok, image)
    assert(image.ncomp == 1, "le PNG doit être en niveaux de gris")
    local data = ffi.cast("unsigned char*", image.data)
    local dark = 0
    for i = 0, image.width * image.height - 1 do
        if data[i] < 250 then
            dark = dark + 1
        end
    end
    return image.width, image.height, dark
end

local path = api.render_png(gabc, opts)
if not (path and path:sub(1, #cache_dir + 1) == cache_dir .. "/") then
    error("chemin de cache inattendu: " .. tostring(path) .. " / " .. cache_dir)
end
local w, h, dark = inspect(path)
assert(w == 640, "largeur " .. tostring(w))
assert(h > 50, "hauteur " .. tostring(h))
assert(dark > 100, "image uniformément blanche (" .. dark .. " pixels sombres)")
print(string.format("render: PNG %dx%d, %d pixels sombres", w, h, dark))

-- Un second appel identique ne refait pas le rendu.
local f = assert(io.open(path, "wb"))
f:write("SENTINELLE")
f:close()
local again = api.render_png(gabc, opts)
assert(again == path, "nom de cache instable")
f = assert(io.open(path, "rb"))
local content = f:read("*a")
f:close()
assert(content == "SENTINELLE", "le rendu a été refait")
print("cache: empreinte stable,second appel sans rendu")

-- Après suppression, le rendu est rejoué et sert d'exemple conservé.
os.remove(path)
local fresh = api.render_png(gabc, opts)
assert(fresh == path)
local w2, h2, dark2 = inspect(fresh)
assert(w2 == w and h2 == h and dark2 == dark)
local src = assert(io.open(fresh, "rb"))
local example = assert(io.open(root .. "/tmp/api-exemple.png", "wb"))
example:write(src:read("*a"))
src:close()
example:close()

-- Une autre échelle change l'empreinte ; un GABC invalide renvoie une erreur.
local scaled = api.render_png(gabc, {
    width_px = 640, cache_dir = cache_dir, note_scale = 1.5,
    staff_line_red = false,
})
assert(scaled and scaled ~= path, "l'échelle doit faire partie de l'empreinte")

-- La préférence de coupure aux barres entre dans l'empreinte : l'option
-- explicite prime, sinon le réglage utilisateur est lu (défaut 1).
local pref0 = api.render_png(gabc, {
    width_px = 640, cache_dir = cache_dir, staff_line_red = false,
    bar_break_preference = 0,
})
assert(pref0 and pref0 ~= path, "bar_break_preference doit faire partie de l'empreinte")
assert(api.path_for(gabc, { width_px = 640, cache_dir = cache_dir,
    staff_line_red = false, bar_break_preference = 0 }) == pref0,
    "path_for doit suivre bar_break_preference")
G_reader_settings = {
    readSetting = function(_, key)
        if key == api.BAR_BREAK_KEY then return 2 end
    end,
}
local pref2 = api.path_for(gabc, { width_px = 640, cache_dir = cache_dir,
    staff_line_red = false })
assert(pref2 ~= path and pref2 ~= pref0,
    "le réglage de coupure aux barres doit changer l'empreinte")
G_reader_settings = nil
assert(api.path_for(gabc, { width_px = 640, cache_dir = cache_dir,
    staff_line_red = false }) == path, "sans réglage, la préférence vaut 1")

-- La taille des annotations de rubrique <alt> entre aussi dans l'empreinte :
-- option explicite, puis réglage utilisateur.
local alt = api.render_png(gabc, {
    width_px = 640, cache_dir = cache_dir, staff_line_red = false,
    rubric_alt_scale = 0.8,
})
assert(alt and alt ~= path, "rubric_alt_scale doit faire partie de l'empreinte")
assert(api.path_for(gabc, { width_px = 640, cache_dir = cache_dir,
    staff_line_red = false, rubric_alt_scale = 0.8 }) == alt,
    "path_for doit suivre rubric_alt_scale")
G_reader_settings = {
    readSetting = function(_, key)
        if key == api.RUBRIC_ALT_KEY then return 120 end
    end,
}
local alt_setting = api.path_for(gabc, { width_px = 640, cache_dir = cache_dir,
    staff_line_red = false })
assert(alt_setting ~= path and alt_setting ~= alt,
    "le réglage de taille des annotations doit changer l'empreinte")
G_reader_settings = nil

local bad, bad_err = api.render_png("sans notes", opts)
if not (bad == nil and bad_err) then
    error("GABC sans note non refusé: " .. tostring(bad) .. " / " .. tostring(bad_err))
end
print("render: échelles et erreurs OK")

-- text_size_px : l'appelant (office cum cantu) demande la taille du texte
-- lyrique en px écran. L'échelle globale est ajustée pour l'atteindre, les
-- trois échelles bougent du même facteur (rapport notes/texte conservé), et
-- la taille demandée entre dans l'empreinte du cache.
local engine = require "gabc_engine"
local env = require "gabc_env"
local sized = api.render_png(gabc, {
    width_px = 640, cache_dir = cache_dir, text_size_px = 24,
    note_scale = 1.5, staff_line_red = false,
})
assert(sized and sized ~= path, "text_size_px doit faire partie de l'empreinte")
assert(api.path_for(gabc, { width_px = 640, cache_dir = cache_dir,
    text_size_px = 24, note_scale = 1.5, staff_line_red = false }) == sized,
    "path_for doit nommer comme render_png")
local _, base_text = env.get().font_sizes()
local lyric = env.get().scale(base_text) * engine.text_scale * 0.9
assert(math.abs(lyric - 24) < 1e-6,
    "texte lyrique " .. tostring(lyric) .. " px au lieu de 24")
assert(math.abs(engine.note_scale / engine.text_scale - 1.5) < 1e-9,
    "le rapport notes/texte doit être conservé")
print("render: text_size_px fixe la taille du texte lyrique")

-- Découpe par système : un GABC réel à plusieurs lignes donne N PNG de la
-- même largeur et du même zoom que le rendu entier, et la somme des hauteurs
-- vaut (à l'arrondi près) la hauteur entière. La lettrine et l'annotation
-- restent sur la première image, rien n'est rogné.
local split_dir = root .. "/tmp/api-split"
os.execute("rm -rf '" .. split_dir .. "'")
os.execute("mkdir -p '" .. split_dir .. "'")
local multi = assert(io.open(root .. "/test/corpus/fixture-ad-te-domine-verse-1.gabc", "rb"))
local multi_gabc = multi:read("*a")
multi:close()
local whole = api.render_png(multi_gabc, {
    width_px = 640, cache_dir = split_dir, staff_line_red = false,
})
assert(whole and whole:sub(-4) == ".png", "rendu entier attendu: " .. tostring(whole))
local whole_w, whole_h = inspect(whole)
local parts = api.render_png(multi_gabc, {
    width_px = 640, cache_dir = split_dir, split_lines = true,
    staff_line_red = false,
})
assert(type(parts) == "table", "split_lines doit renvoyer une liste")
assert(#parts >= 2, "un GABC à plusieurs systèmes doit donner plusieurs PNG")
local total_h = 0
for i, part in ipairs(parts) do
    assert(type(part) == "string" and part ~= whole, "chemin de tranche " .. i)
    local w, h, dark = inspect(part)
    assert(w == whole_w, "largeur de la tranche " .. i .. ": " .. tostring(w))
    assert(h > 0, "hauteur nulle pour la tranche " .. i)
    assert(dark > 0, "tranche blanche " .. i)
    total_h = total_h + h
end
assert(math.abs(total_h - whole_h) <= 2 * #parts,
    string.format("somme des hauteurs %d ≠ hauteur entière %d", total_h, whole_h))
print(string.format("split: %d PNG, %d px au total (entier : %d)", #parts, total_h, whole_h))

-- Le nom des tranches dépend de l'option, et le second appel ne regrave pas.
local sentinel = parts[1]
local f2 = assert(io.open(sentinel, "wb"))
f2:write("SENTINELLE")
f2:close()
local again_parts = api.render_png(multi_gabc, {
    width_px = 640, cache_dir = split_dir, split_lines = true,
    staff_line_red = false,
})
assert(#again_parts == #parts and again_parts[1] == sentinel, "liste de tranches instable")
f2 = assert(io.open(sentinel, "rb"))
assert(f2:read("*a") == "SENTINELLE", "les tranches ont été regravées")
f2:close()
print("split: cache par option stable")
