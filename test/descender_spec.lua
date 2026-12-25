require("ffi/loadlib")
local Font = require("gabc_font")
local env = require("gabc_env")
local pure = require("gabc_pure")
local engine = require("gabc_engine")
local root = (arg[0]:match("^(.*)/[^/]+$")) or "."
root = (root:match("^(.*)/test$")) or "."
local fontdir = assert(os.getenv("FONTDIR"), "FONTDIR absent")
local first_existing
first_existing = function(...)
  for i = 1, select("#", ...) do
    local path = select(i, ...)
    if path then
      local f = io.open(path, "rb")
      if f then
        f:close()
        return path
      end
    end
  end
  return nil
end
local otf = assert(first_existing((os.getenv("GABC_PROBE_OTF")), fontdir .. "/urw/NimbusRomNo9L-Reg.cff"), "aucune police OTF/CFF pour la spec")
local ttf = assert(first_existing((os.getenv("GABC_PROBE_TTF")), fontdir .. "/noto/NotoSerif-Regular.ttf"), "aucune police TTF pour la spec")
local load_font
load_font = function(path)
  local font = Font.load({
    family = "Spec Descender",
    faces = {
      Regular = {
        path = path,
        index = 0
      }
    },
    key = "Spec Descender|" .. path
  })
  assert(font.dictionary and font.dictionary.Regular, "police illisible : " .. tostring(path))
  return font
end
local fonts = {
  {
    name = "défaut",
    measure = Font.load()
  },
  {
    name = "OTF",
    measure = load_font(otf)
  },
  {
    name = "TTF",
    measure = load_font(ttf)
  }
}
for _index_0 = 1, #fonts do
  local item = fonts[_index_0]
  local _list_0 = Font.STYLES
  for _index_1 = 1, #_list_0 do
    local style = _list_0[_index_1]
    local measure = item.measure.dictionary[style]
    assert(measure, tostring(item.name) .. " : style " .. tostring(style) .. " absent")
    local descender = measure.descender
    assert(type(descender) == "number" and descender > 0 and descender < 0.6, string.format("%s %s : descender %s hors de ]0, 0,6[", item.name, style, tostring(descender)))
  end
end
local deps = setmetatable({ }, {
  __index = pure
})
deps.load_font = function(text_font)
  return Font.load(text_font)
end
deps.font_sizes = function()
  return 12, 18
end
deps.scale = function(n)
  return n
end
env.set(deps)
local source = "(c4) Ma(h)gní(h)fi(h)cat(h) *(,) Dó(h)mi(h)num,(h) qg(h) (::)"
local svg = assert(engine.render(source, 400, { }))
local descender = Font.load().dictionary.Regular.descender
local attribute
attribute = function(attrs, name)
  for key, value in attrs:gmatch('([%w:_%-]+)="([^"]*)"') do
    if key == name then
      return value
    end
  end
  return nil
end
local svg_open = assert(svg:match("<svg[^>]*>"))
local height_value = attribute(svg_open, "height")
local height = assert(tonumber(height_value), "hauteur SVG absente")
local line_y = 0
local baseline = -math.huge
local lyric_size = nil
for tag in svg:gmatch("<([^>]+)>") do
  local _continue_0 = false
  repeat
    local cls = attribute(tag, "class")
    if not (cls) then
      _continue_0 = true
      break
    end
    local names = { }
    for name in cls:gmatch("%S+") do
      names[name] = true
    end
    if names.chantLine then
      local transform = attribute(tag, "transform")
      if transform then
        local y = transform:match("translate%([^%,]-,%s*([%-]?[%d%.]+)")
        if y then
          line_y = tonumber(y)
        end
      end
    elseif tag:sub(1, 5) == "text " and names.lyric then
      local y = tonumber(attribute(tag, "y"))
      local size = tonumber(attribute(tag, "font-size"))
      assert(y and size, "texte lyrique sans position ou taille")
      baseline = math.max(baseline, line_y + y)
      lyric_size = size
    end
    _continue_0 = true
  until true
  if not _continue_0 then
    break
  end
end
assert(baseline > -math.huge, "aucune parole dans le SVG")
assert(lyric_size, "taille des paroles absente")
local reserved = baseline + descender * lyric_size
assert(height + 0.001 >= reserved, string.format("hauteur SVG %.3f < ligne de base %.3f + descender %.4f × %.3f = %.3f", height, baseline, descender, lyric_size, reserved))
return print(string.format("descender: %d styles OK, SVG %.2f >= %.2f + %.4f × %.2f = %.2f", #Font.STYLES * #fonts, height, baseline, descender, lyric_size, reserved))
