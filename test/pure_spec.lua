-- Le cœur tourne sous LuaJIT nu : adaptateur pur, aucun module KOReader.
-- Ce spec force gabc_env sur gabc_pure et vérifie les quatre dépendances
-- injectées (sha1, sqlite, police, chemins) par des appels réels.
package.path = "./?.lua;" .. package.path

local env = require "gabc_env"
env.set(require "gabc_pure")

local norm = require "gabc_norm"
local lookup = require "gabc_lookup"
local tones = require "gabc_tones"
local engine = require "gabc_engine"

local vectors = 0
for line in io.lines("test/norm_vectors.tsv") do
    local key, hex, mode = line:match("^([^\t]+)\t([^\t]+)\t(.+)$")
    if key and hex and mode then
        local text = (hex:gsub("..", function(c) return string.char(tonumber(c, 16)) end))
        local got = mode == "raw" and norm.key_for(text) or norm.text_key(text)
        assert(got == key, "sha1 pur : " .. key .. " attendu, " .. got .. " obtenu")
        vectors = vectors + 1
    end
end
assert(vectors == 497, vectors .. " vecteurs de normalisation")
print(string.format("pur: sha1/norm %d/%d", vectors, vectors))

local db = assert(lookup.open("test/fixtures/conditions_mini.sqlite"))
local hit = assert(db:lookup("Prope est jam Dóminus, * Veníte, adorémus.",
    "invitatorium", { "Solesmes 2000s" }))
assert(tonumber(hit.id) == 15747, "lookup via sqlite3 : " .. tostring(hit.id))
assert(hit.gabc and #hit.gabc > 20)
-- Le GABC doit être littéral : en-tête multiligne, accents UTF-8 bruts,
-- jamais l'emballage unistr('…\u000a…') de sqlite3 -quote récent.
assert(hit.gabc:find("name:Prope est iam Dominus;\noffice-part:Antiphona;", 1, true),
    "en-tête GABC multiligne perdu")
assert(hit.gabc:find("\195", 1, true), "accents UTF-8 perdus")
assert(not hit.gabc:find("unistr(", 1, true), "GABC emballé en unistr()")
assert(db:close())
print("pur: lookup via sqlite3 en sous-processus OK (texte littéral)")

-- Les trois fonctions d'invitatoire tournent aussi sans FFI ni KOReader ;
-- leurs textes et GABC passent par le même adaptateur, donc on vérifie ici
-- aussi le contenu, pas seulement la structure.
local inv_path = os.getenv("GABC_INVITATORIUM_DB") or
    "/home/jacques/Musique/Gregorien/gabc-wt-invtone/data/export/gregobase-office.sqlite"
if io.open(inv_path, "rb") then
    local inv = assert(lookup.open(inv_path))
    local tones = assert(inv:list_invitatorium_tones("4"))
    assert(#tones == 15, "tons d'invitatoire purs")
    assert(tones[1].chant_id == 13368 and tones[6].chant_id == 14095)
    assert(inv:list_invitatorium_tones("4", {prefs = {"Sandhofe"}})[1].chant_id == 14095)
    local segs = assert(inv:lookup_invitatorium(14095))
    assert(#segs == 6 and segs.tone.label == "Tonus 4d solemnis")
    for i, seg in ipairs(segs) do
        assert(seg.idx == i - 1 and #seg.key == 16 and seg.gabc:find("mode:", 1, true))
        assert(seg.gabc:find("\n", 1, true), "GABC du segment " .. i .. " sur une ligne")
        assert(not seg.gabc:find("unistr(", 1, true), "segment emballé en unistr()")
    end
    assert(segs[1].text:find("uenite exsultemus", 1, true), "texte de la première strophe")
    local rep = assert(inv:lookup_invitatorium_reprise("Veníte, adorémus."))
    assert(rep.key == "890b0f31524556dc" and rep.chant_id == 8170)
    assert(rep.text == "uenite adoremus", "texte de la reprise : " .. tostring(rep.text))
    assert(not rep.gabc:find("unistr(", 1, true), "reprise emballée en unistr()")
    assert(inv:lookup_invitatorium(8115) == nil)
    assert(inv:close())
    print("pur: invitatoire (tons, segments, reprise) OK")
end

local gabc = "(c4) Al(f)le(f)lu(fg)ia.(g.) (::)\n"
local svg, lines, err = engine.render(gabc, 400, {})
assert(svg and not err, err)
assert(svg:match("^<svg") and not svg:find(">ERR<", 1, true))
assert(lines and #lines >= 1, "bornes de ligne absentes")
print(string.format("pur: SVG %d octets, %d système(s), police factice", #svg, #lines))

local verse = "Sed in lege Dómini volúntas eius, * in lege eius meditábitur die ac nocte."
local segments = assert(tones.pointed_text(verse, "8G"))
assert(#segments > 10)
local marked = 0
for _, seg in ipairs(segments) do
    if seg.role then marked = marked + 1 end
end
assert(marked > 0, "aucune syllabe pointée")
local verse_gabc = assert(tones.psalm_verse(verse, "8G"))
local verse_svg, verse_lines, verse_err = engine.render(verse_gabc, 400, {})
assert(verse_svg and not verse_err, verse_err)
assert(#verse_lines >= 1)
print(string.format("pur: verset pointé (%d marques), GABC %d octets, SVG %d octets",
    marked, #verse_gabc, #verse_svg))

for _, name in ipairs({ "ffi/sha2", "ffi/freetype", "ffi/mupdf", "gabc_font",
    "lua-ljsqlite3/init", "datastorage", "device", "gettext" }) do
    assert(package.loaded[name] == nil, "module KOReader chargé : " .. name)
end
print("pur: aucun module KOReader chargé")
