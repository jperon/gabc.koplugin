-- API publique appelable par d'autres plugins (et par un sous-processus
-- Trapper\dismissableRunInSubprocess) : aucun widget, aucune fenêtre, aucun
-- accès à l'UI. Le rendu passe par gabc_engine, exactement comme le viewer.

env = require "gabc_env"

NOTE_KEY = "gabc_note_scale"
TEXT_KEY = "gabc_text_scale"
NABC_KEY = "gabc_nabc_scale"
STAFF_RED_KEY = "gabc_staff_lines_red"
STAFF_COLOR_KEY = "gabc_staff_line_color"
ORTHO_KEY = "gabc_orthography_1962"
BAR_BREAK_KEY = "gabc_bar_break_preference"
RUBRIC_ALT_KEY = "gabc_rubric_alt_scale"
-- Préférence de coupure aux barres : 0 = coupures historiques, 1 = barème
-- par importance de barre (défaut), 2 et 3 = préférence renforcée.
MIN_BAR_BREAK = 0
MAX_BAR_BREAK = 3
DEFAULT_BAR_BREAK = 1
-- Rouge des rubriques du bréviaire (CSS `red` de son office).
DEFAULT_STAFF_COLOR = "#ff0000"
-- Version du rendu côté plugin : à incrémenter quand gabc_font change le
-- rendu, car engine_version! ne le voit pas.
RENDER_VERSION = "render2"

-- L'empreinte du moteur change avec son code source ; le sidecar est la même clé
-- que celle utilisée par le chargeur à empreintes du plugin. Le résultat est
-- mémorisé : le sidecar ne change pas pendant la vie du processus, et chaque
-- render_png le relisait sinon.
engine_version_cache = nil
engine_version = ->
  return engine_version_cache if engine_version_cache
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
  engine_version_cache = version
  version

setting_factor = (key, lo, hi) ->
  value = nil
  ok, read = pcall (env.get!).read_setting, key
  value = read if ok
  number = tonumber value
  number = 100 unless number
  number = math.max lo, math.min hi, number
  number / 100

setting_value = (key) ->
  ok, read = pcall (env.get!).read_setting, key
  return nil unless ok
  read

normalize_color = (value) ->
  return nil unless type(value) == "string"
  hex = value\match "^#?(%x%x%x%x%x%x)$"
  hex and "#" .. hex\lower!

-- Couleur effective des lignes de portée : `staff_line_red = false` (ou le
-- réglage décoché) les noircit ; sinon `staff_line_color`, le réglage, puis
-- le rouge du bréviaire. Noir = rendu identique à celui d'avant l'option.
staff_line_color = (opts) ->
  opts = opts or {}
  red = opts.staff_line_red
  red = setting_value STAFF_RED_KEY if red == nil
  return "#000000" if red == false
  color = normalize_color(opts.staff_line_color) or
    normalize_color(setting_value(STAFF_COLOR_KEY))
  color or DEFAULT_STAFF_COLOR

-- Orthographe de 1962 : option explicite, sinon le réglage, sinon activée.
orthography_1962 = (opts) ->
  value = opts and opts.orthography_1962
  value = setting_value ORTHO_KEY if value == nil
  value != false

-- Préférence de coupure aux barres : option explicite, sinon le réglage,
-- sinon 1. Bornée comme dans le menu (entier de 0 à 3).
bar_break_preference = (opts) ->
  value = opts and opts.bar_break_preference
  value = setting_value BAR_BREAK_KEY if value == nil
  value = tonumber value
  value = DEFAULT_BAR_BREAK unless value
  value = math.floor value
  math.max MIN_BAR_BREAK, math.min MAX_BAR_BREAK, value

-- Taille des annotations de rubrique <alt> : option en facteur (1 = corps
-- des paroles), sinon le réglage en pourcentage. nil = défaut du moteur.
rubric_alt_scale = (opts) ->
  explicit = opts and opts.rubric_alt_scale
  value = nil
  if explicit != nil
    value = tonumber explicit
  else
    percent = tonumber setting_value RUBRIC_ALT_KEY
    value = percent / 100 if percent
  return nil unless value and value > 0
  math.max 0.5, math.min 2, value

-- Une couleur autre que le noir demande une rastérisation RGB (le rouge doit
-- survivre au PNG) ; le noir garde le gris 8 bpp, plus léger. Le format entre
-- dans l'empreinte pour qu'un ancien PNG gris ne soit jamais servi.
is_colored = (color) ->
  color and color != "#000" and color != "#000000"

color_key = (color) ->
  (color or "") .. (is_colored(color) and "/rgb" or "/gray")

default_cache_dir = ->
  ok, dir = pcall (env.get!).data_dir
  if ok and dir
    dir
  else
    "tmp/api-cache"

