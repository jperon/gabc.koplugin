-- Pagination du visualiseur : bornes des ChantLine fournies par le moteur,
-- repli par groupes SVG, mesure réelle et messages d'erreur.

-- Gettext factice identité : les messages du moteur sont comparés tels quels.
package.loaded["gettext"] = (s) -> s

Engine = require "gabc_engine"
Exsurge = require "exsurge"

ROOT = "."
here = debug.getinfo(1, "S").source
here = here\sub 2 if here\sub(1, 1) == "@"
found = here\match "^(.*)/test/[^/]+$"
ROOT = found if found

read = (path) ->
  f = assert io.open path, "r"
  text = f\read "*a"
  f\close!
  text

read_svg = (name) -> read ROOT .. "/test/reference/" .. name .. ".svg"

stub = (name, value) -> package.loaded[name] = value

-- (0) Aucune frontière ne tombe à l'intérieur d'une ligne.
assert_no_cut = (bounds, lines, label) ->
  for i, b in ipairs bounds
    assert b[2] > b[1], "#{label}: page #{i} vide"
  prev = 0
  for i, b in ipairs bounds
    assert b[1] == prev, "#{label}: page #{i} ne commence pas où la précédente finit"
    prev = b[2]
  for b in *bounds
    for line in *lines
      assert not (b[1] > line.top + 0.001 and b[1] < line.bottom - 0.001),
        "#{label}: frontière #{b[1]} dans la ligne #{line.top}..#{line.bottom}"

-- (1) Repli par groupes SVG : frontières au milieu des lignes, pages étanches.
svg = read_svg "fixture-ad-te-domine-verse-1"
w, h = Engine.parse_size svg
assert w == 400 and h > 700, "dimensions SVG inattendues: #{w}x#{h}"
ys = Engine.line_positions svg
assert #ys > 0, "aucune ligne de chant dans la référence"
bounds = Engine.page_bounds svg, 800, 1100, 60
assert #bounds >= 2, "attendu au moins 2 pages, obtenu #{#bounds}"
capacity = 1040 / (800 / w)
prev = 0
for i, b in ipairs bounds
  assert b[1] == prev, "page #{i} ne commence pas où la précédente finit"
  assert b[2] > b[1], "page #{i} vide"
  assert b[2] - b[1] <= capacity + 0.001,
    "page #{i} trop haute: #{b[2] - b[1]} > #{capacity}"
  for y in *ys
    assert math.abs(b[1] - y) > 8 or b[1] == 0,
      "frontière sur la ligne de chant #{y}"
  prev = b[2]
assert prev == h, "la dernière page ne couvre pas la fin du SVG"
piece = Engine.svg_for_page svg, bounds[1][1], bounds[1][2]
assert (piece\find('height="' .. bounds[1][2] .. '"', 1, true)),
  "hauteur de page non réécrite"
assert (piece\find('viewBox="0 0 400 ' .. bounds[1][2] .. '"', 1, true)),
  "viewBox non réécrit"
assert (piece\match "<defs"), "defs perdus"
assert #Engine.line_positions(piece) == #ys, "contenu des lignes altéré"

-- (2) Découpe par les bornes du moteur : une ligne n'est jamais tranchée,
--     même quand la capacité tombe au milieu d'une portée.
lines = {
  { top: 0, bottom: 100 }
  { top: 115, bottom: 200 }
  { top: 215, bottom: 300 }
}
b2 = Engine.line_page_bounds lines, 300, 180
close_enough = #b2 == 3 and b2[1][1] == 0 and b2[1][2] == 115 and b2[2][1] == 115 and
  b2[2][2] == 215 and b2[3][1] == 215 and b2[3][2] == 300
assert close_enough, "découpe entre lignes incorrecte"
assert_no_cut b2, lines, "capacité 180"
-- Capacité plus petite qu'une ligne : la ligne déborde seule, sans être coupée.
b3 = Engine.line_page_bounds lines, 300, 90
assert #b3 == 3, "attendu 3 pages (une ligne débordante chacune), obtenu #{#b3}"
assert_no_cut b3, lines, "capacité 90"
-- Sans ligne, repli à la hauteur d'écran (aucune page ne dépasse).
plain = '<svg xmlns="http://www.w3.org/2000/svg" width="400" height="1000" ' ..
  'viewBox="0 0 400 1000"><g><g class="Titles"></g></g></svg>'
