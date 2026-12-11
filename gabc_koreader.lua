local fs
fs = function()
  return require("libs/libkoreader-lfs")
end
local is_file_path
is_file_path = function(source)
  if source:find("\0", 1, true) then
    return false
  end
  local lfs = fs()
  return lfs.attributes(source, "mode") == "file"
end
local read_file
read_file = function(path)
  local f = io.open(path, "rb")
  if not (f) then
    return nil
  end
  local data = f:read("*a")
  f:close()
  return data
end
local image_mime
image_mime = function(data)
  if data:sub(1, 8) == "\137PNG\r\n\26\n" then
    return "image/png"
  elseif data:sub(1, 3) == "\255\216\255" then
    return "image/jpeg"
  elseif data:sub(1, 4) == "GIF8" then
    return "image/gif"
  elseif data:sub(1, 4) == "RIFF" and data:sub(9, 12) == "WEBP" then
    return "image/webp"
  else
    return "application/octet-stream"
  end
end
local coverage_rows
coverage_rows = function(bb, width, height)
  local alpha_rows, luminance_rows = { }, { }
  local has_alpha = false
  for y = 1, height do
    local alpha_row, luminance_row = { }, { }
    for x = 1, width do
      local color = bb:getPixel(x - 1, y - 1)
      local alpha = color:getAlpha()
      if alpha < 255 then
        has_alpha = true
      end
      alpha_row[x] = alpha
      luminance_row[x] = 255 - ((color:getR() * 299 + color:getG() * 587 + color:getB() * 114) / 1000)
    end
    alpha_rows[y] = alpha_row
    luminance_rows[y] = luminance_row
  end
  if has_alpha then
    return alpha_rows
  else
    return luminance_rows
  end
end
local draw_band
draw_band = function(W, ffi, BlitBuffer, page, width, height, ctm, color)
  local bbox = ffi.new("fz_irect", 0, 0, width, height)
  local bb = BlitBuffer.new(width, height, color and BlitBuffer.TYPE_BBRGB32 or BlitBuffer.TYPE_BB8)
  local colorspace = color and W.fz_device_rgb(page.ctx) or W.fz_device_gray(page.ctx)
  local pix = W.mupdf_new_pixmap_with_bbox_and_data(page.ctx, colorspace, bbox, nil, color and 1 or 0, ffi.cast("unsigned char*", bb.data))
  if not (pix) then
    bb:free()
    error("cannot allocate pixmap")
  end
  W.fz_clear_pixmap_with_value(page.ctx, pix, 0xff)
  local dev = W.mupdf_new_draw_device(page.ctx, nil, pix)
  if not (dev) then
    W.fz_drop_pixmap(page.ctx, pix)
    bb:free()
    error("cannot create draw device")
  end
  local ok = W.mupdf_run_page(page.ctx, page.page, dev, ctm, nil) and W.mupdf_close_device(page.ctx, dev)
  W.fz_drop_device(page.ctx, dev)
  W.fz_drop_pixmap(page.ctx, pix)
  if not (ok) then
    bb:free()
    error("could not run page")
  end
  return bb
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
  load_image = function(source)
    if not (type(source) == "string" and #source > 0) then
      return nil
    end
    local is_file = is_file_path(source)
    local data
    if is_file then
      data = read_file(source)
    else
      data = source
    end
    if not (data) then
      return nil
    end
    local ok, RenderImage = pcall(require, "ui/renderimage")
    if not (ok and RenderImage) then
      return nil
    end
    local decode
    if is_file then
      decode = function()
        return RenderImage:renderImageFile(source, false)
      end
    else
      decode = function()
        return RenderImage:renderImageData(source, #source, false)
      end
    end
    local bb
    ok, bb = pcall(decode)
    if not (ok and bb) then
      return nil
    end
    local result
    ok, result = pcall(function()
      local width, height = bb:getWidth(), bb:getHeight()
      local rows = coverage_rows(bb, width, height)
      local mask = (require("gabc_dropcap")).mask_from_coverage(rows, width, height)
      local href = "data:" .. image_mime(data) .. ";base64," .. ((require("ffi/sha2")).bin_to_base64(data))
      return {
        width = mask.width,
        height = mask.height,
        rows = mask.rows,
        href = href
      }
    end)
    bb:free()
    if ok then
      return result
    else
      return nil
    end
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
  rasterize_many = function(svg, width, zoom, bands, color)
    local ok, modules = pcall(function()
      require("ffi/loadlib")
      return {
        ffi = require("ffi"),
        mupdf = require("ffi/mupdf"),
        drawcontext = require("ffi/drawcontext"),
        blitbuffer = require("ffi/blitbuffer")
      }
    end)
    if not (ok) then
      return nil, "MuPDF indisponible : " .. tostring(modules)
    end
    local ffi = modules.ffi
    local W
    ok, W = pcall(ffi.loadlib, "wrap-mupdf")
    if not (ok and W) then
      return nil, "MuPDF indisponible : " .. tostring(W)
    end
    local supported = pcall(function()
      local _scrap_0 = W.mupdf_fz_scale
      _scrap_0 = W.mupdf_fz_pre_translate
      _scrap_0 = W.mupdf_new_pixmap_with_bbox_and_data
      _scrap_0 = W.mupdf_new_draw_device
      _scrap_0 = W.mupdf_run_page
      _scrap_0 = W.mupdf_close_device
      _scrap_0 = W.fz_clear_pixmap_with_value
      _scrap_0 = W.fz_drop_device
      _scrap_0 = W.fz_drop_pixmap
      _scrap_0 = W.fz_device_gray
      return true
    end)
    if not (supported) then
      return nil, "dessin par bandes indisponible"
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
      for _index_0 = 1, #bands do
        local band = bands[_index_0]
        local ctm = ffi.new("fz_matrix")
        W.mupdf_fz_scale(ctm, zoom, zoom)
        W.mupdf_fz_pre_translate(ctm, 0, -band.y0 * zoom)
        bb = draw_band(W, ffi, modules.blitbuffer, page, width, band.height, ctm, color)
        bb:writePNG(band.path)
        bb:free()
        bb = nil
      end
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
