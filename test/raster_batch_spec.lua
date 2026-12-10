-- Une pièce à plusieurs systèmes ne doit ouvrir le SVG qu'une fois :
-- l'adaptateur reçoit toutes les bandes en un seul appel (rasterize_many),
-- pas un document par système. L'ancien chemin appelait rasterize N fois.
local env = require "gabc_env"
local pure = require "gabc_pure"
local api = require "gabc_api"

local root = arg[0]:match("^(.*)/[^/]+$") or "."
root = root:match("^(.*)/test$") or "."
local dir = root .. "/tmp/raster-batch"
os.execute("rm -rf '" .. dir .. "'; mkdir -p '" .. dir .. "'")

local batch_calls = {}
local bands_seen = nil
local single_calls = 0
function pure.rasterize_many(svg, width, zoom, bands, color)
    batch_calls[#batch_calls + 1] = { svg = svg, width = width, zoom = zoom, color = color }
    bands_seen = bands
    for _, band in ipairs(bands) do
        local out = assert(io.open(band.path, "wb"))
        out:write("PNG")
        out:close()
    end
    return true
end
function pure.rasterize()
    single_calls = single_calls + 1
    return nil, "un document par système"
end
env.set(pure)

local f = assert(io.open(root .. "/test/corpus/fixture-ad-te-domine-verse-1.gabc", "rb"))
local gabc = f:read("*a")
f:close()

local parts = api.render_png(gabc, {
    width_px = 640, cache_dir = dir, split_lines = true, staff_line_red = false,
})
assert(type(parts) == "table", "render_png doit renvoyer les tranches : " .. tostring(parts))
assert(#batch_calls == 1, "un seul appel batch attendu, reçu " .. #batch_calls)
assert(single_calls == 0, "aucun document par système attendu, reçu " .. single_calls)
assert(bands_seen and #bands_seen >= 2, "plusieurs systèmes attendus")

-- Les bandes partitionnent la hauteur du SVG et gardent la hauteur du rendu
-- entier par système : ceil((y1 - y0) * zoom), au moins 1 px.
local zoom = batch_calls[1].zoom
local y = 0
for i, band in ipairs(bands_seen) do
    assert(band.y0 == y, string.format("bande %d : début %.3f au lieu de %.3f", i, band.y0, y))
    y = band.y1
    local height = math.max(1, math.ceil((band.y1 - band.y0) * zoom))
    assert(band.height == height,
        string.format("bande %d : hauteur %d au lieu de %d", i, band.height, height))
end
local svg_h = tonumber(batch_calls[1].svg:match('<svg[^>]-height="([%d%.]+)"'))
assert(svg_h and math.abs(y - svg_h) < 1e-6,
    string.format("les bandes doivent couvrir le SVG : %.3f ≠ %.3f", y, svg_h or -1))
for i, part in ipairs(parts) do
    local file = assert(io.open(part, "rb"), "tranche " .. i .. " absente : " .. part)
    file:close()
end
print(string.format("raster: 1 ouverture pour %d systèmes", #bands_seen))
