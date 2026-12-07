-- Incipit « Deus in adjutorium » : la fin du jour (Alleluia ou Laus tibi)
-- choisit le segment du même chant dans la base ; sans segments (base v1),
-- la formule fixe est découpée localement (rubrique et fin inutile
-- retirées). Deux partitions témoins, Avent et Carême, gravées en PNG 772 px.
local ffi = require "ffi"
require "ffi/loadlib"
local Png = require "ffi/png"
local env = require "gabc_env"
-- SQLite en sous-processus (gabc_pure) : la spec tourne aussi hors de
-- l'émulateur, avec un LuaJIT nu ; le rendu PNG réinjecte l'adaptateur
-- KOReader juste avant de graver.
env.set(require "gabc_pure")
local api = require "gabc_api"
local lookup = require "gabc_lookup"
local tones = require "gabc_tones"

local root = arg[0]:match("^(.*)/[^/]+$") or "."
root = root:match("^(.*)/test$") or "."
os.execute("mkdir -p '" .. root .. "/tmp'")

local function load_sql(name, path)
    os.remove(path)
    local code = os.execute("sqlite3 '" .. path .. "' < '" ..
        root .. "/test/fixtures/" .. name .. "'")
    assert(code == 0, "chargement de " .. name .. " impossible")
end

-- 1. Fin du jour lue dans le texte DO : la ligne « v. Allelúja. » ou
-- « v. Laus tibi, Dómine, Rex ætérnæ glóriæ. », ou l'Incipit entier.
local ENDINGS = {
    {"v. Allelúja.", "alleluia"},
    {"… Amen. v. Allelúja.", "alleluia"},
    {"v. Laus tibi, Dómine, Rex ætérnæ glóriæ.", "laus"},
    {"… Amen.\nv. Laus tibi, Dómine, Rex ætérnæ glóriæ.", "laus"},
}
for _, case in ipairs(ENDINGS) do
    assert(tones.incipit_ending(case[1]) == case[2],
        case[1] .. " -> " .. tostring(tones.incipit_ending(case[1])))
end
assert(tones.incipit_ending("v. Orémus.") == nil, "fin inconnue acceptée")
assert(tones.incipit_ending(nil) == nil, "texte absent accepté")

-- Une variante ne garde ni rubrique ni l'autre fin.
local function check_variant(gabc, ending, label)
    -- Segment de la base : en-tête puis « %% » ; formule fixe : corps seul.
    assert(type(gabc) == "string" and
        (gabc:match("%%\n%(%a%d%)") or gabc:match("^%(%a%d%)")),
        label .. " : GABC sans clé")
    assert(not gabc:find("<alt>", 1, true), label .. " : rubrique <alt> restée")
    assert(not gabc:find("<i>Or :</i>", 1, true), label .. " : rubrique Or restée")
    assert(not gabc:find("Septuagesima", 1, true), label .. " : rubrique de temps restée")
    if ending == "alleluia" then
        assert(gabc:find("Al(h)le", 1, true), label .. " : Alleluia absent")
        assert(not gabc:find("Laus(h)", 1, true), label .. " : Laus tibi resté")
    else
        assert(gabc:find("Laus(h)", 1, true), label .. " : Laus tibi absent")
        assert(not gabc:find("Al(h)le", 1, true), label .. " : Alleluia resté")
    end
end

-- 2. Décision de breviarium : le ton choisi donne le chant (7417 festif,
-- 8235 simple), le texte du jour donne la fin, la base donne le segment.
local function incipit(db, key, text)
    local ending = assert(tones.incipit_ending(text), "fin inconnue : " .. text)
    local entry = assert(tones.FIXED[key], key)
    local seg = db and db:lookup_incipit(entry.id, ending)
    if seg then
        return seg.gabc, ending, "base"
    end
    return assert(tones.fixed(key, {ending = ending})), ending, "repli"
end

local mini_path = root .. "/tmp/incipit-mini.sqlite"
load_sql("incipit_mini.sql", mini_path)
local db = assert(lookup.open(mini_path))

