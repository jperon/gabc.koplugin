-- Mesure une police OTF/CFF et une TTF avec gabc_font, et compare chacune à
-- FreeType (FT_Get_Advance / métriques chargées sans échelle) :
--   GABC_PROBE_OTF=... GABC_PROBE_TTF=... sh test/run.sh test/font_probe.lua
-- Sans variables : la CFF URW et la TTF Noto du FONTDIR. Pour les Libertine
-- (même dessin, em 1000 en OTF et 2048 en TTF), pointer les deux variables
-- sur LinLibertine_DR.otf et LinLibertine_DRah.ttf.
local ffi = require "ffi"
require "ffi/loadlib"
local FT = require "ffi/freetype"
require "ffi/freetype_h"
local ft = ffi.loadlib("freetype", "6")
local Font = require "gabc_font"

ffi.cdef [[
FT_Error FT_Get_Advance(FT_Face, FT_UInt, FT_Int32, FT_Fixed *);
]]

local fontdir = os.getenv("FONTDIR") or "fonts"
local OTF = os.getenv("GABC_PROBE_OTF") or (fontdir .. "/urw/NimbusRomNo9L-Reg.cff")
local TTF = os.getenv("GABC_PROBE_TTF") or (fontdir .. "/noto/NotoSerif-Regular.ttf")
local TEXT = "Dóminus"
local SIZE = 20

local flags = bit.bor(ft.FT_LOAD_NO_SCALE, ft.FT_LOAD_NO_HINTING)

-- Décode l'UTF-8 en points de code.
local codepoints = function(text)
  local out, i = {}, 1
  while i <= #text do
    local b = text:byte(i)
    local cp, len
    if b < 0x80 then
      cp, len = b, 1
    elseif b >= 0xF0 then
      cp = (b - 0xF0) * 0x40000 + (text:byte(i + 1) - 0x80) * 0x1000
        + (text:byte(i + 2) - 0x80) * 0x40 + (text:byte(i + 3) - 0x80)
      len = 4
    elseif b >= 0xE0 then
      cp = (b - 0xE0) * 0x1000 + (text:byte(i + 1) - 0x80) * 0x40
        + (text:byte(i + 2) - 0x80)
      len = 3
    elseif b >= 0xC0 then
      cp, len = (b - 0xC0) * 0x40 + (text:byte(i + 1) - 0x80), 2
    else
      cp, len = 0, 1
    end
    out[#out + 1] = cp
    i = i + len
  end
  return out
end

-- Référence FreeType : avance (FT_Get_Advance) et bbox cumulée des glyphes
-- chargés sans échelle.
local freetype_metrics = function(path)
  local size = FT.newFaceSize(path, 16, 0)
  local face = size.face
  local pen, min_x, max_y, min_y = 0, math.huge, -math.huge, math.huge
  local advance = ffi.new("FT_Fixed[1]")
  for _, cp in ipairs(codepoints(TEXT)) do
    local index = ft.FT_Get_Char_Index(face, cp)
    assert(ft.FT_Get_Advance(face, index, flags, advance) == 0, "FT_Get_Advance a échoué")
    assert(ft.FT_Load_Glyph(face, index, flags) == 0, "FT_Load_Glyph a échoué")
    local metrics = face.glyph.metrics
    local width, height = tonumber(metrics.width), tonumber(metrics.height)
    if width > 0 and height > 0 then
      min_x = math.min(min_x, pen + tonumber(metrics.horiBearingX))
      max_y = math.max(max_y, tonumber(metrics.horiBearingY))
      min_y = math.min(min_y, tonumber(metrics.horiBearingY) - height)
    end
    pen = pen + tonumber(advance[0])
  end
  return {
    unitsPerEm = tonumber(face.units_per_EM),
    advance = pen,
    bbox = { minX = min_x, maxY = max_y, height = max_y - min_y },
  }
end

-- Extrêmes d'un chemin SVG produit par gabc_font.outline.
local path_extents = function(d)
  local min_x, max_x, min_y, max_y = math.huge, -math.huge, math.huge, -math.huge
  local numbers = {}
  for n in d:gmatch "([%-%d%.]+)" do numbers[#numbers + 1] = tonumber(n) end
  local i = 1
  while i + 1 <= #numbers do
    local x, y = numbers[i], numbers[i + 1]
    min_x, max_x = math.min(min_x, x), math.max(max_x, x)
    min_y, max_y = math.min(min_y, y), math.max(max_y, y)
    i = i + 2
  end
  return min_x, max_x, min_y, max_y
end

local widths = {}
local check = function(label, path)
  local loaded = Font.load {
    family = "Probe",
    faces = { Regular = { path = path, index = 0 } },
    key = "Probe|" .. path,
  }
  local m = assert(loaded.dictionary, "chargement impossible").Regular
  local ref = freetype_metrics(path)
  local layout = m.layout(TEXT)
  local d, pen = m.outline(TEXT, SIZE / m.unitsPerEm, 0, 0)
  local ink_min, ink_max = path_extents(d)
  widths[#widths + 1] = { label = label, path = path, px = layout.advanceWidth * SIZE / m.unitsPerEm }
  print(label)
  print(string.format("  units_per_em   gabc_font=%-6s freetype=%-6s", tostring(m.unitsPerEm), tostring(ref.unitsPerEm)))
  print(string.format("  avance %-10s gabc_font=%-6d freetype=%-6d", TEXT, layout.advanceWidth, ref.advance))
  print(string.format("  bbox minX      gabc_font=%-6d freetype=%-6d", layout.bbox.minX, ref.bbox.minX))
  print(string.format("  bbox maxY      gabc_font=%-6d freetype=%-6d", layout.bbox.maxY, ref.bbox.maxY))
  print(string.format("  bbox height    gabc_font=%-6d freetype=%-6d", layout.bbox.height, ref.bbox.height))
  print(string.format("  largeur à %dpx  %8.2f px (encre x=[%.2f, %.2f], plume %.2f)",
    SIZE, widths[#widths].px, ink_min, ink_max, pen))
  local ok = m.unitsPerEm == ref.unitsPerEm and layout.advanceWidth == ref.advance
    and layout.bbox.minX == ref.bbox.minX and layout.bbox.maxY == ref.bbox.maxY
    and layout.bbox.height == ref.bbox.height
    and math.abs(pen - layout.advanceWidth * SIZE / m.unitsPerEm) < 1e-6
    and ink_max <= pen + 1e-6
  print(string.format("  => %s", ok and "OK" or "ÉCART"))
  return ok
end

local all = true
for _, entry in ipairs {
  { "OTF/CFF " .. OTF:match "[^/]+$", OTF },
  { "TTF     " .. TTF:match "[^/]+$", TTF },
} do
  local ok, err = pcall(check, entry[1], entry[2])
  if not ok then
    print(string.format("%-24s ERREUR %s", entry[1], tostring(err)))
    all = false
  end
end
if #widths == 2 then
  local ratio = math.abs(widths[1].px - widths[2].px) / math.max(widths[1].px, widths[2].px)
  print(string.format("largeur relative OTF/TTF : %.2f %% d'écart", ratio * 100))
end
os.exit(all and 0 or 1)
