-- API publique appelable par d'autres plugins (et par un sous-processus
-- Trapper\dismissableRunInSubprocess) : aucun widget, aucune fenêtre, aucun
-- accès à l'UI. Le rendu passe par gabc_engine, exactement comme le viewer.

import sha1 from require "ffi/sha2"
lfs = require "libs/libkoreader-lfs"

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

cache_name = (gabc, width, note, text, nabc, mode, split) ->
  digest = sha1 table.concat({
    gabc
    tostring width
    tostring note
    tostring text
    tostring nabc
    tostring(mode or "")
    split and "split" or "whole"
    engine_version!
  }, "\0")
  digest .. ".png"

-- Manifeste de la découpe : un nom de fichier par système. Il évite de
-- graver le SVG à chaque appel pour connaître le nombre de lignes.
split_manifest = (path) -> (path\gsub "%.png$", ".split")

read_split_cache = (path, dir) ->
  f = io.open split_manifest(path), "r"
  return nil unless f
  content = f\read "*a"
  f\close!
  names = [name for name in content\gmatch "[^\n]+"]
  return nil if #names == 0
  paths = {}
  for name in *names
    file = dir .. "/" .. name
    cached = io.open file, "rb"
    return nil unless cached
    size = cached\seek "end"
    cached\close!
    return nil unless size and size > 0
    paths[#paths + 1] = file
  paths

write_split_manifest = (path, names) ->
  f = io.open split_manifest(path), "w"
  return nil, "manifeste de découpe inscriptible" unless f
  f\write (table.concat names, "\n") .. "\n"
  f\close!
  true

-- Création récursive sans shell : os.execute passe par JNI sur Android et
-- échoue dans un enfant de fork (Trapper\dismissableRunInSubprocess).
ensure_dir = (dir) ->
  return dir unless dir and dir != ""
  return dir if (lfs.attributes dir, "mode") == "directory"
  parent = dir\match "^(.*)/[^/]+$"
  ensure_dir parent if parent and parent != "" and parent != dir
  lfs.mkdir dir unless (lfs.attributes dir, "mode") == "directory"
  dir

-- Rend un SVG (entier ou tranche) en PNG, à l'échelle zoom, largeur width.
draw_png = (svg, width, height, zoom, path) ->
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
  true

-- opts.mode : mode de la pièce (p. ex. chants.mode), utilisé comme
-- annotation au-dessus de la lettrine quand le GABC n'en porte pas.
-- opts.split_lines : renvoie la liste ordonnée des PNG, une image par système
-- (ligne de chant), toutes à la même largeur et au même zoom que le rendu
-- entier ; la somme des hauteurs vaut la hauteur entière.
render_png = (gabc, opts) ->
  opts = opts or {}
  width = tonumber opts.width_px
  return nil, "width_px est obligatoire" unless width and width > 0
  width = math.floor width
  note = opts.note_scale or setting_factor NOTE_KEY, 10, 400
  text = opts.text_scale or setting_factor TEXT_KEY, 10, 300
  nabc = opts.nabc_scale or setting_factor NABC_KEY, 50, 200
  dir = opts.cache_dir or default_cache_dir!
  split = opts.split_lines == true
  path = dir .. "/" .. cache_name gabc, width, note, text, nabc, opts.mode, split
  if split
    cached = read_split_cache path, dir
    return cached if cached
  else
    cached = io.open path, "rb"
    if cached
      size = cached\seek "end"
      cached\close!
      return path if size and size > 0

  ok, engine = pcall require, "gabc_engine"
  return nil, "moteur GABC indisponible : " .. tostring engine unless ok
  engine.set_sizes note, text, nabc
  engine.path = nil
  svg, lines, engrave_error = engine.render gabc, width, mode: opts.mode
  unless svg
    return nil, engine.readable_error engrave_error
  svg_w, svg_h = engine.parse_size svg
  svg_w = width unless svg_w and svg_w > 0
  zoom = width / svg_w
  ensure_dir dir
  unless split
    height = math.max 1, math.ceil svg_h * zoom
    drawn, err = draw_png svg, width, height, zoom, path
    return nil, err unless drawn
    return path, nil

  stem = path\match "^(.*)%.png$" or path
  names = {}
  bounds_list = engine.system_bounds lines, svg_h
  for i, bounds in ipairs bounds_list
    y0, y1 = bounds[1], bounds[2]
    height = math.max 1, math.ceil (y1 - y0) * zoom
    piece = engine.svg_for_page svg, y0, y1
    slice_path = string.format "%s-%02d.png", stem, i
    drawn, err = draw_png piece, width, height, zoom, slice_path
    return nil, err unless drawn
    names[#names + 1] = slice_path\match "([^/]+)$"
  written, err = write_split_manifest path, names
  return nil, err unless written
  paths = [dir .. "/" .. name for name in *names]
  paths, nil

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
      opts.nabc_scale or setting_factor(NABC_KEY, 50, 200),
      opts.mode)
}

M
