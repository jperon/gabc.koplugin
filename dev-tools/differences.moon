-- Mesure reproductible des DIFFÉRENCES d'antiennes (et non de leur dernière
-- note) : elles sont stockées dans l'en-tête GABC `annotation:` de
-- `chants.gabc` (second bloc d'en-tête, après le premier `%%`), par exemple
-- GregoBase 10704 `annotation: 7c;`, 14387 `annotation: 1g2;`,
-- 10703 `annotation: 8g;`. Le mode vient de la colonne `chants.mode`.
-- `office-part` (ex. `Laudes Ant 3`) est un numéro d'antienne, pas une
-- différence. La base est lue en `mode=ro` via gabc_sqlite_cli.
--
--   luajit dev-tools/differences.lua [base.sqlite] [sortie.tsv]
--   (la base vient de l'argument ou de GABC_DB)
--
-- Sortie (une ligne par différence) : mode <TAB> différence <TAB> occurrences
-- <TAB> id d'exemple <TAB> annotation brute <TAB> présente dans gabc_tones
-- (o/n). Les annotations non canoniques (variantes `*`,`-`, chiffres seuls,
-- mention « Ant », etc.) sont comptées à part et affichées en fin de sortie.

root = (debug.getinfo(1, "S").source\match "^@(.*)/dev%-tools/") or "./"
package.path = root .. "/?.lua;" .. root .. "/?/init.lua;" .. root .. "/engine/?.lua;" .. root .. "/engine/?/init.lua;" .. package.path

sqlite = require "gabc_sqlite_cli"
tones = require "gabc_tones"

db_path = arg[1] or os.getenv("GABC_DB")
unless db_path
    error "base absente : donnez un chemin en argument ou définissez GABC_DB"
out_path = arg[2] or "test/fixtures/differences.tsv"

-- Clés déjà présentes dans les tables imprimées (comparaison insensible à
-- la casse : `8g` / `8G`, `4e` / `4E`).
known = {}
for mode, tone in pairs tones.TONES
    continue unless mode\match "^[1-8]$"
    for key in pairs tone.terminations
        continue if key\match "^%-%-"
        known[mode .. ":" .. (key\lower!)] = true

counts = {}
examples = {}
raw = {}
ignored = {}
total = 0
with_mode = 0
with_annotation = 0

db, db_err = sqlite.open db_path
assert db, db_err
-- `hex(gabc)` évite l'emballage `unistr('…')` que sqlite3 -quote applique
-- aux chaînes contenant des caractères non ASCII (noms de transcripteurs) ;
-- on redécodera les octets en Lua.
stmt = db\prepare "select id, mode, hex(gabc) from chants"

while true
    row = stmt\step!
    break unless row
    total += 1
    mode = tostring(row[2] or "")
    continue unless mode\match "^[1-8]$"
    with_mode += 1
    gabc = (tostring(row[3] or "")\gsub "..", (h) -> string.char tonumber(h, 16))

    annotation = nil
    for line in (gabc\gmatch "[^\n]+")
        value = line\match "^%s*[Aa]nnotation%s*:%s*(.-)%s*$"
        if value
            annotation = value
            break

    continue unless annotation
    with_annotation += 1
    -- On retire espaces, point-virgule et retours éventuels, puis on
    -- normalise les variantes monastiques `*`/`-` en différence simple.
    value = (annotation\gsub("[%s;%*%-]", ""))\lower!
    key = value\match "^([1-8][a-z]+%d*)$"
    unless key
        ignored[value] = (ignored[value] or 0) + 1
        continue
    mode, diff = key\sub(1, 1), key\sub(2)
    id = tostring row[1]
    k = mode .. ":" .. diff
    counts[k] = (counts[k] or 0) + 1
    unless examples[k]
        examples[k] = id
        raw[k] = annotation

keys = {}
for k in pairs counts
    keys[#keys + 1] = k
table.sort keys, (a, b) ->
    ma, da = a\match "^(%d):(.*)$"
    mb, db_diff = b\match "^(%d):(.*)$"
    return ma < mb if ma != mb
    da < db_diff

f = assert io.open out_path, "w"
for k in *keys
    mode, diff = k\match "^(%d):(.*)$"
    present = known[k] and "o" or "n"
    f\write "#{mode}\t#{diff}\t#{counts[k]}\t#{examples[k]}\t#{raw[k]}\t#{present}\n"
f\close!
assert db\close!

present_n, absent_n, absent_chants = 0, 0, 0
for k in *keys
    if known[k]
        present_n += 1
    else
        absent_n += 1
        absent_chants += counts[k]

print "différences : source = chants.gabc, en-tête `annotation:` ; mode = chants.mode"
print "différences : #{total} chants, #{with_mode} en mode 1–8, #{with_annotation} avec annotation"
print "différences : #{#keys} valeurs canoniques, #{present_n} déjà dans gabc_tones, #{absent_n} absentes (#{absent_chants} chants) -> #{out_path}"
absent = {}
for k in *keys
    absent[#absent + 1] = k unless known[k]
table.sort absent
for k in *absent
    print "absente: #{k}\t#{counts[k]} chants\tex. #{examples[k]}\tannotation #{raw[k]}"

ignored_keys = {}
for k in pairs ignored
    ignored_keys[#ignored_keys + 1] = k
table.sort ignored_keys
for k in *ignored_keys
    print "autre: #{k}\t#{ignored[k]} chants"
