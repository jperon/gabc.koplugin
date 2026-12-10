-- Le chemin par bandes (un document par pièce) doit graver exactement les
-- mêmes PNG que l'ancien chemin (un document par système), octet pour octet,
-- en gris comme en RGB. On masque rasterize_many pour rejouer l'ancien chemin.
local api = require "gabc_api"
local adapter = require "gabc_koreader"

local root = arg[0]:match("^(.*)/[^/]+$") or "."
root = root:match("^(.*)/test$") or "."
local dir = root .. "/tmp/raster-identity"
os.execute("rm -rf '" .. dir .. "'; mkdir -p '" .. dir .. "'")

local f = assert(io.open(root .. "/test/corpus/fixture-ad-te-domine-verse-1.gabc", "rb"))
local gabc = f:read("*a")
f:close()

local function read(path)
    local file = assert(io.open(path, "rb"))
    local data = file:read("*a")
    file:close()
    return data
end

local saved = adapter.rasterize_many
assert(saved, "l'adaptateur doit fournir rasterize_many")
for _, red in ipairs({ false, true }) do
    local opts = { width_px = 640, split_lines = true, staff_line_red = red }
    local function render(name)
        local o = { width_px = opts.width_px, split_lines = true,
            staff_line_red = opts.staff_line_red,
            cache_dir = dir .. "/" .. name .. (red and "-red" or "-gray") }
        return api.render_png(gabc, o)
    end
    adapter.rasterize_many = nil
    local legacy = render("legacy")
    adapter.rasterize_many = saved
    local batch = render("batch")
    assert(type(legacy) == "table" and type(batch) == "table", "rendus attendus")
    assert(#legacy == #batch, "nombre de systèmes différent")
    for i = 1, #legacy do
        assert(read(legacy[i]) == read(batch[i]),
            string.format("%s : système %d différent du chemin par document",
                red and "RGB" or "gris", i))
    end
end
print("raster: bandes identiques au chemin par document (gris et RGB)")
