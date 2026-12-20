package.loaded["gettext"] = function(s)
  return s
end
local Engine = require("gabc_engine")
local Exsurge = require("exsurge")
local ROOT = "."
local here = debug.getinfo(1, "S").source
if here:sub(1, 1) == "@" then
  here = here:sub(2)
end
local found = here:match("^(.*)/test/[^/]+$")
if found then
  ROOT = found
end
local read
read = function(path)
  local f = assert(io.open(path, "r"))
  local text = f:read("*a")
  f:close()
  return text
end
local read_svg
read_svg = function(name)
  return read(ROOT .. "/test/reference/" .. name .. ".svg")
end
local stub
stub = function(name, value)
  package.loaded[name] = value
end
local assert_no_cut
assert_no_cut = function(bounds, lines, label)
  for i, b in ipairs(bounds) do
    assert(b[2] > b[1], tostring(label) .. ": page " .. tostring(i) .. " vide")
  end
  local prev = 0
  for i, b in ipairs(bounds) do
    assert(b[1] == prev, tostring(label) .. ": page " .. tostring(i) .. " ne commence pas où la précédente finit")
    prev = b[2]
  end
  for _index_0 = 1, #bounds do
    local b = bounds[_index_0]
    for _index_1 = 1, #lines do
      local line = lines[_index_1]
      assert(not (b[1] > line.top + 0.001 and b[1] < line.bottom - 0.001), tostring(label) .. ": frontière " .. tostring(b[1]) .. " dans la ligne " .. tostring(line.top) .. ".." .. tostring(line.bottom))
    end
  end