-- Identité stable de la police de texte demandée, pour l'empreinte du cache :
-- chaîne courte fournie par l'appelant (`key`), sinon sérialisation triée des
-- champs simples (famille, chemin, index, visages).
font_identity = (text_font) ->
  return "" if text_font == nil
  return tostring text_font unless type(text_font) == "table"
  return tostring(text_font.key) if text_font.key
  parts = {}
  for key, value in pairs text_font
    kind = type value
    if kind == "string" or kind == "number" or kind == "boolean"
      parts[#parts + 1] = tostring(key) .. "=" .. tostring value
    elseif kind == "table"
      parts[#parts + 1] = tostring(key) .. "={" .. font_identity(value) .. "}"
  table.sort parts
  table.concat parts, ";"

cache_name = (gabc, width, note, text, nabc, mode, split, staff_color, text_font, ortho, bar_break, rubric_alt) ->
  digest = (env.get!).sha1 table.concat({
    gabc
    tostring width
    tostring note
    tostring text
    tostring nabc
    tostring(mode or "")
    split and "split" or "whole"
    color_key(staff_color)
    font_identity(text_font)
    (if ortho then "ortho1962" else "source")
    tostring bar_break
    tostring(rubric_alt or "")
    RENDER_VERSION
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
  fs = (env.get!).fs
  return dir if fs.attributes(dir, "mode") == "directory"
  parent = dir\match "^(.*)/[^/]+$"
  ensure_dir parent if parent and parent != "" and parent != dir
  fs.mkdir dir unless fs.attributes(dir, "mode") == "directory"
  dir

-- Rend un SVG (entier ou tranche) en PNG, à l'échelle zoom, largeur width.
-- `color` demande un PNG RGB : MuPDF/BlitBuffer reste en gris 8 bpp sinon.
draw_png = (svg, width, height, zoom, path, color) ->
  ok, drawn, err = pcall (env.get!).rasterize, svg, width, height, zoom, path, color
  return nil, err or tostring drawn unless ok and drawn
  drawn

-- Échelles effectives de gravure : les réglages (ou les options) puis, quand
-- l'appelant demande une taille de texte précise (`text_size_px`, en px
-- écran), le facteur global qui amène le texte lyrique à cette taille. Le
-- texte lyrique vaut 0.9 × la taille de base (style « lyric » d'exsurge,
-- exsurge/drawing.lua) ; le facteur s'applique aux trois échelles pour garder
-- le rapport notes/texte choisi par l'utilisateur.
sizes = (opts) ->
  note = opts.note_scale or setting_factor NOTE_KEY, 10, 400
  text = opts.text_scale or setting_factor TEXT_KEY, 10, 300
  nabc = opts.nabc_scale or setting_factor NABC_KEY, 50, 200
  target = tonumber opts.text_size_px
  if target and target > 0
    _, base_text = (env.get!).font_sizes!
    base = (env.get!).scale(base_text) * text * 0.9
    if base > 0
      factor = target / base
      note *= factor
      text *= factor
      nabc *= factor
  note, text, nabc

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
  note, text, nabc = sizes opts
  dir = opts.cache_dir or default_cache_dir!
  split = opts.split_lines == true
  color = staff_line_color opts
  ortho = orthography_1962 opts
  bar_break = bar_break_preference opts
  rubric_alt = rubric_alt_scale opts
  path = dir .. "/" .. cache_name gabc, width, note, text, nabc, opts.mode, split, color, opts.text_font, ortho, bar_break, rubric_alt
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
  svg, lines, engrave_error = engine.render gabc, width,
    mode: opts.mode
    staff_line_color: color
    text_font: opts.text_font
    orthography_1962: ortho
    bar_break_preference: bar_break
    rubric_alt_scale: rubric_alt
  unless svg
    return nil, engine.readable_error engrave_error
  svg_w, svg_h = engine.parse_size svg
  svg_w = width unless svg_w and svg_w > 0
  zoom = width / svg_w
  colored = is_colored color
  ensure_dir dir
  unless split
    height = math.max 1, math.ceil svg_h * zoom
    drawn, err = draw_png svg, width, height, zoom, path, colored
    return nil, err unless drawn
    return path, nil

  stem = path\match "^(.*)%.png$" or path
  names = {}
  bands = {}
  bounds_list = engine.system_bounds lines, svg_h
  for i, bounds in ipairs bounds_list
    y0, y1 = bounds[1], bounds[2]
    height = math.max 1, math.ceil (y1 - y0) * zoom
    slice_path = string.format "%s-%02d.png", stem, i
    bands[#bands + 1] = {y0: y0, y1: y1, height: height, path: slice_path}
    names[#names + 1] = slice_path\match "([^/]+)$"
  -- Une seule ouverture du SVG par pièce quand l'adaptateur sait dessiner
  -- plusieurs bandes ; sinon un document par système, comme avant (un
  -- adaptateur externe peut ne fournir que `rasterize`).
  batch = (env.get!).rasterize_many
  if batch
    ok, drawn, err = pcall batch, svg, width, zoom, bands, colored
    return nil, tostring drawn unless ok
    batch = nil unless drawn
  unless batch
    for band in *bands
      piece = engine.svg_for_page svg, band.y0, band.y1
      drawn, err = draw_png piece, width, band.height, zoom, band.path, colored
      return nil, err unless drawn
  written, err = write_split_manifest path, names
  return nil, err unless written
  paths = [dir .. "/" .. name for name in *names]
  paths, nil

M = {
  :render_png
  :NOTE_KEY, :TEXT_KEY, :NABC_KEY, :STAFF_RED_KEY, :STAFF_COLOR_KEY
  :BAR_BREAK_KEY, :MIN_BAR_BREAK, :MAX_BAR_BREAK, :DEFAULT_BAR_BREAK
  :RUBRIC_ALT_KEY
  :DEFAULT_STAFF_COLOR

  available: ->
    ok, engine = pcall require, "gabc_engine"
    return false, tostring engine unless ok
    ok, reason = pcall (env.get!).can_rasterize
    return false, tostring reason unless ok
    return false, reason or "rastérisation indisponible" unless reason == true or reason == nil
    true

  path_for: (gabc, opts) ->
    opts = opts or {}
    width = tonumber opts.width_px
    return nil, "width_px est obligatoire" unless width and width > 0
    dir = opts.cache_dir or default_cache_dir!
    note, text, nabc = sizes opts
    dir .. "/" .. cache_name(gabc, math.floor(width), note, text, nabc,
      opts.mode, nil, staff_line_color(opts), opts.text_font,
      orthography_1962(opts), bar_break_preference(opts), rubric_alt_scale(opts))
}

M
