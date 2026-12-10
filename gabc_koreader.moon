-- Adaptateur KOReader : toutes les dépendances locales du plugin sont ici.
-- Chaque require est différé : un module du cœur peut être chargé avant
-- l'environnement KOReader, il ne touchera à l'adaptateur qu'au premier appel.

fs = -> require "libs/libkoreader-lfs"

-- Dessine une bande [y0, y1) du document déjà ouvert dans un tampon de sa
-- hauteur. Reproduit page:draw_new de ffi/mupdf.lua, mais avec une matrice
-- fournie par l'appelant : c'est elle qui place y0 en haut du tampon sans
-- réécrire le SVG ni le ré-analyser.
draw_band = (W, ffi, BlitBuffer, page, width, height, ctm, color) ->
  bbox = ffi.new "fz_irect", 0, 0, width, height
  bb = BlitBuffer.new width, height,
    color and BlitBuffer.TYPE_BBRGB32 or BlitBuffer.TYPE_BB8
  colorspace = color and W.fz_device_rgb(page.ctx) or W.fz_device_gray(page.ctx)
  pix = W.mupdf_new_pixmap_with_bbox_and_data page.ctx, colorspace, bbox,
    nil, color and 1 or 0, ffi.cast "unsigned char*", bb.data
  unless pix
    bb\free!
    error "cannot allocate pixmap"
  W.fz_clear_pixmap_with_value page.ctx, pix, 0xff
  dev = W.mupdf_new_draw_device page.ctx, nil, pix
  unless dev
    W.fz_drop_pixmap page.ctx, pix
    bb\free!
    error "cannot create draw device"
  ok = W.mupdf_run_page(page.ctx, page.page, dev, ctm, nil) and
    W.mupdf_close_device page.ctx, dev
  W.fz_drop_device page.ctx, dev
  W.fz_drop_pixmap page.ctx, pix
  unless ok
    bb\free!
    error "could not run page"
  bb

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

  -- Rastérisation de plusieurs tranches d'un même SVG : le document n'est
  -- ouvert qu'une fois par pièce. Chaque bande {y0, y1, height, path} est
  -- dessinée avec la matrice zoom puis translation -y0*zoom, exactement le
  -- repère du SVG découpé (gabc_engine.svg_for_page) : mêmes pixels, sans
  -- ré-analyser tout le SVG à chaque système. `nil` (sans erreur) si le
  -- dessin par bandes n'est pas disponible : l'appelant garde l'ancien
  -- chemin par système.
  rasterize_many: (svg, width, zoom, bands, color) ->
    ok, modules = pcall ->
      require "ffi/loadlib"
      {
        ffi: require "ffi"
        mupdf: require "ffi/mupdf"
        drawcontext: require "ffi/drawcontext"
        blitbuffer: require "ffi/blitbuffer"
      }
    return nil, "MuPDF indisponible : " .. tostring modules unless ok
    ffi = modules.ffi
    ok, W = pcall ffi.loadlib, "wrap-mupdf"
    return nil, "MuPDF indisponible : " .. tostring W unless ok and W
    -- Le module ffi/mupdf n'expose pas la bibliothèque C : les fonctions de
    -- matrice et de dessin sont relues ici. Un KOReader qui ne les exporterait
    -- plus fait simplement garder l'ancien chemin.
    supported = pcall ->
      W.mupdf_fz_scale
      W.mupdf_fz_pre_translate
      W.mupdf_new_pixmap_with_bbox_and_data
      W.mupdf_new_draw_device
      W.mupdf_run_page
      W.mupdf_close_device
      W.fz_clear_pixmap_with_value
      W.fz_drop_device
      W.fz_drop_pixmap
      W.fz_device_gray
      true
    return nil, "dessin par bandes indisponible" unless supported
    ok, doc = pcall modules.mupdf.openDocumentFromText, svg, "svg"
    return nil, "SVG illisible : " .. tostring doc unless ok
    page = nil
    bb = nil
    ok, err = pcall ->
      doc\setColorRendering color == true
      page = doc\openPage 1
      dc = modules.drawcontext.new!
      dc\setZoom zoom
      for band in *bands
        ctm = ffi.new "fz_matrix"
        W.mupdf_fz_scale ctm, zoom, zoom
        W.mupdf_fz_pre_translate ctm, 0, -band.y0 * zoom
        bb = draw_band W, ffi, modules.blitbuffer, page, width, band.height, ctm, color
        bb\writePNG band.path
        bb\free!
        bb = nil
    unless ok
      bb\free! if bb
      page\close! if page
      doc\close!
      return nil, "rendu PNG impossible : " .. tostring err
    page\close!
    doc\close!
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
