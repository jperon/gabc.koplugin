local Engine = require("gabc_engine")
local Exsurge = require("exsurge")
local ROOT = "."
local here = debug.getinfo(1, "S").source
if here:sub(1, 1) == "@" then
  here = here:sub(2)
end
local found = here:match("^(.*)/test/[^/]+$")
if found then
  ROOT = found
end
local read
read = function(name)
  local f = assert(io.open(ROOT .. "/test/reference/" .. name .. ".svg", "r"))
  local svg = f:read("*a")
  f:close()
  return svg
end
local svg = read("fixture-ad-te-domine-verse-1")
local w, h = Engine.parse_size(svg)
assert(w == 400 and h > 700, "dimensions SVG inattendues: " .. tostring(w) .. "x" .. tostring(h))
local ys = Engine.line_positions(svg)
assert(#ys == 8, "attendu 8 lignes de chant, obtenu " .. tostring(#ys))
local bounds = Engine.page_bounds(svg, 800, 1100, 60)
assert(#bounds >= 2, "attendu au moins 2 pages, obtenu " .. tostring(#bounds))
local capacity = 1040 / (800 / w)
local prev = 0
for i, b in ipairs(bounds) do
  assert(b[1] == prev, "page " .. tostring(i) .. " ne commence pas où la précédente finit")
  assert(b[2] > b[1], "page " .. tostring(i) .. " vide")
  assert(b[2] - b[1] <= capacity + 0.001, "page " .. tostring(i) .. " trop haute: " .. tostring(b[2] - b[1]) .. " > " .. tostring(capacity))
  for _index_0 = 1, #ys do
    local y = ys[_index_0]
    assert(math.abs(b[1] - y) > 8 or b[1] == 0, "frontière sur la ligne de chant " .. tostring(y))
  end
  prev = b[2]
end
assert(prev == h, "la dernière page ne couvre pas la fin du SVG")
local piece = Engine.svg_for_page(svg, bounds[1][1], bounds[1][2])
assert((piece:find('height="' .. bounds[1][2] .. '"', 1, true)), "hauteur de page non réécrite")
assert((piece:find('viewBox="0 0 400 ' .. bounds[1][2] .. '"', 1, true)), "viewBox non réécrit")
assert((piece:match("<defs")), "defs perdus")
assert(#Engine.line_positions(piece) == #ys, "contenu des lignes altéré")
local plain = '<svg xmlns="http://www.w3.org/2000/svg" width="400" height="1000" ' .. 'viewBox="0 0 400 1000"><g><g class="Titles"></g></g></svg>'
local b2 = Engine.page_bounds(plain, 400, 400, 0)
assert(#b2 == 3, "attendu 3 pages sans lignes, obtenu " .. tostring(#b2))
assert(((b2[1][1] == 0 and b2[1][2] == 400 and b2[2][2] == 800 and b2[3][2] == 1000)), "découpe de repli incorrecte")
local one = '<svg width="400" height="1000"><g class="chantLine" ' .. 'transform="translate(0,500)"></g></svg>'
local b3 = Engine.page_bounds(one, 400, 400, 0)
assert((#b3 == 3 and b3[1][2] == 400 and b3[2][1] == 400), "une ligne isolée doit encore être découpée")
local f = assert(io.open(ROOT .. "/test/corpus/fixture-ad-te-domine-verse-1.gabc", "r"))
local source = f:read("*a")
f:close()
local got = Exsurge.render_svg(source, 400, {
  path = ROOT .. "/test/corpus/fixture-ad-te-domine-verse-1.gabc"
})
assert(got == svg, "le shim ne renvoie pas le SVG de référence")
local ok, err = pcall(Exsurge.render_svg, source, 400, {
  path = "/tmp/inconnu.gabc"
})
assert(not ok and (tostring(err):match("moteur non port")), "un fichier hors corpus doit être refusé: " .. tostring(tostring(err)))
return print("viewer_spec: OK")
