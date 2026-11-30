-- Mesure du coût de render_svg + du rendu MuPDF de la première page.
-- À lancer depuis la racine de l'émulateur (libs/ et fonts/ en relatif) :
--   cd "$EMU" && luajit -e "package.path=..." "$ROOT/test/perf.lua" 800 1100 60 \
--     "$ROOT/test/corpus/fixture-ad-te-domine-verse-1.gabc" ...
-- Chaque fichier produit une ligne : octets, SVG, pages, police, gravure,
-- ouverture totale et rendu MuPDF de la page 1, en millisecondes.

local Engine = require("gabc_engine")
local Font = require("gabc_font")

local width = tonumber(arg[1]) or 800
local height = tonumber(arg[2]) or 1100
local reserve = tonumber(arg[3]) or 60

-- Même règle que Screen:scaleBySize quand le DPI n'est pas forcé (émulateur) :
-- l'échelle de taille suit le plus petit côté, 600 px = 100 %.
local scale = math.min(width, height) / 600
local staff = tonumber(os.getenv("GABC_PERF_STAFF")) or math.ceil(12 * scale)
local text = tonumber(os.getenv("GABC_PERF_TEXT")) or math.ceil(18 * scale)
-- Même marge que gabc_viewer (MARGIN_DP = 15).
local margin = tonumber(os.getenv("GABC_PERF_MARGIN")) or math.ceil(15 * scale)
Engine.set_base_sizes(staff, text)

local function ms(seconds)
  return string.format("%.1f", seconds * 1000)
end

-- Le chargement FreeType n'a lieu qu'une fois par processus : il est mesuré
-- sur le premier fichier, puis nul pour les suivants (cache du module).
local t0 = os.clock()
Font.load()
local font_ms = (os.clock() - t0) * 1000

for i = 4, #arg do
  local path = arg[i]
  local f = assert(io.open(path, "rb"))
  local source = f:read("*a")
  f:close()

  local t1 = os.clock()
  local pages, err = Engine.open(path, width, height, reserve, margin, margin)
  local open_ms = (os.clock() - t1) * 1000
  assert(pages, tostring(err))

  local t2 = os.clock()
  local bb, ph = Engine.page(0, width, height)
  local page_ms = (os.clock() - t2) * 1000
  assert(bb, tostring(ph))

  local svg_w, svg_h = Engine.parse_size(Engine.svg)
  print(string.format(
    "%s\tbytes=%d\tsvg=%dx%.0f\tsvg_bytes=%d\tpages=%d\tstaff=%d\ttext=%d\tmargin=%d\tfont=%.1fms\trender=%sms\topen=%sms\tmupdf_page1=%sms\tpage_px=%dx%d",
    path:match("[^/]+$"), #source, svg_w, svg_h, #Engine.svg, pages, staff, text, margin,
    font_ms, ms(Engine.render_time), ms(open_ms / 1000), ms(page_ms / 1000), bb.w, ph))
  font_ms = 0
  Engine.close()
end
