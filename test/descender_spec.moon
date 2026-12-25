-- Les jambages des paroles ne sont pas coupés au bas de la dernière ligne :
-- gabc_font expose le descender de la police réelle et gabc_engine le réserve
-- dans la hauteur du SVG.
require "ffi/loadlib"
Font = require "gabc_font"
env = require "gabc_env"
pure = require "gabc_pure"
engine = require "gabc_engine"

root = (arg[0]\match "^(.*)/[^/]+$") or "."
root = (root\match "^(.*)/test$") or "."
fontdir = assert os.getenv("FONTDIR"), "FONTDIR absent"

first_existing = (...) ->
  for i = 1, select "#", ...
    path = select i, ...
    if path
      f = io.open path, "rb"
      if f
        f\close!
        return path
  nil

otf = assert first_existing(
  (os.getenv "GABC_PROBE_OTF"),
  fontdir .. "/urw/NimbusRomNo9L-Reg.cff"), "aucune police OTF/CFF pour la spec"
ttf = assert first_existing(
  (os.getenv "GABC_PROBE_TTF"),
  fontdir .. "/noto/NotoSerif-Regular.ttf"), "aucune police TTF pour la spec"

load_font = (path) ->
  font = Font.load {
    family: "Spec Descender"
    faces: { Regular: { path: path, index: 0 } }
    key: "Spec Descender|" .. path
  }
  assert font.dictionary and font.dictionary.Regular, "police illisible : #{path}"
  font

-- 1. Chaque style du dictionnaire expose un descender positif et plausible,
-- y compris les styles synthétiques.
fonts = {
  { name: "défaut", measure: Font.load! }
  { name: "OTF", measure: load_font otf }
  { name: "TTF", measure: load_font ttf }
}
for item in *fonts
  for style in *Font.STYLES
    measure = item.measure.dictionary[style]
    assert measure, "#{item.name} : style #{style} absent"
    descender = measure.descender
    assert type(descender) == "number" and descender > 0 and descender < 0.6,
      string.format("%s %s : descender %s hors de ]0, 0,6[",
        item.name, style, tostring descender)

-- 2. Le rendu réserve le descender sous la ligne de base des paroles.
deps = setmetatable {}, { __index: pure }
deps.load_font = (text_font) -> Font.load text_font
deps.font_sizes = ->
  return 12, 18
deps.scale = (n) -> n
env.set deps

source = "(c4) Ma(h)gní(h)fi(h)cat(h) *(,) Dó(h)mi(h)num,(h) qg(h) (::)"
svg = assert engine.render source, 400, {}
descender = Font.load!.dictionary.Regular.descender

attribute = (attrs, name) ->
  for key, value in attrs\gmatch '([%w:_%-]+)="([^"]*)"'
    return value if key == name
  nil

svg_open = assert svg\match "<svg[^>]*>"
height_value = attribute svg_open, "height"
height = assert tonumber(height_value), "hauteur SVG absente"

line_y = 0
baseline = -math.huge
lyric_size = nil
for tag in svg\gmatch "<([^>]+)>"
  cls = attribute tag, "class"
  continue unless cls
  names = {}
  for name in cls\gmatch "%S+"
    names[name] = true
  if names.chantLine
    transform = attribute tag, "transform"
    if transform
      y = transform\match "translate%([^%,]-,%s*([%-]?[%d%.]+)"
      line_y = tonumber y if y
  elseif tag\sub(1, 5) == "text " and names.lyric
    y = tonumber attribute tag, "y"
    size = tonumber attribute tag, "font-size"
    assert y and size, "texte lyrique sans position ou taille"
    baseline = math.max baseline, line_y + y
    lyric_size = size

assert baseline > -math.huge, "aucune parole dans le SVG"
assert lyric_size, "taille des paroles absente"
reserved = baseline + descender * lyric_size
assert height + 0.001 >= reserved,
  string.format("hauteur SVG %.3f < ligne de base %.3f + descender %.4f × %.3f = %.3f",
    height, baseline, descender, lyric_size, reserved)

print(string.format(
  "descender: %d styles OK, SVG %.2f >= %.2f + %.4f × %.2f = %.2f",
  #Font.STYLES * #fonts, height, baseline, descender, lyric_size, reserved))
