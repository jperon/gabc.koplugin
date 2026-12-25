local ffi = require("ffi")
require("ffi/loadlib")
local DefaultFont = nil
local Fonts = { }
local FILES = {
  Regular = "urw/NimbusRomNo9L-Reg.cff",
  Italic = "urw/NimbusRomNo9L-RegIta.cff",
  Bold = "urw/NimbusRomNo9L-Med.cff",
  BoldItalic = "urw/NimbusRomNo9L-MedIta.cff"
}
local FAMILY = "serif"
local BASE_STAFF_INTERVAL = 12
local BASE_TEXT_SIZE = 18
local STYLES = {
  "Regular",
  "Italic",
  "Bold",
  "BoldItalic"
}
local OFFICE_SIGNS = {
  [0x2123] = true,
  [0x211F] = true
}
local OFFICE_FALLBACK_FONTS = {
  "noto/NotoSerif-Regular.ttf",
  "freefont/FreeSerif.ttf",
  "noto/NotoSans-Regular.ttf",
  "freefont/FreeSans.ttf"
}
local OfficeFallback = nil
local SYNTHETIC_BOLD = 0.02
local OPTICAL_VARIANTS = {
  "Display",
  "Text",
  "Caption"
}
local warn
warn = function(msg)
  local ok, logger = pcall(require, "logger")
  if ok and logger and logger.warn then
    return logger.warn(msg)
  else
    return io.stderr:write(tostring(msg) .. "\n")
  end
end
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
local utf8_char
utf8_char = function(cp)
  if cp < 0x80 then
    return string.char(cp)
  elseif cp < 0x800 then
    return string.char(0xC0 + math.floor(cp / 0x40), 0x80 + cp % 0x40)
  elseif cp < 0x10000 then
    return string.char(0xE0 + math.floor(cp / 0x1000), 0x80 + math.floor(cp / 0x40) % 0x40, 0x80 + cp % 0x40)
  else
    return string.char(0xF0 + math.floor(cp / 0x40000), 0x80 + math.floor(cp / 0x1000) % 0x40, 0x80 + math.floor(cp / 0x40) % 0x40, 0x80 + cp % 0x40)
  end
end
local load_face
load_face = function(path, index)
  local FT = require("ffi/freetype")
  require("ffi/freetype_h")
  ffi.loadlib("freetype", "6")
  local size = FT.newFaceSize(path, 16, index or 0)
  local face = size.face
  return {
    face = face,
    size = size
  }
end
local format_number
format_number = function(value)
  local text = string.format("%.3f", value)
  if text:match("%.") then
    text = (text:gsub("0+$", "")):gsub("%.$", "")
  end
  if text == "" or text == "-0" then
    text = "0"
  end
  return text
