local ex = require("exsurge")
local Drawing = require("exsurge.drawing")
local Gabc = require("exsurge.gabc")
local Chant = require("exsurge.chant")
local CL = require("exsurge.chantline")
local NoteShape = require("exsurge.chantconst").NoteShape
local SCREEN_W, SCREEN_H = 800, 1100
local scale = math.min(SCREEN_W, SCREEN_H) / 600
local MARGIN = math.ceil(15 * scale)
local KOBO_WIDTH = SCREEN_W - 2 * MARGIN
local KOBO_STAFF = math.ceil(12 * scale) / 2
local KOBO_TEXT = math.ceil(18 * scale)
local layout
layout = function(source, width, opts, font)
  if width == nil then
    width = KOBO_WIDTH
  end
  if opts == nil then
    opts = { }
  end
  if font == nil then
    font = nil
  end
  local ctxt = Drawing.ChantContext.new()
  if font then
    ctxt:setFont(font.family, KOBO_TEXT, { }, font.dictionary)
  else
    ctxt:setFont("Fake", KOBO_TEXT, { }, {
      Regular = ex.fakeFont
    })
  end
  ctxt:setGlyphScaling(KOBO_STAFF / ctxt.glyphPunctumWidth)
  for key, value in pairs(opts) do
    ctxt[key] = value
  end
  local mappings = Gabc.createMappingsFromSource(ctxt, source)
  local score = Chant.ChantScore.new(ctxt, mappings, false)
  score:performLayout(ctxt)
  score:layoutChantLines(ctxt, width)
  return score, ctxt
end
local one_syllable
one_syllable = function(notes, width, opts)
  if width == nil then
    width = KOBO_WIDTH
  end
  if opts == nil then
    opts = { }
  end
  return layout("name: Test;\n%%\n(" .. notes .. ") Test (::)", width, opts)
