-- Conditions d'usage (match_conditions) : même texte, mélodie selon le jour.
-- La miniature est extraite de la base exportée réelle, sans écriture dessus.
package.loaded["gettext"] = function(s) return s end

local norm = require "gabc_norm"
local lookup = require "gabc_lookup"

local root = arg[0]:match("^(.*)/[^/]+$") or "."
root = root:match("^(.*)/test$") or "."

local db = assert(lookup.open(root .. "/test/fixtures/conditions_mini.sqlite"))

local function key(text)
    return norm.text_key(norm.normalize_text(text))
end

-- Trois clés réelles, telles que le port les calcule depuis le texte DO.
local PROPE = "Prope est jam Dóminus, * Veníte, adorémus."
local REGEM = "Regem ventúrum Dóminum, * Veníte, adorémus."
local CONFESSOR = "Regem Confessórum Dóminum, * Veníte, adorémus, allelúja."
assert(key(PROPE) == "0f36c50f051391a0", "clé Prope inattendue")
assert(key(REGEM) == "8bd29715330227c2", "clé Regem inattendue")
assert(key(CONFESSOR) == "1d044fd08db03be4", "clé Regem confessorum inattendue")

local function id(text, prefs, context)
    local hit = db:lookup(text, "invitatorium", prefs, context)
    return hit and tonumber(hit.id)
end

-- Avent III : #14108 « in Dominicis », #14109 « in Feriis ». La condition
-- passe AVANT la préférence de version : Solesmes 2000s perd pour les deux
-- jours, alors que sans contexte il gagne.
local solesmes_2000s = { "Solesmes 2000s" }
assert(id(PROPE, solesmes_2000s) == 15747, "sans contexte : comportement v1 altéré")
assert(id(PROPE, solesmes_2000s, { dominica = true }) == 14108, "dimanche : #14108 attendu")
assert(id(PROPE, solesmes_2000s, { feria = true }) == 14109, "férie : #14109 attendu")
assert(id(PROPE, solesmes_2000s, {}) == 15747, "contexte vide : repli v1 attendu")
assert(id(PROPE, solesmes_2000s, { dominica = true, minor = true }) == 14108)

-- « Regem venturum » : #14106/#14107, mêmes règles. Un chant sans condition
-- (#8225) reprend la main quand toutes les conditions sont fausses.
assert(id(REGEM, { "Solesmes 2000s" }) == 15746)
assert(id(REGEM, { "Solesmes 2000s" }, { dominica = true }) == 14106)
assert(id(REGEM, { "Solesmes 2000s" }, { feria = true }) == 14107)
assert(id(REGEM, {}, { major = true }) == 8225,
    "chant sans condition attendu quand toutes les conditions sont fausses")

-- Deux autres conditions réelles de la table, sur la même clé pascale :
-- #16903 (min.), #16904 (maj.), #16905 (t.p.), #16902 (simpl.).
assert(id(CONFESSOR, {}, { simplex = true }) == 16902)
assert(id(CONFESSOR, {}, { minor = true }) == 16903)
assert(id(CONFESSOR, {}, { major = true }) == 16904)
assert(id(CONFESSOR, {}, { tempus_paschale = true }) == 16905)
-- Sans contexte : proofread/id, identique à la base v1.
assert(id(CONFESSOR, {}) == 16902)
assert(db:close())

-- Une base v1 sans match_conditions ignore le contexte fourni.
local old_path = root .. "/tmp/api-conditions-old.sqlite"
os.remove(old_path)
assert(os.execute("sqlite3 '" .. old_path .. "' < '" ..
    root .. "/test/fixtures/office_mini.sql'") == 0)
local old = assert(lookup.open(old_path))
local function old_id(context)
    local hit = old:lookup("Tu Domine", "antiphona", { "Vatican" }, context)
    return hit and tonumber(hit.id)
end
assert(old_id(nil) == 3 and old_id({ dominica = true }) == 3,
    "base sans conditions : le contexte ne doit rien changer")
assert(old:close())
os.remove(old_path)

-- Répons en parties : la condition est lue sur la clé du répons entier et
-- départage les chants avant la couverture et la préférence de version.
local resp_path = root .. "/tmp/api-conditions-responsory.sqlite"
os.remove(resp_path)
assert(os.execute("cp '" .. root .. "/test/fixtures/response_mini.sqlite' '" .. resp_path .. "'") == 0)
assert(os.execute("sqlite3 '" .. resp_path .. "' \"CREATE TABLE match_conditions"
    .. "(key TEXT, chant_id INTEGER, condition TEXT, source TEXT);"
    .. "INSERT INTO match_conditions VALUES"
    .. "('10f0f2891fca6f9a',11818,'dominica','titre'),"
    .. "('10f0f2891fca6f9a',3102,'feria','titre');\"") == 0)
local resp = assert(lookup.open(resp_path))
local SEDES = "R.br. Christe, Fili Dei vivi, * Miserére nobis.\n" ..
    "R. Christe, Fili Dei vivi, * Miserére nobis.\n" ..
    "V. Qui sedes ad déxteram Patris.\n" ..
    "R. Miserére nobis.\n&Gloria1\n" ..
    "R. Christe, Fili Dei vivi, * Miserére nobis."
local function resp_id(context)
    local parts = resp:lookup_responsory(SEDES, { "Solesmes 1961" }, context)
    return parts and parts[1] and tonumber(parts[1].chant_id)
end
assert(resp_id(nil) == 3102, "répons sans contexte : comportement v1 altéré")
assert(resp_id({ dominica = true }) == 11818, "répons du dimanche : #11818 attendu")
assert(resp_id({ feria = true }) == 3102, "répons de férie : #3102 attendu")
-- Contexte vide : toutes les conditions sont fausses, donc le chant sans
-- condition (#13127) reprend la main, même sans préférence pour sa version.
assert(resp_id({}) == 13127, "répons : chant sans condition attendu")
assert(resp:close())
os.remove(resp_path)

print("conditions: dominica/feria, simplex/minor/major/tempus_paschale, repli v1 et répons OK")
