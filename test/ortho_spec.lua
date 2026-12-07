-- Équivalences orthographiques attestées (docs/orthographe.md §5) : les seize
-- vecteurs texte -> normalisé -> clé, chaque paire canonique/variante devant
-- produire la même clé. Le contrôle négatif michi/mihi reste non fusionné.
-- La base d'export sert à vérifier les clés effectivement présentes : seules
-- les clés des textes appariés y figurent, les autres vecteurs sont des
-- do_texts en revue, absents de l'export (§2 du même document).
local env = require "gabc_env"
env.set(require "gabc_pure")

local norm = require "gabc_norm"
local lookup = require "gabc_lookup"
local sqlite = require "gabc_sqlite_cli"

local vectors = {
  {"Dei Génetrix, intercede pro nobis", "dei genetrix intercede pro nobis", "48ef41a8973e5062"},
  {"Dei Genitrix, intercede pro nobis", "dei genetrix intercede pro nobis", "48ef41a8973e5062"},
  {"Veníte, exultémus Dómino, iubilémus Deo", "uenite exsultemus domino iubilemus deo", "d90fadb59cd161ad"},
  {"Veníte, exultémus Dómino, iubilémus Deo", "uenite exsultemus domino iubilemus deo", "d90fadb59cd161ad"},
  {"Bracchia peccatorum conterentur", "bracchia peccatorum conterentur", "d5336c96e1b6d653"},
  {"Brachia peccatorum conterentur", "bracchia peccatorum conterentur", "d5336c96e1b6d653"},
  {"Fuerunt mihi lacrime mee", "fuerunt mihi lacrime mee", "8aeb58f7278e243d"},
  {"Fuerunt mihi lacryme mee", "fuerunt mihi lacrime mee", "8aeb58f7278e243d"},
  {"Annuntiauerunt opera Dei", "annuntiauerunt opera dei", "1159d18d6a96ba68"},
  {"Adnuntiauerunt opera Dei", "annuntiauerunt opera dei", "1159d18d6a96ba68"},
  {"Intellegite qui obliviscimini Deum", "intellegite qui obliuiscimini deum", "d05eca5bc1d98e40"},
  {"Intelligite qui obliviscimini Deum", "intellegite qui obliuiscimini deum", "d05eca5bc1d98e40"},
  {"Caelum et terra", "celum et terra", "8196b508c7a42937"},
  {"Celum et terra", "celum et terra", "8196b508c7a42937"},
  {"Michi nihil esse", "michi nihil esse", "22b7704829ca4d88"},
  {"Mihi nihil esse", "mihi nihil esse", "89a5400caa9317d4"},
}
assert(#vectors == 16, "16 vecteurs attendus")

local distinct, present, total_keys = {}, {}, 0
for _, v in ipairs(vectors) do
    local normalized = norm.normalize_text(v[1])
    assert(normalized == v[2], string.format("normalisation %q : %q au lieu de %q",
        v[1], normalized, v[2]))
    local key = norm.text_key(normalized)
    assert(key == v[3], string.format("clé %q : %s au lieu de %s", v[1], key, v[3]))
    assert(norm.key_for(v[1]) == key, "key_for diverge de text_key pour " .. v[1])
    local was_seen = distinct[key] ~= nil
    distinct[key] = true
    total_keys = total_keys + (was_seen and 0 or 1)
end
-- Le §5 répète deux fois la graphie « exultémus » : le contrôle canonique
-- « exsultémus » est ajouté ici, sans compter dans les seize vecteurs.
assert(norm.key_for("Veníte, exsultémus Dómino, iubilémus Deo") ==
    "d90fadb59cd161ad", "graphie canonique exsultemus")
assert(norm.key_for("Michi nihil esse") ~= norm.key_for("Mihi nihil esse"),
    "michi/mihi ne doivent pas être fusionnés")

local db_path = os.getenv("GABC_ORTHO_DB") or
    "/tmp/claude-1000/-home-jacques-programmes-liseuse-koreader/" ..
    "dbf631a8-350f-455d-9617-c1da50ff9f66/scratchpad/office-var.sqlite"
local f = assert(io.open(db_path, "rb"), "base de test absente : " .. db_path)
f:close()

local db = assert(sqlite.open(db_path))
local queries = {
    "SELECT 1 FROM texts WHERE key = ? LIMIT 1",
    "SELECT 1 FROM matches WHERE key = ? LIMIT 1",
    "SELECT 1 FROM segment_texts WHERE key = ? LIMIT 1",
    "SELECT 1 FROM response_parts WHERE key = ? OR part_key = ? LIMIT 1",
}
for key in pairs(distinct) do
    for _, sql in ipairs(queries) do
        local stmt = assert(db:prepare(sql))
        stmt:bind(key, key)
        if stmt:step() then present[key] = true end
        stmt:close()
    end
end
db:close()

local n = 0
for _ in pairs(present) do n = n + 1 end
assert(present["48ef41a8973e5062"], "clé dei genetrix absente de la base d'export")
assert(present["d05eca5bc1d98e40"], "clé intellegite absente de la base d'export")

-- Bout en bout : graphie canonique et variante trouvent le même chant.
local handle = assert(lookup.open(db_path))
local canon = assert(handle:lookup("Intellegite qui obliviscimini Deum", "antiphona"))
local variant = assert(handle:lookup("Intelligite qui obliviscimini Deum", "antiphona"))
assert(tonumber(canon.id) == 8275 and tonumber(variant.id) == tonumber(canon.id),
    "recherche canonique/variante")
assert(handle:close())

print(string.format("ortho: 16/16 vecteurs, %d/%d clés présentes dans la base d'export",
    n, total_keys))