end
local boundaries
boundaries = function(score)
  local out = { }
  local _list_0 = score.lines
  for _index_0 = 1, #_list_0 do
    local line = _list_0[_index_0]
    out[#out + 1] = line.notationsStartIndex + line.numNotationsOnLine
  end
  return out
end
local between
between = function(score, a, b)
  local _list_0 = boundaries(score)
  for _index_0 = 1, #_list_0 do
    local k = _list_0[_index_0]
    if k >= a and k < b then
      return true
    end
  end
  return false
end
local assert_same_line
assert_same_line = function(score, a, b, label)
  return assert(not between(score, a, b), tostring(label) .. " : coupure entre les notations " .. tostring(a) .. " et " .. tostring(b) .. " alors qu'elles sont insécables")
end
local assert_split
assert_split = function(score, a, b, label)
  return assert(between(score, a, b), tostring(label) .. " : aucune coupure entre les notations " .. tostring(a) .. " et " .. tostring(b))
end
local assert_no_pressus_cut
assert_no_pressus_cut = function(score, label)
  local _list_0 = boundaries(score)
  for _index_0 = 1, #_list_0 do
    local k = _list_0[_index_0]
    local prev, next = score.notations[k], score.notations[k + 1]
    if prev and next and prev.notes and next.notes and prev.mapping == next.mapping then
      local lastNote, firstNote = prev.notes[#prev.notes], next.notes[1]
      if lastNote.staffPosition == firstNote.staffPosition and lastNote.shape ~= NoteShape.Stropha and firstNote.shape ~= NoteShape.Stropha then
        error(tostring(label) .. " : pressus coupé entre les notations " .. tostring(k) .. " et " .. tostring(k + 1))
      end
    end
  end
end
local assert_no_count_cut
assert_no_count_cut = function(score, label, total, initial, final)
  if total == nil then
    total = 10
  end
  if initial == nil then
    initial = 4
  end
  if final == nil then
    final = 4
  end
  local notations = score.notations
  local cuts = { }
  local _list_0 = boundaries(score)
  for _index_0 = 1, #_list_0 do
    local k = _list_0[_index_0]
    cuts[k] = true
  end
  local starts = { }
  for k = 1, #notations do
    if notations[k].firstOfParentheses then
      starts[#starts + 1] = k
    end
  end
  for si, s in ipairs(starts) do
    local e = (starts[si + 1] or #notations + 1) - 1
    local count = 0
    for k = s, e do
      count = count + #(notations[k].notes or { })
    end
    local before = 0
    for k = s, e - 1 do
      local _continue_0 = false
      repeat
        before = before + #(notations[k].notes or { })
        if not (cuts[k]) then
          _continue_0 = true
          break
        end
        local next = notations[k + 1]
        if notations[k].isDivider or next.isClef or next.isDivider or next.firstOfParentheses then
          _continue_0 = true
          break
        end
        if count < total or before < initial or count - before < final then
          error(tostring(label) .. " : syllabe coupée après " .. tostring(before) .. "/" .. tostring(count) .. " notes (borne " .. tostring(k) .. ")")
        end
        _continue_0 = true
      until true
      if not _continue_0 then
        break
      end
    end
  end
end
local assert_line_geometry
assert_line_geometry = function(score, label)
  local dividers = 0
  for li, line in ipairs(score.lines) do
    local prevNotation = nil
    local prevLyric = nil
    for k = line.notationsStartIndex + 1, line.notationsStartIndex + line.numNotationsOnLine do
      local n = score.notations[k]
      if n.isDivider then
        dividers = dividers + 1
        assert(n.bounds:right() <= line.staffRight + 0.01, tostring(label) .. " : barre hors largeur ligne " .. tostring(li))
      end
      if prevNotation then
        assert(n.bounds.x >= prevNotation.bounds:right() - 0.01, tostring(label) .. " : notations superposées ligne " .. tostring(li) .. " (" .. tostring(prevNotation.className) .. "/" .. tostring(n.className) .. ")")
      end
      prevNotation = n
      local _list_0 = (n.lyrics or { })
      for _index_0 = 1, #_list_0 do
        local lyric = _list_0[_index_0]
        if prevLyric and lyric.bounds.y == prevLyric.bounds.y then
          assert(lyric:getLeft() >= prevLyric:getRight() - 0.01, tostring(label) .. " : paroles superposées ligne " .. tostring(li) .. " (" .. tostring(prevLyric.text) .. "/" .. tostring(lyric.text) .. ")")
        end
        prevLyric = lyric
      end
    end
    local last = score.notations[line.notationsStartIndex + line.numNotationsOnLine]
    if last then
      if last.isDivider then
        assert(last.bounds:right() <= line.staffRight + 0.01, tostring(label) .. " : barre finale hors largeur ligne " .. tostring(li))
      else
        assert(last.bounds:right() + (last.calculatedTrailingSpace or 0) <= line.staffRight + 0.01, tostring(label) .. " : ligne " .. tostring(li) .. " au-delà de la largeur")
      end
    end
  end
  return assert(dividers > 0, tostring(label) .. " : aucune barre")
end
local noCounts = {
  unbreakableSyllableNotes = 0,
  unbreakableInitialNotes = 0,
  unbreakableFinalNotes = 0
}
assert_same_line(one_syllable("ghggf", 80, noCounts), 1, 2, "ghggf à 80 px")
local pair = layout("name: Test;\n%%\n(g) A (ghggf) Test (::)", 80, noCounts)
assert_same_line(pair, 2, 3, "paire déplacée d'un bloc à 80 px")
assert_split(one_syllable("ghggf", 40, noCounts), 1, 2, "ghggf à 40 px (repli)")
local _list_0 = {
  "ghhg",
  "jvIHhg",
  "ghh"
}
for _index_0 = 1, #_list_0 do
  local notes = _list_0[_index_0]
  local score, ctxt = one_syllable(notes, KOBO_WIDTH, noCounts)
  local checked = 0
  for k = 1, #score.notations - 1 do
    local _continue_0 = false
    repeat
      local prev, next = score.notations[k], score.notations[k + 1]
      if not (prev.notes and next.notes and prev.mapping == next.mapping) then
        _continue_0 = true
        break
      end
      if not (prev.notes[#prev.notes].staffPosition == next.notes[1].staffPosition) then
        _continue_0 = true
        break
      end
      checked = checked + 1
      assert(CL.isUnbreakableBefore(ctxt, score, k), tostring(notes) .. " : unisson coupable en " .. tostring(k))
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  assert(checked > 0, tostring(notes) .. " : aucun unisson trouvé")
end
local score, ctxt = one_syllable("hgg'f", KOBO_WIDTH, noCounts)
assert(CL.isUnbreakableBefore(ctxt, score, 1), "hgg'f : unisson coupé malgré l'ictus")
score, ctxt = one_syllable("gssss", KOBO_WIDTH, noCounts)
assert(CL.isUnbreakableBefore(ctxt, score, 1), "strophæ sans espace : coupure permise à tort")
score, ctxt = one_syllable("gs/gs/gs/gs", KOBO_WIDTH, noCounts)
assert(not CL.isUnbreakableBefore(ctxt, score, 1), "strophæ avec / : coupure interdite à tort")
score, ctxt = one_syllable("gs!/gs", KOBO_WIDTH, noCounts)
assert(CL.isUnbreakableBefore(ctxt, score, 1), "strophæ avec !/ : coupure permise à tort")
score, ctxt = one_syllable("g/g", KOBO_WIDTH, noCounts)
assert(not CL.isUnbreakableBefore(ctxt, score, 1), "g/g : coupure interdite à tort")
score, ctxt = one_syllable("g!/g", KOBO_WIDTH, noCounts)
assert(CL.isUnbreakableBefore(ctxt, score, 1), "g!/g : coupure permise à tort")
local _list_1 = {
  "g//g",
  "g/[2]g"
}
for _index_0 = 1, #_list_1 do
  local notes = _list_1[_index_0]
  score, ctxt = one_syllable(notes, KOBO_WIDTH, noCounts)
  assert(not CL.isUnbreakableBefore(ctxt, score, 1), tostring(notes) .. " : coupure interdite à tort")
end
local _list_2 = {
  "g/[0]g",
  "g/!g"
}
for _index_0 = 1, #_list_2 do
  local notes = _list_2[_index_0]
  score, ctxt = one_syllable(notes, KOBO_WIDTH, noCounts)
  assert(CL.isUnbreakableBefore(ctxt, score, 1), tostring(notes) .. " : coupure permise à tort")
end
local opts = {
  unisonBreakBehavior = "breakable"
}
for key, value in pairs(noCounts) do
  opts[key] = value
end
assert_split(one_syllable("ghggf", 60, opts), 1, 2, "ghggf breakable à 60 px")
local gabc_source = "name: Test;\n%%\n(g) A (ghggf) Test (::)"
local default_svg = ex.render_svg(gabc_source, 60, noCounts)
local breakable_svg = ex.render_svg(gabc_source, 60, opts)
assert(default_svg ~= breakable_svg, "render_svg : l'option ne change pas les coupures")
require("gabc_env").set(require("gabc_pure"))
local Engine = require("gabc_engine")
Engine.set_base_sizes(12, 18)
local engine_source = "name: Test;\n%%\n(g) A (h) B (ghghghhhghghgh) Long (::)"
local engine_svg = Engine.render(engine_source, 100, {
  unison_break_behavior = "breakable"
})
local engine_default = Engine.render(engine_source, 100)
assert(engine_svg and engine_default and engine_svg ~= engine_default, "gabc_engine : option non transmise")
score, ctxt = one_syllable("ghghghghghgh")
local before = 0
for k = 1, #score.notations - 1 do
  local _continue_0 = false
  repeat
    local prev, next = score.notations[k], score.notations[k + 1]
    before = before + #(prev.notes or { })
    local count = before
    for j = k + 1, #score.notations do
      count = count + #(score.notations[j].notes or { })
    end
    if prev.isDivider or next.isClef or next.isDivider or next.firstOfParentheses then
      _continue_0 = true
      break
    end
    local blocked = count < 10 or before < 4 or count - before < 4
    assert(CL.isUnbreakableBefore(ctxt, score, k) == blocked, "12 notes : borne " .. tostring(k) .. " (" .. tostring(before) .. "/" .. tostring(count) .. ") " .. tostring((function()
      if blocked then
        return 'doit être'
      else
        return 'ne doit pas être'
      end
    end)()) .. " bloquée")
    _continue_0 = true
  until true
  if not _continue_0 then
    break
  end
end
score, ctxt = one_syllable("g h g h g h g h g h g h")
ctxt.unbreakableSyllableNotes = 0
ctxt.unbreakableInitialNotes = 2
ctxt.unbreakableFinalNotes = 2
assert(CL.isUnbreakableBefore(ctxt, score, 1), "initial=2 : borne 1 bloquée")
assert(not CL.isUnbreakableBefore(ctxt, score, 2), "initial=2 : borne 2 libre")
local f = assert(io.open("test/fixtures/ad-te-levavi.gabc", "rb"))
local source = f:read("*a")
f:close()
require("ffi/loadlib")
local Font = require("gabc_font")
local real = Font.load()
local _list_3 = {
  nil,
  real
}
for _index_0 = 1, #_list_3 do
  local font = _list_3[_index_0]
  local label
  if font then
    label = "Ad te levavi (police réelle)"
  else
    label = "Ad te levavi"
  end
  score = layout(source, KOBO_WIDTH, { }, font)
  assert(#score.lines > 3, tostring(label) .. " : une seule ligne ?")
  assert_no_pressus_cut(score, label)
  assert_no_count_cut(score, label)
  assert_line_geometry(score, label)
end
return print("line_break_spec : ok")