b4 = Engine.page_bounds plain, 400, 400, 0
assert #b4 == 3, "attendu 3 pages sans lignes, obtenu #{#b4}"
assert ((b4[1][1] == 0 and b4[1][2] == 400 and b4[2][2] == 800 and b4[3][2] == 1000)),
  "découpe de repli incorrecte"

-- (3) Le vrai moteur reproduit l'oracle à police factice (400 px). Le corpus
-- est l'oracle d'exsurge 40a2f01 : les règles de coupure de syllabe ajoutées
-- par ce port (test/line_break_spec) sont épinglées à l'ancien comportement.
source = read ROOT .. "/test/corpus/fixture-ad-te-domine-verse-1.gabc"
got, got_lines = Exsurge.render_svg source, 400,
  unisonBreakBehavior: "breakable"
  unbreakableSyllableNotes: 0, unbreakableInitialNotes: 0, unbreakableFinalNotes: 0
  -- Extensions du port activées par défaut : l'oracle garde le rendu amont.
  avoidFinalWidow: false, greedyStretchLimit: false, asteriskProperties: {}
  rubric_italics: false
assert got == svg, "le moteur ne renvoie pas le SVG de référence"
assert #got_lines == #ys,
  "attendu #{#ys} bornes de ligne, obtenu #{#got_lines}"
prev_top = -math.huge
for line in *got_lines
  assert line.top >= prev_top, "bornes de ligne non ordonnées"
  assert line.bottom > line.top, "borne de ligne vide"
  prev_top = line.top

-- (4) Mise en page à la largeur réelle : les tailles transmises changent le
--     SVG, et la pagination par bornes ne coupe aucune ligne.
wide, wide_lines = Exsurge.render_svg source, 800,
  staff_interval: 10, note_scale: 1, text_size: 20, text_scale: 1
w2, h2 = Engine.parse_size wide
assert w2 > 400 and #wide_lines >= 3, "SVG large inattendu: #{w2}x#{h2}, #{#wide_lines} lignes"
scale = 800 / w2
cap = (1100 - 60) / scale
b5 = Engine.line_page_bounds wide_lines, h2, cap
assert #b5 >= 1 and b5[#b5][2] == h2, "pagination incomplète du SVG large"
assert_no_cut b5, wide_lines, "SVG large"

-- (5) Un fichier hors corpus s'ouvre désormais (plus de shim).
extra = read ROOT .. "/test/extra.gabc"
extra_svg, extra_lines = Exsurge.render_svg extra, 400
assert (type(extra_svg) == "string" and extra_svg\match "^<svg"), "SVG hors corpus absent"
assert (extra_svg\match 'class="chantLine"'), "aucune ligne de chant hors corpus"
assert #extra_lines >= 1, "bornes de ligne absentes hors corpus"

-- (6) GABC invalide : refusé par le chemin du plugin (render appelle
--     has_note_group), message lisible et traduit, sans trace interne.
invalid = read ROOT .. "/test/invalid.gabc"
svg, invalid_lines, render_err = Engine.render invalid, 400
assert svg == nil, "un GABC invalide ne doit pas être gravé"
assert render_err == "GABC invalide : aucune note dans le GABC",
  "message de refus inattendu: #{render_err}"
message = Engine.readable_error render_err
assert (message\match "^GABC invalide"), "message invalide peu lisible: #{message}"
assert (not message\match "%.lua:%d+:"), "chemin interne resté dans le message: #{message}"

