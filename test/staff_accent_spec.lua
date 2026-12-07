-- Couleur des accents : l'annotation du mode suit la couleur des lignes de
-- portée (même source, `staff_line_color`), et le noir les noircit.
--   sh test/run.sh test/staff_accent_spec.lua

local X = require "exsurge"

local src = [==[
name:Accents;
mode:8;
%%
(c4) Al(c) ** le(f) <c>lú</c>(fg) * ia.(g.) (::)
]==]

local opts = {useDropCap = true, dropCapLines = 2, mode = "8"}
local function render(color)
    local o = {}
    for k, v in pairs(opts) do o[k] = v end
    if color then o.staff_line_color = color end
    return assert(X.render_svg(src, 400, o))
end

local plain = render(nil)
local red = render("#ff0000")
local black = render("#000000")
assert(red ~= plain and black ~= plain, "la couleur doit changer le rendu")
assert(X.render_svg(src, 400, {useDropCap = true, dropCapLines = 2, mode = "8",
    staff_line_color = "#ff0000"}) == red, "rendu instable")

-- Annotation : la couleur de la portée est posée sur le <text> de l'annotation
-- (le style de l'oracle n'a aucune propriété).
local function annotation(svg)
    return svg:match('<text[^>]*class="annotation"[^>]*>')
end
assert(annotation(plain), "annotation absente")
assert(not annotation(plain):find("fill", 1, true),
    "sans option, l'annotation garde le style de l'oracle")
assert(annotation(red):find("fill: #ff0000", 1, true),
    "annotation non rouge : " .. annotation(red))
assert(annotation(black):find("fill: #000000", 1, true),
    "annotation non noire : " .. annotation(black))
assert(not black:find("#ff0000", 1, true), "du rouge survit en noir")

-- <c>…</c> : la balise couleur de Gregorio est une rubrique ; elle prend la
-- même couleur que les lignes. Par défaut elle garde le rouge de l'oracle.
local function rubric(svg)
    local out = {}
    for open in svg:gmatch("(<tspan[^>]*)>") do
        if open:find('class="rubric"', 1, true) then out[#out + 1] = open end
    end
    return out
end
assert(#rubric(plain) > 0, "<c> non rendu")
for _, span in ipairs(rubric(plain)) do
    assert(span:find("fill: #d00", 1, true), "rubrique par défaut : " .. span)
end
for _, span in ipairs(rubric(red)) do
    assert(span:find("fill: #ff0000", 1, true), "rubrique non rouge : " .. span)
end
for _, span in ipairs(rubric(black)) do
    assert(span:find("fill: #000000", 1, true), "rubrique non noire : " .. span)
end
assert(not black:find("#d00", 1, true), "le rouge de rubrique survit en noir")

-- Les lignes noires restent exactement celles du défaut (attribut inchangé).
local function staff_strokes(svg)
    local out = {}
    for tag in svg:gmatch("<line[^>]*>") do
        if tag:find('class="staffLine"', 1, true)
            or tag:find('class="ledgerLine"', 1, true) then
            out[#out + 1] = assert(tag:match('stroke="([^"]+)"'))
        end
    end
    return out
end
for _, stroke in ipairs(staff_strokes(black)) do
    assert(stroke == "#000", "ligne noire réécrite : " .. stroke)
end
assert(#staff_strokes(red) > 0 and staff_strokes(red)[1] == "#ff0000",
    "les lignes ne portent pas la couleur")

print("annotation: couleur des lignes appliquée, noir = aucun rouge")