-- Les deux variantes existent pour les deux tons, dans la même table.
for _, key in ipairs({"deus_festal", "deus_simple"}) do
    local id = tones.FIXED[key].id
    for _, kind in ipairs({"alleluia", "laus"}) do
        local seg = assert(db:lookup_incipit(id, kind), key .. " " .. kind)
        assert(seg.kind == "incipit_" .. kind, "kind complet")
        assert(seg.chant_id == id and seg.idx == (kind == "alleluia" and 0 or 1))
        assert(#seg.key == 16 and seg.text and #seg.text > 0, "texte et clé du segment")
        check_variant(seg.gabc, kind, "base " .. id .. " " .. kind)
    end
    -- Le nom complet de la table est aussi accepté.
    local full = assert(db:lookup_incipit(id, "incipit_laus"))
    assert(full.kind == "incipit_laus" and full.idx == 1)
end
assert(db:lookup_incipit(99999999, "alleluia") == nil, "chant inconnu")
assert(db:lookup_incipit(7417, "ordinarium") == nil, "kind inconnu")

-- Avent : Alleluia seul ; Carême : Laus tibi seul. Jamais de rubrique.
local avent, _, source = incipit(db, "deus_festal", "v. Allelúja.")
assert(source == "base")
check_variant(avent, "alleluia", "Avent")
local careme = incipit(db, "deus_festal", "v. Laus tibi, Dómine, Rex ætérnæ glóriæ.")
check_variant(careme, "laus", "Carême")
local simple_avent = incipit(db, "deus_simple", "v. Allelúja.")
check_variant(simple_avent, "alleluia", "Avent (ton simple)")
local simple_careme = incipit(db, "deus_simple", "v. Laus tibi, Dómine, Rex ætérnæ glóriæ.")
check_variant(simple_careme, "laus", "Carême (ton simple)")
assert(db:close())

-- 3. Ancienne base (v1, sans tables de segments) : repli local. La formule
-- entière reste par défaut (API publique inchangée) ; avec une fin, elle est
-- découpée.
local old_path = root .. "/tmp/incipit-old.sqlite"
load_sql("office_mini.sql", old_path)
local old = assert(lookup.open(old_path))
assert(old:lookup_incipit(7417, "alleluia") == nil, "segments sur une base v1")
for _, key in ipairs({"deus_festal", "deus_simple"}) do
    for _, ending in ipairs({"alleluia", "laus"}) do
        local gabc = assert(tones.fixed(key, {ending = ending}))
        check_variant(gabc, ending, "repli " .. key .. " " .. ending)
    end
    local whole = assert(tones.fixed(key))
    assert(whole:find("Al(h)le", 1, true) and whole:find("Laus(h)", 1, true),
        key .. " : formule entière par défaut")
end
assert(old:close())

-- 4. Les deux partitions témoins, gravées à 772 px.
local cache = root .. "/tmp/incipitlec-png"
os.execute("rm -rf '" .. cache .. "'")
os.execute("mkdir -p '" .. cache .. "'")
env.reset()
-- La rastérisation PNG demande l'adaptateur KOReader complet : avec un
-- LuaJIT nu (GABC_LUA=luajit-ok), la spec vérifie le reste et l'annonce.
local render_ok, render_reason = api.available()

local function render(gabc, name)
    local path = assert(api.render_png(gabc, {width_px = 772, cache_dir = cache}))
    local src = assert(io.open(path, "rb"))
    local data = src:read "*a"
    src:close()
    local dst = assert(io.open(root .. "/tmp/" .. name, "wb"))
    dst:write(data)
    dst:close()
    local ok, image = Png.decodeFromFile(path, 1)
    assert(ok, image)
    assert(image.width == 772, "largeur " .. tostring(image.width))
    local raw = ffi.cast("unsigned char*", image.data)
    local dark = 0
    for i = 0, image.width * image.height - 1 do
        dark = dark + ((raw[i] < 250) and 1 or 0)
    end
    assert(dark > 100, name .. " : image uniformément blanche")
    print(string.format("%s : PNG %dx%d, %d pixels sombres",
        name, image.width, image.height, dark))
    return image.height
end

if render_ok then
    local h_avent = render(avent, "incipitlec-avent.png")
    local h_careme = render(careme, "incipitlec-careme.png")
    assert(h_avent > 0 and h_careme > 0)
else
    print("rendu PNG ignoré : " .. tostring(render_reason))
end

print("incipit: variantes Avent/Carême et repli v1 OK")
