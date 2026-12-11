-- Répons découpé : API lookup_responsory sur une miniature de la base
-- enrichie, construite à partir de GABC et de textes DO réels.
package.loaded["gettext"] = function(s) return s end

local lookup = require "gabc_lookup"
local engine = require "gabc_engine"

local root = arg[0]:match("^(.*)/[^/]+$") or "."
root = root:match("^(.*)/test$") or "."

local db_path = root .. "/test/fixtures/response_mini.sqlite"
local handle, err = lookup.open(db_path)
assert(handle, err)
assert(type(handle.lookup_responsory) == "function", "lookup_responsory absent de l'API")

local NATUS = "R.br. Christe, Fili Dei vivi, * Miserére nobis.\n" ..
    "R. Christe, Fili Dei vivi, * Miserére nobis.\n" ..
    "V. Qui natus es de María Vírgine.\n" ..
    "R. Miserére nobis.\n" ..
    "&Gloria1\n" ..
    "R. Christe, Fili Dei vivi, * Miserére nobis."
local SEDES = NATUS:gsub("Qui natus es de María Vírgine", "Qui sedes ad déxteram Patris")
local INMANUS = "R.br. In manus tuas, Dómine, * Comméndo spíritum meum.\n" ..
    "R. In manus tuas, Dómine, * Comméndo spíritum meum.\n" ..
    "V. Redemísti nos, Dómine, Deus veritátis.\n" ..
    "R. Comméndo spíritum meum.\n" ..
    "&Gloria1\n" ..
    "R. In manus tuas, Dómine, * Comméndo spíritum meum."
-- Plusieurs ℟. après le verset : chacun est une reprise, le Gloria garde sa
-- place, et la reprise finale n'est un « corpus » que si son texte est celui
-- du corps.
local MULTI = "R. Corpus primum, * Quod cantatur.\n" ..
    "V. Versus primus.\n" ..
    "R. Prima reprise.\n" ..
    "R. Secunda reprise.\n" ..
    "&Gloria1\n" ..
    "R. Tertia reprise."

local function kinds(parts)
    local out = {}
    for i, part in ipairs(parts) do out[i] = part.kind end
    return table.concat(out, ",")
end

local function check(parts, expected_kinds, chant_id, label)
    assert(parts, label .. ": parties absentes")
    assert(kinds(parts) == expected_kinds,
        label .. ": ordre " .. kinds(parts) .. " au lieu de " .. expected_kinds)
    for i, part in ipairs(parts) do
        if chant_id and part.gabc then
            assert(part.chant_id == chant_id,
                string.format("%s: partie %d du chant %s au lieu de %s",
                    label, i, tostring(part.chant_id), tostring(chant_id)))
            assert(part.gabc:match("%%\n%(%a%d%)"), label .. ": segment non rendable")
        else
            assert(part.gabc == nil, label .. ": GABC inattendu en position " .. i)
            assert(part.chant_id == nil, label .. ": chant inattendu en position " .. i)
        end
        assert(type(part.text) == "string" and part.text ~= "", label .. ": texte vide")
    end
    return parts
end

