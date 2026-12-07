-- Résolution des indications H###/W### : extraction pure du code et lookup
-- dans invitatorium_indications. Tourne avec l'adaptateur pur (sqlite3 en
-- sous-processus) ; une base v1, ou une table absente, rend nil sans erreur.
local env = require "gabc_env"
env.set(require "gabc_pure")

local lookup = require "gabc_lookup"
local tones = require "gabc_tones"
local sqlite = require "gabc_sqlite_cli"

local root = arg[0]:match("^(.*)/[^/]+$") or "."
root = root:match("^(.*)/test$") or "."
os.execute("mkdir -p '" .. root .. "/tmp'")

local function check_code(gabc, wanted)
    local got = tones.indication_of(gabc)
    assert(got == wanted, string.format("indication_of : %s au lieu de %s",
        tostring(got), tostring(wanted)))
end
check_code("commentary:{\\itshape\\mdseries  Cantor;\\/} {\\bfseries H450};", "H450")
check_code("name:Regem Confessorum Dominum;\nmode:4;\ncommentary:Cantor W304;\n%%\n(c4) Re(g)gem(f)", "W304")
check_code("commentary:Cantor H 450 ;", "H450")
check_code("commentary:{\\bfseries h452};", "H452")
check_code("commentary:Cantor;", nil)
check_code("name:Veníte;\n%%\n(c4) H(f)450(g) (::)", nil)

local db_path = os.getenv("GABC_ORTHO_DB") or
    "/tmp/claude-1000/-home-jacques-programmes-liseuse-koreader/" ..
    "dbf631a8-350f-455d-9617-c1da50ff9f66/scratchpad/office-var.sqlite"
local raw = assert(sqlite.open(db_path))
local stmt = assert(raw:prepare("SELECT gabc FROM chants WHERE id = 16902"))
local row = assert(stmt:step())
stmt:close()
raw:close()
local gabc = row[1]
assert(gabc and gabc:find("commentary:", 1, true), "GABC de l'antienne 16902")
check_code(gabc, "H450")

local db = assert(lookup.open(db_path))
local ind = assert(db:lookup_invitatorium_indication("H450"), "code H450")
assert(ind.chant_id == 14094 and ind.source_book == "Nocturnale Romanum, 2002"
    and ind.source_page == "XXX" and ind.note:find("H450", 1, true),
    "champs de l'indication H450")
local alias = assert(db:invitatorium_indication("H450"))
assert(alias.chant_id == ind.chant_id and alias.source_page == ind.source_page,
    "alias court")
assert(db:lookup_invitatorium_indication("H136").chant_id == 13366)
assert(db:lookup_invitatorium_indication("H268").chant_id == 14097)
assert(db:lookup_invitatorium_indication("H102").chant_id == 14095)
assert(db:lookup_invitatorium_indication("H312") == nil, "code non résolu")
assert(db:lookup_invitatorium_indication(nil) == nil)
assert(db:lookup_invitatorium_indication("") == nil)

-- Chaîne complète : code lu dans l'en-tête -> ton -> segments ordonnés.
local code = tones.indication_of(gabc)
local tone = assert(db:invitatorium_indication(code))
local segs = assert(db:lookup_invitatorium(tone.chant_id))
assert(#segs == 6 and segs.tone.chant_id == 14094, "segments du ton " ..
    tostring(tone.chant_id))
assert(segs[1].idx == 0 and segs[6].kind == "gloria", "ordre des segments")
assert(db:close())

-- Base v1 : aucune table d'invitatoire, l'API rend nil et le lookup existe.
local old_path = root .. "/tmp/api-indication-old.sqlite"
os.remove(old_path)
assert(os.execute("sqlite3 '" .. old_path .. "' < '" ..
    root .. "/test/fixtures/office_mini.sql'") == 0)
local old = assert(lookup.open(old_path))
assert(old:lookup_invitatorium_indication("H450") == nil)
assert(old:invitatorium_indication("H450") == nil)
assert(old:lookup("Tu Domine", "antiphona", {"Solesmes"}).id == 2)
assert(old:close())
os.remove(old_path)

-- Base partielle : tons présents, table des indications absente.
local part_path = root .. "/tmp/api-indication-partial.sqlite"
os.remove(part_path)
assert(os.execute("sqlite3 '" .. part_path .. "' \""
    .. "CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT);"
    .. "INSERT INTO meta VALUES('schema_version','1');"
    .. "CREATE TABLE chants(id INTEGER PRIMARY KEY, version TEXT, mode TEXT, proofread INTEGER, gabc TEXT);"
    .. "CREATE TABLE texts(key TEXT, genre TEXT);"
    .. "CREATE TABLE matches(key TEXT, chant_id INTEGER);"
    .. "CREATE TABLE invitatorium_tones(chant_id INTEGER PRIMARY KEY, mode TEXT,"
    .. " label TEXT, version TEXT, source_book TEXT, source_page TEXT, note TEXT);"
    .. "INSERT INTO invitatorium_tones VALUES(14095,'4','Tonus 4d solemnis',"
    .. "'Sandhofe','Nocturnale Romanum','XXXVI',NULL);\"") == 0)
local part = assert(lookup.open(part_path))
assert(part:list_invitatorium_tones("4")[1].chant_id == 14095)
assert(part:lookup_invitatorium_indication("H102") == nil)
assert(part:invitatorium_indication("H102") == nil)
assert(part:close())
os.remove(part_path)

print("indication: code H###/W###, lookup pur et repli sans table OK")
