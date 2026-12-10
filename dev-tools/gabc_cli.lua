local root = (debug.getinfo(1, "S").source:match("^@(.*)/dev%-tools/")) or "./"
package.path = root .. "/?.lua;" .. root .. "/?/init.lua;" .. root .. "/engine/?.lua;" .. root .. "/engine/?/init.lua;" .. package.path
local env = require("gabc_env")
env.set(require("gabc_pure"))
local lookup = require("gabc_lookup")
local tones = require("gabc_tones")
local engine = require("gabc_engine")
local DEFAULT_TEXT = "Prope est iam Dominus, * Veníte, adorémus."
local DEFAULT_VERSE = "Sed in lege Dómini volúntas eius, * in lege eius meditábitur die ac nocte."
local DEFAULT_TONE = "8G"
local opts = { }
local i = 1
while i <= #arg do
  local flag = arg[i]
  if flag == "--db" or flag == "--texte" or flag == "--verset" or flag == "--ton" or flag == "--sortie" then
    i = i + 1
    opts[flag:sub(3)] = arg[i]
  elseif flag == "--aide" or flag == "-h" or flag == "--help" then
    print("gabc_cli: --db BASE --texte TEXTE --verset VERSET --ton TON --sortie DOSSIER")
    return 
  end
  i = i + 1
end
local db_path = opts.db or os.getenv("GABC_DB")
if not (db_path) then
  io.stderr:write("gabc_cli: base absente : --db BASE ou GABC_DB\n")
  os.exit(2)
end
local text = opts.texte or DEFAULT_TEXT
local verse = opts.verset or DEFAULT_VERSE
local tone_name = opts.ton or DEFAULT_TONE
local out = opts.sortie or "tmp/cli"
local mkdir
mkdir = function(path)
  local parent = path:match("^(.*)/[^/]+$")
  if parent and parent ~= "" and parent ~= path then
    mkdir(parent)
  end
  if not ((require("gabc_pure")).fs.attributes(path, "mode")) then
    return os.execute("mkdir -p '" .. (path:gsub("'", "'\\''")) .. "'")
  end
end
local write
write = function(path, content)
  local f = assert(io.open(path, "w"))
  f:write(content)
  return f:close()
end
mkdir(out)
print("gabc_cli: adaptateur pur (sans KOReader, sans FFI, sans MuPDF)")
local db, open_err = lookup.open(db_path)
assert(db, open_err)
local hit, lookup_err = db:lookup(text, "invitatorium")
assert(hit, "recherche sans résultat pour " .. tostring(text) .. " : " .. tostring(tostring(lookup_err)))
print("recherche: chant #" .. tostring(hit.id) .. ", version " .. tostring(hit.version) .. ", mode " .. tostring(hit.mode))
write(out .. "/piece.gabc", hit.gabc)
print("GABC pièce: " .. tostring(#hit.gabc) .. " octets -> " .. tostring(out) .. "/piece.gabc")
local svg, lines, engrave_err = engine.render(hit.gabc, 400, {
  mode = hit.mode
})
assert(svg, "SVG de la pièce impossible : " .. tostring(engrave_err))
write(out .. "/piece.svg", svg)
print("SVG pièce: " .. tostring(#svg) .. " octets, #" .. tostring(lines and #lines or 0) .. " systèmes -> " .. tostring(out) .. "/piece.svg")
local segments = assert(tones.pointed_text(verse, tone_name))
local pointed = { }
for _index_0 = 1, #segments do
  local seg = segments[_index_0]
  pointed[#pointed + 1] = seg.role and "<" .. tostring(seg.role) .. ">" .. tostring(seg.text) .. "</" .. tostring(seg.role) .. ">" or seg.text
end
print("verset pointé: " .. table.concat(pointed))
local verse_gabc, verse_err = tones.psalm_verse(verse, tone_name)
assert(verse_gabc, verse_err)
write(out .. "/verset.gabc", verse_gabc .. "\n")
print("GABC verset: " .. tostring(#verse_gabc) .. " octets -> " .. tostring(out) .. "/verset.gabc")
local verse_svg, verse_lines, verse_engrave_err = engine.render(verse_gabc, 400, { })
assert(verse_svg, "SVG du verset impossible : " .. tostring(verse_engrave_err))
write(out .. "/verset.svg", verse_svg)
print("SVG verset: " .. tostring(#verse_svg) .. " octets, #" .. tostring(verse_lines and #verse_lines or 0) .. " systèmes -> " .. tostring(out) .. "/verset.svg")
assert(db:close())
return print("gabc_cli: OK (recherche + GABC + SVG, pièce et verset, hors KOReader)")
