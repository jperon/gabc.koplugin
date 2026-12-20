-- Full-screen GABC viewer: one paginated SVG slice at a time, rendered by
-- MuPDF into a blitbuffer owned by gabc_engine. The same touch contract as
-- score_viewer: left/right turns, KOReader's own menu tap zones open the
-- tabbed top menu, the bottom bar shows/navigates and can be hidden.

Blitbuffer = require "ffi/blitbuffer"
CenterContainer = require "ui/widget/container/centercontainer"
Device = require "device"
Font = require "ui/font"
Geom = require "ui/geometry"
GestureRange = require "ui/gesturerange"
InfoMessage = require "ui/widget/infomessage"
InputContainer = require "ui/widget/container/inputcontainer"
RenderText = require "ui/rendertext"
TouchMenu = require "ui/widget/touchmenu"
UIManager = require "ui/uimanager"
Gabc_engine = require "gabc_engine"
Settings = require "gabc_settings"
_ = require "gettext"

Screen = Device.screen

import max, min from math

DEFAULT_MENU_ZONE = {x: 0, y: 0, w: 1, h: 1 / 8}
DEFAULT_MENU_ZONE_EXT = {x: 1 / 4, y: 0, w: 2 / 4, h: 1 / 5}

-- KOReader's own menu tap zones, as ratios of the screen. They are read from
-- G_defaults at runtime so a user who customised them in "Advanced settings"
-- gets the same reach as in the reader. The fallbacks are KOReader's defaults.
read_menu_zone = (key, fallback) ->
  defaults = G_defaults
  if type(defaults) == "table" and type(defaults.readSetting) == "function"
    zone = defaults\readSetting key
    return zone if type(zone) == "table" and zone.x and zone.y and zone.w and zone.h
  -- Host-side tests (and older frontends without luadefaults) use the plain
  -- defaults table; the runtime plugin always has G_defaults from reader.lua.
  ok, builtin = pcall require, "defaults"
  return builtin[key] if ok and type(builtin) == "table" and type(builtin[key]) == "table"
  fallback

menu_zones = ->
  {
    read_menu_zone "DTAP_ZONE_MENU", DEFAULT_MENU_ZONE
    read_menu_zone "DTAP_ZONE_MENU_EXT", DEFAULT_MENU_ZONE_EXT
  }

-- Options de lettrine transmises à chaque ouverture. Une valeur absente laisse
-- l'en-tête GABC (initial-style / initial-image) décider.
dropcap_options = ->
  opts = {}
  lines = Settings.get_dropcap_lines!
  opts.dropCapLines = lines if lines != nil
  image = Settings.get_dropcap_image!
  opts.dropCapImage = image if image
  opts

-- Options de rendu relues à chaque ouverture : lettrine, préférence de
-- coupure aux barres (0 = coupures historiques, 1 = barème par défaut) et
-- taille des annotations de rubrique (<alt>).
render_options = ->
  opts = dropcap_options!
  opts.bar_break_preference = Settings.get_bar_break_preference!
  alt = Settings.rubric_alt_factor!
  opts.rubric_alt_scale = alt if alt != 1
  opts

