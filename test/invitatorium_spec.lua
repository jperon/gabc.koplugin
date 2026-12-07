-- API des tons d'invitatoire : base d'export réelle (lecture seule) et repli
-- sur une base v1. L'adaptateur KOReader lit les textes accentués ; la
-- compatibilité avec l'adaptateur pur est vérifiée dans pure_spec.
package.loaded["gettext"] = function(s) return s end

local lookup = require "gabc_lookup"

local root = arg[0]:match("^(.*)/[^/]+$") or "."
root = root:match("^(.*)/test$") or "."
os.execute("mkdir -p '" .. root .. "/tmp'")
local db_path = os.getenv("GABC_INVITATORIUM_DB") or
    "/home/jacques/Musique/Gregorien/gabc-wt-invtone/data/export/gregobase-office.sqlite"

local db, err = lookup.open(db_path)
assert(db, err)
for _, name in ipairs({"list_invitatorium_tones", "lookup_invitatorium",
        "lookup_invitatorium_reprise"}) do
    assert(type(db[name]) == "function", name .. " absent de l'API")
end

local function by_id(tones)
    local out = {}
    for _, tone in ipairs(tones) do out[tone.chant_id] = tone end
    return out
end

-- Le mode est le seul filtre obligatoire : le mode 4 a 15 tons, le libellé
-- et la version départagent, sans aucune règle d'Office dans gabc.
local mode4 = assert(db:list_invitatorium_tones("4"))
assert(#mode4 == 15, "tons du mode 4 : " .. #mode4)
local tones4 = by_id(mode4)
assert(tones4[13370] and tones4[13370].label == "Tonus 4"
    and tones4[13370].version == "Solesmes 1961"
    and tones4[13370].source_page == "368")
assert(tones4[14095] and tones4[14095].label == "Tonus 4d solemnis"
    and tones4[14095].version == "Sandhofe"
    and tones4[14095].source_page == "XXXVI")
for i = 2, #mode4 do
    local a, b = mode4[i - 1], mode4[i]
    assert(a.label < b.label or (a.label == b.label
        and (a.version or "") <= (b.version or "")), "ordre des tons")
end
local mode5 = assert(db:list_invitatorium_tones("5"))
assert(#mode5 == 2 and by_id(mode5)[10248] and by_id(mode5)[14097])
assert(by_id(mode5)[14097].label == "Tonus 5g")

-- Critères fournis par l'appelant : différence/libellé et versions ordonnées.
local solemn = assert(db:list_invitatorium_tones("4", {label = "4d"}))
assert(#solemn == 1 and solemn[1].chant_id == 14095, "filtre de libellé")
local preferred = assert(db:list_invitatorium_tones("4", {prefs = {"Sandhofe"}}))
assert(preferred[1].chant_id == 14095, "préférence de version")
local criteria = assert(db:list_invitatorium_tones {mode = "5", difference = "5g"})
assert(#criteria == 1 and criteria[1].chant_id == 14097, "critères en table")

-- Quatre tons réels : strophes 0–4, Gloria en 5, GABC autonome et ordonné.
local function check_tone(chant_id, first_text)
    local segs = assert(db:lookup_invitatorium(chant_id), "ton " .. chant_id)
    assert(segs.tone and segs.tone.chant_id == chant_id, "métadonnées du ton")
    assert(segs.tone.mode and segs.tone.label and segs.tone.version)
    assert(#segs == 6, "segments de " .. chant_id .. " : " .. #segs)
    local kinds = {}
    for i, seg in ipairs(segs) do
        assert(seg.idx == i - 1, "idx du segment " .. i .. " de " .. chant_id)
        kinds[i] = seg.kind
        assert(type(seg.text) == "string" and #seg.text > 0, "texte vide")
        assert(#seg.key == 16, "clé du segment " .. i)
        assert(seg.gabc:match("%%\n%(%a%d%)"), "segment non rendable")
        if i == 1 then
            assert(not seg.gabc:match("initial%-style"), "lettrine supprimée")
        else
            assert(seg.gabc:match("initial%-style: 0;"), "lettrine en doublon")
        end
    end
    assert(table.concat(kinds, ",") ==
        "versus,versus,versus,versus,versus,gloria", "ordre des parties")
    if first_text then
        assert(segs[1].text:find(first_text, 1, true), "texte de la première strophe")
    end
    return segs
end

check_tone(14095, "uenite exsultemus")
check_tone(13370)
check_tone(10248)
-- 14097 porte la variante « exultemus » : les strophes sont cherchées par
-- chant_id, pas par la clé du texte du DO.
check_tone(14097, "uenite exsultemus")
assert(db:lookup_invitatorium(8115) == nil, "antienne prise pour un ton")
assert(db:lookup_invitatorium(99999999) == nil, "chant inconnu")
local chosen = assert(db:lookup_invitatorium {mode = "4", label = "4d"})
assert(chosen.tone.chant_id == 14095 and #chosen == 6, "ton par critères")

-- Reprise partielle : clé du texte après le premier '*' du DO.
local rep = assert(db:lookup_invitatorium_reprise("Veníte, adorémus."))
assert(rep.key == "890b0f31524556dc" and rep.text == "uenite adoremus")
assert(rep.gabc:match("name:") and rep.chant_id == 8170, "reprise par défaut")
local noel = assert(db:lookup_invitatorium_reprise("Veníte, adorémus.",
    {chant_id = 13367}))
assert(noel.chant_id == 13367
    and noel.gabc:match("name:Christus natus est nobis;"), "reprise de Noël")
local sal = assert(db:lookup_invitatorium_reprise("Salutári nostro."))
assert(sal.key == "ccfc1a4c113c7c70" and sal.chant_id == 10303)
assert(db:lookup_invitatorium_reprise("Texte inconnu") == nil)
assert(db:close())

-- Base v1 : les tables d'invitatoire sont absentes, tout rend vide sans
-- erreur, et le lookup existant reste inchangé.
local function empty(handle, label)
    local tones = handle:list_invitatorium_tones("4")
    assert(tones == nil or #tones == 0, label .. " : tons inattendus")
    assert(handle:lookup_invitatorium(14095) == nil, label .. " : segments inattendus")
    assert(handle:lookup_invitatorium_reprise("Veníte, adorémus.") == nil,
        label .. " : reprise inattendue")
end

local old_path = root .. "/tmp/api-invitatorium-old.sqlite"
os.remove(old_path)
assert(os.execute("sqlite3 '" .. old_path .. "' < '" ..
    root .. "/test/fixtures/office_mini.sql'") == 0)
local old = assert(lookup.open(old_path))
empty(old, "base v1")
assert(old:lookup("Tu Domine", "antiphona", {"Solesmes"}).id == 2)
assert(old:close())
os.remove(old_path)

-- Base partielle : la table des tons existe, pas celle des segments.
local part_path = root .. "/tmp/api-invitatorium-partial.sqlite"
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
local only = assert(part:list_invitatorium_tones("4"))
assert(#only == 1 and only[1].chant_id == 14095, "table des tons seule")
assert(part:lookup_invitatorium(14095) == nil)
assert(part:lookup_invitatorium_reprise("Veníte, adorémus.") == nil)
assert(part:close())
os.remove(part_path)

print("invitatorium: tons, segments, reprises et repli v1 OK")
