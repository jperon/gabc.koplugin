-- Persistent note/text/NABC size percentages, the viewer's rotation mode and
-- the visibility of its footer, stored in G_reader_settings under gabc_* keys.
-- Values are integers in percent; the engine receives note/100, text/100 and
-- nabc/100.

Blitbuffer = require "ffi/blitbuffer"
ButtonTable = require "ui/widget/buttontable"
CenterContainer = require "ui/widget/container/centercontainer"
Device = require "device"
FocusManager = require "ui/widget/focusmanager"
Font = require "ui/font"
FrameContainer = require "ui/widget/container/framecontainer"
Geom = require "ui/geometry"
GestureRange = require "ui/gesturerange"
HorizontalGroup = require "ui/widget/horizontalgroup"
MovableContainer = require "ui/widget/container/movablecontainer"
NumberPickerWidget = require "ui/widget/numberpickerwidget"
Size = require "ui/size"
TextWidget = require "ui/widget/textwidget"
TitleBar = require "ui/widget/titlebar"
UIManager = require "ui/uimanager"
VerticalGroup = require "ui/widget/verticalgroup"
WidgetContainer = require "ui/widget/container/widgetcontainer"
_ = require "gettext"

Screen = Device.screen

NOTE_KEY = "gabc_note_scale"
TEXT_KEY = "gabc_text_scale"
NABC_KEY = "gabc_nabc_scale"
ROTATION_KEY = "gabc_rotation"
FOOTER_KEY = "gabc_footer_visible"
STAFF_RED_KEY = "gabc_staff_lines_red"
STAFF_COLOR_KEY = "gabc_staff_line_color"
ORTHO_KEY = "gabc_orthography_1962"
BAR_BREAK_KEY = "gabc_bar_break_preference"
RUBRIC_ALT_KEY = "gabc_rubric_alt_scale"
DROPCAP_LINES_KEY = "gabc_dropcap_lines"
DROPCAP_IMAGE_KEY = "gabc_dropcap_image"
MAX_DROPCAP_LINES = 12
-- Rouge des rubriques du bréviaire (CSS `red` de son office).
DEFAULT_STAFF_COLOR = "#ff0000"
MIN_NOTE = 10
MAX_NOTE = 400
MIN_TEXT = 10
MAX_TEXT = 300
-- Les neumes NABC ont leur propre plage : ni les bornes ni le pas des
-- réglages notes/texte ne leur conviennent (100 % = taille d'origine).
MIN_NABC = 50
MAX_NABC = 200
NABC_STEP = 1
-- Préférence de coupure aux barres : 0 = coupures historiques, 1 = barème
-- par importance de barre, 2 et 3 = préférence renforcée.
MIN_BAR_BREAK = 0
MAX_BAR_BREAK = 3
DEFAULT_BAR_BREAK = 1
-- Taille des annotations de rubrique <alt>, en pourcentage du corps des
-- paroles (100 % = même corps). Le Graduale imprime ces annotations plus
-- petites que le texte chanté : 80 % est proche de la gravure mesurée.
MIN_RUBRIC_ALT = 50
MAX_RUBRIC_ALT = 200
DEFAULT_RUBRIC_ALT = 100
RUBRIC_ALT_CHOICES = {60, 80, 100, 120, 150}
STEP = 10
DEFAULT = 100

-- The four canonical modes, in clockwise order, from framebuffer.lua.
ROTATION_MODES = {
  Screen.DEVICE_ROTATED_UPRIGHT
  Screen.DEVICE_ROTATED_CLOCKWISE
  Screen.DEVICE_ROTATED_UPSIDE_DOWN
  Screen.DEVICE_ROTATED_COUNTER_CLOCKWISE
}

bounds = (key) ->
  if key == NOTE_KEY
    MIN_NOTE, MAX_NOTE
  elseif key == NABC_KEY
    MIN_NABC, MAX_NABC
  elseif key == RUBRIC_ALT_KEY
    MIN_RUBRIC_ALT, MAX_RUBRIC_ALT
  else
    MIN_TEXT, MAX_TEXT

clamp = (key, value) ->
  value = tonumber value
  return DEFAULT unless value
  value = math.floor value
  lo, hi = bounds key
  math.max lo, math.min hi, value

get_rotation = ->
  mode = G_reader_settings\readSetting ROTATION_KEY
  for candidate in *ROTATION_MODES
    return candidate if candidate == mode

next_rotation = (mode) ->
  for i, candidate in ipairs ROTATION_MODES
    if candidate == mode
      return ROTATION_MODES[i % #ROTATION_MODES + 1]
  ROTATION_MODES[1]

save_rotation = (mode) ->
  G_reader_settings\saveSetting ROTATION_KEY, mode
  G_reader_settings\flush!
  mode

-- An unset key means visible; only an explicit false hides the footer.
get_footer_visible = ->
  G_reader_settings\readSetting(FOOTER_KEY) ~= false

save_footer_visible = (visible) ->
  value = visible ~= false
  G_reader_settings\saveSetting FOOTER_KEY, value
  G_reader_settings\flush!
  value

-- Préférence de coupure après une barre : entière de 0 à 3, 1 par défaut.
get_bar_break_preference = ->
  value = tonumber G_reader_settings\readSetting BAR_BREAK_KEY
  return DEFAULT_BAR_BREAK unless value
  value = math.floor value
  math.max MIN_BAR_BREAK, math.min MAX_BAR_BREAK, value

save_bar_break_preference = (value) ->
  value = math.max MIN_BAR_BREAK,
    math.min MAX_BAR_BREAK, math.floor (tonumber(value) or DEFAULT_BAR_BREAK)
  G_reader_settings\saveSetting BAR_BREAK_KEY, value
  G_reader_settings\flush!
  value

-- Taille des annotations <alt> : pourcentage du corps des paroles, 100 par
-- défaut. Le moteur reçoit le facteur (1 = même corps).
get_rubric_alt = -> clamp RUBRIC_ALT_KEY, (G_reader_settings\readSetting RUBRIC_ALT_KEY)

save_rubric_alt = (value) ->
  value = clamp RUBRIC_ALT_KEY, value
  G_reader_settings\saveSetting RUBRIC_ALT_KEY, value
  G_reader_settings\flush!
  value

rubric_alt_factor = -> get_rubric_alt! / 100

-- Orthographe des livres de 1962 : activée par défaut, désactivable.
get_orthography_1962 = -> G_reader_settings\readSetting(ORTHO_KEY) ~= false

save_orthography_1962 = (enabled) ->
  value = enabled ~= false
  G_reader_settings\saveSetting ORTHO_KEY, value
  G_reader_settings\flush!
  value

-- Lignes de portée : rouges par défaut, noires seulement sur un false explicite.
get_staff_lines_red = -> G_reader_settings\readSetting(STAFF_RED_KEY) ~= false

save_staff_lines_red = (enabled) ->
  value = enabled ~= false
  G_reader_settings\saveSetting STAFF_RED_KEY, value
  G_reader_settings\flush!
  value

normalize_color = (value) ->
  return nil unless type(value) == "string"
  hex = value\match "^#?(%x%x%x%x%x%x)$"
  hex and "#" .. hex\lower!

get_staff_line_color = ->
  normalize_color(G_reader_settings\readSetting(STAFF_COLOR_KEY)) or DEFAULT_STAFF_COLOR

save_staff_line_color = (color) ->
  value = normalize_color(color) or DEFAULT_STAFF_COLOR
  G_reader_settings\saveSetting STAFF_COLOR_KEY, value
  G_reader_settings\flush!
  value

-- Couleur effective transmise au moteur : noir quand l'option est décochée.
staff_line_color = ->
  if get_staff_lines_red! then get_staff_line_color! else "#000000"

-- Lettrine : nombre de lignes et image facultative. Une valeur absente laisse
-- l'en-tête GABC (initial-style / initial-image) décider.
get_dropcap_lines = ->
  value = tonumber G_reader_settings\readSetting DROPCAP_LINES_KEY
  return nil unless value
  math.max 0, math.min MAX_DROPCAP_LINES, math.floor value

save_dropcap_lines = (lines) ->
  if lines == nil
    G_reader_settings\delSetting DROPCAP_LINES_KEY
  else
    value = math.max 0, math.min MAX_DROPCAP_LINES,
      math.floor (tonumber(lines) or 1)
    G_reader_settings\saveSetting DROPCAP_LINES_KEY, value
  G_reader_settings\flush!
  get_dropcap_lines!

get_dropcap_image = ->
  value = G_reader_settings\readSetting DROPCAP_IMAGE_KEY
  (type(value) == "string" and value != "") and value or nil

save_dropcap_image = (path) ->
  if path and path != ""
    G_reader_settings\saveSetting DROPCAP_IMAGE_KEY, path
  else
    G_reader_settings\delSetting DROPCAP_IMAGE_KEY
  G_reader_settings\flush!
  get_dropcap_image!

-- Sélecteur de fichiers de KOReader, filtré sur les PNG.
choose_dropcap_image = (on_change) ->
  PathChooser = require "ui/widget/pathchooser"
  DataStorage = require "datastorage"
  current = get_dropcap_image!
  dir = (current and (current\match "^(.*)/[^/]+$")) or DataStorage\getDataDir!
  UIManager\show PathChooser\new
    select_directory: false
    select_file: true
    path: dir
    file_filter: (path) -> (path\lower!\match "%.png$") != nil
    onConfirm: (path) ->
      save_dropcap_image path
      on_change "layout" if on_change

-- Tons proposés : le rouge du bréviaire, puis des rouges plus sombres qui
-- restent contrastés une fois convertis en niveaux de gris sur une liseuse N&B.
COLOR_CHOICES = {
  {label: "Breviary red", color: DEFAULT_STAFF_COLOR}
  {label: "Dark red", color: "#8b0000"}
  {label: "Sepia", color: "#704214"}
  {label: "Black", color: "#000000"}
}

local ^  -- M est référencé par ses propres méthodes déclarées plus bas

-- Same layout as KOReader's DoubleSpinWidget, with one extra "Rotate 90°"
-- action and one picker per size field. Each field carries its own label,
-- bounds, step, hold step and default.
SettingsDialog = with FocusManager\extend
  modal: true

  .init = =>
    @title_face = Font\getFace "x_smalltfont"
    if Device\hasKeys!
      @key_events.Close = {{Device.input.group.Back}}
    @build!

  -- Rebuilds the whole layout: the dialog follows a rotation, since the
  -- screen dimensions are read again here. A moved dialog keeps its offset.
  .build = (values) =>
    values = @values unless values
    @values = values
    @screen_width = Screen\getWidth!
    @screen_height = Screen\getHeight!
    @width = math.floor math.min(@screen_width, @screen_height) * 0.8
    prev_offset, prev_alpha = nil, nil
    if @movable
      prev_offset = @movable\getMovedOffset!
      prev_alpha = @movable.alpha
    @layout = {}
    @widgets = {}
    columns = {}
    labels_width = math.floor 0.95 * @width / #values

    for i, field in ipairs @fields
      widget = NumberPickerWidget\new
        show_parent: @
        value: values[i]
        value_min: field.min
        value_max: field.max
        value_step: field.step
        value_hold_step: field.hold_step
        precision: "%1d"
        unit: @unit
      @widgets[i] = widget
      widget.picker_updated_callback = (value) ->
        current = [w\getValue! for w in *@widgets]
        current[i] = value
        @build current
      group = VerticalGroup\new {
        align: "center"
        TextWidget\new {
          text: field.text
          face: @title_face
          max_width: labels_width
        }
        widget
      }
      table.insert columns, CenterContainer\new {
        dimen: Geom\new w: @width / #values, h: group\getSize!.h
        group
      }
      @mergeLayoutInHorizontal widget

    picker_args = {align: "center"}
    for column in *columns
      table.insert picker_args, column
    pickers = HorizontalGroup\new picker_args

    buttons = {}
    has_defaults = true
    for field in *@fields
      has_defaults = false unless field.default
    if has_defaults
      table.insert buttons, {
        {
          text: @default_text or _("Reset")
          callback: -> @reset_values!
        }
      }
    if @on_rotate
      table.insert buttons, {
        {
          text: _("Rotate 90°")
          callback: -> @rotate!
        }
      }
    table.insert buttons, {
      {
        text: @cancel_text
        callback: -> @onClose!
      }
      {
        text: @ok_text
        callback: -> @apply!
      }
    }
    button_table = ButtonTable\new {
      width: @width - 2 * Size.padding.default
      buttons: buttons
      zero_sep: true
      show_parent: @
    }
    @button_table = button_table
    @mergeLayoutInVertical button_table

    title_bar = TitleBar\new {
      width: @width
      align: "left"
      with_bottom_line: true
      title: @title_text
      title_shrink_font_to_fit: true
      show_parent: @
    }

    widget_frame = FrameContainer\new {
      radius: Size.radius.window
      padding: 0
      margin: 0
      background: Blitbuffer.COLOR_WHITE
      VerticalGroup\new {
        align: "left"
        title_bar
        CenterContainer\new {
          dimen: Geom\new w: @width, h: pickers\getSize!.h + 4 * Size.padding.large
          pickers
        }
        CenterContainer\new {
          dimen: Geom\new w: @width, h: button_table\getSize!.h
          button_table
        }
      }
    }
    @widget_frame = widget_frame
    @movable = MovableContainer\new {
      alpha: prev_alpha
      widget_frame
    }
    @movable\setMovedOffset prev_offset if prev_offset
    @[1] = WidgetContainer\new {
      align: "center"
      dimen: Geom\new x: 0, y: 0, w: @screen_width, h: @screen_height
      @movable
    }

    if Device\isTouchDevice!
      @ges_events.TapClose = {
        GestureRange\new
          ges: "tap"
          range: Geom\new x: 0, y: 0, w: @screen_width, h: @screen_height
      }
    @refocusWidget!
    UIManager\setDirty @, ->
      "ui", widget_frame.dimen

  .onTapClose = (_, ges) =>
    @onClose! if ges.pos\notIntersectWith @widget_frame.dimen
    true

  .hasMoved = =>
    offset = @movable\getMovedOffset!
    offset.x ~= 0 or offset.y ~= 0

  .onCloseWidget = =>
    UIManager\setDirty nil, ->
      "ui", @widget_frame.dimen

  .onShow = =>
    UIManager\setDirty @, ->
      "ui", @widget_frame.dimen
    true

  .onClose = =>
    UIManager\close @
    @close_callback! if @close_callback
    true

  -- Apply keeps the dialog open, like the stock widget.
  .apply = =>
    @values = [widget\getValue! for widget in *@widgets]
    cb = @callback
    if cb
      cb unpack @values
    @build @values

  .reset_values = => @build [field.default for field in *@fields]

  .rotate = =>
    @on_rotate!
    @build [widget\getValue! for widget in *@widgets]

M = {
  :NOTE_KEY, :TEXT_KEY, :NABC_KEY, :ROTATION_KEY, :FOOTER_KEY, :STEP, :DEFAULT
  :STAFF_RED_KEY, :STAFF_COLOR_KEY, :ORTHO_KEY, :DEFAULT_STAFF_COLOR
  :BAR_BREAK_KEY, :MIN_BAR_BREAK, :MAX_BAR_BREAK, :DEFAULT_BAR_BREAK
  :RUBRIC_ALT_KEY, :MIN_RUBRIC_ALT, :MAX_RUBRIC_ALT, :DEFAULT_RUBRIC_ALT
  :DROPCAP_LINES_KEY, :DROPCAP_IMAGE_KEY, :MAX_DROPCAP_LINES
  :MIN_NOTE, :MAX_NOTE, :MIN_TEXT, :MAX_TEXT
  :MIN_NABC, :MAX_NABC, :NABC_STEP

  bounds: bounds

  min_for: (key) ->
    lo = bounds key
    lo

  max_for: (key) ->
    -- Ne pas réutiliser `_` : c'est le gettext local du module.
    lo, hi = bounds key
    hi

  get: (key) -> clamp key, (G_reader_settings\readSetting key)
  get_note: -> M.get NOTE_KEY
  get_text: -> M.get TEXT_KEY
  get_nabc: -> M.get NABC_KEY

  get_rotation: get_rotation
  next_rotation: next_rotation
  save_rotation: save_rotation

  get_footer_visible: get_footer_visible
  save_footer_visible: save_footer_visible

  get_staff_lines_red: get_staff_lines_red
  save_staff_lines_red: save_staff_lines_red
  get_orthography_1962: get_orthography_1962
  save_orthography_1962: save_orthography_1962
  get_bar_break_preference: get_bar_break_preference
  save_bar_break_preference: save_bar_break_preference
  get_rubric_alt: get_rubric_alt
  save_rubric_alt: save_rubric_alt
  rubric_alt_factor: rubric_alt_factor
  get_staff_line_color: get_staff_line_color
  save_staff_line_color: save_staff_line_color
  staff_line_color: staff_line_color

  get_dropcap_lines: get_dropcap_lines
  save_dropcap_lines: save_dropcap_lines
  get_dropcap_image: get_dropcap_image
  save_dropcap_image: save_dropcap_image
  choose_dropcap_image: choose_dropcap_image

  save: (key, value) ->
    value = clamp key, value
    G_reader_settings\saveSetting key, value
    value

  note_factor: -> M.get_note! / 100
  text_factor: -> M.get_text! / 100
  nabc_factor: -> M.get_nabc! / 100

  -- Same reset as the dialog's "Reset" button, for the menus: one call
  -- restores all three sizes and reports the layout change to an open viewer.
  reset_sizes: (on_change) ->
    for key in *{NOTE_KEY, TEXT_KEY, NABC_KEY}
      M.save key, DEFAULT
    on_change "layout" if on_change

  -- One dialog for all three sizes, shared by the viewer and the menu.
  -- `rotate_ctx` adds "Rotate 90°" only when a viewer is open.
  show_dialog: (on_apply, on_close, rotate_ctx) ->
    fields = {
      {key: NOTE_KEY, text: _("Notes"), min: MIN_NOTE, max: MAX_NOTE,
        step: STEP, hold_step: STEP, default: DEFAULT}
      {key: TEXT_KEY, text: _("Text"), min: MIN_TEXT, max: MAX_TEXT,
        step: STEP, hold_step: STEP, default: DEFAULT}
      {key: NABC_KEY, text: _("NABC"), min: MIN_NABC, max: MAX_NABC,
        step: NABC_STEP, hold_step: NABC_STEP * 5, default: DEFAULT}
    }
    values = {M.get(NOTE_KEY), M.get(TEXT_KEY), M.get(NABC_KEY)}
    opts = {
      modal: true
      title_text: _("Sizes")
      fields: fields
      values: values
      default_text: _("Reset")
      unit: "%"
      cancel_text: _("Close")
      ok_text: _("Apply")
      close_callback: on_close
      on_rotate: rotate_ctx and rotate_ctx.on_rotate
      callback: (note, text, nabc) ->
        note = M.save NOTE_KEY, note
        text = M.save TEXT_KEY, text
        nabc = M.save NABC_KEY, nabc
        on_apply note, text, nabc if on_apply
    }

    dialog = SettingsDialog\new opts
    UIManager\show dialog
    dialog

  -- Sous-menu de la couleur : tons proposés puis saisie hexadécimale.
  color_menu_items: (on_change) ->
    make = (choice) ->
      {
        text: _(choice.label)
        radio: true
        checked_func: -> M.get_staff_line_color! == choice.color
        callback: ->
          M.save_staff_line_color choice.color
          on_change "layout" if on_change
      }
    items = {}
    for choice in *COLOR_CHOICES
      items[#items + 1] = make choice
    items[#items + 1] = {
      text: _("Custom hex…")
      callback: -> M.show_color_dialog on_change
    }
    items

  show_color_dialog: (on_change) ->
    InputDialog = require "ui/widget/inputdialog"
    dialog = nil
    apply = ->
      color = M.save_staff_line_color(dialog\getInputText!)
      UIManager\close dialog
      on_change "layout" if on_change
      color
    dialog = InputDialog\new {
      title: _("Staff line color")
      input: M.get_staff_line_color!
      description: _("Hex colour (6 digits), e.g. #ff0000")
      buttons: {
        {
          {text: _("Cancel"), callback: -> UIManager\close dialog}
          {text: _("Apply"), is_enter_default: true, callback: apply}
        }
      }
    }
    UIManager\show dialog
    dialog\onShowKeyboard!
    dialog

  -- Shared menu items for the plugin's main-menu entry and the viewer's GABC
  -- tab. `on_change(reason)` is "layout" when the engraved page must be
  -- rebuilt, "visual" for the footer only. `rotate_ctx` only supplies an
  -- action while a viewer is open; the main menu disables that item otherwise.
  menu_items: (on_change, rotate_ctx) ->
    items = {
      {
        text: _("Sizes…")
        callback: ->
          apply = -> on_change "layout" if on_change
          M.show_dialog apply, nil, rotate_ctx
      }
      {
        text: _("Reset sizes")
        callback: -> M.reset_sizes on_change
      }
    }
    table.insert items, {
      text: _("Rubric annotation size")
      sub_item_table_func: ->
        entries = {}
        for n in *RUBRIC_ALT_CHOICES
          entries[#entries + 1] = {
            text: if n == DEFAULT_RUBRIC_ALT
              _("100 % (lyrics)")
            else
              string.format "%d %%", n
            radio: true
            checked_func: -> M.get_rubric_alt! == n
            callback: ->
              M.save_rubric_alt n
              on_change "layout" if on_change
          }
        entries
    }
    table.insert items, {
      text: _("Bar break preference")
      sub_item_table_func: ->
        entries = {}
        for n in *{MIN_BAR_BREAK, 1, 2, MAX_BAR_BREAK}
          entries[#entries + 1] = {
            text: tostring n
            radio: true
            checked_func: -> M.get_bar_break_preference! == n
            callback: ->
              M.save_bar_break_preference n
              on_change "layout" if on_change
          }
        entries
    }
    table.insert items, {
      text: _("1962 spelling")
      checked_func: -> M.get_orthography_1962!
      callback: ->
        M.save_orthography_1962 not M.get_orthography_1962!
        on_change "layout" if on_change
    }
    table.insert items, {
      text: _("Red staff lines")
      checked_func: -> M.get_staff_lines_red!
      callback: ->
        M.save_staff_lines_red(not M.get_staff_lines_red!)
        on_change "layout" if on_change
    }
    table.insert items, {
      text: _("Staff line color")
      sub_item_table_func: -> M.color_menu_items on_change
    }
    table.insert items, {
      text: _("Drop cap lines")
      sub_item_table_func: ->
        entries = {
          {
            text: _("From the GABC file")
            radio: true
            checked_func: -> M.get_dropcap_lines! == nil
            callback: ->
              M.save_dropcap_lines nil
              on_change "layout" if on_change
          }
        }
        for n in *{0, 1, 2, 3, 4, 5, 6}
          entries[#entries + 1] = {
            text: if n == 0 then _("None") else tostring n
            radio: true
            checked_func: -> M.get_dropcap_lines! == n
            callback: ->
              M.save_dropcap_lines n
              on_change "layout" if on_change
          }
        entries
    }
    table.insert items, {
      text: _("Drop cap image")
      sub_item_table_func: ->
        current = M.get_dropcap_image!
        entries = {
          {
            text: _("None")
            radio: true
            checked_func: -> M.get_dropcap_image! == nil
            callback: ->
              M.save_dropcap_image nil
              on_change "layout" if on_change
          }
          {
            text: _("Choose a PNG…")
            callback: -> M.choose_dropcap_image on_change
          }
        }
        if current
          entries[#entries + 1] = {
            text: current\match "([^/]+)$" or current
            checked_func: -> M.get_dropcap_image! == current
            callback: -> nil
          }
        entries
    }
    table.insert items, {
      text: _("Rotate 90°")
      select_enabled_func: -> rotate_ctx ~= nil and rotate_ctx.on_rotate ~= nil
      callback: -> rotate_ctx.on_rotate! if rotate_ctx and rotate_ctx.on_rotate
    }
    table.insert items, {
      text: _("Show position bar")
      checked_func: -> M.get_footer_visible!
      callback: ->
        M.save_footer_visible not M.get_footer_visible!
        on_change "visual" if on_change
    }
    items
}

return M