-- Noël : le même chant (#13127, Solesmes) couvre les cinq parties, y compris
-- le verset propre « Qui natus es » (session idx 6) et la reprise (idx 3).
-- Les préférences ne font pas choisir #18119, qui ne couvre que 3 parties.
local nat = handle:lookup_responsory(NATUS, {"Solesmes"})
check(nat, "corpus,versus,repetitio,gloria,corpus", 13127, "Noël/Solesmes")
assert(nat[2].text == "qui natus es de maria uirgine")
assert(nat[2].gabc:match("initial%-style: 0;"), "lettrine au milieu du répons")
assert(not nat[1].gabc:match("initial%-style: 0;"), "lettrine supprimée au début")

-- Une seule lettrine par pièce : le premier corps est inchangé, le corps
-- final porte un unique `initial-style: 0;` dans son en-tête (avant le %%).
assert(not nat[1].gabc:match("initial%-style"), "en-tête du premier corps modifié")
assert(nat[5].gabc, "corps final sans segment")
local header = nat[5].gabc:match("^(.-)%%")
assert(header and header:match("initial%-style: 0;"), "en-tête initial-style absent avant %%")
local occurrences = 0
for _ in nat[5].gabc:gmatch "initial%-style%s*:%s*0%s*;" do
    occurrences = occurrences + 1
end
assert(occurrences == 1, "initial-style présent " .. occurrences .. " fois dans le corps final")
assert((nat[5].gabc:gsub("initial%-style: 0;\n", "", 1)) == nat[1].gabc,
    "corps final différent du premier hors en-tête")

-- Les segments qui portaient déjà l'en-tête sont remplacés, pas doublés.
for _, i in ipairs({2, 4}) do
    local occurrences = 0
    for _ in nat[i].gabc:gmatch "initial%-style%s*:%s*0%s*;" do
        occurrences = occurrences + 1
    end
    assert(occurrences == 1, "en-tête initial-style dupliqué en position " .. i)
end

-- Le rendu du corps final n'a ni lettrine ni annotation de mode ; celui du
-- premier corps garde les deux (l'annotation vient de `mode:8;` du segment).
local final_svg = assert(engine.render(nat[5].gabc, 400))
assert(not final_svg:find('class="dropCap"', 1, true), "lettrine sur le corps final")
assert(not final_svg:find('class="annotation"', 1, true), "annotation sur le corps final")
local first_svg = assert(engine.render(nat[1].gabc, 400))
assert(first_svg:find('class="dropCap"', 1, true), "lettrine absente du premier corps")
assert(first_svg:find('class="annotation"', 1, true), "annotation absente du premier corps")
check(handle:lookup_responsory(NATUS, {"Solesmes 1961"}),
    "corpus,versus,repetitio,gloria,corpus", 13127, "Noël/couverture avant préférence")

-- Répons ordinaire « Qui sedes » : trois chants couvrent les cinq parties ;
-- la préférence de version, puis proofread/id, départagent (#3102, #11818).
local sed = handle:lookup_responsory(SEDES, {"Solesmes 1961"})
check(sed, "corpus,versus,repetitio,gloria,corpus", 3102, "Qui sedes/1961")
check(handle:lookup_responsory(SEDES, {"Solesmes"}),
    "corpus,versus,repetitio,gloria,corpus", 11818, "Qui sedes/Solesmes")
check(handle:lookup_responsory(SEDES, {}),
    "corpus,versus,repetitio,gloria,corpus", 3102, "Qui sedes/sans préférence")
check(handle:lookup_responsory(SEDES, {"Vatican"}),
    "corpus,versus,repetitio,gloria,corpus", 3102, "Qui sedes/hors préférence")

-- Complies : la reprise DO « Comméndo spíritum meum » n'a pas de segment
-- (le chant #7667 ne chante que « Commendo ») : elle reste en texte, sans
-- revenir à un autre chant pour la parties manquante.
local inm = handle:lookup_responsory(INMANUS, {})
check(inm, "corpus,versus,repetitio,gloria,corpus", 7667, "In manus")
assert(inm[3].text == "commendo spiritum meum" and inm[3].gabc == nil and inm[3].chant_id == nil,
    "reprise non notée rendue en texte")

-- Sans plan `response_parts`, le texte brut est découpé comme l'exporteur.
local needle = "\nR. Christe, Fili Dei vivi, * Miserére nobis.\nV."
local at = assert(NATUS:find(needle, 1, true))
local raw = NATUS:sub(1, at - 1) .. "\nV." .. NATUS:sub(at + #needle)
local direct = handle:lookup_responsory(raw, {"Solesmes"})
assert(direct, "découpage local sans plan")
check(direct, "corpus,versus,repetitio,gloria,corpus", 13127, "découpage local")

-- Plusieurs reprises après le verset : toutes comptent (jamais seulement la
-- première et la dernière), et la reprise finale reste une reprise quand son
-- texte diffère du corps.
local multi = handle:lookup_responsory(MULTI, {})
assert(kinds(multi) == "corpus,versus,repetitio,repetitio,gloria,repetitio",
    "multi-reprises: " .. kinds(multi))
assert(multi[3].text == "prima reprise" and multi[4].text == "secunda reprise",
    "reprises après le verset incomplètes")
assert(multi[6].text == "tertia reprise", "reprise finale perdue")

-- Sans plan ni segment, chaque partie reste en texte (aucun GABC inventé) ;
-- un texte qui n'est pas un répons rend une liste vide, sans erreur.
local unknown = handle:lookup_responsory("R.br. Inconnu, * Nihil.\nV. Nihil.", {})
assert(#unknown == 2 and unknown[1].kind == "corpus" and unknown[2].kind == "versus",
    "parties de texte inattendues")
check(unknown, "corpus,versus", nil, "sans segment")
local none = handle:lookup_responsory("texte quelconque sans répons", {})
assert(type(none) == "table" and #none == 0, "texte inconnu : réponse inattendue")

assert(handle:close())

-- Une base v1 sans les tables additionnelles continue de fonctionner :
-- lookup_responsory renvoie nil (repli sur lookup), sans erreur.
local old_path = root .. "/tmp/api-response-old.sqlite"
os.remove(old_path)
local code = os.execute("sqlite3 '" .. old_path .. "' < '" ..
    root .. "/test/fixtures/office_mini.sql'")
assert(code == 0, "chargement de l'ancienne fixture impossible")
local old, old_err = lookup.open(old_path)
assert(old, old_err)
assert(old:lookup("Tu Domine", "antiphona", {"Solesmes"}).id == 2)
assert(old:lookup_responsory("R.br. Christe, Fili Dei vivi, * Miserére nobis.", {}) == nil,
    "base ancienne : repli attendu")
assert(old:close())
os.remove(old_path)

print("response: plan, découpage, chant unique, parties sans segment et repli OK")
