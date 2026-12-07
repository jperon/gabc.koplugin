-- Tables de différences : mesure complète de la base de l'Office (fixture
-- générée par tools/finales.py) et couverture par gabc_tones.
-- Aucune lecture de la base ici : la fixture est versionnée.
package.path = "./?.lua;" .. package.path

local tones = require "gabc_tones"
local engine = require "gabc_engine"

local baseline = {
    ["1"] = "dfga", ["2"] = "d", ["3"] = "bag", ["4"] = "eg",
    ["5"] = "a", ["6"] = "f", ["7"] = "abcd", ["8"] = "gce"
}
local listed = {}
for key, letters in pairs(baseline) do
    for letter in letters:gmatch "." do
        listed[key .. letter] = true
    end
end

local rows = {}
local total = 0
for line in io.lines("test/fixtures/finales.tsv") do
    local mode, final, count, example = line:match("^(%d)\t([a-m])\t(%d+)\t(%d+)$")
    assert(mode, "ligne de fixture invalide : " .. line)
    rows[#rows + 1] = { mode = mode, final = final, count = tonumber(count), example = example }
    total = total + tonumber(count)
end
assert(#rows == 74, #rows .. " paires mode/finale au lieu de 74")
assert(total == 6030, total .. " chants au lieu de 6030")
print(string.format("finales: %d chants, %d paires", total, #rows))

local function termination(mode, final)
    local tone = assert(tones.resolve(mode), "ton inconnu " .. mode)
    for key, entry in pairs(tone.terminations) do
        if not key:match("^%-%-") and key:lower() == final then
            return entry
        end
    end
end

-- 7c figurait déjà dans jgabc/GregoBase 18361 : non-régression.
local seven_c = assert(termination("7", "c"), "différence 7c absente")
assert(seven_c.source:match("jgabc") and seven_c.source:match("GregoBase"))
print("finales: 7c présent (jgabc 7.c, GregoBase 18361)")

local verse = "Gloria patri et filio et spiritui sancto, * sicut erat in principio."
local added, tested = 0, 0
local rare = 0
for _, row in ipairs(rows) do
    if row.count < 10 then
        -- Transcriptions atypiques : mesurées, mais pas érigées en différences.
        rare = rare + 1
    else
        local entry = assert(termination(row.mode, row.final),
            string.format("différence %s%s absente (%d chants, ex. %s)",
                row.mode, row.final, row.count, row.example))
        if not listed[row.mode .. row.final] then
            added = added + 1
            assert(type(entry.notes) == "string" and #entry.notes > 0,
                "cadence vide pour " .. row.mode .. row.final)
            assert(entry.source and entry.source:match("LU p%.") and
                entry.source:match("GregoBase") and entry.source:match("jgabc"),
                "source incomplète pour " .. row.mode .. row.final)
            local gabc, err = tones.psalm_verse(verse, row.mode .. row.final)
            assert(gabc and not err, (row.mode .. row.final) .. " : " .. tostring(err))
            local svg, lines, engrave_err = engine.render(gabc, 400, {})
            assert(svg and not engrave_err,
                (row.mode .. row.final) .. " SVG : " .. tostring(engrave_err))
            assert(not svg:find(">ERR<", 1, true),
                (row.mode .. row.final) .. " : neumes non dessinés")
            assert(lines and #lines >= 1, (row.mode .. row.final) .. " : bornes absentes")
            tested = tested + 1
        end
    end
end
assert(added == 25, added .. " différences ajoutées au lieu de 25")
assert(rare == 40, rare .. " paires rares au lieu de 40")
print(string.format("finales: %d différences ajoutées, %d GABC gravés sans erreur, %d rares",
    added, tested, rare))
