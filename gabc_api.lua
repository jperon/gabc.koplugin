local sha1
sha1 = require("ffi/sha2").sha1
local lfs = require("libs/libkoreader-lfs")
local NOTE_KEY = "gabc_note_scale"
local TEXT_KEY = "gabc_text_scale"
local NABC_KEY = "gabc_nabc_scale"
local engine_version
engine_version = function()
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
  return version
end
local setting_factor
setting_factor = function(key, lo, hi)
  local value = nil
  local settings = _G.G_reader_settings
  if settings and settings.readSetting then
    local ok, read = pcall(settings.readSetting, settings, key)
    if ok then
      value = read
    end
  end
  local number = tonumber(value)
  if not (number) then
    number = 100
  end
  number = math.max(lo, math.min(hi, number))
  return number / 100
end
local default_cache_dir
default_cache_dir = function()
  local ok, DataStorage = pcall(require, "datastorage")
  if ok and DataStorage and DataStorage.getDataDir then
    return (DataStorage:getDataDir()) .. "/cache/gabc"
  else
    return "tmp/api-cache"
  end
end
local cache_name
cache_name = function(gabc, width, note, text, nabc, mode)
  local digest = sha1(table.concat({
    gabc,
    tostring(width),
    tostring(note),
    tostring(text),
    tostring(nabc),
    tostring(mode or ""),
    engine_version()
  }, "\0"))
  return digest .. ".png"
end
local ensure_dir
ensure_dir = function(dir)
  if not (dir and dir ~= "") then
    return dir
  end
  if (lfs.attributes(dir, "mode")) == "directory" then
    return dir
  end
  local parent = dir:match("^(.*)/[^/]+$")
  if parent and parent ~= "" and parent ~= dir then
    ensure_dir(parent)
  end
  if not ((lfs.attributes(dir, "mode")) == "directory") then
    lfs.mkdir(dir)
  end
  return dir
end
local render_png
render_png = function(gabc, opts)
  opts = opts or { }
  local width = tonumber(opts.width_px)
  if not (width and width > 0) then
    return nil, "width_px est obligatoire"
  end
  width = math.floor(width)
  local note = opts.note_scale or setting_factor(NOTE_KEY, 10, 400)
  local text = opts.text_scale or setting_factor(TEXT_KEY, 10, 300)
  local nabc = opts.nabc_scale or setting_factor(NABC_KEY, 50, 200)
  local dir = opts.cache_dir or default_cache_dir()
  local path = dir .. "/" .. cache_name(gabc, width, note, text, nabc, opts.mode)
  local cached = io.open(path, "rb")
  if cached then
    local size = cached:seek("end")
    cached:close()
    if size and size > 0 then
      return path
    end
  end
  local ok, engine = pcall(require, "gabc_engine")
  if not (ok) then
    return nil, "moteur GABC indisponible : " .. tostring(engine)
  end
  engine.set_sizes(note, text, nabc)
  engine.path = nil
  local svg, _, engrave_error = engine.render(gabc, width, {
    mode = opts.mode
  })
  if not (svg) then
    return nil, engine.readable_error(engrave_error)
  end
  local svg_w, svg_h = engine.parse_size(svg)
  if not (svg_w and svg_w > 0) then
    svg_w = width
  end
  local zoom = width / svg_w
  local height = math.max(1, math.ceil(svg_h * zoom))
  ensure_dir(dir)
  local modules
  ok, modules = pcall(function()
    require("ffi/loadlib")
    return {
      mupdf = require("ffi/mupdf"),
      drawcontext = require("ffi/drawcontext")
    }
  end)
  if not (ok) then
    return nil, "MuPDF indisponible : " .. tostring(modules)
  end
  local mupdf = modules.mupdf
  local drawcontext = modules.drawcontext
  local doc
  ok, doc = pcall(mupdf.openDocumentFromText, svg, "svg")
  if not (ok) then
    return nil, "SVG illisible : " .. tostring(doc)
  end
  local page = nil
  local bb = nil
  local err
  ok, err = pcall(function()
    doc:setColorRendering(false)
    page = doc:openPage(1)
    local dc = drawcontext.new()
    dc:setZoom(zoom)
    bb = page:draw_new(dc, width, height, 0, 0)
    return bb:writePNG(path)
  end)
  if not (ok) then
    if bb then
      bb:free()
    end
    if page then
      page:close()
    end
    doc:close()
    return nil, "rendu PNG impossible : " .. tostring(err)
  end
  page:close()
  doc:close()
  bb:free()
  return path, nil
end
local M = {
  render_png = render_png,
  NOTE_KEY = NOTE_KEY,
  TEXT_KEY = TEXT_KEY,
  NABC_KEY = NABC_KEY,
  available = function()
    local ok, engine = pcall(require, "gabc_engine")
    if not (ok) then
      return false, tostring(engine)
    end
    local loaded
    ok, loaded = pcall(function()
      require("ffi/loadlib")
      require("ffi/mupdf")
      return require("ffi/drawcontext")
    end)
    if not (ok) then
      return false, tostring(loaded)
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
    return dir .. "/" .. cache_name(gabc, math.floor(width), opts.note_scale or setting_factor(NOTE_KEY, 10, 400), opts.text_scale or setting_factor(TEXT_KEY, 10, 300), opts.nabc_scale or setting_factor(NABC_KEY, 50, 200), opts.mode)
  end
}
return M
