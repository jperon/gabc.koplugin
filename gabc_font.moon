-- Mesure du texte lyrique avec la police que MuPDF dessine réellement.
--
-- MuPDF (source/svg/svg-run.c, svg_load_font) ne retient de `font-family` que
-- les familles génériques : serif -> Times-Roman, sans-serif -> Helvetica,
-- monospace -> Courier. Les noms explicites sont ignorés et il ne charge pas
-- de police système pour le SVG. Dans KOReader, Times-Roman est résolu par
-- fz_lookup_base14_font_from_file vers fonts/urw/NimbusRomNo9L-Reg.cff (et
-- -RegIta/-Med/-MedIta pour italique/gras), donc c'est CE fichier qu'il faut
-- mesurer : une autre police (Noto Serif par exemple) ferait chevaucher le
-- texte mesuré et le texte dessiné.
--
-- L'API exposée à exsurge est le contrat `opts.font` du port :
--   { unitsPerEm = <entier>, layout(text) -> { advanceWidth, bbox } }
-- bbox = { minX, maxY, height }, en unités de la police (comme la police
-- factice). FreeType est interrogé sans échelle ni hinting : les métriques
-- sont les unités du fichier, sans arrondi de pixels.

ffi = require "ffi"
require "ffi/loadlib"

Font = nil

-- Fichiers URW utilisés par MuPDF pour la famille serif (base 14 Times).
FILES = {
  Regular: "urw/NimbusRomNo9L-Reg.cff"
  Italic: "urw/NimbusRomNo9L-RegIta.cff"
  Bold: "urw/NimbusRomNo9L-Med.cff"
  BoldItalic: "urw/NimbusRomNo9L-MedIta.cff"
}

-- MuPDF ne peut pas charger une police nommée en SVG : la famille générique
-- « serif » est le seul réglage qui correspond à ce qu'il dessine vraiment.
FAMILY = "serif"

-- Tailles de référence à 100 %, en dp (gabc_engine les convertit selon
-- l'écran avec Device.screen:scaleBySize). Le réglage « notes » multiplie
-- l'écart entre deux lignes de portée (l'« interligne »), le réglage
-- « texte » la taille de base dont dérivent tous les styles (lyrique
-- = 0.9 × base). Le lyrique vaut ainsi ≈ 1,35 interligne, comme dans un
-- livre de chant ; exsurge nomme « staffInterval » la moitié de cet écart
-- (un pas de portée), d'où la division par deux dans gabc_engine.render.
BASE_STAFF_INTERVAL = 12
BASE_TEXT_SIZE = 18

font_dir = ->
  -- Même résolution que MuPDF : FONTDIR, sinon ./fonts depuis la racine
  -- KOReader. FontList n'est qu'un repli (son chargement est plus lourd).
  candidates = {}
  dir = os.getenv "FONTDIR"
  table.insert candidates, dir if dir
  table.insert candidates, "./fonts"
  exists = (candidate) ->
    f = io.open candidate .. "/urw/NimbusRomNo9L-Reg.cff", "rb"
    if f
      f\close!
      return true
    false
  for candidate in *candidates
    return candidate if exists candidate
  ok, FontList = pcall require, "fontlist"
  if ok and FontList and FontList.fontdir and exists FontList.fontdir
    return FontList.fontdir
  nil

-- Décode l'UTF-8 en points de code (les glyphes CFF sont indexés par Unicode).
codepoints = (text) ->
  out = {}
  i = 1
  n = #text
  while i <= n
    b = text\byte i
    if b < 0x80
      out[#out + 1] = b
      i += 1
    elseif b >= 0xF0
      out[#out + 1] = (b - 0xF0) * 0x40000 + (text\byte(i + 1) - 0x80) * 0x1000 +
        (text\byte(i + 2) - 0x80) * 0x40 + (text\byte(i + 3) - 0x80)
      i += 4
    elseif b >= 0xE0
      out[#out + 1] = (b - 0xE0) * 0x1000 + (text\byte(i + 1) - 0x80) * 0x40 +
        (text\byte(i + 2) - 0x80)
      i += 3
    elseif b >= 0xC0
      out[#out + 1] = (b - 0xC0) * 0x40 + (text\byte(i + 1) - 0x80)
      i += 2
    else
      i += 1
  out

load_face = (path) ->
  FT = require "ffi/freetype"
  require "ffi/freetype_h"
  ffi.loadlib "freetype", "6"
  size = FT.newFaceSize path, 16
  face = size.face
  -- Un FT_Face n'est libéré qu'avec sa FT_Size : garder les deux ensemble.
  { :face, :size }

new_measure_font = (path) ->
  loaded = load_face path
  face = loaded.face
  ft = ffi.loadlib "freetype", "6"
  flags = ft.FT_LOAD_NO_SCALE + ft.FT_LOAD_NO_HINTING
  units_per_em = tonumber face.units_per_EM
  units_per_em = 1000 if units_per_em == 0
  layout = (text) ->
    pen = 0
    min_x = math.huge
    max_y = -math.huge
    min_y = math.huge
    for cp in *codepoints text
      index = ft.FT_Get_Char_Index face, cp
      ft.FT_Load_Glyph face, index, flags
      metrics = face.glyph.metrics
      advance = tonumber metrics.horiAdvance
      width = tonumber metrics.width
      height = tonumber metrics.height
      if width > 0 and height > 0
        bearing_x = tonumber metrics.horiBearingX
        bearing_y = tonumber metrics.horiBearingY
        min_x = math.min min_x, pen + bearing_x
        max_y = math.max max_y, bearing_y
        min_y = math.min min_y, bearing_y - height
      pen += advance
    if min_x == math.huge
      min_x, max_y, min_y = 0, 0, 0
    {
      advanceWidth: pen
      bbox: { minX: min_x, maxY: max_y, height: max_y - min_y }
    }
  {
    unitsPerEm: units_per_em
    :layout
    path: path
    :face
    size: loaded.size
  }

-- Charge (une fois) les quatre visages et le dictionnaire attendu par
-- ChantContext:setFont : les clés sont celles de getFontFilenameForProperties
-- quand la famille passée à setFont ne contient pas « {} ».
load = ->
  return Font if Font
  start = os.clock!
  dir = font_dir!
  error "police MuPDF introuvable (fonts/urw/NimbusRomNo9L-Reg.cff)" unless dir
  dictionary = {}
  for style, name in pairs FILES
    path = dir .. "/" .. name
    f = io.open path, "rb"
    unless f
      error "police MuPDF introuvable : " .. path
    f\close!
    dictionary[style] = new_measure_font path
  Font = {
    :dictionary
    family: FAMILY
    :dir
    staff_interval: BASE_STAFF_INTERVAL
    text_size: BASE_TEXT_SIZE
    load_time: os.clock! - start
  }
  Font

M = {
  :FAMILY, :FILES, :BASE_STAFF_INTERVAL, :BASE_TEXT_SIZE
  :codepoints
  :load
  font_dir: -> font_dir!
}

return M
