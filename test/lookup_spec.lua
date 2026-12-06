-- La fixture est chargée dans une base temporaire du worktree, jamais ailleurs.
local lookup = require "gabc_lookup"

local root = arg[0]:match("^(.*)/[^/]+$") or "."
root = root:match("^(.*)/test$") or "."
local db_path = root .. "/tmp/api-lookup.sqlite"
os.execute("mkdir -p '" .. root .. "/tmp'")
os.remove(db_path)

local code = os.execute("sqlite3 '" .. db_path .. "' < '" ..
    root .. "/test/fixtures/office_mini.sql'")
assert(code == 0, "chargement de la fixture impossible")

local handle, err = lookup.open(db_path)
assert(handle, err)
assert(handle:meta().schema_version == "1")
assert(handle:meta().do_label == "fixture")

local function check(text, genre, prefs, expected_id, expected_version)
    local found = handle:lookup(text, genre, prefs)
    assert(found, "aucun résultat pour " .. text)
    assert(found.id == expected_id,
        string.format("%s : id %s au lieu de %s", text, tostring(found.id), expected_id))
    if expected_version then
        assert(found.version == expected_version, "version inattendue: " .. tostring(found.version))
    end
    assert(found.gabc:match("^name:"), "GABC absent du résultat")
    return found
end

-- Les préférences sont ordonnées et priment sur proofread.
check("Tu Domine", "antiphona", {"Solesmes 1961", "Solesmes"}, 1, "Solesmes 1961")
check("Tu Domine", "antiphona", {"Solesmes"}, 2, "Solesmes")
check("Tu Domine", "antiphona", {"Vatican"}, 3, "Vatican")
-- Sans préférence : proofread=1 puis plus petit id.
check("Tu Domine", "antiphona", {}, 2, "Solesmes")
check("TU DOMINE", "antiphona", {"Vatican"}, 3)
check("v. Tu Domine", "antiphona", {"Vatican"}, 3)
-- Le genre filtre.
check("Jubilate Deo", "hymnus", {}, 3, "Vatican")
assert(handle:lookup("Jubilate Deo", "antiphona", {}) == nil)
assert(handle:lookup("Inconnu", "antiphona", {}) == nil)

local versions = handle:versions()
assert(#versions == 3)
local counts = {}
for _, v in ipairs(versions) do
    counts[v.version] = v.count
end
assert(counts["Solesmes 1961"] == 2 and counts["Solesmes"] == 1 and counts["Vatican"] == 2)
assert(handle:close())

-- Une version de schéma inconnue est refusée.
local bad_path = root .. "/tmp/api-lookup-bad.sqlite"
os.remove(bad_path)
os.execute("sqlite3 '" .. bad_path .. "' \"CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT);"
    .. "INSERT INTO meta VALUES('schema_version','2');\"")
local bad, bad_err = lookup.open(bad_path)
assert(bad == nil and bad_err:match("schema_version"))
local missing, missing_err = lookup.open(root .. "/tmp/api-lookup-absent.sqlite")
assert(missing == nil and missing_err)
os.remove(db_path)
os.remove(bad_path)

print("lookup: préférences, genre, versions et schéma OK")
