-- Annotation de mode au-dessus de la lettrine, comme dans les livres de
-- Solesmes : « 8 » en chiffres arabes, dérivé de mode: quand l'en-tête n'a
-- pas d'annotation:, rien sans lettrine (initial-style: 0).
package.loaded["gettext"] = function(s) return s end

local X = require "exsurge"
local E = require "gabc_engine"
local api = require "gabc_api"

local font = {
    unitsPerEm = 1000,
    layout = function(text)
        return {
            advanceWidth = 500 * #text,
            bbox = { minX = 0, maxY = 700, height = 900 },
        }
    end,
}

-- Le SVG de l'oracle n'écrit pas font-size sur les <text> (c'est la classe
-- CSS qui le porte) : on lit la taille déclarée pour la classe.
local function css_size(svg, cls)
    local size = svg:match("%." .. cls .. "{fill:#000;font%-family:Fake;font%-size:([%d%.]+)px")
    assert(size, "taille CSS absente pour " .. cls)
    return tonumber(size)
end

-- x/y d'un <text> de classe donnée, sans confondre x= avec source-index=.
local function text_xy(svg, cls)
    local tag = svg:match('<text[^>]-class="' .. cls .. '"[^>]*>')
    assert(tag, "texte " .. cls .. " absent")
    local x = tonumber(tag:match('%sx="([%-%d%.]+)"'))
    local y = tonumber(tag:match('%sy="([%-%d%.]+)"'))
    assert(x and y, "position absente pour " .. cls)
    return x, y
end

local function first_staff_x(svg)
    local x = svg:match('<line x1="([%-%d%.]+)"')
    assert(x, "portée absente")
    return tonumber(x)
end

local function annotation_text(svg)
    local body = svg:match('<text[^>]-class="annotation"[^>]*>(.-)</text>')
    return body and (body:gsub("<[^>]->", ""))
end

-- 1. Géométrie (police factice de l'oracle) : l'annotation est centrée
--    au-dessus de la lettrine, sans déplacer la lettrine ni la portée, et
--    sans chevaucher ni l'une ni l'autre.
local source = "name:Test;\nmode:8;\n%%\n(c4) A(f)ve(g) Ma(f)rí(gh)a.(h) (::)\n"
local base = X.render_svg(source, 400, { useDropCap = true, dropCapLines = 1 })
local annotated = X.render_svg(source, 400, {
    useDropCap = true,
    dropCapLines = 1,
    mode = "8",
    mode_number_system = "arabic",
})
assert(annotation_text(annotated) == "8", "annotation de mode 8 attendue")
assert(annotation_text(base) == nil, "sans option, pas d'annotation")

local function geometry(svg)
    local dx, dy = text_xy(svg, "dropCap")
    local result = {
        drop_x = dx,
        drop_y = dy,
        staff_x = first_staff_x(svg),
    }
    if not svg:find('class="annotation"', 1, true) then
        return result
    end
    local ax, ay = text_xy(svg, "annotation")
    local asize = css_size(svg, "annotation")
    local dsize = css_size(svg, "dropCap")
    local text = annotation_text(svg)
    -- police factice : avance 0.5 em, ascension 0.7 em, descente 0.2 em
    result.ann_x = ax
    result.ann_y = ay
    result.ann_right = ax + 0.5 * asize * #text / 2
    result.ann_bottom = ay + 0.2 * asize
    result.drop_top = dy - 0.7 * dsize
    return result
end

local g0, g1 = geometry(base), geometry(annotated)
assert(g0.drop_x == g1.drop_x, "la lettrine a bougé horizontalement")
assert(g0.drop_y == g1.drop_y, "la lettrine a bougé verticalement")
assert(g0.staff_x == g1.staff_x, "l'alignement de la portée a bougé")
assert(math.abs(g1.ann_x - g1.drop_x) < 0.001, "annotation non centrée sur la lettrine")
assert(g1.ann_y < g1.drop_y, "annotation non au-dessus de la lettrine")
assert(g1.ann_bottom < g1.drop_top, "annotation chevauchant la lettrine")
assert(g1.ann_right < g1.staff_x, "annotation chevauchant la portée")

-- 2. Chemin du visualiseur : mode: en en-tête -> annotation.
local mode_svg = assert(E.render(source, 400))
assert(annotation_text(mode_svg) == "8", "le moteur ne dérive pas le mode 8")

-- 2 bis. Valeur de mode sans point-virgule final (dernière ligne d'en-tête).
local no_semicolon = "name:Test;\nmode: 7\n%%\n(c4) A(f)ve(g) (::)\n"
local no_semicolon_svg = assert(E.render(no_semicolon, 400))
assert(annotation_text(no_semicolon_svg) == "7", "mode sans point-virgule ignoré")

-- 3. Une annotation: d'en-tête l'emporte sur le mode.
local explicit = "name:Test;\nmode:8;\nannotation: 1. f;\n%%\n(c4) A(f)ve(g) (::)\n"
local explicit_svg = assert(E.render(explicit, 400))
assert(annotation_text(explicit_svg) == "1. f", "annotation: non utilisée")

-- 4. Pas de lettrine (initial-style: 0), pas d'annotation.
local no_initial = "name:Test;\nmode:8;\ninitial-style: 0;\n%%\n(c4) A(f)ve(g) (::)\n"
local no_initial_svg = assert(E.render(no_initial, 400))
assert(annotation_text(no_initial_svg) == nil, "annotation malgré initial-style: 0")

-- 5. Mode inconnu ou vide : pas d'annotation.
for _, head in ipairs({ "mode:p;", "mode:e;", "mode:;" }) do
    local unknown = "name:Test;\n" .. head .. "\n%%\n(c4) A(f)ve(g) (::)\n"
    local unknown_svg = assert(E.render(unknown, 400))
    assert(annotation_text(unknown_svg) == nil, "annotation pour un mode inconnu: " .. head)
end

-- 6. Repli opts.mode (chants.mode passé par breviarium) quand l'en-tête n'en
--    a pas ; il est inclus dans l'empreinte du cache.
local bare = "name:Test;\n%%\n(c4) A(f)ve(g) (::)\n"
local fallback_svg = assert(E.render(bare, 400, { mode = "2" }))
assert(annotation_text(fallback_svg) == "2", "opts.mode non utilisé")

local opts = { width_px = 640, cache_dir = "/tmp/gabc-annotation-cache" }
local path8 = assert(api.path_for(bare, { width_px = 640, cache_dir = opts.cache_dir, mode = "8" }))
local path2 = assert(api.path_for(bare, { width_px = 640, cache_dir = opts.cache_dir, mode = "2" }))
local path1 = assert(api.path_for(bare, { width_px = 640, cache_dir = opts.cache_dir, mode = "8" }))
assert(path8 ~= path2, "le mode n'est pas dans l'empreinte du cache")
assert(path8 == path1, "empreinte de cache instable")

print("annotation_spec: ok")