end
local svg = read_svg("fixture-ad-te-domine-verse-1")
local w, h = Engine.parse_size(svg)
assert(w == 400 and h > 700, "dimensions SVG inattendues: " .. tostring(w) .. "x" .. tostring(h))
local ys = Engine.line_positions(svg)
assert(#ys > 0, "aucune ligne de chant dans la référence")
local bounds = Engine.page_bounds(svg, 800, 1100, 60)
assert(#bounds >= 2, "attendu au moins 2 pages, obtenu " .. tostring(#bounds))
local capacity = 1040 / (800 / w)
local prev = 0
for i, b in ipairs(bounds) do
  assert(b[1] == prev, "page " .. tostring(i) .. " ne commence pas où la précédente finit")
  assert(b[2] > b[1], "page " .. tostring(i) .. " vide")
  assert(b[2] - b[1] <= capacity + 0.001, "page " .. tostring(i) .. " trop haute: " .. tostring(b[2] - b[1]) .. " > " .. tostring(capacity))
  for _index_0 = 1, #ys do
    local y = ys[_index_0]
    assert(math.abs(b[1] - y) > 8 or b[1] == 0, "frontière sur la ligne de chant " .. tostring(y))
  end
  prev = b[2]
end
assert(prev == h, "la dernière page ne couvre pas la fin du SVG")
local piece = Engine.svg_for_page(svg, bounds[1][1], bounds[1][2])
assert((piece:find('height="' .. bounds[1][2] .. '"', 1, true)), "hauteur de page non réécrite")
assert((piece:find('viewBox="0 0 400 ' .. bounds[1][2] .. '"', 1, true)), "viewBox non réécrit")
assert((piece:match("<defs")), "defs perdus")
assert(#Engine.line_positions(piece) == #ys, "contenu des lignes altéré")
local lines = {
  {
    top = 0,
    bottom = 100
  },
  {
    top = 115,
    bottom = 200
  },
  {
    top = 215,
    bottom = 300
  }
}
local b2 = Engine.line_page_bounds(lines, 300, 180)
local close_enough = #b2 == 3 and b2[1][1] == 0 and b2[1][2] == 115 and b2[2][1] == 115 and b2[2][2] == 215 and b2[3][1] == 215 and b2[3][2] == 300
assert(close_enough, "découpe entre lignes incorrecte")
assert_no_cut(b2, lines, "capacité 180")
local b3 = Engine.line_page_bounds(lines, 300, 90)
assert(#b3 == 3, "attendu 3 pages (une ligne débordante chacune), obtenu " .. tostring(#b3))
assert_no_cut(b3, lines, "capacité 90")
local plain = '<svg xmlns="http://www.w3.org/2000/svg" width="400" height="1000" ' .. 'viewBox="0 0 400 1000"><g><g class="Titles"></g></g></svg>'
local b4 = Engine.page_bounds(plain, 400, 400, 0)
assert(#b4 == 3, "attendu 3 pages sans lignes, obtenu " .. tostring(#b4))
assert(((b4[1][1] == 0 and b4[1][2] == 400 and b4[2][2] == 800 and b4[3][2] == 1000)), "découpe de repli incorrecte")
local source = read(ROOT .. "/test/corpus/fixture-ad-te-domine-verse-1.gabc")
local got, got_lines = Exsurge.render_svg(source, 400, {
  unisonBreakBehavior = "breakable",
  unbreakableSyllableNotes = 0,
  unbreakableInitialNotes = 0,
  unbreakableFinalNotes = 0,
  avoidFinalWidow = false,
  greedyStretchLimit = false,
  asteriskProperties = { },
  rubric_italics = false
})
assert(got == svg, "le moteur ne renvoie pas le SVG de référence")
assert(#got_lines == #ys, "attendu " .. tostring(#ys) .. " bornes de ligne, obtenu " .. tostring(#got_lines))
local prev_top = -math.huge
for _index_0 = 1, #got_lines do
  local line = got_lines[_index_0]
  assert(line.top >= prev_top, "bornes de ligne non ordonnées")
  assert(line.bottom > line.top, "borne de ligne vide")
  prev_top = line.top
end
local wide, wide_lines = Exsurge.render_svg(source, 800, {
  staff_interval = 10,
  note_scale = 1,
  text_size = 20,
  text_scale = 1
})
local w2, h2 = Engine.parse_size(wide)
assert(w2 > 400 and #wide_lines >= 3, "SVG large inattendu: " .. tostring(w2) .. "x" .. tostring(h2) .. ", " .. tostring(#wide_lines) .. " lignes")
local scale = 800 / w2
local cap = (1100 - 60) / scale
local b5 = Engine.line_page_bounds(wide_lines, h2, cap)
assert(#b5 >= 1 and b5[#b5][2] == h2, "pagination incomplète du SVG large")
assert_no_cut(b5, wide_lines, "SVG large")
local extra = read(ROOT .. "/test/extra.gabc")
local extra_svg, extra_lines = Exsurge.render_svg(extra, 400)
assert((type(extra_svg) == "string" and extra_svg:match("^<svg")), "SVG hors corpus absent")
assert((extra_svg:match('class="chantLine"')), "aucune ligne de chant hors corpus")
assert(#extra_lines >= 1, "bornes de ligne absentes hors corpus")
local invalid = read(ROOT .. "/test/invalid.gabc")
local invalid_lines, render_err
svg, invalid_lines, render_err = Engine.render(invalid, 400)
assert(svg == nil, "un GABC invalide ne doit pas être gravé")
assert(render_err == "GABC invalide : aucune note dans le GABC", "message de refus inattendu: " .. tostring(render_err))
local message = Engine.readable_error(render_err)
assert((message:match("^GABC invalide")), "message invalide peu lisible: " .. tostring(message))
assert((not message:match("%.lua:%d+:")), "chemin interne resté dans le message: " .. tostring(message))
local nabc_source = read(ROOT .. "/test/corpus/nabc-only.gabc")
local nabc_svg, nabc_lines = Exsurge.render_svg(nabc_source, 400, {
  nabcFont = "gregall"
})
assert((type(nabc_svg) == "string" and nabc_svg:match("^<svg")), "SVG NABC absent")
assert((nabc_svg:find('class="nabc', 1, true)), "aucun NABC dans le SVG")
assert((not nabc_svg:find("nabcError", 1, true)), "NABC rendu en erreur")
assert((#nabc_lines >= 1), "bornes de ligne absentes pour le NABC")
local ok, plain_svg = pcall(Exsurge.render_svg, nabc_source, 400)
assert((ok and type(plain_svg) == "string"), "NABC sans police doit rester rendable")
local styled = '<svg><style>svg.Exsurge .lyric{fill:#000;font-family:serif;' .. 'font-size:24.3px;font-kerning:normal}svg.Exsurge .title{fill:#000;' .. 'font-family:serif;font-size:40.5px}</style>' .. '<text class="lyric" x="0" style="">AL</text>' .. '<text class="title" x="0">T</text>' .. '<text class="lyric" x="0" font-size="10">déjà</text></svg>'
local inlined = Engine.inline_text_styles(styled, "serif")
assert((inlined:find('<text class="lyric" x="0" style="" font-family="serif" font-size="24.3">', 1, true)), "taille du lyrique non recopiée")
assert((inlined:find('<text class="title" x="0" font-family="serif" font-size="40.5">', 1, true)), "taille du titre non recopiée")
assert((inlined:find('<text class="lyric" x="0" font-size="10">', 1, true)), "une taille explicite a été écrasée")
plain = read(ROOT .. "/test/corpus/no-drop-cap.gabc")
local headed
headed = function(value)
  return ("initial-style: " .. tostring(value) .. ";\n%%\n") .. plain
end
local opts_for
opts_for = function(source)
  local n = Engine.initial_style(source)
  return {
    useDropCap = n ~= 0,
    dropCapLines = n
  }
end
local none = headed(0)
assert((Engine.initial_style(plain) == 1 and Engine.initial_style(none) == 0 and Engine.initial_style(headed(1)) == 1 and Engine.initial_style(headed(2)) == 2 and Engine.initial_style(headed(9)) == 9), "initial_style: en-tête 0/1/2/9 et absence")
assert((Engine.initial_style("%%\ninitial-style: 0;\n" .. plain) == 1), "initial_style: le corps après %% ne doit pas être lu")
local svg_default = Exsurge.render_svg(plain, 400, opts_for(plain))
local svg_none = Exsurge.render_svg(none, 400, opts_for(none))
assert((svg_default:find('class="dropCap"', 1, true) and not svg_none:find('class="dropCap"', 1, true)), "lettrine : présente par défaut, absente avec initial-style: 0")
local values = { }
_G.G_reader_settings = {
  readSetting = function(_, key)
    return values[key]
  end,
  saveSetting = function(_, key, value)
    values[key] = value
  end,
  flush = function() end
}
local _list_0 = {
  "ffi/blitbuffer",
  "ui/widget/buttontable",
  "ui/widget/container/centercontainer",
  "device",
  "ui/font",
  "ui/widget/container/framecontainer",
  "ui/geometry",
  "ui/gesturerange",
  "ui/widget/horizontalgroup",
  "ui/widget/container/movablecontainer",
  "ui/widget/numberpickerwidget",
  "ui/size",
  "ui/widget/textwidget",
  "ui/widget/titlebar",
  "ui/uimanager",
  "ui/widget/verticalgroup",
  "ui/widget/container/widgetcontainer"
}
for _index_0 = 1, #_list_0 do
  local name = _list_0[_index_0]
  stub(name, {
    screen = { }
  })
end
local dialog_class = nil
stub("ui/widget/focusmanager", {
  extend = function(fields)
    local cls = nil
    cls = {
      new = function(_, opts)
        return setmetatable(opts, {
          __index = cls
        })
      end
    }
    dialog_class = cls
    return cls
  end
})
stub("ui/uimanager", {
  show = function() end
})
package.loaded["gabc_settings"] = nil
local RealSettings = require("gabc_settings")
assert(RealSettings.NABC_KEY == "gabc_nabc_scale", "clé NABC inattendue")
assert(RealSettings.min_for(RealSettings.NOTE_KEY) == 10 and RealSettings.max_for(RealSettings.NOTE_KEY) == 400 and RealSettings.min_for(RealSettings.TEXT_KEY) == 10 and RealSettings.max_for(RealSettings.TEXT_KEY) == 300 and RealSettings.min_for(RealSettings.NABC_KEY) == 50 and RealSettings.max_for(RealSettings.NABC_KEY) == 200, "bornes des trois tailles inattendues")
assert(RealSettings.get_note() == 100 and RealSettings.get_text() == 100 and RealSettings.get_nabc() == 100, "tailles par défaut != 100 %")
local built = nil
dialog_class.build = function(_, values)
  built = values
end
local applied = nil
local dialog = RealSettings.show_dialog(function(note, text, nabc)
  applied = {
    note,
    text,
    nabc
  }
end)
assert(dialog.title_text == "Sizes" and #dialog.fields == 3 and dialog.fields[1].key == RealSettings.NOTE_KEY and dialog.fields[2].key == RealSettings.TEXT_KEY and dialog.fields[3].key == RealSettings.NABC_KEY, "dialogue « Sizes » mal configuré")
assert(dialog.fields[1].text == "Notes" and dialog.fields[2].text == "Text" and dialog.fields[3].text == "NABC", "libellés des trois curseurs inattendus")
assert(#dialog.values == 3 and dialog.values[1] == 100 and dialog.values[2] == 100 and dialog.values[3] == 100, "les trois valeurs courantes doivent être transmises au dialogue")
assert(dialog.fields[1].min == 10 and dialog.fields[1].max == 400 and dialog.fields[2].min == 10 and dialog.fields[2].max == 300 and dialog.fields[3].min == 50 and dialog.fields[3].max == 200 and dialog.fields[3].step == RealSettings.NABC_STEP and dialog.fields[3].step ~= RealSettings.STEP and dialog.unit == "%", "bornes ou pas des curseurs incorrects")
dialog:reset_values()
assert(built and #built == 3 and built[1] == 100 and built[2] == 100 and built[3] == 100, "Reset ne remet pas les trois tailles à 100 %")
dialog.widgets = {
  {
    getValue = function()
      return 120
    end
  },
  {
    getValue = function()
      return 90
    end
  },
  {
    getValue = function()
      return 150
    end
  }
}
dialog:apply()
assert(RealSettings.get_note() == 120 and RealSettings.get_text() == 90 and RealSettings.get_nabc() == 150 and applied and applied[1] == 120 and applied[2] == 90 and applied[3] == 150, "Apply n'a pas enregistré puis transmis 120/90/150")
assert(built[1] == 120 and built[2] == 90 and built[3] == 150, "Apply doit conserver le dialogue ouvert")
local rotated = 0
local rotate_dialog = RealSettings.show_dialog(nil, nil, {
  on_rotate = function()
    rotated = rotated + 1
  end
})
rotate_dialog.widgets = dialog.widgets
rotate_dialog:rotate()
assert(rotated == 1 and built[3] == 150, "bouton Rotate 90° perdu")
assert(RealSettings.save(RealSettings.NOTE_KEY, 999) == 400 and RealSettings.save(RealSettings.TEXT_KEY, 1) == 10 and RealSettings.save(RealSettings.NABC_KEY, 999) == 200 and RealSettings.save(RealSettings.NABC_KEY, 1) == 50, "bornes des trois tailles non appliquées")
local _list_1 = {
  RealSettings.NOTE_KEY,
  RealSettings.TEXT_KEY,
  RealSettings.NABC_KEY
}
for _index_0 = 1, #_list_1 do
  local key = _list_1[_index_0]
  RealSettings.save(key, 100)
end
local shown = 0
stub("ffi/blitbuffer", { })
stub("device", {
  screen = {
    getSize = function()
      return {
        w = 800,
        h = 1100
      }
    end,
    getWidth = function()
      return 800
    end,
    getHeight = function()
      return 1100
    end,
    scaleBySize = function(n)
      return n
    end,
    getRotationMode = function()
      return 0
    end
  },
  hasKaleidoWfm = function()
    return false
  end,
  hasKeys = function()
    return false
  end,
  isTouchDevice = function()
    return false
  end
})
stub("ui/font", {
  getFace = function()
    return {
      size = 12
    }
  end
})
stub("ui/geometry", {
  new = function(d)
    return d
  end
})
stub("ui/gesturerange", {
  new = function()
    return { }
  end
})
stub("ui/widget/infomessage", { })
stub("ui/widget/container/inputcontainer", {
  extend = function(fields)
    return fields
  end
})
stub("ui/widget/container/centercontainer", {
  new = function(d)
    return d
  end
})
stub("ui/widget/touchmenu", {
  new = function(cls, d)
    return d
  end
})
stub("ui/rendertext", {
  sizeUtf8Text = function()
    return {
      x = 20
    }, {
      renderUtf8Text = function() end
    }
  end
})
stub("ui/uimanager", {
  setDirty = function() end,
  close = function() end,
  show = function()
    shown = shown + 1
  end
})
local zones = {
  DTAP_ZONE_MENU = {
    x = 0,
    y = 0,
    w = 1,
    h = 0.1
  },
  DTAP_ZONE_MENU_EXT = {
    x = 0.25,
    y = 0,
    w = 0.5,
    h = 0.2
  }
}
_G.G_defaults = {
  readSetting = function(_, key)
    return zones[key]
  end
}
values = {
  gabc_note_scale = 100,
  gabc_text_scale = 100,
  gabc_nabc_scale = 100
}
local settings_stub = {
  NOTE_KEY = "gabc_note_scale",
  TEXT_KEY = "gabc_text_scale",
  NABC_KEY = "gabc_nabc_scale",
  get = function(key)
    return values[key]
  end,
  get_footer_visible = function()
    return true
  end,
  save_footer_visible = function(visible)
    values.gabc_footer_visible = visible
  end,
  get_orthography_1962 = function()
    return false
  end,
  get_bar_break_preference = function()
    return 1
  end,
  get_dropcap_lines = function()
    return nil
  end,
  get_dropcap_image = function()
    return nil
  end,
  staff_line_color = function()
    return "#ff0000"
  end,
  show_dialog = function(on_apply)
    values.gabc_note_scale = 120
    values.gabc_text_scale = 90
    values.gabc_nabc_scale = 150
    if on_apply then
      on_apply(120, 90, 150)
    end
    return {
      value = 150
    }
  end
}
settings_stub.menu_items = function(on_change, rotate_ctx)
  return {
    {
      text = "Sizes…",
      callback = function()
        return settings_stub.show_dialog((function()
          if on_change then
            return on_change("layout")
          end
        end))
      end
    },
    {
      text = "Reset sizes",
      callback = function()
        if on_change then
          return on_change("layout")
        end
      end
    },
    {
      text = "Rotate 90°",
      callback = function()
        if rotate_ctx and rotate_ctx.on_rotate then
          return rotate_ctx.on_rotate()
        end
      end
    },
    {
      text = "Show position bar",
      checked_func = function()
        return true, {
          callback = function()
            if on_change then
              return on_change("visual")
            end
          end
        }
      end
    }
  }
end
stub("gabc_settings", settings_stub)
stub("gettext", function(s)
  return s
end)
local Viewer = require("gabc_viewer")
local viewer = Viewer
viewer.w = 800
viewer.h = 1100
viewer.pages = 2
viewer.footer_visible = false
viewer.error = nil
viewer.top_menu = nil
viewer.top_menu_container = nil
viewer.menu_zones = viewer:read_menu_zones()
viewer.parent_ui = {
  menu = {
    tab_item_table = {
      {
        id = "main",
        text = "Main"
      }
    }
  }
}
local closed = 0
local reopened = 0
local turned = 0
viewer.onClose = function()
  closed = closed + 1
end
viewer.turn = function(_, delta)
  turned = turned + delta
  return true
end
viewer.reopen = function()
  reopened = reopened + 1
  return Engine.set_sizes((viewer.note_scale or 100) / 100, (viewer.text_scale or 100) / 100, (viewer.nabc_scale or 100) / 100)
end
assert(viewer.menu_zones[1] == zones.DTAP_ZONE_MENU and viewer.menu_zones[2] == zones.DTAP_ZONE_MENU_EXT, "les zones de menu doivent venir de G_defaults")
assert(viewer:in_menu_zone(400, 180) and not viewer:in_menu_zone(30, 180) and not viewer:in_menu_zone(400, 300), "la zone étendue centrale doit descendre sous la bande du haut")
viewer:onTap(nil, {
  pos = {
    x = 400,
    y = 20
  }
})
local tabs = viewer.top_menu and viewer.top_menu.tab_item_table or { }
assert(shown == 1 and closed == 0 and #tabs == 3 and tabs[1].icon == "appbar.settings" and tabs[2].icon == "appbar.filebrowser" and tabs[3].id == "main", "tap en haut doit ouvrir le menu à 3 onglets, pas fermer (shown=" .. tostring(shown) .. ", closed=" .. tostring(closed) .. ", tabs=" .. tostring(#tabs) .. ")")
viewer.top_menu = nil
viewer.top_menu_container = nil
viewer:onTap(nil, {
  pos = {
    x = 400,
    y = 180
  }
})
assert(shown == 2 and turned == 0, "tap dans l'extension du menu doit ouvrir le menu")
viewer.top_menu = nil
viewer.top_menu_container = nil
viewer:onTap(nil, {
  pos = {
    x = 30,
    y = 180
  }
})
assert(shown == 2 and turned == -1, "tap hors des zones de menu doit tourner la page")
viewer:onSwipe(nil, {
  direction = "south",
  start_pos = {
    x = 400,
    y = 180
  }
})
assert(shown == 3, "swipe vers le bas depuis la zone étendue doit ouvrir le menu")
viewer.top_menu = nil
viewer.top_menu_container = nil
viewer.error = "GABC invalide"
viewer:onTap(nil, {
  pos = {
    x = 400,
    y = 20
  }
})
assert(shown == 4 and closed == 0 and reopened == 0 and viewer.top_menu ~= nil, "tap en haut en erreur doit ouvrir le menu (shown=" .. tostring(shown) .. ", closed=" .. tostring(closed) .. ", reopened=" .. tostring(reopened) .. ")")
viewer:onTap(nil, {
  pos = {
    x = 400,
    y = 500
  }
})
assert(reopened == 1 and shown == 4 and closed == 0, "tap au milieu en erreur doit relancer (closed=" .. tostring(closed) .. ", reopened=" .. tostring(reopened) .. ")")
local offertoire = read(ROOT .. "/test/offertoire-ad-te-domine.gabc")
local prefix = "nabc-lines: 1;\n"
local fixed, added = Engine.with_nabc_header(offertoire)
assert(added and fixed == prefix .. offertoire, "en-tête NABC non ajouté")
local nabc_corpus = read(ROOT .. "/test/corpus/nabc-only.gabc")
assert(((Engine.with_nabc_header(nabc_corpus)) == nabc_corpus), "en-tête NABC existant modifié")
assert(((Engine.with_nabc_header(plain)) == plain), "GABC sans NABC modifié")
local naive = Exsurge.render_svg(offertoire, 400)
local with_nabc = Exsurge.render_svg(fixed, 400, {
  nabcFont = "gregall"
})
assert((with_nabc ~= naive and with_nabc:find('class="nabc', 1, true)), "le NABC n'est pas dessiné après ajout de l'en-tête")
assert(Viewer.get_settings_icon == nil and Viewer.icon_dimen == nil and Viewer.in_icon_zone == nil and Viewer.show_size_dialog == nil, "l'icône de réglages, sa zone de tap et son dialogue privé doivent avoir disparu")
local gabc_entries
do
  local _accum_0 = { }
  local _len_0 = 1
  local _list_2 = tabs[1]
  for _index_0 = 1, #_list_2 do
    local entry = _list_2[_index_0]
    if entry.text then
      _accum_0[_len_0] = entry
      _len_0 = _len_0 + 1
    end
  end
  gabc_entries = _accum_0
end
local _list_2 = {
  "Sizes…",
  "Reset sizes",
  "Rotate 90°",
  "Show position bar"
}
for _index_0 = 1, #_list_2 do
  local text = _list_2[_index_0]
  do
    local _accum_0 = { }
    local _len_0 = 1
    for _index_1 = 1, #gabc_entries do
      local entry = gabc_entries[_index_1]
      if entry.text == text then
        _accum_0[_len_0] = entry
        _len_0 = _len_0 + 1
      end
    end
    found = _accum_0
  end
  assert(#found == 1, "réglage absent de l'onglet GABC: " .. tostring(text))
end
local old_entry = false
for _index_0 = 1, #gabc_entries do
  local entry = gabc_entries[_index_0]
  if entry.text:find("NABC neume size", 1, true) then
    old_entry = true
  end
end
assert(not old_entry, "l'ancienne entrée « NABC neume size… » doit avoir disparu")
local footers
do
  local _accum_0 = { }
  local _len_0 = 1
  for _index_0 = 1, #gabc_entries do
    local entry = gabc_entries[_index_0]
    if entry.text == "Show position bar" then
      _accum_0[_len_0] = entry
      _len_0 = _len_0 + 1
    end
  end
  footers = _accum_0
end
assert(footers[1].checked_func, "Show position bar doit être une case à cocher")
Engine.set_sizes(1, 1, 1)
local sizes_entries
do
  local _accum_0 = { }
  local _len_0 = 1
  for _index_0 = 1, #gabc_entries do
    local entry = gabc_entries[_index_0]
    if entry.text == "Sizes…" then
      _accum_0[_len_0] = entry
      _len_0 = _len_0 + 1
    end
  end
  sizes_entries = _accum_0
end
sizes_entries[1].callback()
assert(viewer.note_scale == 120 and viewer.text_scale == 90 and viewer.nabc_scale == 150 and Engine.note_scale == 1.2 and Engine.text_scale == 0.9 and Engine.nabc_scale == 1.5, "120/90/150 doit donner 1.2/0.9/1.5 dans Gabc_engine, obtenu " .. tostring(Engine.note_scale) .. "/" .. tostring(Engine.text_scale) .. "/" .. tostring(Engine.nabc_scale))
rotated = 0
viewer.rotate_view = function()
  rotated = rotated + 1
end
local rotation_entries
do
  local _accum_0 = { }
  local _len_0 = 1
  for _index_0 = 1, #gabc_entries do
    local entry = gabc_entries[_index_0]
    if entry.text == "Rotate 90°" then
      _accum_0[_len_0] = entry
      _len_0 = _len_0 + 1
    end
  end
  rotation_entries = _accum_0
end
rotation_entries[1].callback()
assert(rotated == 1, "l'entrée Rotate 90° doit agir sur le visualiseur ouvert")
local reference = read_svg("offertoire-ad-te-domine-nabc")
local oracle = Exsurge.render_svg(offertoire, 400, {
  nabcFont = "gregall",
  nabc_scale = 1,
  unisonBreakBehavior = "breakable",
  unbreakableSyllableNotes = 0,
  unbreakableInitialNotes = 0,
  unbreakableFinalNotes = 0,
  avoidFinalWidow = false,
  greedyStretchLimit = false,
  asteriskProperties = { },
  rubric_italics = false
})
assert(oracle == reference, "nabc_scale 1 ne reproduit pas le SVG de référence")
local svg_100 = Exsurge.render_svg(fixed, 400, {
  nabcFont = "gregall",
  nabc_scale = 1
})
local svg_150 = Exsurge.render_svg(fixed, 400, {
  nabcFont = "gregall",
  nabc_scale = 1.5
})
assert(svg_150 ~= svg_100 and svg_150:find('class="nabc', 1, true), "nabc_scale 1.5 ne change pas le SVG du NABC")
stub("gabc_font", {
  load = function()
    return {
      family = "Fake",
      dictionary = {
        Regular = Exsurge.fakeFont
      }
    }
  end,
  BASE_STAFF_INTERVAL = 12,
  BASE_TEXT_SIZE = 18
})
Engine.set_base_sizes(12, 18)
local _list_3 = {
  "nabc-stgall-18196.gabc",
  "nabc-laon-18198.gabc"
}
for _index_0 = 1, #_list_3 do
  local name = _list_3[_index_0]
  source = read(ROOT .. "/test/corpus/" .. name)
  local got_err
  got, got_lines, got_err = Engine.render(source, 600)
  assert(got and not got_err, tostring(name) .. ": rendu impossible: " .. tostring(got_err))
  assert(not got:find(">ERR<", 1, true), tostring(name) .. ": neumes non dessinés (ERR)")
  assert(got:find('class="nabc', 1, true), tostring(name) .. ": NABC absent du SVG")
  assert(got_lines and #got_lines >= 1, tostring(name) .. ": bornes de ligne absentes")
end
return print("viewer_spec: OK")