-- (7) NABC : le moteur le rend avec sa police, sans erreur ni ERR.
nabc_source = read ROOT .. "/test/corpus/nabc-only.gabc"
nabc_svg, nabc_lines = Exsurge.render_svg nabc_source, 400, nabcFont: "gregall"
assert (type(nabc_svg) == "string" and nabc_svg\match "^<svg"), "SVG NABC absent"
assert (nabc_svg\find('class="nabc', 1, true)), "aucun NABC dans le SVG"
assert (not nabc_svg\find("nabcError", 1, true)), "NABC rendu en erreur"
assert (#nabc_lines >= 1), "bornes de ligne absentes pour le NABC"
-- un GABC à NABC sans police se rend quand même (sans NABC), sans planter
ok, plain_svg = pcall Exsurge.render_svg, nabc_source, 400
assert (ok and type(plain_svg) == "string"), "NABC sans police doit rester rendable"

-- (8) MuPDF ignore la feuille <style> : la taille et la famille de chaque
--     classe sont recopiées en attributs sur les <text> (sinon syllabes
--     minuscules et positions mesurées fausses).
styled = '<svg><style>svg.Exsurge .lyric{fill:#000;font-family:serif;' ..
  'font-size:24.3px;font-kerning:normal}svg.Exsurge .title{fill:#000;' ..
  'font-family:serif;font-size:40.5px}</style>' ..
  '<text class="lyric" x="0" style="">AL</text>' ..
  '<text class="title" x="0">T</text>' ..
  '<text class="lyric" x="0" font-size="10">déjà</text></svg>'
inlined = Engine.inline_text_styles styled, "serif"
assert (inlined\find(
  '<text class="lyric" x="0" style="" font-family="serif" font-size="24.3">',
  1, true)), "taille du lyrique non recopiée"
assert (inlined\find(
  '<text class="title" x="0" font-family="serif" font-size="40.5">', 1, true)),
  "taille du titre non recopiée"
assert (inlined\find('<text class="lyric" x="0" font-size="10">', 1, true)),
  "une taille explicite a été écrasée"

-- (9) Lettrine selon initial-style de l'en-tête GABC : 0 = aucune, 1 =
--     défaut (en-tête absent), N = N lignes (extension du moteur au-delà de 2).
--     Ce qui suit %% est le corps : un initial-style là-bas est ignoré.
plain = read ROOT .. "/test/corpus/no-drop-cap.gabc"
headed = (value) -> "initial-style: #{value};\n%%\n" .. plain
opts_for = (source) ->
  n = Engine.initial_style source
  { useDropCap: n != 0, dropCapLines: n }
none = headed 0
assert (Engine.initial_style(plain) == 1 and Engine.initial_style(none) == 0 and
  Engine.initial_style(headed 1) == 1 and Engine.initial_style(headed 2) == 2 and
  Engine.initial_style(headed 9) == 9),
  "initial_style: en-tête 0/1/2/9 et absence"
assert (Engine.initial_style("%%\ninitial-style: 0;\n" .. plain) == 1),
  "initial_style: le corps après %% ne doit pas être lu"
svg_default = Exsurge.render_svg plain, 400, opts_for plain
svg_none = Exsurge.render_svg none, 400, opts_for none
assert (svg_default\find('class="dropCap"', 1, true) and
  not svg_none\find('class="dropCap"', 1, true)),
  "lettrine : présente par défaut, absente avec initial-style: 0"

-- (10) Le dialogue « Sizes » pilote les trois pourcentages, chacun avec ses
--      bornes et son pas. gabc_settings est chargé pour de vrai, avec des
--      dépendances KOReader factices : ni écran ni police ne sont nécessaires.
values = {}
_G.G_reader_settings = {
  readSetting: (_, key) -> values[key]
  saveSetting: (_, key, value) -> values[key] = value
  flush: ->
}
for name in *{
  "ffi/blitbuffer", "ui/widget/buttontable", "ui/widget/container/centercontainer"
  "device", "ui/font", "ui/widget/container/framecontainer", "ui/geometry"
  "ui/gesturerange", "ui/widget/horizontalgroup"
  "ui/widget/container/movablecontainer", "ui/widget/numberpickerwidget"
  "ui/size", "ui/widget/textwidget", "ui/widget/titlebar", "ui/uimanager"
  "ui/widget/verticalgroup", "ui/widget/container/widgetcontainer"
}
  stub name, {screen: {}}
dialog_class = nil
stub "ui/widget/focusmanager", {extend: (fields) ->
  -- Pas de mise en page réelle : on observe la configuration et les callbacks.
  cls = nil  -- déclaré avant la closure pour qu'elle capture la bonne table
  cls = {new: (_, opts) -> setmetatable(opts, {__index: cls})}
  dialog_class = cls
  cls
}
stub "ui/uimanager", {show: ->}
package.loaded["gabc_settings"] = nil
RealSettings = require "gabc_settings"
assert RealSettings.NABC_KEY == "gabc_nabc_scale", "clé NABC inattendue"
assert RealSettings.min_for(RealSettings.NOTE_KEY) == 10 and
  RealSettings.max_for(RealSettings.NOTE_KEY) == 400 and
  RealSettings.min_for(RealSettings.TEXT_KEY) == 10 and
  RealSettings.max_for(RealSettings.TEXT_KEY) == 300 and
  RealSettings.min_for(RealSettings.NABC_KEY) == 50 and
  RealSettings.max_for(RealSettings.NABC_KEY) == 200,
  "bornes des trois tailles inattendues"
assert RealSettings.get_note! == 100 and RealSettings.get_text! == 100 and
  RealSettings.get_nabc! == 100, "tailles par défaut != 100 %"

-- Remplacer build permet de vérifier Reset/Apply/Rotate sans widgets KOReader.
built = nil
dialog_class.build = (_, values) -> built = values
applied = nil
dialog = RealSettings.show_dialog (note, text, nabc) -> applied = {note, text, nabc}
assert dialog.title_text == "Sizes" and #dialog.fields == 3 and
  dialog.fields[1].key == RealSettings.NOTE_KEY and
  dialog.fields[2].key == RealSettings.TEXT_KEY and
  dialog.fields[3].key == RealSettings.NABC_KEY,
  "dialogue « Sizes » mal configuré"
assert dialog.fields[1].text == "Notes" and dialog.fields[2].text == "Text" and
  dialog.fields[3].text == "NABC", "libellés des trois curseurs inattendus"
assert #dialog.values == 3 and dialog.values[1] == 100 and
  dialog.values[2] == 100 and dialog.values[3] == 100,
  "les trois valeurs courantes doivent être transmises au dialogue"
assert dialog.fields[1].min == 10 and dialog.fields[1].max == 400 and
  dialog.fields[2].min == 10 and dialog.fields[2].max == 300 and
  dialog.fields[3].min == 50 and dialog.fields[3].max == 200 and
  dialog.fields[3].step == RealSettings.NABC_STEP and
  dialog.fields[3].step ~= RealSettings.STEP and dialog.unit == "%",
  "bornes ou pas des curseurs incorrects"

dialog\reset_values!
assert built and #built == 3 and built[1] == 100 and built[2] == 100 and
  built[3] == 100, "Reset ne remet pas les trois tailles à 100 %"

dialog.widgets = {
  {getValue: -> 120}
  {getValue: -> 90}
  {getValue: -> 150}
}
dialog\apply!
assert RealSettings.get_note! == 120 and RealSettings.get_text! == 90 and
  RealSettings.get_nabc! == 150 and applied and applied[1] == 120 and
  applied[2] == 90 and applied[3] == 150,
  "Apply n'a pas enregistré puis transmis 120/90/150"
assert built[1] == 120 and built[2] == 90 and built[3] == 150,
  "Apply doit conserver le dialogue ouvert"

rotated = 0
rotate_dialog = RealSettings.show_dialog nil, nil, {on_rotate: -> rotated += 1}
rotate_dialog.widgets = dialog.widgets
rotate_dialog\rotate!
assert rotated == 1 and built[3] == 150, "bouton Rotate 90° perdu"

assert RealSettings.save(RealSettings.NOTE_KEY, 999) == 400 and
  RealSettings.save(RealSettings.TEXT_KEY, 1) == 10 and
  RealSettings.save(RealSettings.NABC_KEY, 999) == 200 and
  RealSettings.save(RealSettings.NABC_KEY, 1) == 50,
  "bornes des trois tailles non appliquées"
for key in *{RealSettings.NOTE_KEY, RealSettings.TEXT_KEY, RealSettings.NABC_KEY}
  RealSettings.save key, 100

-- (11) Les zones de menu de KOReader ouvrent le menu à onglets, y compris en
--      état d'erreur : sans touche Retour, c'est la seule issue. Ailleurs en
--      erreur, le tap relance l'ouverture. Les zones sont lues dans
--      G_defaults, proportionnelles à l'écran, pas fixes en pixels. Le
--      visualiseur est chargé avec des dépendances factices (pas d'écran).
shown = 0
stub "ffi/blitbuffer", {}
stub "device", {
  screen: {
    getSize: -> {w: 800, h: 1100}
    getWidth: -> 800
    getHeight: -> 1100
    scaleBySize: (n) -> n
    getRotationMode: -> 0
  }
  hasKaleidoWfm: -> false
  hasKeys: -> false
  isTouchDevice: -> false
}
stub "ui/font", {getFace: -> {size: 12}}
stub "ui/geometry", {new: (d) -> d}
stub "ui/gesturerange", {new: -> {}}
stub "ui/widget/infomessage", {}
stub "ui/widget/container/inputcontainer", {extend: (fields) -> fields}
stub "ui/widget/container/centercontainer", {new: (d) -> d}
stub "ui/widget/touchmenu", {new: (cls, d) -> d}
stub "ui/rendertext", {sizeUtf8Text: -> {x: 20}, renderUtf8Text: ->}
stub "ui/uimanager", {setDirty: ->, close: ->, show: -> shown += 1}
-- Zones distinctives : le visualiseur doit suivre G_defaults, pas une bande
-- fixe de 60 px. L'extension centrale descend à 220 px sur 1100.
zones = {
  DTAP_ZONE_MENU: {x: 0, y: 0, w: 1, h: 0.1}
  DTAP_ZONE_MENU_EXT: {x: 0.25, y: 0, w: 0.5, h: 0.2}
}
_G.G_defaults = {readSetting: (_, key) -> zones[key]}

-- Les réglages factices exposent les mêmes entrées de menu que gabc_settings.
values = {
  gabc_note_scale: 100
  gabc_text_scale: 100
  gabc_nabc_scale: 100
}
settings_stub = {
  NOTE_KEY: "gabc_note_scale"
  TEXT_KEY: "gabc_text_scale"
  NABC_KEY: "gabc_nabc_scale"
  get: (key) -> values[key]
  get_footer_visible: -> true
  save_footer_visible: (visible) -> values.gabc_footer_visible = visible
  get_orthography_1962: -> false
  get_bar_break_preference: -> 1
  get_dropcap_lines: -> nil
  get_dropcap_image: -> nil
  staff_line_color: -> "#ff0000"
  -- Simule l'application du dialogue : 120/90/150 sont enregistrés puis
  -- notifiés au visualiseur, qui doit les recharger avant de rouvrir.
  show_dialog: (on_apply) ->
    values.gabc_note_scale = 120
    values.gabc_text_scale = 90
    values.gabc_nabc_scale = 150
    on_apply 120, 90, 150 if on_apply
    {value: 150}
}
settings_stub.menu_items = (on_change, rotate_ctx) -> {
  {text: "Sizes…", callback: ->
    settings_stub.show_dialog (-> on_change "layout" if on_change)
  }
  {text: "Reset sizes", callback: -> on_change "layout" if on_change}
  {text: "Rotate 90°", callback: -> rotate_ctx.on_rotate! if rotate_ctx and rotate_ctx.on_rotate}
  {text: "Show position bar", checked_func: -> true, callback: -> on_change "visual" if on_change}
}
stub "gabc_settings", settings_stub
stub "gettext", (s) -> s

Viewer = require "gabc_viewer"
viewer = Viewer
viewer.w = 800
viewer.h = 1100
viewer.pages = 2
viewer.footer_visible = false
viewer.error = nil
viewer.top_menu = nil
viewer.top_menu_container = nil
viewer.menu_zones = viewer\read_menu_zones!
viewer.parent_ui = {menu: {tab_item_table: {{id: "main", text: "Main"}}}}
closed = 0
reopened = 0
turned = 0
viewer.onClose = -> closed += 1
viewer.turn = (_, delta) ->
  turned += delta
  true
viewer.reopen = ->
  reopened += 1
  -- Même transmission que reopen() : c'est le contrat testé ici.
  Engine.set_sizes (viewer.note_scale or 100) / 100,
    (viewer.text_scale or 100) / 100, (viewer.nabc_scale or 100) / 100

assert viewer.menu_zones[1] == zones.DTAP_ZONE_MENU and
  viewer.menu_zones[2] == zones.DTAP_ZONE_MENU_EXT,
  "les zones de menu doivent venir de G_defaults"
assert viewer\in_menu_zone(400, 180) and not viewer\in_menu_zone(30, 180) and
  not viewer\in_menu_zone(400, 300),
  "la zone étendue centrale doit descendre sous la bande du haut"

-- Hors erreur, le tap dans une zone de menu ouvre le menu (3 onglets) sans
-- fermer la vue ; un tap à côté tourne la page.
viewer\onTap nil, {pos: {x: 400, y: 20}}
tabs = viewer.top_menu and viewer.top_menu.tab_item_table or {}
assert shown == 1 and closed == 0 and #tabs == 3 and
  tabs[1].icon == "appbar.settings" and tabs[2].icon == "appbar.filebrowser" and
  tabs[3].id == "main",
  "tap en haut doit ouvrir le menu à 3 onglets, pas fermer (shown=#{shown}, closed=#{closed}, tabs=#{#tabs})"
viewer.top_menu = nil
viewer.top_menu_container = nil
viewer\onTap nil, {pos: {x: 400, y: 180}}
assert shown == 2 and turned == 0, "tap dans l'extension du menu doit ouvrir le menu"
viewer.top_menu = nil
viewer.top_menu_container = nil
viewer\onTap nil, {pos: {x: 30, y: 180}}
assert shown == 2 and turned == -1, "tap hors des zones de menu doit tourner la page"
viewer\onSwipe nil, {direction: "south", start_pos: {x: 400, y: 180}}
assert shown == 3, "swipe vers le bas depuis la zone étendue doit ouvrir le menu"

-- En erreur, le haut ouvre aussi le menu ; ailleurs, on relance l'ouverture.
viewer.top_menu = nil
viewer.top_menu_container = nil
viewer.error = "GABC invalide"
viewer\onTap nil, {pos: {x: 400, y: 20}}
assert shown == 4 and closed == 0 and reopened == 0 and viewer.top_menu != nil,
  "tap en haut en erreur doit ouvrir le menu (shown=#{shown}, closed=#{closed}, reopened=#{reopened})"
viewer\onTap nil, {pos: {x: 400, y: 500}}
assert reopened == 1 and shown == 4 and closed == 0,
  "tap au milieu en erreur doit relancer (closed=#{closed}, reopened=#{reopened})"

-- (12) NABC sans en-tête : on ajoute nabc-lines: 1; et la police, sans toucher
--      à un en-tête existant ni aux GABC sans NABC.
offertoire = read ROOT .. "/test/offertoire-ad-te-domine.gabc"
prefix = "nabc-lines: 1;\n"
fixed, added = Engine.with_nabc_header offertoire
assert added and fixed == prefix .. offertoire, "en-tête NABC non ajouté"
nabc_corpus = read ROOT .. "/test/corpus/nabc-only.gabc"
assert ((Engine.with_nabc_header nabc_corpus) == nabc_corpus),
  "en-tête NABC existant modifié"
assert ((Engine.with_nabc_header plain) == plain), "GABC sans NABC modifié"
naive = Exsurge.render_svg offertoire, 400
with_nabc = Exsurge.render_svg fixed, 400, nabcFont: "gregall"
assert (with_nabc != naive and with_nabc\find('class="nabc', 1, true)),
  "le NABC n'est pas dessiné après ajout de l'en-tête"

-- (13) Plus d'icône de réglages : chaque réglage est une entrée de l'onglet
--      GABC, et « Sizes… » pilote les trois facteurs du moteur.
assert Viewer.get_settings_icon == nil and Viewer.icon_dimen == nil and
  Viewer.in_icon_zone == nil and Viewer.show_size_dialog == nil,
  "l'icône de réglages, sa zone de tap et son dialogue privé doivent avoir disparu"
gabc_entries = [entry for entry in *tabs[1] when entry.text]
for text in *{"Sizes…", "Reset sizes", "Rotate 90°", "Show position bar"}
  found = [entry for entry in *gabc_entries when entry.text == text]
  assert #found == 1, "réglage absent de l'onglet GABC: #{text}"
old_entry = false
for entry in *gabc_entries
  old_entry = true if entry.text\find "NABC neume size", 1, true
assert not old_entry, "l'ancienne entrée « NABC neume size… » doit avoir disparu"
footers = [entry for entry in *gabc_entries when entry.text == "Show position bar"]
assert footers[1].checked_func, "Show position bar doit être une case à cocher"
Engine.set_sizes 1, 1, 1
sizes_entries = [entry for entry in *gabc_entries when entry.text == "Sizes…"]
sizes_entries[1].callback!
assert viewer.note_scale == 120 and viewer.text_scale == 90 and
  viewer.nabc_scale == 150 and Engine.note_scale == 1.2 and
  Engine.text_scale == 0.9 and Engine.nabc_scale == 1.5,
  "120/90/150 doit donner 1.2/0.9/1.5 dans Gabc_engine, obtenu " ..
    "#{Engine.note_scale}/#{Engine.text_scale}/#{Engine.nabc_scale}"
rotated = 0
viewer.rotate_view = -> rotated += 1
rotation_entries = [entry for entry in *gabc_entries when entry.text == "Rotate 90°"]
rotation_entries[1].callback!
assert rotated == 1, "l'entrée Rotate 90° doit agir sur le visualiseur ouvert"

-- (14) Le facteur change effectivement le SVG ; à 1 l'oracle reste intact
-- (avec le comportement de coupure d'exsurge amont épinglé, comme en (3)).
reference = read_svg "offertoire-ad-te-domine-nabc"
oracle = Exsurge.render_svg offertoire, 400,
  {nabcFont: "gregall", nabc_scale: 1, unisonBreakBehavior: "breakable"
   unbreakableSyllableNotes: 0, unbreakableInitialNotes: 0, unbreakableFinalNotes: 0
   avoidFinalWidow: false, greedyStretchLimit: false, asteriskProperties: {}
   rubric_italics: false}
assert oracle == reference, "nabc_scale 1 ne reproduit pas le SVG de référence"
svg_100 = Exsurge.render_svg fixed, 400,
  {nabcFont: "gregall", nabc_scale: 1}
svg_150 = Exsurge.render_svg fixed, 400,
  {nabcFont: "gregall", nabc_scale: 1.5}
assert svg_150 != svg_100 and svg_150\find('class="nabc', 1, true),
  "nabc_scale 1.5 ne change pas le SVG du NABC"

-- (15) Choix de la police NABC par le moteur : le même chant noté en St-Gall
--      et en Laon doit se rendre sans ERR. Police de mesure factice : c'est le
--      chemin Engine.render de la visionneuse qui est testé, pas Exsurge seul.
stub "gabc_font", {
  load: -> { family: "Fake", dictionary: {Regular: Exsurge.fakeFont} }
  BASE_STAFF_INTERVAL: 12
  BASE_TEXT_SIZE: 18
}
-- Tailles de base fixes pour ne pas dépendre du device factice des tests
-- précédents : Engine.render les utilise telles quelles.
Engine.set_base_sizes 12, 18
for name in *{"nabc-stgall-18196.gabc", "nabc-laon-18198.gabc"}
  source = read ROOT .. "/test/corpus/" .. name
  got, got_lines, got_err = Engine.render source, 600
  assert got and not got_err, "#{name}: rendu impossible: #{got_err}"
  assert not got\find(">ERR<", 1, true), "#{name}: neumes non dessinés (ERR)"
  assert got\find('class="nabc', 1, true), "#{name}: NABC absent du SVG"
  assert got_lines and #got_lines >= 1, "#{name}: bornes de ligne absentes"

print "viewer_spec: OK"
