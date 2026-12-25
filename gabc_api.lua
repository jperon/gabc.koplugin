local env = require("gabc_env")
local NOTE_KEY = "gabc_note_scale"
local TEXT_KEY = "gabc_text_scale"
local NABC_KEY = "gabc_nabc_scale"
local STAFF_RED_KEY = "gabc_staff_lines_red"
local STAFF_COLOR_KEY = "gabc_staff_line_color"
local ORTHO_KEY = "gabc_orthography_1962"
local BAR_BREAK_KEY = "gabc_bar_break_preference"
local RUBRIC_ALT_KEY = "gabc_rubric_alt_scale"
local MIN_BAR_BREAK = 0
local MAX_BAR_BREAK = 3
local DEFAULT_BAR_BREAK = 1
local DEFAULT_STAFF_COLOR = "#ff0000"
local RENDER_VERSION = "render2"
local engine_version_cache = nil
local engine_version
engine_version = function()
  if engine_version_cache then
    return engine_version_cache
  end
  local ok, engine = pcall(require, "gabc_engine")
  local version = ok and engine.version() or "moteur absent"
  local found = nil
  local path
  ok, path = pcall(package.searchpath, "gabc_engine", package.path)
  if ok and path then
    local f = io.open(path:gsub("%.lua$", ".lua.sha256"), "r")
    if f then
      local hash = f:read("*l")
      f:close()
      if hash then
        version = version .. ("/" .. hash)
      end
    end
  end
  engine_version_cache = version
  return version
end
local setting_factor
setting_factor = function(key, lo, hi)
  local value = nil
  local ok, read = pcall((env.get()).read_setting, key)
  if ok then
    value = read
  end
  local number = tonumber(value)
  if not (number) then
    number = 100
  end
  number = math.max(lo, math.min(hi, number))
  return number / 100
end
local setting_value
setting_value = function(key)
  local ok, read = pcall((env.get()).read_setting, key)
  if not (ok) then
    return nil
  end
  return read
end
local normalize_color
normalize_color = function(value)
  if not (type(value) == "string") then
    return nil
  end
  local hex = value:match("^#?(%x%x%x%x%x%x)$")
  return hex and "#" .. hex:lower()
end
local staff_line_color
staff_line_color = function(opts)
  opts = opts or { }
  local red = opts.staff_line_red
  if red == nil then
    red = setting_value(STAFF_RED_KEY)
  end
  if red == false then
    return "#000000"
  end
  local color = normalize_color(opts.staff_line_color) or normalize_color(setting_value(STAFF_COLOR_KEY))
  return color or DEFAULT_STAFF_COLOR
end
local orthography_1962
orthography_1962 = function(opts)
  local value = opts and opts.orthography_1962
  if value == nil then
    value = setting_value(ORTHO_KEY)
  end
  return value ~= false
end
local bar_break_preference
bar_break_preference = function(opts)
  local value = opts and opts.bar_break_preference
  if value == nil then
    value = setting_value(BAR_BREAK_KEY)
  end
  value = tonumber(value)
  if not (value) then
    value = DEFAULT_BAR_BREAK
  end
  value = math.floor(value)
  return math.max(MIN_BAR_BREAK, math.min(MAX_BAR_BREAK, value))
end
local rubric_alt_scale
rubric_alt_scale = function(opts)
  local explicit = opts and opts.rubric_alt_scale
  local value = nil
  if explicit ~= nil then
    value = tonumber(explicit)
  else
    local percent = tonumber(setting_value(RUBRIC_ALT_KEY))
    if percent then
      value = percent / 100
    end
  end
  if not (value and value > 0) then
    return nil
  end
  return math.max(0.5, math.min(2, value))
end
local is_colored
is_colored = function(color)
  return color and color ~= "#000" and color ~= "#000000"
end
local color_key
color_key = function(color)
  return (color or "") .. (is_colored(color) and "/rgb" or "/gray")
end
local default_cache_dir
default_cache_dir = function()
  local ok, dir = pcall((env.get()).data_dir)
  if ok and dir then
    return dir
  else
    return "tmp/api-cache"
  end
