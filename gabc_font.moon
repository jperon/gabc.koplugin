-- Mesure et dessin du texte lyrique avec la police demandée.
--
-- MuPDF (source/svg/svg-run.c, svg_load_font) ne retient de `font-family` que
-- les familles génériques : serif -> Times-Roman, sans-serif -> Helvetica,
-- monospace -> Courier. Les noms explicites sont ignorés et il ne charge pas
-- de police système pour le SVG. Une police quelconque (celle de l'office, par
-- exemple Noto Serif) ne peut donc pas être dessinée en laissant MuPDF lire
-- `<text>` : on convertit le texte en `<path>` avec FreeType, et MuPDF ne voit
-- plus que des tracés. La mesure, elle, se fait avec la même police, donc la
-- justification d'exsurge et le dessin concordent.
--
-- L'API exposée à exsurge est le contrat `opts.font` du port :
--   { unitsPerEm = <entier>, layout(text) -> { advanceWidth, bbox } }
-- bbox = { minX, maxY, height }, en unités de la police (comme la police
-- factice). FreeType est interrogé sans échelle ni hinting : les métriques
-- sont les unités du fichier, sans arrondi de pixels.

ffi = require "ffi"
require "ffi/loadlib"

DefaultFont = nil
Fonts = {}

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

-- Styles du contrat exsurge, dans l'ordre où on les essaie.
STYLES = { "Regular", "Italic", "Bold", "BoldItalic" }

-- Signes d'office ℣ (U+2123) et ℟ (U+211F). La police du texte les dessine
-- quand elle les a ; sinon leur contour vient de la police de repli d'office,
-- à l'échelle du texte et posé sur la ligne de base comme une lettre. Aucune
-- barre n'est dessinée à la main : le signe ne dépend jamais de la police de
-- l'office.
OFFICE_SIGNS = {
  [0x2123]: true  -- ℣
  [0x211F]: true  -- ℟
}

-- Police de repli des signes d'office : Noto Serif, livrée avec KOReader sur
-- Kobo comme sur Android, a U+2123 et U+211F. Les entrées suivantes ne
-- servent qu'aux installations amputées : mêmes signes, aussi livrés.
OFFICE_FALLBACK_FONTS = {
  "noto/NotoSerif-Regular.ttf"
  "freefont/FreeSerif.ttf"
  "noto/NotoSans-Regular.ttf"
  "freefont/FreeSans.ttf"
}

-- Face de repli (chargée une fois), ou false si aucune police ne convient.
OfficeFallback = nil

-- Épaisseur du gras synthétique, en fraction de l'em (2 %). Le trait est
-- centré sur le contour : chaque glyphe élargit l'avance d'une épaisseur.
SYNTHETIC_BOLD = 0.02

-- Mots de variante optique d'une famille : « X Display O » est la même
-- famille que « X O », au dessin adapté à un usage précis.
OPTICAL_VARIANTS = { "Display", "Text", "Caption" }

warn = (msg) ->
  ok, logger = pcall require, "logger"
  if ok and logger and logger.warn
    logger.warn msg
  else
    io.stderr\write tostring(msg) .. "\n"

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

-- Encode un point de code en UTF-8 (entités numériques des textes SVG).
utf8_char = (cp) ->
  if cp < 0x80
    string.char cp
  elseif cp < 0x800
    string.char(0xC0 + math.floor(cp / 0x40), 0x80 + cp % 0x40)
  elseif cp < 0x10000
    string.char(0xE0 + math.floor(cp / 0x1000),
      0x80 + math.floor(cp / 0x40) % 0x40, 0x80 + cp % 0x40)
  else
    string.char(0xF0 + math.floor(cp / 0x40000),
      0x80 + math.floor(cp / 0x1000) % 0x40,
      0x80 + math.floor(cp / 0x40) % 0x40, 0x80 + cp % 0x40)

load_face = (path, index) ->
  FT = require "ffi/freetype"
  require "ffi/freetype_h"
  ffi.loadlib "freetype", "6"
  size = FT.newFaceSize path, 16, index or 0
  face = size.face
  -- Un FT_Face n'est libéré qu'avec sa FT_Size : garder les deux ensemble.
  { :face, :size }

