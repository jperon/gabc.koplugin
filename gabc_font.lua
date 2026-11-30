local ffi = require("ffi")
require("ffi/loadlib")
local Font = nil
local FILES = {
  Regular = "urw/NimbusRomNo9L-Reg.cff",
  Italic = "urw/NimbusRomNo9L-RegIta.cff",
  Bold = "urw/NimbusRomNo9L-Med.cff",
  BoldItalic = "urw/NimbusRomNo9L-MedIta.cff"
}
local FAMILY = "serif"
local BASE_STAFF_INTERVAL = 10
local BASE_TEXT_SIZE = 20
local font_dir
font_dir = function()
  local candidates = { }
  local dir = os.getenv("FONTDIR")
  if dir then
    table.insert(candidates, dir)
  end
  table.insert(candidates, "./fonts")
  local exists
  exists = function(candidate)
    local f = io.open(candidate .. "/urw/NimbusRomNo9L-Reg.cff", "rb")
    if f then
      f:close()
      return true
    end
    return false
  end
  for _index_0 = 1, #candidates do
    local candidate = candidates[_index_0]
    if exists(candidate) then
      return candidate
    end
  end
  local ok, FontList = pcall(require, "fontlist")
  if ok and FontList and FontList.fontdir and exists(FontList.fontdir) then
    return FontList.fontdir
  end
  return nil
end
local codepoints
codepoints = function(text)
  local out = { }
  local i = 1
  local n = #text
  while i <= n do
    local b = text:byte(i)
    if b < 0x80 then
      out[#out + 1] = b
      i = i + 1
    elseif b >= 0xF0 then
      out[#out + 1] = (b - 0xF0) * 0x40000 + (text:byte(i + 1) - 0x80) * 0x1000 + (text:byte(i + 2) - 0x80) * 0x40 + (text:byte(i + 3) - 0x80)
      i = i + 4
    elseif b >= 0xE0 then
      out[#out + 1] = (b - 0xE0) * 0x1000 + (text:byte(i + 1) - 0x80) * 0x40 + (text:byte(i + 2) - 0x80)
      i = i + 3
    elseif b >= 0xC0 then
      out[#out + 1] = (b - 0xC0) * 0x40 + (text:byte(i + 1) - 0x80)
      i = i + 2
    else
      i = i + 1
    end
  end
  return out
end
local load_face
load_face = function(path)
  local FT = require("ffi/freetype")
  require("ffi/freetype_h")
  ffi.loadlib("freetype", "6")
  local size = FT.newFaceSize(path, 16)
  local face = size.face
  return {
    face = face,
    size = size
  }
end
local new_measure_font
new_measure_font = function(path)
  local loaded = load_face(path)
  local face = loaded.face
  local ft = ffi.loadlib("freetype", "6")
  local flags = ft.FT_LOAD_NO_SCALE + ft.FT_LOAD_NO_HINTING
  local units_per_em = tonumber(face.units_per_EM)
  if units_per_em == 0 then
    units_per_em = 1000
  end
  local layout
  layout = function(text)
    local pen = 0
    local min_x = math.huge
    local max_y = -math.huge
    local min_y = math.huge
    local _list_0 = codepoints(text)
    for _index_0 = 1, #_list_0 do
      local cp = _list_0[_index_0]
      local index = ft.FT_Get_Char_Index(face, cp)
      ft.FT_Load_Glyph(face, index, flags)
      local metrics = face.glyph.metrics
      local advance = tonumber(metrics.horiAdvance)
      local width = tonumber(metrics.width)
      local height = tonumber(metrics.height)
      if width > 0 and height > 0 then
        local bearing_x = tonumber(metrics.horiBearingX)
        local bearing_y = tonumber(metrics.horiBearingY)
        min_x = math.min(min_x, pen + bearing_x)
        max_y = math.max(max_y, bearing_y)
        min_y = math.min(min_y, bearing_y - height)
      end
      pen = pen + advance
    end
    if min_x == math.huge then
      min_x, max_y, min_y = 0, 0, 0
    end
    return {
      advanceWidth = pen,
      bbox = {
        minX = min_x,
        maxY = max_y,
        height = max_y - min_y
      }
    }
  end
  return {
    unitsPerEm = units_per_em,
    layout = layout,
    path = path,
    face = face,
    size = loaded.size
  }
end
local load
load = function()
  if Font then
    return Font
  end
  local start = os.clock()
  local dir = font_dir()
  if not (dir) then
    error("police MuPDF introuvable (fonts/urw/NimbusRomNo9L-Reg.cff)")
  end
  local dictionary = { }
  for style, name in pairs(FILES) do
    local path = dir .. "/" .. name
    local f = io.open(path, "rb")
    if not (f) then
      error("police MuPDF introuvable : " .. path)
    end
    f:close()
    dictionary[style] = new_measure_font(path)
  end
  Font = {
    dictionary = dictionary,
    family = FAMILY,
    dir = dir,
    staff_interval = BASE_STAFF_INTERVAL,
    text_size = BASE_TEXT_SIZE,
    load_time = os.clock() - start
  }
  return Font
end
local M = {
  FAMILY = FAMILY,
  FILES = FILES,
  BASE_STAFF_INTERVAL = BASE_STAFF_INTERVAL,
  BASE_TEXT_SIZE = BASE_TEXT_SIZE,
  codepoints = codepoints,
  load = load,
  font_dir = function()
    return font_dir()
  end
}
return M