end
local font_identity
font_identity = function(text_font)
  if text_font == nil then
    return ""
  end
  if not (type(text_font) == "table") then
    return tostring(text_font)
  end
  if text_font.key then
    return tostring(text_font.key)
  end
  local parts = { }
  for key, value in pairs(text_font) do
    local kind = type(value)
    if kind == "string" or kind == "number" or kind == "boolean" then
      parts[#parts + 1] = tostring(key) .. "=" .. tostring(value)
    elseif kind == "table" then
      parts[#parts + 1] = tostring(key) .. "={" .. font_identity(value) .. "}"
    end
  end
  table.sort(parts)
  return table.concat(parts, ";")
end
local cache_name
cache_name = function(gabc, width, note, text, nabc, mode, split, staff_color, text_font, ortho, bar_break, rubric_alt)
  local digest = (env.get()).sha1(table.concat({
    gabc,
    tostring(width),
    tostring(note),
    tostring(text),
    tostring(nabc),
    tostring(mode or ""),
    split and "split" or "whole",
    color_key(staff_color),
    font_identity(text_font),
    ((function()
      if ortho then
        return "ortho1962"
      else
        return "source"
      end
    end)()),
    tostring(bar_break),
    tostring(rubric_alt or ""),
    RENDER_VERSION,
    engine_version()
  }, "\0"))
  return digest .. ".png"
end
local split_manifest
split_manifest = function(path)
  return (path:gsub("%.png$", ".split"))
end
local read_split_cache
read_split_cache = function(path, dir)
  local f = io.open(split_manifest(path), "r")
  if not (f) then
    return nil
  end
  local content = f:read("*a")
  f:close()
  local names
  do
    local _accum_0 = { }
    local _len_0 = 1
    for name in content:gmatch("[^\n]+") do
      _accum_0[_len_0] = name
      _len_0 = _len_0 + 1
    end
    names = _accum_0
  end
  if #names == 0 then
    return nil
  end
  local paths = { }
  for _index_0 = 1, #names do
    local name = names[_index_0]
    local file = dir .. "/" .. name
    local cached = io.open(file, "rb")
    if not (cached) then
      return nil
    end
    local size = cached:seek("end")
    cached:close()
    if not (size and size > 0) then
      return nil
    end
    paths[#paths + 1] = file
  end
  return paths
end
local write_split_manifest
write_split_manifest = function(path, names)
  local f = io.open(split_manifest(path), "w")
  if not (f) then
    return nil, "manifeste de découpe inscriptible"
  end
  f:write((table.concat(names, "\n")) .. "\n")
  f:close()
  return true
end
local ensure_dir
ensure_dir = function(dir)
  if not (dir and dir ~= "") then
    return dir
  end
  local fs = (env.get()).fs
  if fs.attributes(dir, "mode") == "directory" then
    return dir
  end
  local parent = dir:match("^(.*)/[^/]+$")
  if parent and parent ~= "" and parent ~= dir then
    ensure_dir(parent)
  end
  if not (fs.attributes(dir, "mode") == "directory") then
    fs.mkdir(dir)
  end
  return dir
end
local draw_png
draw_png = function(svg, width, height, zoom, path, color)
  local ok, drawn, err = pcall((env.get()).rasterize, svg, width, height, zoom, path, color)
  if not (ok and drawn) then
    return nil, err or tostring(drawn)
  end
  return drawn
end
local sizes
sizes = function(opts)
  local note = opts.note_scale or setting_factor(NOTE_KEY, 10, 400)
  local text = opts.text_scale or setting_factor(TEXT_KEY, 10, 300)
  local nabc = opts.nabc_scale or setting_factor(NABC_KEY, 50, 200)
  local target = tonumber(opts.text_size_px)
  if target and target > 0 then
    local _, base_text = (env.get()).font_sizes()
    local base = (env.get()).scale(base_text) * text * 0.9
    if base > 0 then
      local factor = target / base
      note = note * factor
      text = text * factor
      nabc = nabc * factor
    end
  end
  return note, text, nabc
end
local render_png
render_png = function(gabc, opts)
  opts = opts or { }
  local width = tonumber(opts.width_px)
  if not (width and width > 0) then
    return nil, "width_px est obligatoire"
  end
  width = math.floor(width)
  local note, text, nabc = sizes(opts)
  local dir = opts.cache_dir or default_cache_dir()
  local split = opts.split_lines == true
  local color = staff_line_color(opts)
  local ortho = orthography_1962(opts)
  local bar_break = bar_break_preference(opts)
  local rubric_alt = rubric_alt_scale(opts)
  local path = dir .. "/" .. cache_name(gabc, width, note, text, nabc, opts.mode, split, color, opts.text_font, ortho, bar_break, rubric_alt)
  if split then
    local cached = read_split_cache(path, dir)
    if cached then
      return cached
    end
  else
    local cached = io.open(path, "rb")
    if cached then
      local size = cached:seek("end")
      cached:close()
      if size and size > 0 then
        return path
      end
    end
  end
  local ok, engine = pcall(require, "gabc_engine")
  if not (ok) then
    return nil, "moteur GABC indisponible : " .. tostring(engine)
  end
  engine.set_sizes(note, text, nabc)
  engine.path = nil
  local svg, lines, engrave_error = engine.render(gabc, width, {
    mode = opts.mode,
    staff_line_color = color,
    text_font = opts.text_font,
    orthography_1962 = ortho,
    bar_break_preference = bar_break,
    rubric_alt_scale = rubric_alt
  })
  if not (svg) then
    return nil, engine.readable_error(engrave_error)
  end
  local svg_w, svg_h = engine.parse_size(svg)
  if not (svg_w and svg_w > 0) then
    svg_w = width
  end
  local zoom = width / svg_w
  local colored = is_colored(color)
  ensure_dir(dir)
  if not (split) then
    local height = math.max(1, math.ceil(svg_h * zoom))
    local drawn, err = draw_png(svg, width, height, zoom, path, colored)
    if not (drawn) then
      return nil, err
    end
    return path, nil
  end
  local stem = path:match("^(.*)%.png$" or path)
  local names = { }
  local bands = { }
  local bounds_list = engine.system_bounds(lines, svg_h)
  for i, bounds in ipairs(bounds_list) do
    local y0, y1 = bounds[1], bounds[2]
    local height = math.max(1, math.ceil((y1 - y0) * zoom))
    local slice_path = string.format("%s-%02d.png", stem, i)
    bands[#bands + 1] = {
      y0 = y0,
      y1 = y1,
      height = height,
      path = slice_path
    }
    names[#names + 1] = slice_path:match("([^/]+)$")
  end
  local batch = (env.get()).rasterize_many
  if batch then
    local drawn, err
    ok, drawn, err = pcall(batch, svg, width, zoom, bands, colored)
    if not (ok) then
      return nil, tostring(drawn)
    end
    if not (drawn) then
      batch = nil
    end
  end
  if not (batch) then
    for _index_0 = 1, #bands do
      local band = bands[_index_0]
      local piece = engine.svg_for_page(svg, band.y0, band.y1)
      local drawn, err = draw_png(piece, width, band.height, zoom, band.path, colored)
      if not (drawn) then
        return nil, err
      end
    end
  end
  local written, err = write_split_manifest(path, names)
  if not (written) then
    return nil, err
  end
  local paths
  do
    local _accum_0 = { }
    local _len_0 = 1
    for _index_0 = 1, #names do
      local name = names[_index_0]
      _accum_0[_len_0] = dir .. "/" .. name
      _len_0 = _len_0 + 1
    end
    paths = _accum_0
  end
  return paths, nil
end
local M = {
  render_png = render_png,
  NOTE_KEY = NOTE_KEY,
  TEXT_KEY = TEXT_KEY,
  NABC_KEY = NABC_KEY,
  STAFF_RED_KEY = STAFF_RED_KEY,
  STAFF_COLOR_KEY = STAFF_COLOR_KEY,
  BAR_BREAK_KEY = BAR_BREAK_KEY,
  MIN_BAR_BREAK = MIN_BAR_BREAK,
  MAX_BAR_BREAK = MAX_BAR_BREAK,
  DEFAULT_BAR_BREAK = DEFAULT_BAR_BREAK,
  RUBRIC_ALT_KEY = RUBRIC_ALT_KEY,
  DEFAULT_STAFF_COLOR = DEFAULT_STAFF_COLOR,
  available = function()
    local ok, engine = pcall(require, "gabc_engine")
    if not (ok) then
      return false, tostring(engine)
    end
    local reason
    ok, reason = pcall((env.get()).can_rasterize)
    if not (ok) then
      return false, tostring(reason)
    end
    if not (reason == true or reason == nil) then
      return false, reason or "rastérisation indisponible"
    end
    return true
  end,
  path_for = function(gabc, opts)
    opts = opts or { }
    local width = tonumber(opts.width_px)
    if not (width and width > 0) then
      return nil, "width_px est obligatoire"
    end
    local dir = opts.cache_dir or default_cache_dir()
    local note, text, nabc = sizes(opts)
    return dir .. "/" .. cache_name(gabc, math.floor(width), note, text, nabc, opts.mode, nil, staff_line_color(opts), opts.text_font, orthography_1962(opts), bar_break_preference(opts), rubric_alt_scale(opts))
  end
}
return M