end
local contour_path
contour_path = function(outline, first, last, transform)
  local points = outline.points
  local tags = outline.tags
  local n = last - first + 1
  if n <= 0 then
    return ""
  end
  local index
  index = function(k)
    return first + ((k - 1) % n)
  end
  local px
  px = function(k)
    return tonumber(points[index(k) - 1].x)
  end
  local py
  py = function(k)
    return tonumber(points[index(k) - 1].y)
  end
  local tag
  tag = function(k)
    return tonumber(tags[index(k) - 1]) % 4
  end
  local out = { }
  local start = nil
  for k = 1, n do
    if tag(k) == 1 then
      start = k
      break
    end
  end
  if not (start) then
    out[#out + 1] = "M" .. transform((px(n) + px(1)) / 2, (py(n) + py(1)) / 2)
    for k = 1, n do
      local nxt = k % n + 1
      out[#out + 1] = "Q" .. transform(px(k), py(k)) .. transform((px(k) + px(nxt)) / 2, (py(k) + py(nxt)) / 2)
    end
    out[#out + 1] = "Z"
    return table.concat(out, " ")
  end
  local seq = { }
  for k = start, start + n - 1 do
    seq[#seq + 1] = k
  end
  local at
  at = function(i)
    return seq[((i - 1) % #seq) + 1]
  end
  out[#out + 1] = "M" .. transform(px(at(1)), py(at(1)))
  local i = 2
  while i <= #seq do
    local kind = tag(at(i))
    if kind == 1 then
      out[#out + 1] = "L" .. transform(px(at(i)), py(at(i)))
      i = i + 1
    elseif kind == 0 then
      local nxt = at(i + 1)
      if tag(nxt) == 1 then
        out[#out + 1] = "Q" .. transform(px(at(i)), py(at(i))) .. transform(px(nxt), py(nxt))
        i = i + 2
      else
        out[#out + 1] = "Q" .. transform(px(at(i)), py(at(i))) .. transform((px(at(i)) + px(nxt)) / 2, (py(at(i)) + py(nxt)) / 2)
        i = i + 1
      end
    else
      local c2 = at(i + 1)
      local e = at(i + 2)
      out[#out + 1] = "C" .. transform(px(at(i)), py(at(i))) .. transform(px(c2), py(c2)) .. transform(px(e), py(e))
      i = i + 3
    end
  end
  out[#out + 1] = "Z"
  return table.concat(out, " ")
end
local office_fallback
office_fallback = function()
  if OfficeFallback ~= nil then
    return OfficeFallback
  end
  OfficeFallback = false
  local dir = font_dir()
  if not (dir) then
    return false
  end
  local ft = ffi.loadlib("freetype", "6")
  for _index_0 = 1, #OFFICE_FALLBACK_FONTS do
    local _continue_0 = false
    repeat
      local name = OFFICE_FALLBACK_FONTS[_index_0]
      local path = dir .. "/" .. name
      local f = io.open(path, "rb")
      if not (f) then
        _continue_0 = true
        break
      end
      f:close()
      local ok, loaded = pcall(load_face, path, 0)
      if not (ok and loaded) then
        _continue_0 = true
        break
      end
      if ft.FT_Get_Char_Index(loaded.face, 0x2123) ~= 0 and ft.FT_Get_Char_Index(loaded.face, 0x211F) ~= 0 then
        OfficeFallback = loaded
        break
      end
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  return OfficeFallback
end
local new_measure_font
new_measure_font = function(path, index)
  local loaded = load_face(path, index)
  local face = loaded.face
  local ft = ffi.loadlib("freetype", "6")
  local flags = ft.FT_LOAD_NO_SCALE + ft.FT_LOAD_NO_HINTING
  local kerning
  kerning = function(target, left, right)
    local vector = ffi.new("FT_Vector[1]")
    if ft.FT_Get_Kerning(target, left, right, 2, vector) == 0 then
      return tonumber(vector[0].x)
    else
      return 0
    end
  end
  local units_per_em = tonumber(face.units_per_EM)
  if units_per_em == 0 then
    units_per_em = 1000
  end
  local descender = -tonumber(face.descender) / units_per_em
  if descender < 0 then
    descender = 0
  end
  local office_target
  office_target = function(cp)
    if not (OFFICE_SIGNS[cp]) then
      return 
    end
    if ft.FT_Get_Char_Index(face, cp) ~= 0 then
      return 
    end
    local fallback = office_fallback()
    if not (fallback) then
      return 
    end
    return {
      face = fallback.face,
      factor = units_per_em / tonumber(fallback.face.units_per_EM)
    }
  end
  local layout
  layout = function(text)
    local pen = 0
    local previous = nil
    local previous_target = nil
    local min_x = math.huge
    local max_y = -math.huge
    local min_y = math.huge
    local _list_0 = codepoints(text)
    for _index_0 = 1, #_list_0 do
      local cp = _list_0[_index_0]
      local target = face
      local factor = 1
      local office = office_target(cp)
      if office then
        target = office.face
        factor = office.factor
      end
      local glyph_index = ft.FT_Get_Char_Index(target, cp)
      if previous and previous_target == face and target == face and previous ~= 0 and glyph_index ~= 0 then
        pen = pen + kerning(face, previous, glyph_index)
      end
      ft.FT_Load_Glyph(target, glyph_index, flags)
      local metrics = target.glyph.metrics
      local advance = tonumber(metrics.horiAdvance) * factor
      local width = tonumber(metrics.width) * factor
      local height = tonumber(metrics.height) * factor
      if width > 0 and height > 0 then
        local bearing_x = tonumber(metrics.horiBearingX) * factor
        local bearing_y = tonumber(metrics.horiBearingY) * factor
        min_x = math.min(min_x, pen + bearing_x)
        max_y = math.max(max_y, bearing_y)
        min_y = math.min(min_y, bearing_y - height)
      end
      pen = pen + advance
      previous = glyph_index
      previous_target = target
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
  local outline
  outline = function(text, scale, x, y, shear, fallback)
    shear = shear or 0
    local pen = 0
    local previous = nil
    local previous_target = nil
    local parts = { }
    local transform
    transform = function(gx, gy)
      local sx = x + (pen + gx) * scale - shear * gy * scale
      local sy = y - gy * scale
      return " " .. format_number(sx) .. " " .. format_number(sy)
    end
    local _list_0 = codepoints(text)
    for _index_0 = 1, #_list_0 do
      local cp = _list_0[_index_0]
      local target = face
      local factor = 1
      local office = office_target(cp)
      if office then
        target = office.face
        factor = office.factor
      end
      local glyph_index = ft.FT_Get_Char_Index(target, cp)
      if glyph_index == 0 and fallback and target == face then
        target = fallback.face
        glyph_index = ft.FT_Get_Char_Index(target, cp)
        factor = units_per_em / fallback.unitsPerEm
      end
      if previous and previous_target == face and target == face and previous ~= 0 and glyph_index ~= 0 then
        pen = pen + kerning(face, previous, glyph_index)
      end
      ft.FT_Load_Glyph(target, glyph_index, flags)
      local metrics = target.glyph.metrics
      local advance = tonumber(metrics.horiAdvance)
      local glyph_outline = target.glyph.outline
      if tonumber(glyph_outline.n_contours) > 0 and tonumber(glyph_outline.n_points) > 0 then
        local saved_points = glyph_outline.points
        if factor ~= 1 then
          local points = ffi.new("FT_Vector[?]", glyph_outline.n_points)
          for i = 0, glyph_outline.n_points - 1 do
            points[i].x = saved_points[i].x * factor
            points[i].y = saved_points[i].y * factor
          end
          glyph_outline.points = points
        end
        local first = 1
        for c = 0, tonumber(glyph_outline.n_contours) - 1 do
          local last = tonumber(glyph_outline.contours[c]) + 1
          parts[#parts + 1] = contour_path(glyph_outline, first, last, transform)
          first = last + 1
        end
        if factor ~= 1 then
          glyph_outline.points = saved_points
        end
      end
      pen = pen + (advance * factor)
      previous = glyph_index
      previous_target = target
    end
    return table.concat(parts, " "), pen * scale
  end
  return {
    unitsPerEm = units_per_em,
    descender = descender,
    layout = layout,
    outline = outline,
    path = path,
    index = index or 0,
    face = face,
    size = loaded.size
  }
end
local synthetic_bold
synthetic_bold = function(base)
  local stroke = SYNTHETIC_BOLD * base.unitsPerEm
  local glyph_count
  glyph_count = function(text)
    return #codepoints(text)
  end
  return {
    unitsPerEm = base.unitsPerEm,
    descender = base.descender,
    synthetic_bold = true,
    stroke = stroke,
    layout = function(text)
      local metrics = base.layout(text)
      local n = glyph_count(text)
      local bbox = metrics.bbox
      if n > 0 and (bbox.height > 0 or bbox.maxY > 0) then
        bbox = {
          minX = bbox.minX - stroke / 2,
          maxY = bbox.maxY + stroke / 2,
          height = bbox.height + stroke
        }
      end
      return {
        advanceWidth = metrics.advanceWidth + stroke * n,
        bbox = bbox
      }
    end,
    outline = function(text, scale, x, y, shear, fallback)
      local d, width = base.outline(text, scale, x, y, shear, fallback)
      return d, width + stroke * scale * glyph_count(text), stroke * scale
    end
  }
end
local default_font
default_font = function()
  if DefaultFont then
    return DefaultFont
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
    dictionary[style] = new_measure_font(path, 0)
  end
  DefaultFont = {
    dictionary = dictionary,
    family = FAMILY,
    dir = dir,
    staff_interval = BASE_STAFF_INTERVAL,
    text_size = BASE_TEXT_SIZE,
    load_time = os.clock() - start
  }
  return DefaultFont
end
local attribute
attribute = function(attrs, name)
  for key, value in attrs:gmatch('([%w:_%-]+)="([^"]*)"') do
    if key == name then
      return value
    end
  end
  return nil
end
local style_properties
style_properties = function(style)
  local properties = { }
  if not (style) then
    return properties
  end
  for declaration in style:gmatch("[^;]+") do
    local key, value = declaration:match("^%s*([%w%-]+)%s*:%s*(.-)%s*$")
    if key then
      properties[key] = value
    end
  end
  return properties
end
local font_size
font_size = function(attrs, properties, inherited)
  local value = properties["font-size"]
  if not (value) then
    value = attribute(attrs, "font-size")
  end
  if not (value) then
    return inherited
  end
  local number = tonumber(value)
  if not (number) then
    number = tonumber(value:match("^%s*([%-%d%.]+)"))
  end
  if not (number) then
    return inherited
  end
  if value:match("%%%s*$") then
    return inherited * number / 100
  elseif value:match("em%s*$") then
    return inherited * number
  else
    return number
  end
end
local unescape_xml
unescape_xml = function(text)
  text = text:gsub("&#(%d+);", function(n)
    return utf8_char(tonumber(n))
  end)
  text = text:gsub("&#x(%x+);", function(n)
    return utf8_char(tonumber(n, 16))
  end)
  local named = {
    amp = "&",
    lt = "<",
    gt = ">",
    quot = '"',
    apos = "'"
  }
  return text:gsub("&(%a+);", function(name)
    return named[name] or "&" .. name .. ";"
  end)
end
local normalize_space
normalize_space = function(text)
  return text:gsub("%s+", " ")
end
local OFFICE_LETTERS = {
  v = "℣",
  V = "℣",
  r = "℟",
  R = "℟"
}
local map_office_sign
map_office_sign = function(span)
  local family = span.properties and span.properties["font-family"]
  if family and family:find("Exsurge Characters", 1, true) then
    span.text = span.text:gsub("^%s*([vVrR])", function(c)
      return OFFICE_LETTERS[c]
    end)
  end
  return span
end
local span_info
span_info = function(text, attrs, inherited_size)
  local properties = style_properties(attribute(attrs, "style"))
  local size = font_size(attrs, properties, inherited_size)
  local italic = properties["font-style"] == "italic"
  local bold = properties["font-weight"] == "bold"
  local variant
  if bold and italic then
    variant = "BoldItalic"
  elseif bold then
    variant = "Bold"
  elseif italic then
    variant = "Italic"
  else
    variant = "Regular"
  end
  local x = tonumber(attribute(attrs, "x"))
  local y = tonumber(attribute(attrs, "y"))
  local dy = nil
  local raw_dy = attribute(attrs, "dy")
  if raw_dy then
    local number = tonumber(raw_dy)
    if number then
      if raw_dy:match("em%s*$") then
        dy = number * size
      else
        dy = number
      end
    end
  end
  return {
    text = normalize_space(unescape_xml(text)),
    properties = properties,
    size = size,
    italic = italic,
    bold = bold,
    variant = variant,
    x = x,
    y = y,
    dy = dy,
    style = attribute(attrs, "style")
  }
end
local outline_svg
outline_svg = function(svg, font)
  local fallback = nil
  local get_fallback
  get_fallback = function()
    if fallback ~= nil then
      return fallback
    end
    fallback = false
    local ok, loaded = pcall(default_font)
    if ok and loaded then
      fallback = loaded.dictionary.Regular
    end
    return fallback
  end
  local replace_text
  replace_text = function(attrs, content)
    local x = tonumber(attribute(attrs, "x")) or 0
    local y = tonumber(attribute(attrs, "y")) or 0
    local anchor = attribute(attrs, "text-anchor") or "start"
    local properties = style_properties(attribute(attrs, "style"))
    local size = font_size(attrs, properties, 16)
    local spans = { }
    local pos = 1
    while pos <= #content do
      local first, last, span_attrs, span_text = content:find("<tspan([^>]*)>(.-)</tspan>", pos)
      if first then
        local before = content:sub(pos, first - 1)
        if before ~= "" then
          spans[#spans + 1] = span_info(before, "", size)
        end
        spans[#spans + 1] = map_office_sign(span_info(span_text, span_attrs, size))
        pos = last + 1
      else
        local rest = content:sub(pos)
        if rest ~= "" then
          spans[#spans + 1] = span_info(rest, "", size)
        end
        break
      end
    end
    local chunks = { }
    local current = nil
    local pen = x
    local baseline = y
    for _index_0 = 1, #spans do
      local span = spans[_index_0]
      if span.x ~= nil or span.y ~= nil then
        current = nil
      end
      if not (current) then
        if span.x ~= nil then
          pen = span.x
        end
        if span.y ~= nil then
          baseline = span.y
        end
        current = {
          anchor = anchor,
          pen = pen,
          baseline = baseline,
          width = 0,
          spans = { }
        }
        chunks[#chunks + 1] = current
      end
      if span.dy then
        baseline = baseline + span.dy
      end
      span.pen = pen
      span.baseline = baseline
      local measure = font.dictionary[span.variant] or font.dictionary.Regular
      local width = measure.layout(span.text).advanceWidth * span.size / measure.unitsPerEm
      pen = pen + width
      current.width = current.width + width
      current.spans[#current.spans + 1] = span
    end
    local out = { }
    for _index_0 = 1, #chunks do
      local chunk = chunks[_index_0]
      local offset = 0
      if chunk.anchor == "middle" then
        offset = -chunk.width / 2
      elseif chunk.anchor == "end" then
        offset = -chunk.width
      end
      local _list_0 = chunk.spans
      for _index_1 = 1, #_list_0 do
        local span = _list_0[_index_1]
        local measure = font.dictionary[span.variant] or font.dictionary.Regular
        local shear = 0
        local italic_face = font.faces and (font.faces.Italic or (span.variant == "BoldItalic" and font.faces.BoldItalic))
        if span.italic and not italic_face then
          shear = 0.21
        end
        local d, _, stroke = measure.outline(span.text, span.size / measure.unitsPerEm, span.pen + offset, span.baseline, shear, get_fallback())
        if d ~= "" then
          local path = '<path d="' .. d .. '"'
          if stroke then
            local color = span.properties["fill"] or properties["fill"] or "#000"
            path = path .. (' stroke="' .. color .. '" stroke-width="' .. format_number(stroke) .. '" stroke-linejoin="round"')
          end
          path = path .. "/>"
          local style = span.style
          if style and style ~= "" then
            out[#out + 1] = '<g style="' .. style .. '">' .. path .. '</g>'
          else
            out[#out + 1] = path
          end
        end
      end
    end
    if #out == 0 then
      return ""
    else
      local style = attribute(attrs, "style")
      if style and style ~= "" then
        return '<g style="' .. style .. '">' .. table.concat(out) .. "</g>"
      else
        return table.concat(out)
      end
    end
  end
  return svg:gsub("<text([^>]*)>(.-)</text>", replace_text)
end
local resolve_family
resolve_family = function(family)
  local faces = { }
  local ok, FontList = pcall(require, "fontlist")
  if not (ok and FontList) then
    return faces
  end
  pcall(function()
    return FontList:getFontList()
  end)
  for path, list in pairs(FontList.fontinfo or { }) do
    for _index_0 = 1, #list do
      local _continue_0 = false
      repeat
        local face = list[_index_0]
        if not (face.name == family) then
          _continue_0 = true
          break
        end
        local style
        if face.bold and face.italic then
          style = "BoldItalic"
        elseif face.bold then
          style = "Bold"
        elseif face.italic then
          style = "Italic"
        else
          style = "Regular"
        end
        if not (faces[style]) then
          faces[style] = {
            path = path,
            index = face.index or 0
          }
        end
        _continue_0 = true
      until true
      if not _continue_0 then
        break
      end
    end
  end
  return faces
end
local optical_base
optical_base = function(family)
  for _index_0 = 1, #OPTICAL_VARIANTS do
    local word = OPTICAL_VARIANTS[_index_0]
    local pattern = "%s*%f[%a]" .. word .. "%f[%A]%s*"
    if family:match(pattern) then
      local name = family:gsub(pattern, " ", 1)
      name = name:gsub("^%s+", "")
      name = name:gsub("%s+$", "")
      return name
    end
  end
  return nil
end
local sister_faces
sister_faces = function(family, faces)
  if not (not faces.Bold or not faces.BoldItalic) then
    return 
  end
  local name = optical_base(family)
  if not (name and name ~= family) then
    return 
  end
  local sister = resolve_family(name)
  if not (sister.Bold) then
    return 
  end
  return sister
end
local font_key
font_key = function(family, faces)
  local parts = {
    tostring(family or "")
  }
  for _index_0 = 1, #STYLES do
    local style = STYLES[_index_0]
    local face = faces and faces[style]
    if face then
      parts[#parts + 1] = tostring(style) .. "=" .. tostring(face.path) .. "#" .. tostring(face.index or 0)
    else
      parts[#parts + 1] = tostring(style) .. "=-"
    end
  end
  return table.concat(parts, "|")
end
local load
load = function(text_font)
  if not (text_font) then
    return default_font()
  end
  local start = os.clock()
  local request = text_font
  if type(text_font) == "string" then
    request = {
      family = text_font
    }
  end
  local faces = { }
  if type(request.faces) == "table" then
    for style, face in pairs(request.faces) do
      faces[style] = face
    end
  end
  if not faces.Regular and request.path then
    faces.Regular = {
      path = request.path,
      index = request.index or 0
    }
  end
  local family = request.family or "GabcText"
  if not faces.Regular then
    faces = resolve_family(family)
  end
  local sister = sister_faces(family, faces)
  if sister then
    if not (faces.Bold) then
      faces.Bold = sister.Bold
    end
    if not (faces.BoldItalic) then
      faces.BoldItalic = sister.BoldItalic
    end
  end
  local key = request.key or font_key(family, faces)
  if Fonts[key] then
    return Fonts[key]
  end
  if not (faces.Regular) then
    warn("gabc: police introuvable (" .. tostring(family) .. ") : texte gravé avec la police par défaut")
    return default_font()
  end
  local dictionary = { }
  for _index_0 = 1, #STYLES do
    local _continue_0 = false
    repeat
      local style = STYLES[_index_0]
      local face = faces[style]
      if not (face and face.path) then
        _continue_0 = true
        break
      end
      local ok, measure = pcall(new_measure_font, face.path, face.index or 0)
      if ok and measure then
        dictionary[style] = measure
      else
        warn("gabc: police " .. tostring(style) .. " illisible (" .. tostring(tostring(face.path)) .. ") : " .. tostring(tostring(measure)))
      end
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  if not (dictionary.Regular) then
    warn("gabc: police introuvable (" .. tostring(family) .. ") : texte gravé avec la police par défaut")
    return default_font()
  end
  if not (dictionary.Italic) then
    dictionary.Italic = dictionary.Regular
  end
  if not (dictionary.Bold) then
    dictionary.Bold = synthetic_bold(dictionary.Regular)
  end
  if not (dictionary.BoldItalic) then
    if dictionary.Italic ~= dictionary.Regular then
      dictionary.BoldItalic = synthetic_bold(dictionary.Italic)
    else
      dictionary.BoldItalic = dictionary.Bold
    end
  end
  local exsurge_family = family .. "{}"
  local resolved = {
    dictionary = dictionary,
    faces = faces,
    family = exsurge_family,
    dir = ((faces.Regular.path:match("^(.*)/[^/]+$")) or "."),
    staff_interval = BASE_STAFF_INTERVAL,
    text_size = BASE_TEXT_SIZE,
    key = key
  }
  for _index_0 = 1, #STYLES do
    local style = STYLES[_index_0]
    dictionary[exsurge_family:gsub("{}", style)] = dictionary[style]
  end
  resolved.outline = function(svg)
    return outline_svg(svg, resolved)
  end
  resolved.load_time = os.clock() - start
  Fonts[key] = resolved
  return resolved
end
local M = {
  FAMILY = FAMILY,
  FILES = FILES,
  BASE_STAFF_INTERVAL = BASE_STAFF_INTERVAL,
  BASE_TEXT_SIZE = BASE_TEXT_SIZE,
  STYLES = STYLES,
  SYNTHETIC_BOLD = SYNTHETIC_BOLD,
  codepoints = codepoints,
  load = load,
  font_key = font_key,
  outline_svg = outline_svg,
  unescape_xml = unescape_xml,
  font_dir = function()
    return font_dir()
  end
}
return M
