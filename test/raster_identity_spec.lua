-- Le chemin par bandes (un document par pièce) doit graver le même contenu que
-- l'ancien chemin (un document par système), en gris comme en RGB. On masque
-- rasterize_many pour rejouer l'ancien chemin.
--
-- Depuis le moteur 1b84bd7, les bornes de systèmes sont fractionnaires et
-- MuPDF n'applique pas la translation de viewBox (chemin par document, en
-- double avant arrondi) exactement comme une matrice explicite (chemin par
-- bandes, en float) : quelques pixels de bord diffèrent de quelques niveaux
-- d'antialiasing, sans perte d'encre. La comparaison exige donc des
-- dimensions égales, une encre identique et des écarts bornés, au lieu de
-- l'identité octet pour octet.
local ffi = require "ffi"
require "ffi/loadlib"
local api = require "gabc_api"
local adapter = require "gabc_koreader"
local Png = require "ffi/png"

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

-- Compare deux PNG décodés : dimensions, encre totale et écarts par pixel.
local MAX_DELTA = 32          -- un cran d'antialiasing, jamais un glyphe perdu
local MAX_FRACTION = 0.01     -- 1 % des pixels au plus
local INK_TOLERANCE = 0.0001  -- 0,01 % d'encre

local function compare(path_a, path_b, components, label)
    local ok_a, image_a = Png.decodeFromFile(path_a, components)
    assert(ok_a, image_a)
    local ok_b, image_b = Png.decodeFromFile(path_b, components)
    assert(ok_b, image_b)
    assert(image_a.width == image_b.width and image_a.height == image_b.height,
        label .. ": dimensions différentes")
    local data_a = ffi.cast("unsigned char*", image_a.data)
    local data_b = ffi.cast("unsigned char*", image_b.data)
    local total = image_a.width * image_a.height * components
    local differing, max_delta, ink_a, ink_b = 0, 0, 0, 0
    for i = 0, total - 1 do
        local va, vb = data_a[i], data_b[i]
        ink_a = ink_a + (255 - va)
        ink_b = ink_b + (255 - vb)
        if va ~= vb then
            differing = differing + 1
            max_delta = math.max(max_delta, math.abs(va - vb))
        end
    end
    assert(differing <= total * MAX_FRACTION,
        ("%s : %d pixels différents sur %d"):format(label, differing, total))
    assert(max_delta <= MAX_DELTA,
        ("%s : écart maximal %d > %d"):format(label, max_delta, MAX_DELTA))
    assert(math.abs(ink_a - ink_b) <= math.max(1, ink_a * INK_TOLERANCE),
        ("%s : encre %d ≠ %d"):format(label, ink_a, ink_b))
    return differing, max_delta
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
        compare(legacy[i], batch[i], red and 3 or 1,
            string.format("%s : système %d", red and "RGB" or "gris", i))
    end
end
print("raster: bandes identiques au chemin par document (gris et RGB)")
