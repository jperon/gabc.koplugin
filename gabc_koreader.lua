local fs
fs = function()
  return require("libs/libkoreader-lfs")
end
local M = {
  sha1 = function(text)
    return (require("ffi/sha2")).sha1(text)
  end,
  fs = {
    attributes = function(path, name)
      local lfs = fs()
      return lfs.attributes(path, name)
    end,
    mkdir = function(path)
      local lfs = fs()
      return lfs.mkdir(path)
    end
  },
  open_db = function(path)
    require("ffi/loadlib")
    local sqlite = require("lua-ljsqlite3/init")
    return sqlite.open(path, "ro")
  end,
  read_setting = function(key)
    local settings = _G.G_reader_settings
    if not (settings and settings.readSetting) then
      return nil
    end
    local ok, value = pcall(settings.readSetting, settings, key)
    return ok and value or nil
  end,
  data_dir = function()
    local ok, DataStorage = pcall(require, "datastorage")
    if ok and DataStorage and DataStorage.getDataDir then
      local _scrap_0 = (DataStorage:getDataDir()) .. "/cache/gabc"
    end
    return nil
  end,
  load_font = function(text_font)
    return (require("gabc_font")).load(text_font)
  end,
  font_sizes = function()
    local font = require("gabc_font")
    return font.BASE_STAFF_INTERVAL, font.BASE_TEXT_SIZE
  end,
  scale = function(n)
    local ok, Device = pcall(require, "device")
    if ok and Device and Device.screen and Device.screen.scaleBySize then
      return Device.screen:scaleBySize(n)
    end
    return n
  end,
  load_mupdf = function()
    require("ffi/loadlib")
    local Mupdf = require("ffi/mupdf")
    local DrawContext = require("ffi/drawcontext")
    return Mupdf, DrawContext
  end,
  can_rasterize = function()
    local ok, err = pcall(function()
      require("ffi/loadlib")
      require("ffi/mupdf")
      return require("ffi/drawcontext")
    end)
    return ok, ok and nil or tostring(err)
  end,
  rasterize = function(svg, width, height, zoom, path, color)
    local ok, modules = pcall(function()
      require("ffi/loadlib")
      return {
        mupdf = require("ffi/mupdf"),
        drawcontext = require("ffi/drawcontext")
      }
    end)
    if not (ok) then
      return nil, "MuPDF indisponible : " .. tostring(modules)
    end
    local doc
    ok, doc = pcall(modules.mupdf.openDocumentFromText, svg, "svg")
    if not (ok) then
      return nil, "SVG illisible : " .. tostring(doc)
    end
    local page = nil
    local bb = nil
    local err
    ok, err = pcall(function()
      doc:setColorRendering(color == true)
      page = doc:openPage(1)
      local dc = modules.drawcontext.new()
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
    return true
  end,
  tr = function(text)
    return (require("gettext"))(text)
  end,
  log = {
    warn = function(msg)
      local ok, logger = pcall(require, "logger")
      if ok and logger.warn then
        return logger.warn(msg)
      else
        return io.stderr:write(tostring(msg) .. "\n")
      end
    end,
    info = function(msg)
      local ok, logger = pcall(require, "logger")
      if ok and logger.info then
        return logger.info(msg)
      else
        return print(msg)
      end
    end
  }
}
return M
