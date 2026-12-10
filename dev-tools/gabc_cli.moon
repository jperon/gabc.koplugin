-- Démonstration du cœur réutilisable hors KOReader, sous LuaJIT nu.
--
--   luajit dev-tools/gabc_cli.lua [--db BASE] [--texte TEXTE]
--        [--verset VERSET] [--ton TON] [--sortie DOSSIER]
--
-- Aucun module KOReader n'est chargé : gabc_env reçoit l'adaptateur pur
-- (SHA1 Lua, sqlite3 en sous-processus, police factice exsurge). Le CLI
-- fait une recherche dans la base, produit le GABC et le SVG de la pièce
-- trouvée, puis le pointage, le GABC et le SVG d'un verset de psaume.
-- Sorties : <sortie>/piece.gabc, piece.svg, verset.gabc, verset.svg.

root = (debug.getinfo(1, "S").source\match "^@(.*)/dev%-tools/") or "./"
package.path = root .. "/?.lua;" .. root .. "/?/init.lua;" .. root .. "/engine/?.lua;" .. root .. "/engine/?/init.lua;" .. package.path

env = require "gabc_env"
env.set require "gabc_pure"

lookup = require "gabc_lookup"
tones = require "gabc_tones"
engine = require "gabc_engine"

DEFAULT_TEXT = "Prope est iam Dominus, * Veníte, adorémus."
DEFAULT_VERSE = "Sed in lege Dómini volúntas eius, * in lege eius meditábitur die ac nocte."
DEFAULT_TONE = "8G"

opts = {}
i = 1
while i <= #arg
  flag = arg[i]
  if flag == "--db" or flag == "--texte" or flag == "--verset" or
     flag == "--ton" or flag == "--sortie"
    i += 1
    opts[flag\sub 3] = arg[i]
  elseif flag == "--aide" or flag == "-h" or flag == "--help"
    print "gabc_cli: --db BASE --texte TEXTE --verset VERSET --ton TON --sortie DOSSIER"
    return
  i += 1

db_path = opts.db or os.getenv("GABC_DB")
unless db_path
  io.stderr\write "gabc_cli: base absente : --db BASE ou GABC_DB\n"
  os.exit 2
text = opts.texte or DEFAULT_TEXT
verse = opts.verset or DEFAULT_VERSE
tone_name = opts.ton or DEFAULT_TONE
out = opts.sortie or "tmp/cli"

mkdir = (path) ->
  parent = path\match "^(.*)/[^/]+$"
  mkdir parent if parent and parent != "" and parent != path
  os.execute "mkdir -p '" .. (path\gsub("'", "'\\''")) .. "'" unless (require "gabc_pure").fs.attributes(path, "mode")

write = (path, content) ->
  f = assert io.open path, "w"
  f\write content
  f\close!

mkdir out

print "gabc_cli: adaptateur pur (sans KOReader, sans FFI, sans MuPDF)"
db, open_err = lookup.open db_path
assert db, open_err
hit, lookup_err = db\lookup text, "invitatorium"
assert hit, "recherche sans résultat pour #{text} : #{tostring lookup_err}"
print "recherche: chant ##{hit.id}, version #{hit.version}, mode #{hit.mode}"
write out .. "/piece.gabc", hit.gabc
print "GABC pièce: #{#hit.gabc} octets -> #{out}/piece.gabc"

svg, lines, engrave_err = engine.render hit.gabc, 400, mode: hit.mode
assert svg, "SVG de la pièce impossible : " .. tostring engrave_err
write out .. "/piece.svg", svg
print "SVG pièce: #{#svg} octets, ##{lines and #lines or 0} systèmes -> #{out}/piece.svg"

segments = assert tones.pointed_text verse, tone_name
pointed = {}
for seg in *segments
  pointed[#pointed + 1] = seg.role and "<#{seg.role}>#{seg.text}</#{seg.role}>" or seg.text
print "verset pointé: " .. table.concat pointed
verse_gabc, verse_err = tones.psalm_verse verse, tone_name
assert verse_gabc, verse_err
write out .. "/verset.gabc", verse_gabc .. "\n"
print "GABC verset: #{#verse_gabc} octets -> #{out}/verset.gabc"

verse_svg, verse_lines, verse_engrave_err = engine.render verse_gabc, 400, {}
assert verse_svg, "SVG du verset impossible : " .. tostring verse_engrave_err
write out .. "/verset.svg", verse_svg
print "SVG verset: #{#verse_svg} octets, ##{verse_lines and #verse_lines or 0} systèmes -> #{out}/verset.svg"
assert db\close!
print "gabc_cli: OK (recherche + GABC + SVG, pièce et verset, hors KOReader)"
