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
assert(db:close())
print("pur: lookup via sqlite3 en sous-processus OK")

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
