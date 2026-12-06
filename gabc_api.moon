-- API publique appelable par d'autres plugins (et par un sous-processus
-- Trapper\dismissableRunInSubprocess) : aucun widget, aucune fenêtre, aucun
-- accès à l'UI. Le rendu passe par gabc_engine, exactement comme le viewer.

import sha1 from require "ffi/sha2"

NOTE_KEY = "gabc_note_scale"
TEXT_KEY = "gabc_text_scale"
NABC_KEY = "gabc_nabc_scale"

-- L'empreinte du moteur change avec son code source ; le sidecar est la même clé
-- que celle utilisée par le chargeur à empreintes du plugin.
engine_version = ->
  ok, engine = pcall require, "gabc_engine"
  version = ok and engine.version! or "moteur absent"
  found = nil
  ok, path = pcall package.searchpath, "gabc_engine", package.path
  if ok and path
    f = io.open(path\gsub("%.lua$", ".lua.sha256"), "r")
    if f
      hash = f\read "*l"
      f\close!
      version ..= "/" .. hash if hash
  version

setting_factor = (key, lo, hi) ->
  value = nil
  settings = _G.G_reader_settings
  if settings and settings.readSetting
    ok, read = pcall settings.readSetting, settings, key
    value = read if ok
  number = tonumber value
  number = 100 unless number
  number = math.max lo, math.min hi, number
  number / 100

default_cache_dir = ->
  ok, DataStorage = pcall require, "datastorage"
  if ok and DataStorage and DataStorage.getDataDir
    (DataStorage\getDataDir!) .. "/cache/gabc"
  else
    "tmp/api-cache"

cache_name = (gabc, width, note, text, nabc) ->
  digest = sha1 table.concat({
    gabc
    tostring width
    tostring note
    tostring text
    tostring nabc
    engine_version!
  }, "\0")
  digest .. ".png"

ensure_dir = (dir) ->
  os.execute "mkdir -p '" .. dir .. "'"
  dir

render_png = (gabc, opts) ->
  opts = opts or {}
  width = tonumber opts.width_px
  return nil, "width_px est obligatoire" unless width and width > 0
  width = math.floor width
  note = opts.note_scale or setting_factor NOTE_KEY, 10, 400
  text = opts.text_scale or setting_factor TEXT_KEY, 10, 300
  nabc = opts.nabc_scale or setting_factor NABC_KEY, 50, 200
  dir = opts.cache_dir or default_cache_dir!
  path = dir .. "/" .. cache_name gabc, width, note, text, nabc
  cached = io.open path, "rb"
  if cached
    size = cached\seek "end"
    cached\close!
    return path if size and size > 0

  ok, engine = pcall require, "gabc_engine"
  return nil, "moteur GABC indisponible : " .. tostring engine unless ok
  engine.set_sizes note, text, nabc
  engine.path = nil
  svg, _, engrave_error = engine.render gabc, width
  unless svg
    return nil, engine.readable_error engrave_error
  svg_w, svg_h = engine.parse_size svg
  svg_w = width unless svg_w and svg_w > 0
  zoom = width / svg_w
  height = math.max 1, math.ceil svg_h * zoom
  ensure_dir dir

  ok, modules = pcall ->
    require "ffi/loadlib"
    {
      mupdf: require "ffi/mupdf"
      drawcontext: require "ffi/drawcontext"
    }
  return nil, "MuPDF indisponible : " .. tostring modules unless ok
  mupdf = modules.mupdf
  drawcontext = modules.drawcontext
  ok, doc = pcall mupdf.openDocumentFromText, svg, "svg"
  return nil, "SVG illisible : " .. tostring doc unless ok
  page = nil
  bb = nil
  ok, err = pcall ->
    doc\setColorRendering false
    page = doc\openPage 1
    dc = drawcontext.new!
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
  path, nil

M = {
  :render_png
  :NOTE_KEY, :TEXT_KEY, :NABC_KEY

  available: ->
    ok, engine = pcall require, "gabc_engine"
    return false, tostring engine unless ok
    ok, loaded = pcall ->
      require "ffi/loadlib"
      require "ffi/mupdf"
      require "ffi/drawcontext"
    return false, tostring loaded unless ok
    true

  path_for: (gabc, opts) ->
    opts = opts or {}
    width = tonumber opts.width_px
    return nil, "width_px est obligatoire" unless width and width > 0
    dir = opts.cache_dir or default_cache_dir!
    dir .. "/" .. cache_name(gabc, math.floor(width),
      opts.note_scale or setting_factor(NOTE_KEY, 10, 400),
      opts.text_scale or setting_factor(TEXT_KEY, 10, 300),
      opts.nabc_scale or setting_factor(NABC_KEY, 50, 200))
}

M