FOOTER_MARGIN = 14   -- left/right inset of the location text and progress bar
BAR_HEIGHT = 3
-- Marge autour de la gravure, en dp (≈ 3 mm à 160 dpi sur l'émulateur) :
-- la portée ne touche plus les bords et la clé n'est plus rognée.
MARGIN_DP = 15

Viewer = with InputContainer\extend
  name: "gabc_viewer"
  -- Not modal: UIManager stacks a newly shown widget above the topmost
  -- *non-modal* window. A modal viewer would bury the history/collection
  -- menus opened from the general tab underneath it. This viewer still
  -- receives every gesture first: it is above the file manager in the stack.
  covers_fullscreen: true

  -- Kept as a method so a rotation or a test can reread the user's zones.
  .read_menu_zones = => menu_zones!

  .init = =>
    @menu_zones = @read_menu_zones!
    -- Remember KOReader's rotation; onClose restores it if we changed it.
    @original_rotation = Screen\getRotationMode!
    @rotation_restored = false
    saved_rotation = Settings.get_rotation!
    if saved_rotation and saved_rotation != @original_rotation
      Screen\setRotationMode saved_rotation
    @sync_screen!
    @page = 0
    @pages = 0
    @page_h = 0
    @error = nil
    @buffer = nil
    @top_menu = nil
    @top_menu_container = nil
    @last_top_tab = 1
    @note_scale = Settings.get Settings.NOTE_KEY
    @text_scale = Settings.get Settings.TEXT_KEY
    @nabc_scale = Settings.get Settings.NABC_KEY
    @staff_line_color = Settings.staff_line_color!
    @orthography_1962 = Settings.get_orthography_1962!
    @dropcap_lines = Settings.get_dropcap_lines!
    @dropcap_image = Settings.get_dropcap_image!
    @footer_visible = Settings.get_footer_visible!
    Gabc_engine.set_sizes @note_scale / 100, @text_scale / 100, @nabc_scale / 100
    Gabc_engine.set_staff_line_color @staff_line_color
    Gabc_engine.set_orthography_1962 @orthography_1962
    pages, err = Gabc_engine.open @path, @w, @h, @footer_height!,
      @margin_x, @margin_y, render_options!
    if pages
      @pages = pages
      @render_current!
      @on_opened! if @on_opened
    else
      @error = err or _("Cannot open this GABC file")

    @refresh_mode = Device\hasKaleidoWfm! and "partial" or "ui"
    if Device\hasKeys!
      @key_events =
        GabcClose: {{Device.input.group.Back}}
        GabcPrev: {{Device.input.group.PgBack}}
        GabcNext: {{Device.input.group.PgFwd}}

  -- Viewer geometry follows the screen on open and after a rotation.
  .sync_screen = =>
    @open_w = Screen\getWidth!
    @open_h = Screen\getHeight!
    @w = @open_w
    @h = @open_h
    @margin_x = Screen\scaleBySize MARGIN_DP
    @margin_y = @margin_x
    @dimen = Geom\new x: 0, y: 0, w: @w, h: @h
    if Device\isTouchDevice!
      range = Geom\new x: 0, y: 0, w: @w, h: @h
      @ges_events =
        Tap: {GestureRange\new ges: "tap", range: range}
        Swipe: {GestureRange\new ges: "swipe", range: range}
        Hold: {GestureRange\new ges: "hold", range: range}

  .render_current = =>
    bb, page_h = Gabc_engine.page @page, @w, @h
    if bb
      -- The engine owns this buffer; it frees the previous one on a turn.
      @buffer = bb
      @page_h = page_h
    else
      @error = page_h or _("Cannot render this page")

  .reopen = =>
    @staff_line_color = Settings.staff_line_color!
    @orthography_1962 = Settings.get_orthography_1962!
    @dropcap_lines = Settings.get_dropcap_lines!
    @dropcap_image = Settings.get_dropcap_image!
    Gabc_engine.set_sizes @note_scale / 100, @text_scale / 100, @nabc_scale / 100
    Gabc_engine.set_staff_line_color @staff_line_color
    Gabc_engine.set_orthography_1962 @orthography_1962
    pages, err = Gabc_engine.open @path, @open_w, @open_h, @footer_height!,
      @margin_x, @margin_y, render_options!
    unless pages
      @error = err or _("Cannot open this GABC file")
      UIManager\setDirty @, "full"
      return false
    @error = nil
    @pages = pages
    @page = min @page, pages - 1
    @render_current!
    UIManager\setDirty @, "full"
    true

  .apply_sizes = => @reopen!

  .rotate_view = =>
    mode = Settings.next_rotation Screen\getRotationMode!
    return false unless Settings.save_rotation mode
    Screen\setRotationMode mode
    @sync_screen!
    @reopen!
    UIManager\setDirty nil, "full"
    true

  -- Menu changes are written to G_reader_settings by gabc_settings; the open
  -- viewer then reloads all of them. "layout" re-engraves the page with the
  -- new sizes, "visual" only repaints the footer.
  .onGabcSettingsChanged = (reason) =>
    @note_scale = Settings.get Settings.NOTE_KEY
    @text_scale = Settings.get Settings.TEXT_KEY
    @nabc_scale = Settings.get Settings.NABC_KEY
    @staff_line_color = Settings.staff_line_color!
    @orthography_1962 = Settings.get_orthography_1962!
    @dropcap_lines = Settings.get_dropcap_lines!
    @dropcap_image = Settings.get_dropcap_image!
    @footer_visible = Settings.get_footer_visible!
    if reason == "visual"
      UIManager\setDirty @, "ui"
      return true
    @apply_sizes!
    true

  -- KOReader's own "main" tab, from the UI that opened the viewer. FileManager
  -- and ReaderUI register their history/collection widgets with `ui = self`
  -- and register them through `ui.menu:registerToMainMenu`; setUpdateItemTable
  -- then applies the official menu order. The real UI (parent_ui, passed by
  -- main.moon) is what keeps History/Favorites/Exit functional.
  .main_menu_tab = =>
    ui = @parent_ui
    return nil unless ui and ui.menu
    menu = ui.menu
    menu\setUpdateItemTable! unless menu.tab_item_table
    for tab in *menu.tab_item_table
      return tab if tab.id == "main"
    nil

  -- Same top menu as the other KOReader readers: a TouchMenu with icon tabs,
  -- made of KOReader's own widgets. GABC settings on the left, the file browser
  -- as in ReaderMenu, and KOReader's general menu on the right.
  .show_top_menu = =>
    return true if @top_menu
    viewer = @
    -- The same settings as the plugin's main-menu entry, plus "Rotate 90°",
    -- which only makes sense while this viewer is open. Every control of the
    -- old settings icon now lives here.
    settings = Settings.menu_items ((reason) -> viewer\onGabcSettingsChanged reason),
      {on_rotate: -> viewer\rotate_view!}
    gabc_tab = {
      icon: "appbar.settings"
      text: _("GABC")
    }
    for item in *settings
      table.insert gabc_tab, item
    tab_item_table = {
      gabc_tab
      {
        icon: "appbar.filebrowser"
        text: _("File manager")
        remember: false
        callback: -> viewer\on_file_browser!
      }
    }
    main_tab = @main_menu_tab!
    table.insert tab_item_table, main_tab if main_tab
    -- Shown after the viewer, so it is above it in the stack and gets taps and
    -- the Back key first. Like the viewer, it must not be modal: submenus
    -- (History, Favorites…) are plain menus and would otherwise be inserted
    -- underneath it.
    container = CenterContainer\new
      covers_header: true
      ignore: "height"
      dimen: Screen\getSize!
    menu = TouchMenu\new
      width: Screen\getWidth!
      last_index: @last_top_tab
      tab_item_table: tab_item_table
      show_parent: container
    menu.close_callback = -> viewer\close_top_menu!
    container[1] = menu
    @top_menu = menu
    @top_menu_container = container
    UIManager\show container
    true

  .close_top_menu = =>
    return false unless @top_menu
    menu = @top_menu
    container = @top_menu_container
    @last_top_tab = menu.last_index if menu.last_index
    @top_menu = nil
    @top_menu_container = nil
    UIManager\close container if container
    UIManager\setDirty @, "full"
    true

  .on_file_browser = =>
    @close_top_menu!
    @onClose!
    ReaderUI = require "apps/reader/readerui"
    ReaderUI\showFileManager @path
    true

  .turn = (delta) =>
    return false if @error or @pages <= 0
    wanted = @page + delta
    return false if wanted < 0 or wanted >= @pages
    @page = wanted
    @render_current!
    UIManager\setDirty @, @refresh_mode
    true

  -- Short tap on the bar: linear position on the page count.
  .go_to_ratio = (ratio) =>
    return false if @pages <= 0 or @error
    ratio = max 0, min 1, ratio
    -- Arrondi au plus proche : un tap à 75 % tombe sur la page visée même
    -- si le point touché est décalé de quelques pixels sur la barre.
    page = math.floor ratio * @pages + 0.5
    page = min @pages - 1, page
    return false if page == @page
    @page = page
    @render_current!
    UIManager\setDirty @, @refresh_mode
    true

  .footer_height = =>
    Font\getFace("smallinfofont").size + FOOTER_MARGIN

  .indicator_text = => "#{@page + 1} / #{@pages}"

  .bar_dimen = (x=0, y=0) =>
    face = Font\getFace "smallinfofont"
    width = math.floor (RenderText\sizeUtf8Text 0, @w, face,
      @indicator_text!, true).x
    left = math.floor x + width + 2 * FOOTER_MARGIN + 5
    right = math.floor x + @w - FOOTER_MARGIN
    bar_w = right - left
    return nil if bar_w < 8
    bar_h = max 2, Screen\scaleBySize(BAR_HEIGHT)
    Geom\new {
      x: left
      y: math.floor(y + @h - FOOTER_MARGIN - bar_h / 2)
      w: bar_w
      h: bar_h
    }

  .draw_indicator = (target, x, y) =>
    face = Font\getFace "smallinfofont"
    text = @indicator_text!
    width = math.floor (RenderText\sizeUtf8Text 0, @w, face, text, true).x
    left = x + FOOTER_MARGIN
    top = y + @h - face.size - FOOTER_MARGIN
    target\paintRect left - 5, top - 3, width + 10, face.size + 8, Blitbuffer.COLOR_WHITE
    RenderText\renderUtf8Text target, left, top + face.size, face, text,
      true, false, Blitbuffer.COLOR_BLACK
    rect = @bar_dimen x, y
    return unless rect
    fraction = 0
    if @pages > 0
      fraction = (@page + 1) / @pages
    @draw_progress target, rect, (max 0, min 1, fraction)

  .draw_progress = (target, rect, fraction) =>
    target\paintRect rect.x, rect.y, rect.w, rect.h, Blitbuffer.COLOR_BLACK
    target\paintRect rect.x + 1, rect.y + 1, rect.w - 2, rect.h - 2,
      Blitbuffer.COLOR_WHITE
    fill_w = math.floor((rect.w - 2) * fraction)
    if fill_w > 0
      target\paintRect rect.x + 1, rect.y + 1, fill_w, rect.h - 2,
        Blitbuffer.COLOR_DARK_GRAY

  -- KOReader's menu tap zones, in screen ratios. `DTAP_ZONE_MENU` is the wide
  -- top band, `DTAP_ZONE_MENU_EXT` a taller central extension; both come from
  -- G_defaults so customised zones keep their usual reach.
  .in_menu_zone = (px, py) =>
    return false unless px ~= nil and py ~= nil
    for zone in *@menu_zones
      left = zone.x * @w
      top = zone.y * @h
      right = left + zone.w * @w
      bottom = top + zone.h * @h
      return true if px >= left and px < right and py >= top and py < bottom
    false

  -- KOReader's usual menu gesture: a swipe down starting inside either menu
  -- zone, not just a narrow fixed strip.
  .menu_gesture = (g) =>
    return false unless g and g.direction == "south" and g.start_pos
    pos = g.start_pos
    x = pos.x or pos[1]
    y = pos.y or pos[2]
    @in_menu_zone x, y

  .in_footer_zone = (px, py) =>
    py >= @h - @footer_height!

  .toggle_footer = =>
    @footer_visible = Settings.save_footer_visible((not @footer_visible))
    band = Geom\new x: 0, y: @h - @footer_height!, w: @w, h: @footer_height!
    UIManager\setDirty @, "ui", band
    true

  -- Message d'erreur lisible : mise à la largeur de l'écran, sans planter.
  .error_lines = (text, face, max_w) =>
    words = [w for w in tostring(text)\gmatch "%S+"]
    lines = {}
    current = ""
    for word in *words
      candidate = if current == "" then word else current .. " " .. word
      width = RenderText\sizeUtf8Text(0, max_w, face, candidate, true).x
      if width > max_w and current != ""
        lines[#lines + 1] = current
        current = word
      else
        current = candidate
    lines[#lines + 1] = current if current != ""
    if #lines > 0
      lines[#lines + 1] = _("Tap the top of the screen for the menu.")
      lines[#lines + 1] = _("Tap elsewhere to try again.")
    lines

  .draw_error = (target, x, y) =>
    face = Font\getFace "smallinfofont"
    max_w = math.max 120, @w - 40
    lines = @error_lines @error, face, max_w
    line_h = face.size + 4
    box_h = #lines * line_h + 24
    target\paintRect x + 10, y + 40, @w - 20, box_h, Blitbuffer.COLOR_WHITE
    top = y + 40 + 12 + face.size
    for i, line in ipairs lines
      color = if i > #lines - 2 then Blitbuffer.COLOR_DARK_GRAY else Blitbuffer.COLOR_BLACK
      RenderText\renderUtf8Text target, x + 20, top + (i - 1) * line_h, face, line,
        true, false, color


  .paintTo = (target, x=0, y=0) =>
    if @error
      target\paintRect x, y, @w, @h, Blitbuffer.COLOR_WHITE
      @draw_error target, x, y
      return
    return unless @buffer
    -- La gravure est décalée des marges ; le reste de l'écran reste blanc.
    target\paintRect x, y, @w, @h, Blitbuffer.COLOR_WHITE
    mx = @margin_x or 0
    my = @margin_y or 0
    limit = max 0, @h - my
    visible_h = min limit, max(0, @page_h)
    if visible_h > 0
      target\blitFrom @buffer, x + mx, y + my, 0, 0, @buffer.w, visible_h
    @draw_indicator target, x, y if @pages > 0 and @footer_visible

  .onShow = =>
    UIManager\setDirty @, "full"
    true

  -- No subprocess here: suspend just keeps the last page on screen.
  .onSuspend = => true
  .onResume = => true
  .onExit = => Gabc_engine.close!

  -- ReaderUI:showReader broadcasts "ShowingReader" before showing another
  -- document; FileManager and ReaderUI close themselves on it. A viewer must
  -- do the same (and drop its top menu first), otherwise it would stay above
  -- the newly opened book.
  .onShowingReader = =>
    @close_top_menu! if @top_menu
    @onClose!

  .restore_rotation = =>
    return false unless @original_rotation
    return false if @rotation_restored
    return false if Screen\getRotationMode! == @original_rotation
    @rotation_restored = true
    Screen\setRotationMode @original_rotation
    UIManager\setDirty nil, "full"

  .onClose = =>
    @restore_rotation!
    @on_closed! if @on_closed
    UIManager\close @
    true

  .onCloseWidget = =>
    @restore_rotation!
    @ges_events = {}
    @close_top_menu! if @top_menu
    @buffer = nil
    Gabc_engine.close!
    UIManager\setDirty nil, "full"
    collectgarbage!
    true

  .onTap = (_, g) =>
    pos = g.pos
    px = pos.x or pos[1]
    py = pos.y or pos[2]
    -- Les zones de menu de KOReader ouvrent le menu, y compris en erreur :
    -- on en sort par le gestionnaire de fichiers ou le menu général.
    -- Ailleurs en erreur, on relance l'ouverture. Tous les réglages sont dans
    -- le menu ; la bande du bas ne sert qu'à la navigation et à l'affichage.
    if @in_menu_zone px, py
      @show_top_menu!
      return true
    return @reopen! if @error
    if @in_footer_zone px, py
      return @toggle_footer! unless @footer_visible
      rect = @bar_dimen!
      ratio = 0
      if rect and rect.w > 0
        ratio = (px - rect.x) / rect.w
      @go_to_ratio(max 0, min 1, ratio)
      return true
    return @turn(-1) if px < @w / 2
    @turn 1

  .onSwipe = (_, g) =>
    return @show_top_menu! if @menu_gesture g
    switch g.direction
      when "west" then @turn 1
      when "east" then @turn(-1)
    true

  .onHold = (_, g) =>
    -- Un appui long sur la barre visible la masque ; les réglages sont dans
    -- le menu, pas dans un appui long ailleurs sur la page.
    if g and g.pos
      pos = g.pos
      px = pos.x or pos[1]
      py = pos.y or pos[2]
      return @toggle_footer! if @footer_visible and @in_footer_zone px, py
    true

  .onGabcClose = => @onClose!
  .onGabcPrev = => @turn(-1)
  .onGabcNext = => @turn 1

return Viewer
