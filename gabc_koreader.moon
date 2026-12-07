-- Adaptateur KOReader : toutes les dépendances locales du plugin sont ici.
-- Chaque require est différé : un module du cœur peut être chargé avant
-- l'environnement KOReader, il ne touchera à l'adaptateur qu'au premier appel.

fs = -> require "libs/libkoreader-lfs"

M = {
  sha1: (text) -> (require "ffi/sha2").sha1 text

  fs: {
    attributes: (path, name) ->
      lfs = fs!
      lfs.attributes path, name
    mkdir: (path) ->
      lfs = fs!
      lfs.mkdir path
  }

  open_db: (path) ->
    require "ffi/loadlib"
    sqlite = require "lua-ljsqlite3/init"
    sqlite.open path, "ro"

  read_setting: (key) ->
    settings = _G.G_reader_settings
    return nil unless settings and settings.readSetting
    ok, value = pcall settings.readSetting, settings, key
    ok and value or nil

  data_dir: ->
    ok, DataStorage = pcall require, "datastorage"
    if ok and DataStorage and DataStorage.getDataDir
      (DataStorage\getDataDir!) .. "/cache/gabc"
    nil

  load_font: (text_font) ->
    (require "gabc_font").load text_font

  font_sizes: ->
    font = require "gabc_font"
    font.BASE_STAFF_INTERVAL, font.BASE_TEXT_SIZE

  scale: (n) ->
    ok, Device = pcall require, "device"
    if ok and Device and Device.screen and Device.screen.scaleBySize
      return Device.screen\scaleBySize n
    n

  load_mupdf: ->
    require "ffi/loadlib"
    Mupdf = require "ffi/mupdf"
    DrawContext = require "ffi/drawcontext"
    Mupdf, DrawContext

  can_rasterize: ->
    ok, err = pcall ->
      require "ffi/loadlib"
      require "ffi/mupdf"
      require "ffi/drawcontext"
    ok, ok and nil or tostring err

  -- Rastérisation d'une tranche SVG en PNG. `color` demande un tampon RGB
  -- (couleur des lignes de portée) ; sinon gris 8 bpp comme avant. Fond blanc
  -- opaque, sans transparence. Le tampon BlitBuffer est libéré ici :
  -- l'appelant ne reçoit qu'un chemin de fichier.
  rasterize: (svg, width, height, zoom, path, color) ->
    ok, modules = pcall ->
      require "ffi/loadlib"
      {
        mupdf: require "ffi/mupdf"
        drawcontext: require "ffi/drawcontext"
      }
    return nil, "MuPDF indisponible : " .. tostring modules unless ok
    ok, doc = pcall modules.mupdf.openDocumentFromText, svg, "svg"
    return nil, "SVG illisible : " .. tostring doc unless ok
    page = nil
    bb = nil
    ok, err = pcall ->
      doc\setColorRendering color == true
      page = doc\openPage 1
      dc = modules.drawcontext.new!
      dc\setZoom zoom
      bb = page\draw_new dc, width, height, 0, 0
      bb\writePNG path
    unless ok
      bb\free! if bb
      page\close! if page
      doc\close!
      return nil, "rendu PNG impossible : " .. tostring err
    page\close!
    doc\close!
    bb\free!
    true

  tr: (text) -> (require "gettext") text

  log: {
    warn: (msg) ->
      ok, logger = pcall require, "logger"
      if ok and logger.warn then logger.warn msg else io.stderr\write tostring(msg) .. "\n"
    info: (msg) ->
      ok, logger = pcall require, "logger"
      if ok and logger.info then logger.info msg else print msg
  }
}

M