-- Nombre SVG compact : trois décimales suffisent (unités de police ~1000,
-- taille ~20 px) et les zéros inutiles sont retirés.
format_number = (value) ->
  text = string.format "%.3f", value
  if text\match "%."
    text = (text\gsub "0+$", "")\gsub "%.$", ""
  text = "0" if text == "" or text == "-0"
  text

-- Un contour d'outline en commandes SVG absolues. `transform(gx, gy)`
-- convertit un point de la police (y vers le haut) en coordonnées SVG.
-- Les étiquettes FreeType sont 0 = conique, 1 = sur la courbe, 2 = cubique.
contour_path = (outline, first, last, transform) ->
  points = outline.points
  tags = outline.tags
  n = last - first + 1
  return "" if n <= 0
  index = (k) -> first + ((k - 1) % n)
  px = (k) -> tonumber points[index(k) - 1].x
  py = (k) -> tonumber points[index(k) - 1].y
  tag = (k) -> tonumber(tags[index(k) - 1]) % 4
  out = {}
  start = nil
  for k = 1, n
    if tag(k) == 1
      start = k
      break
  unless start
    -- Contour sans point sur la courbe (rare) : partir du milieu du dernier
    -- et du premier point, puis fermer par les milieux successifs.
    out[#out + 1] = "M" .. transform((px(n) + px(1)) / 2, (py(n) + py(1)) / 2)
    for k = 1, n
      nxt = k % n + 1
      out[#out + 1] = "Q" .. transform(px(k), py(k)) ..
        transform((px(k) + px(nxt)) / 2, (py(k) + py(nxt)) / 2)
    out[#out + 1] = "Z"
    return table.concat out, " "
  seq = {}
  for k = start, start + n - 1
    seq[#seq + 1] = k
  at = (i) -> seq[((i - 1) % #seq) + 1]
  out[#out + 1] = "M" .. transform(px(at 1), py(at 1))
  i = 2
  while i <= #seq
    kind = tag at i
    if kind == 1
      out[#out + 1] = "L" .. transform(px(at i), py(at i))
      i += 1
    elseif kind == 0
      nxt = at i + 1
      if tag(nxt) == 1
        out[#out + 1] = "Q" .. transform(px(at i), py(at i)) ..
          transform(px(nxt), py(nxt))
        i += 2
      else
        out[#out + 1] = "Q" .. transform(px(at i), py(at i)) ..
          transform((px(at i) + px(nxt)) / 2, (py(at i) + py(nxt)) / 2)
        i += 1
    else
      c2 = at i + 1
      e = at i + 2
      out[#out + 1] = "C" .. transform(px(at i), py(at i)) ..
        transform(px(c2), py(c2)) .. transform(px(e), py(e))
      i += 3
  out[#out + 1] = "Z"
  table.concat out, " "

-- Face de repli des signes d'office (Noto Serif par défaut), chargée une
-- seule fois. Seule une police qui dessine réellement U+2123 et U+211F est
-- retenue ; sinon false, et le signe absent garde le glyphe .notdef.
office_fallback = ->
  return OfficeFallback if OfficeFallback ~= nil
  OfficeFallback = false
  dir = font_dir!
  return false unless dir
  ft = ffi.loadlib "freetype", "6"
  for name in *OFFICE_FALLBACK_FONTS
    path = dir .. "/" .. name
    f = io.open path, "rb"
    continue unless f
    f\close!
    ok, loaded = pcall load_face, path, 0
    continue unless ok and loaded
    if ft.FT_Get_Char_Index(loaded.face, 0x2123) != 0 and
        ft.FT_Get_Char_Index(loaded.face, 0x211F) != 0
      OfficeFallback = loaded
      break
  OfficeFallback

new_measure_font = (path, index) ->
  loaded = load_face path, index
  face = loaded.face
  ft = ffi.loadlib "freetype", "6"
  flags = ft.FT_LOAD_NO_SCALE + ft.FT_LOAD_NO_HINTING
  -- Crénage du couple en unités de police (FT_KERNING_UNSCALED = 2), la
  -- même valeur pour layout et outline.
  kerning = (target, left, right) ->
    vector = ffi.new "FT_Vector[1]"
    if ft.FT_Get_Kerning(target, left, right, 2, vector) == 0
      tonumber vector[0].x
    else
      0
  units_per_em = tonumber face.units_per_EM
  units_per_em = 1000 if units_per_em == 0
  -- Profondeur sous la ligne de base, en fraction de l'em ; 0 si la valeur
  -- obtenue est négative.
  descender = -tonumber(face.descender) / units_per_em
  descender = 0 if descender < 0
  -- Face et facteur d'échelle pour un signe d'office absent de la police
  -- principale : la police de repli d'office, dont les unités sont ramenées à
  -- celles de la police principale. nil quand la police principale dessine
  -- le signe (ou quand ce n'est pas un signe d'office).
  office_target = (cp) ->
    return unless OFFICE_SIGNS[cp]
    return if ft.FT_Get_Char_Index(face, cp) != 0
    fallback = office_fallback!
    return unless fallback
    {
      face: fallback.face
      factor: units_per_em / tonumber(fallback.face.units_per_EM)
    }
  layout = (text) ->
    pen = 0
    previous = nil
    previous_target = nil
    min_x = math.huge
    max_y = -math.huge
    min_y = math.huge
    for cp in *codepoints text
      target = face
      factor = 1
      office = office_target cp
      if office
        target = office.face
        factor = office.factor
      glyph_index = ft.FT_Get_Char_Index target, cp
      -- Même crénage que dans outline : le couple précédent/courant, dans la
      -- même face, en unités de police. Un glyphe absent (index 0) ou pris
      -- dans la police de repli n'a pas de crénage : outline fait de même.
      if previous and previous_target == face and target == face and
          previous != 0 and glyph_index != 0
        pen += kerning face, previous, glyph_index
      ft.FT_Load_Glyph target, glyph_index, flags
      metrics = target.glyph.metrics
      advance = tonumber(metrics.horiAdvance) * factor
      width = tonumber(metrics.width) * factor
      height = tonumber(metrics.height) * factor
      if width > 0 and height > 0
        bearing_x = tonumber(metrics.horiBearingX) * factor
        bearing_y = tonumber(metrics.horiBearingY) * factor
        min_x = math.min min_x, pen + bearing_x
        max_y = math.max max_y, bearing_y
        min_y = math.min min_y, bearing_y - height
      pen += advance
      previous = glyph_index
      previous_target = target
    if min_x == math.huge
      min_x, max_y, min_y = 0, 0, 0
    {
      advanceWidth: pen
      bbox: { minX: min_x, maxY: max_y, height: max_y - min_y }
    }
  -- Texte en tracés SVG, à l'échelle `scale` (taille / unitsPerEm), posé à
  -- (x, y) : y est la ligne de base, dans le repère SVG (vers le bas).
  -- `shear` incline la romaine quand l'italique réel manque (synthèse).
  -- `fallback` fournit les glyphes absents de cette police.
  outline = (text, scale, x, y, shear, fallback) ->
    shear = shear or 0
    pen = 0
    previous = nil
    previous_target = nil
    parts = {}
    transform = (gx, gy) ->
      sx = x + (pen + gx) * scale - shear * gy * scale
      sy = y - gy * scale
      " " .. format_number(sx) .. " " .. format_number(sy)
    for cp in *codepoints text
      target = face
      factor = 1
      office = office_target cp
      if office
        target = office.face
        factor = office.factor
      glyph_index = ft.FT_Get_Char_Index target, cp
      if glyph_index == 0 and fallback and target == face
        target = fallback.face
        glyph_index = ft.FT_Get_Char_Index target, cp
        factor = units_per_em / fallback.unitsPerEm
      -- Même crénage que layout, et seulement quand le glyphe vient de la
      -- face principale (le repli n'a pas de crénage dans layout non plus).
      if previous and previous_target == face and target == face and
          previous != 0 and glyph_index != 0
        pen += kerning face, previous, glyph_index
      ft.FT_Load_Glyph target, glyph_index, flags
      metrics = target.glyph.metrics
      advance = tonumber metrics.horiAdvance
      glyph_outline = target.glyph.outline
      if tonumber(glyph_outline.n_contours) > 0 and tonumber(glyph_outline.n_points) > 0
        saved_points = glyph_outline.points
        -- Normalise un éventuel glyphe de repli dans les unités de la police
        -- principale : le facteur ne change pas la forme du contour.
        if factor != 1
          points = ffi.new "FT_Vector[?]", glyph_outline.n_points
          for i = 0, glyph_outline.n_points - 1
            points[i].x = saved_points[i].x * factor
            points[i].y = saved_points[i].y * factor
          glyph_outline.points = points
        first = 1
        for c = 0, tonumber(glyph_outline.n_contours) - 1
          last = tonumber(glyph_outline.contours[c]) + 1
          parts[#parts + 1] = contour_path glyph_outline, first, last, transform
          first = last + 1
        glyph_outline.points = saved_points if factor != 1
      pen += advance * factor
      previous = glyph_index
      previous_target = target
    table.concat(parts, " "), pen * scale
  {
    unitsPerEm: units_per_em
    :descender
    :layout
    :outline
    path: path
    index: index or 0
    :face
    size: loaded.size
  }

-- Gras synthétique : le même contour, doublé d'un trait de la même couleur.
-- `stroke` est en unités de police ; l'avance de chaque glyphe est élargie
-- d'autant pour que le gras ne mange pas la syllabe suivante. `outline` rend
-- l'épaisseur du trait (en px) en troisième valeur, pour que le SVG l'écrive.
synthetic_bold = (base) ->
  stroke = SYNTHETIC_BOLD * base.unitsPerEm
  glyph_count = (text) -> #codepoints text
  {
    unitsPerEm: base.unitsPerEm
    descender: base.descender
    synthetic_bold: true
    :stroke
    layout: (text) ->
      metrics = base.layout text
      n = glyph_count text
      bbox = metrics.bbox
      if n > 0 and (bbox.height > 0 or bbox.maxY > 0)
        bbox = {
          minX: bbox.minX - stroke / 2
          maxY: bbox.maxY + stroke / 2
          height: bbox.height + stroke
        }
      { advanceWidth: metrics.advanceWidth + stroke * n, :bbox }
    outline: (text, scale, x, y, shear, fallback) ->
      d, width = base.outline text, scale, x, y, shear, fallback
      d, width + stroke * scale * glyph_count(text), stroke * scale
  }

-- Charge la police par défaut (celle que MuPDF dessine : Times/Nimbus).
default_font = ->
  return DefaultFont if DefaultFont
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
    dictionary[style] = new_measure_font path, 0
  DefaultFont = {
    :dictionary
    family: FAMILY
    :dir
    staff_interval: BASE_STAFF_INTERVAL
    text_size: BASE_TEXT_SIZE
    load_time: os.clock! - start
  }
  DefaultFont

----------------------------------------------------------------------------
-- Texte SVG -> tracés
----------------------------------------------------------------------------

-- Attribut d'une balise, par nom complet : une correspondance de motif
-- `x="…"` trouverait aussi le suffixe de `source-index="…"` (et ramènerait le
-- stylo à 0 pour chaque tspan), d'où un balayage des paires nom/valeur.
attribute = (attrs, name) ->
  for key, value in attrs\gmatch '([%w:_%-]+)="([^"]*)"'
    return value if key == name
  nil

-- Déclarations d'un attribut style="clé: valeur; …".
style_properties = (style) ->
  properties = {}
  return properties unless style
  for declaration in style\gmatch "[^;]+"
    key, value = declaration\match "^%s*([%w%-]+)%s*:%s*(.-)%s*$"
    properties[key] = value if key
  properties

-- Taille de police d'un fragment : style (il prime sur l'attribut, comme en
-- SVG/CSS), puis attribut, puis héritage. « px » est une taille absolue ;
-- « % » et « em » sont relatives à la taille héritée.
font_size = (attrs, properties, inherited) ->
  value = properties["font-size"]
  value = attribute attrs, "font-size" unless value
  return inherited unless value
  number = tonumber value
  number = tonumber(value\match "^%s*([%-%d%.]+)") unless number
  return inherited unless number
  if value\match "%%%s*$"
    inherited * number / 100
  elseif value\match "em%s*$"
    inherited * number
  else
    number

-- Décode les entités XML du contenu des <tspan> (exsurge n'échappe que
-- & < >, mais un SVG écrit à la main peut contenir les autres).
unescape_xml = (text) ->
  text = text\gsub "&#(%d+);", (n) -> utf8_char tonumber n
  text = text\gsub "&#x(%x+);", (n) -> utf8_char tonumber n, 16
  named = { amp: "&", lt: "<", gt: ">", quot: '"', apos: "'" }
  text\gsub "&(%a+);", (name) -> named[name] or "&" .. name .. ";"

-- Espaces normalisés comme le fait un moteur SVG : fins de ligne et tabulations
-- deviennent une espace, les suites d'espaces n'en font qu'une.
normalize_space = (text) ->
  text\gsub "%s+", " "

-- Signes d'office de la police de signes d'exsurge (absente du plugin) : elle
-- écrit v/r, ce sont les glyphes ℣/℟. gabc_font les dessine avec la police du
-- texte (ou la lettre barrée quand elle ne les a pas).
OFFICE_LETTERS = { v: "℣", V: "℣", r: "℟", R: "℟" }

map_office_sign = (span) ->
  family = span.properties and span.properties["font-family"]
  if family and family\find "Exsurge Characters", 1, true
    span.text = span.text\gsub "^%s*([vVrR])", (c) -> OFFICE_LETTERS[c]
  span

-- Un fragment de texte avec son style résolu.
span_info = (text, attrs, inherited_size) ->
  properties = style_properties attribute attrs, "style"
  size = font_size attrs, properties, inherited_size
  italic = properties["font-style"] == "italic"
  bold = properties["font-weight"] == "bold"
  variant = if bold and italic
    "BoldItalic"
  elseif bold
    "Bold"
  elseif italic
    "Italic"
  else
    "Regular"
  x = tonumber attribute attrs, "x"
  y = tonumber attribute attrs, "y"
  dy = nil
  raw_dy = attribute attrs, "dy"
  if raw_dy
    number = tonumber raw_dy
    if number
      dy = if raw_dy\match "em%s*$" then number * size else number
  {
    text: normalize_space unescape_xml text
    :properties
    :size
    :italic
    :bold
    :variant
    :x
    :y
    :dy
    style: attribute attrs, "style"
  }

-- Remplace chaque <text> du SVG par ses tracés, dans le même parent (les
-- transformations de groupe s'appliquent donc encore).
outline_svg = (svg, font) ->
  fallback = nil
  get_fallback = ->
    return fallback if fallback ~= nil
    fallback = false
    ok, loaded = pcall default_font
    fallback = loaded.dictionary.Regular if ok and loaded
    fallback
  replace_text = (attrs, content) ->
    x = tonumber(attribute attrs, "x") or 0
    y = tonumber(attribute attrs, "y") or 0
    anchor = attribute(attrs, "text-anchor") or "start"
    properties = style_properties attribute attrs, "style"
    size = font_size attrs, properties, 16
    spans = {}
    pos = 1
    while pos <= #content
      first, last, span_attrs, span_text = content\find "<tspan([^>]*)>(.-)</tspan>", pos
      if first
        before = content\sub pos, first - 1
        spans[#spans + 1] = span_info before, "", size if before != ""
        spans[#spans + 1] = map_office_sign span_info span_text, span_attrs, size
        pos = last + 1
      else
        rest = content\sub pos
        spans[#spans + 1] = span_info rest, "", size if rest != ""
        break
    -- Découpe en « morceaux » SVG : un attribut x ou y absolu en commence un
    -- nouveau ; dy ne fait que décaler la ligne de base. L'ancrage
    -- (start/middle/end) s'applique à chaque morceau, comme dans un moteur SVG.
    chunks = {}
    current = nil
    pen = x
    baseline = y
    for span in *spans
      if span.x != nil or span.y != nil
        current = nil
      unless current
        pen = span.x if span.x != nil
        baseline = span.y if span.y != nil
        current = { anchor: anchor, pen: pen, baseline: baseline, width: 0, spans: {} }
        chunks[#chunks + 1] = current
      if span.dy
        baseline += span.dy
      span.pen = pen
      span.baseline = baseline
      measure = font.dictionary[span.variant] or font.dictionary.Regular
      width = measure.layout(span.text).advanceWidth * span.size / measure.unitsPerEm
      pen += width
      current.width += width
      current.spans[#current.spans + 1] = span
    out = {}
    for chunk in *chunks
      offset = 0
      if chunk.anchor == "middle"
        offset = -chunk.width / 2
      elseif chunk.anchor == "end"
        offset = -chunk.width
      for span in *chunk.spans
        measure = font.dictionary[span.variant] or font.dictionary.Regular
        shear = 0
        -- L'inclinaison synthétique ne sert que si le dessin italique manque
        -- pour cette variante : un BoldItalic réel de la face sœur n'est pas
        -- réincliné.
        italic_face = font.faces and (font.faces.Italic or
          (span.variant == "BoldItalic" and font.faces.BoldItalic))
        if span.italic and not italic_face
          shear = 0.21
        d, _, stroke = measure.outline span.text, span.size / measure.unitsPerEm,
          span.pen + offset, span.baseline, shear, get_fallback!
        if d != ""
          path = '<path d="' .. d .. '"'
          if stroke
            color = span.properties["fill"] or properties["fill"] or "#000"
            path ..= ' stroke="' .. color .. '" stroke-width="' ..
              format_number(stroke) .. '" stroke-linejoin="round"'
          path ..= "/>"
          style = span.style
          if style and style != ""
            out[#out + 1] = '<g style="' .. style .. '">' .. path .. '</g>'
          else
            out[#out + 1] = path
    if #out == 0
      ""
    else
      style = attribute attrs, "style"
      if style and style != ""
        '<g style="' .. style .. '">' .. table.concat(out) .. "</g>"
      else
        table.concat out
  svg\gsub "<text([^>]*)>(.-)</text>", replace_text

-- Visage par style, à partir d'une famille : FontList connaît tous les
-- fichiers enregistrés (resources/fonts, polices utilisateur, y compris le
-- dossier de polices système sur Android).
resolve_family = (family) ->
  faces = {}
  ok, FontList = pcall require, "fontlist"
  return faces unless ok and FontList
  pcall -> FontList\getFontList!
  for path, list in pairs(FontList.fontinfo or {})
    for face in *list
      continue unless face.name == family
      style = if face.bold and face.italic
        "BoldItalic"
      elseif face.bold
        "Bold"
      elseif face.italic
        "Italic"
      else
        "Regular"
      unless faces[style]
        faces[style] = { path: path, index: face.index or 0 }
  faces

-- Famille de base d'une variante optique : « X Display O » → « X O ». Un
-- seul mot de variante est retiré (Display, Text ou Caption), le premier
-- rencontré, en tant que mot entier.
optical_base = (family) ->
  for word in *OPTICAL_VARIANTS
    pattern = "%s*%f[%a]" .. word .. "%f[%A]%s*"
    if family\match pattern
      name = family\gsub pattern, " ", 1
      name = name\gsub "^%s+", ""
      name = name\gsub "%s+$", ""
      return name
  nil

-- Face sœur pour un gras absent : la famille de base, seulement si FontList
-- lui connaît réellement un Bold. La romaine et l'italique restent celles
-- demandées ; la sœur ne fournit que Bold/BoldItalic.
sister_faces = (family, faces) ->
  return unless not faces.Bold or not faces.BoldItalic
  name = optical_base family
  return unless name and name != family
  sister = resolve_family name
  return unless sister.Bold
  sister

-- Identité stable d'une demande de police : famille et fichier(s) de chaque
-- style. Elle entre dans les clés de cache (gabc_api et office de breviarium).
font_key = (family, faces) ->
  parts = { tostring family or "" }
  for style in *STYLES
    face = faces and faces[style]
    if face
      parts[#parts + 1] = "#{style}=#{face.path}##{face.index or 0}"
    else
      parts[#parts + 1] = "#{style}=-"
  table.concat parts, "|"

-- Charge la police demandée : une chaîne (famille), ou une table
-- { family, path, index, faces = { Regular = { path, index }, … }, key }.
-- Toute police introuvable retombe sur la police MuPDF actuelle, avec un
-- avertissement : le rendu n'échoue jamais pour cela.
load = (text_font) ->
  unless text_font
    return default_font!
  start = os.clock!
  request = text_font
  request = { family: text_font } if type(text_font) == "string"
  faces = {}
  if type(request.faces) == "table"
    for style, face in pairs request.faces
      faces[style] = face
  if not faces.Regular and request.path
    faces.Regular = { path: request.path, index: request.index or 0 }
  family = request.family or "GabcText"
  if not faces.Regular
    faces = resolve_family family
  sister = sister_faces family, faces
  if sister
    faces.Bold = sister.Bold unless faces.Bold
    faces.BoldItalic = sister.BoldItalic unless faces.BoldItalic
  key = request.key or font_key family, faces
  return Fonts[key] if Fonts[key]
  unless faces.Regular
    warn "gabc: police introuvable (#{family}) : texte gravé avec la police par défaut"
    return default_font!
  dictionary = {}
  for style in *STYLES
    face = faces[style]
    continue unless face and face.path
    ok, measure = pcall new_measure_font, face.path, face.index or 0
    if ok and measure
      dictionary[style] = measure
    else
      warn "gabc: police #{style} illisible (#{tostring face.path}) : #{tostring measure}"
  unless dictionary.Regular
    warn "gabc: police introuvable (#{family}) : texte gravé avec la police par défaut"
    return default_font!
  -- Styles absents : l'italique synthétique (inclinaison au tracé) garde la
  -- romaine ; le gras manquant devient gras synthétique, jamais romain.
  unless dictionary.Italic
    dictionary.Italic = dictionary.Regular
  unless dictionary.Bold
    dictionary.Bold = synthetic_bold dictionary.Regular
  unless dictionary.BoldItalic
    if dictionary.Italic != dictionary.Regular
      dictionary.BoldItalic = synthetic_bold dictionary.Italic
    else
      dictionary.BoldItalic = dictionary.Bold
  -- La famille porte « {} » pour qu'exsurge choisisse la variante de style
  -- dans le dictionnaire (getFontFilenameForProperties remplace « {} » par
  -- Regular/Italic/Bold/BoldItalic) : la mesure suit ainsi le dessin.
  exsurge_family = family .. "{}"
  resolved = {
    :dictionary
    :faces
    family: exsurge_family
    dir: ((faces.Regular.path\match "^(.*)/[^/]+$") or ".")
    staff_interval: BASE_STAFF_INTERVAL
    text_size: BASE_TEXT_SIZE
    :key
  }
  for style in *STYLES
    dictionary[exsurge_family\gsub("{}", style)] = dictionary[style]
  resolved.outline = (svg) -> outline_svg svg, resolved
  resolved.load_time = os.clock! - start
  Fonts[key] = resolved
  resolved

M = {
  :FAMILY, :FILES, :BASE_STAFF_INTERVAL, :BASE_TEXT_SIZE
  :STYLES, :SYNTHETIC_BOLD
  :codepoints
  :load
  :font_key
  :outline_svg
  :unescape_xml
  font_dir: -> font_dir!
}

return M
