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
SpinWidget = require "ui/widget/spinwidget"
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
MIN_NOTE = 10
MAX_NOTE = 400
MIN_TEXT = 10
MAX_TEXT = 300
-- Les neumes NABC ont leur propre plage : ni les bornes ni le pas des
-- réglages notes/texte ne leur conviennent (100 % = taille d'origine).
MIN_NABC = 50
MAX_NABC = 200
NABC_STEP = 1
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

local ^  -- forward declaration of M for the dialog callbacks

-- Same layout as KOReader's DoubleSpinWidget, with one extra "Rotate 90°"
-- action (the double spin widget only offers a single extra button).
SettingsDialog = with FocusManager\extend
  modal: true

  .init = =>
    @title_face = Font\getFace "x_smalltfont"
    if Device\hasKeys!
      @key_events.Close = {{Device.input.group.Back}}
    @build!

  -- Rebuilds the whole layout: the dialog follows a rotation, since the
  -- screen dimensions are read again here. A moved dialog keeps its offset.
  .build = (left_value, right_value) =>
    @screen_width = Screen\getWidth!
    @screen_height = Screen\getHeight!
    @width = math.floor math.min(@screen_width, @screen_height) * 0.8
    prev_offset, prev_alpha = nil, nil
    if @movable
      prev_offset = @movable\getMovedOffset!
      prev_alpha = @movable.alpha
    @layout = {}

    left = NumberPickerWidget\new
      show_parent: @
      value: left_value or @left_value
      value_min: @left_min
      value_max: @left_max
      value_step: @left_step
      value_hold_step: @left_hold_step
      precision: "%1d"
      unit: @unit
    right = NumberPickerWidget\new
      show_parent: @
      value: right_value or @right_value
      value_min: @right_min
      value_max: @right_max
      value_step: @right_step
      value_hold_step: @right_hold_step
      precision: "%1d"
      unit: @unit
    @left_widget = left
    @right_widget = right
    left.picker_updated_callback = (value) -> @build value, right\getValue!
    right.picker_updated_callback = (value) -> @build left\getValue!, value
    @mergeLayoutInHorizontal left
    @mergeLayoutInHorizontal right

    labels_width = math.floor 0.95 * @width / 2
    left_group = VerticalGroup\new {
      align: "center"
      TextWidget\new {
        text: @left_text
        face: @title_face
        max_width: labels_width
      }
      left
    }
    right_group = VerticalGroup\new {
      align: "center"
      TextWidget\new {
        text: @right_text
        face: @title_face
        max_width: labels_width
      }
      right
    }
    pickers = HorizontalGroup\new {
      align: "center"
      CenterContainer\new {
        dimen: Geom\new w: @width / 2, h: left_group\getSize!.h
        left_group
      }
      CenterContainer\new {
        dimen: Geom\new w: @width / 2, h: right_group\getSize!.h
        right_group
      }
    }

    buttons = {}
    if @left_default and @right_default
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
    @left_value = @left_widget\getValue!
    @right_value = @right_widget\getValue!
    cb = @callback
    cb @left_value, @right_value if cb
    @build @left_value, @right_value

  .reset_values = => @build @left_default, @right_default

  .rotate = =>
    @on_rotate!
    @build @left_widget\getValue!, @right_widget\getValue!

M = {
  :NOTE_KEY, :TEXT_KEY, :NABC_KEY, :ROTATION_KEY, :FOOTER_KEY, :STEP, :DEFAULT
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

  save: (key, value) ->
    value = clamp key, value
    G_reader_settings\saveSetting key, value
    value

  note_factor: -> M.get_note! / 100
  text_factor: -> M.get_text! / 100
  nabc_factor: -> M.get_nabc! / 100

  -- One dialog for both sizes, shared by the viewer and the menu. `rotate_ctx`
  -- adds "Rotate 90°" only when a viewer is open.
  show_dialog: (on_apply, on_close, rotate_ctx) ->
    opts = {
      modal: true
      title_text: _("Note and text size")
      left_text: _("Notes")
      right_text: _("Text")
      left_value: M.get NOTE_KEY
      right_value: M.get TEXT_KEY
      left_min: MIN_NOTE
      left_max: MAX_NOTE
      right_min: MIN_TEXT
      right_max: MAX_TEXT
      left_step: STEP
      right_step: STEP
      left_hold_step: STEP
      right_hold_step: STEP
      left_default: DEFAULT
      right_default: DEFAULT
      default_text: _("Reset")
      unit: "%"
      cancel_text: _("Close")
      ok_text: _("Apply")
      close_callback: on_close
      on_rotate: rotate_ctx and rotate_ctx.on_rotate
      callback: (note, text) ->
        note = M.save NOTE_KEY, note
        text = M.save TEXT_KEY, text
        on_apply note, text if on_apply
    }

    dialog = SettingsDialog\new opts
    UIManager\show dialog
    dialog

  -- A single spin widget for the NABC neumes, with its own bounds and step.
  -- Same contract as show_dialog: Apply saves and redraws without closing.
  show_nabc_dialog: (on_apply, on_close) ->
    dialog = SpinWidget\new {
      modal: true
      title_text: _("NABC neume size")
      value: M.get NABC_KEY
      value_min: MIN_NABC
      value_max: MAX_NABC
      value_step: NABC_STEP
      value_hold_step: NABC_STEP * 5
      precision: "%1d"
      unit: "%"
      default_value: DEFAULT
      keep_shown_on_apply: true
      cancel_text: _("Close")
      ok_text: _("Apply")
      close_callback: on_close
      callback: (spin) ->
        nabc = M.save NABC_KEY, spin.value
        on_apply nabc if on_apply
    }
    UIManager\show dialog
    dialog
}

return M
