local Blitbuffer = require("ffi/blitbuffer")
local ButtonTable = require("ui/widget/buttontable")
local CenterContainer = require("ui/widget/container/centercontainer")
local Device = require("device")
local FocusManager = require("ui/widget/focusmanager")
local Font = require("ui/font")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local MovableContainer = require("ui/widget/container/movablecontainer")
local NumberPickerWidget = require("ui/widget/numberpickerwidget")
local Size = require("ui/size")
local TextWidget = require("ui/widget/textwidget")
local TitleBar = require("ui/widget/titlebar")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local _ = require("gettext")
local Screen = Device.screen
local NOTE_KEY = "gabc_note_scale"
local TEXT_KEY = "gabc_text_scale"
local NABC_KEY = "gabc_nabc_scale"
local ROTATION_KEY = "gabc_rotation"
local FOOTER_KEY = "gabc_footer_visible"
local STAFF_RED_KEY = "gabc_staff_lines_red"
local STAFF_COLOR_KEY = "gabc_staff_line_color"
local ORTHO_KEY = "gabc_orthography_1962"
local BAR_BREAK_KEY = "gabc_bar_break_preference"
local RUBRIC_ALT_KEY = "gabc_rubric_alt_scale"
local DROPCAP_LINES_KEY = "gabc_dropcap_lines"
local DROPCAP_IMAGE_KEY = "gabc_dropcap_image"
local MAX_DROPCAP_LINES = 12
local DEFAULT_STAFF_COLOR = "#ff0000"
local MIN_NOTE = 10
local MAX_NOTE = 400
local MIN_TEXT = 10
local MAX_TEXT = 300
local MIN_NABC = 50
local MAX_NABC = 200
local NABC_STEP = 1
local MIN_BAR_BREAK = 0
local MAX_BAR_BREAK = 3
local DEFAULT_BAR_BREAK = 1
local MIN_RUBRIC_ALT = 50
local MAX_RUBRIC_ALT = 200
local DEFAULT_RUBRIC_ALT = 100
local RUBRIC_ALT_CHOICES = {
  60,
  80,
  100,
  120,
  150
}
local STEP = 10
local DEFAULT = 100
local ROTATION_MODES = {
  Screen.DEVICE_ROTATED_UPRIGHT,
  Screen.DEVICE_ROTATED_CLOCKWISE,
  Screen.DEVICE_ROTATED_UPSIDE_DOWN,
  Screen.DEVICE_ROTATED_COUNTER_CLOCKWISE
}
local bounds
bounds = function(key)
  if key == NOTE_KEY then
    return MIN_NOTE, MAX_NOTE
  elseif key == NABC_KEY then
    return MIN_NABC, MAX_NABC
  elseif key == RUBRIC_ALT_KEY then
    return MIN_RUBRIC_ALT, MAX_RUBRIC_ALT
  else
    return MIN_TEXT, MAX_TEXT
  end
end
local clamp
clamp = function(key, value)
  value = tonumber(value)
  if not (value) then
    return DEFAULT
  end
  value = math.floor(value)
  local lo, hi = bounds(key)
  return math.max(lo, math.min(hi, value))
end
local get_rotation
get_rotation = function()
  local mode = G_reader_settings:readSetting(ROTATION_KEY)
  for _index_0 = 1, #ROTATION_MODES do
    local candidate = ROTATION_MODES[_index_0]
    if candidate == mode then
      return candidate
    end
  end
end
local next_rotation
next_rotation = function(mode)
  for i, candidate in ipairs(ROTATION_MODES) do
    if candidate == mode then
      return ROTATION_MODES[i % #ROTATION_MODES + 1]
    end
  end
  return ROTATION_MODES[1]
end
local save_rotation
save_rotation = function(mode)
  G_reader_settings:saveSetting(ROTATION_KEY, mode)
  G_reader_settings:flush()
  return mode
end
local get_footer_visible
get_footer_visible = function()
  return G_reader_settings:readSetting(FOOTER_KEY) ~= false
end
local save_footer_visible
save_footer_visible = function(visible)
  local value = visible ~= false
  G_reader_settings:saveSetting(FOOTER_KEY, value)
  G_reader_settings:flush()
  return value
end
local get_bar_break_preference
get_bar_break_preference = function()
  local value = tonumber(G_reader_settings:readSetting(BAR_BREAK_KEY))
  if not (value) then
    return DEFAULT_BAR_BREAK
  end
  value = math.floor(value)
  return math.max(MIN_BAR_BREAK, math.min(MAX_BAR_BREAK, value))
end
local save_bar_break_preference
save_bar_break_preference = function(value)
  value = math.max(MIN_BAR_BREAK, math.min(MAX_BAR_BREAK, math.floor((tonumber(value) or DEFAULT_BAR_BREAK))))
  G_reader_settings:saveSetting(BAR_BREAK_KEY, value)
  G_reader_settings:flush()
  return value
end
local get_rubric_alt
get_rubric_alt = function()
  return clamp(RUBRIC_ALT_KEY, (G_reader_settings:readSetting(RUBRIC_ALT_KEY)))
end
local save_rubric_alt
save_rubric_alt = function(value)
  value = clamp(RUBRIC_ALT_KEY, value)
  G_reader_settings:saveSetting(RUBRIC_ALT_KEY, value)
  G_reader_settings:flush()
  return value
end
local rubric_alt_factor
rubric_alt_factor = function()
  return get_rubric_alt() / 100
end
local get_orthography_1962
get_orthography_1962 = function()
  return G_reader_settings:readSetting(ORTHO_KEY) ~= false
end
local save_orthography_1962
save_orthography_1962 = function(enabled)
  local value = enabled ~= false
  G_reader_settings:saveSetting(ORTHO_KEY, value)
  G_reader_settings:flush()
  return value
end
local get_staff_lines_red
get_staff_lines_red = function()
  return G_reader_settings:readSetting(STAFF_RED_KEY) ~= false
end
local save_staff_lines_red
save_staff_lines_red = function(enabled)
  local value = enabled ~= false
  G_reader_settings:saveSetting(STAFF_RED_KEY, value)
  G_reader_settings:flush()
  return value
end
local normalize_color
normalize_color = function(value)
  if not (type(value) == "string") then
    return nil
  end
  local hex = value:match("^#?(%x%x%x%x%x%x)$")
  return hex and "#" .. hex:lower()
end
local get_staff_line_color
get_staff_line_color = function()
  return normalize_color(G_reader_settings:readSetting(STAFF_COLOR_KEY)) or DEFAULT_STAFF_COLOR
end
local save_staff_line_color
save_staff_line_color = function(color)
  local value = normalize_color(color) or DEFAULT_STAFF_COLOR
  G_reader_settings:saveSetting(STAFF_COLOR_KEY, value)
  G_reader_settings:flush()
  return value
end
local staff_line_color
staff_line_color = function()
  if get_staff_lines_red() then
    return get_staff_line_color()
  else
    return "#000000"
  end
end
local get_dropcap_lines
get_dropcap_lines = function()
  local value = tonumber(G_reader_settings:readSetting(DROPCAP_LINES_KEY))
  if not (value) then
    return nil
  end
  return math.max(0, math.min(MAX_DROPCAP_LINES, math.floor(value)))
end
local save_dropcap_lines
save_dropcap_lines = function(lines)
  if lines == nil then
    G_reader_settings:delSetting(DROPCAP_LINES_KEY)
  else
    local value = math.max(0, math.min(MAX_DROPCAP_LINES, math.floor((tonumber(lines) or 1))))
    G_reader_settings:saveSetting(DROPCAP_LINES_KEY, value)
  end
  G_reader_settings:flush()
  return get_dropcap_lines()
end
local get_dropcap_image
get_dropcap_image = function()
  local value = G_reader_settings:readSetting(DROPCAP_IMAGE_KEY)
  return (type(value) == "string" and value ~= "") and value or nil
end
local save_dropcap_image
save_dropcap_image = function(path)
  if path and path ~= "" then
    G_reader_settings:saveSetting(DROPCAP_IMAGE_KEY, path)
  else
    G_reader_settings:delSetting(DROPCAP_IMAGE_KEY)
  end
  G_reader_settings:flush()
  return get_dropcap_image()
end
local choose_dropcap_image
choose_dropcap_image = function(on_change)
  local PathChooser = require("ui/widget/pathchooser")
  local DataStorage = require("datastorage")
  local current = get_dropcap_image()
  local dir = (current and (current:match("^(.*)/[^/]+$"))) or DataStorage:getDataDir()
  return UIManager:show(PathChooser:new({
    select_directory = false,
    select_file = true,
    path = dir,
    file_filter = function(path)
      return (path:lower():match("%.png$")) ~= nil
    end,
    onConfirm = function(path)
      save_dropcap_image(path)
      if on_change then
        return on_change("layout")
      end
    end
  }))
end
local COLOR_CHOICES = {
  {
    label = "Breviary red",
    color = DEFAULT_STAFF_COLOR
  },
  {
    label = "Dark red",
    color = "#8b0000"
  },
  {
    label = "Sepia",
    color = "#704214"
  },
  {
    label = "Black",
    color = "#000000"
  }
}
local SettingsDialog, M
do
  local _with_0 = FocusManager:extend({
    modal = true
  })
  _with_0.init = function(self)
    self.title_face = Font:getFace("x_smalltfont")
    if Device:hasKeys() then
      self.key_events.Close = {
        {
          Device.input.group.Back
        }
      }
    end
    return self:build()
  end
  _with_0.build = function(self, values)
    if not (values) then
      values = self.values
    end
    self.values = values
    self.screen_width = Screen:getWidth()
    self.screen_height = Screen:getHeight()
    self.width = math.floor(math.min(self.screen_width, self.screen_height) * 0.8)
    local prev_offset, prev_alpha = nil, nil
    if self.movable then
      prev_offset = self.movable:getMovedOffset()
      prev_alpha = self.movable.alpha
    end
    self.layout = { }
    self.widgets = { }
    local columns = { }
    local labels_width = math.floor(0.95 * self.width / #values)
    for i, field in ipairs(self.fields) do
      local widget = NumberPickerWidget:new({
        show_parent = self,
        value = values[i],
        value_min = field.min,
        value_max = field.max,
        value_step = field.step,
        value_hold_step = field.hold_step,
        precision = "%1d",
        unit = self.unit
      })
      self.widgets[i] = widget
      widget.picker_updated_callback = function(value)
        local current
        do
          local _accum_0 = { }
          local _len_0 = 1
          local _list_0 = self.widgets
          for _index_0 = 1, #_list_0 do
            local w = _list_0[_index_0]
            _accum_0[_len_0] = w:getValue()
            _len_0 = _len_0 + 1
          end
          current = _accum_0
        end
        current[i] = value
        return self:build(current)
      end
      local group = VerticalGroup:new({
        align = "center",
        TextWidget:new({
          text = field.text,
          face = self.title_face,
          max_width = labels_width
        }),
        widget
      })
      table.insert(columns, CenterContainer:new({
        dimen = Geom:new({
          w = self.width / #values,
          h = group:getSize().h
        }),
        group
      }))
      self:mergeLayoutInHorizontal(widget)
    end
    local picker_args = {
      align = "center"
    }
    for _index_0 = 1, #columns do
      local column = columns[_index_0]
      table.insert(picker_args, column)
    end
    local pickers = HorizontalGroup:new(picker_args)
    local buttons = { }
    local has_defaults = true
    local _list_0 = self.fields
    for _index_0 = 1, #_list_0 do
      local field = _list_0[_index_0]
      if not (field.default) then
        has_defaults = false
      end
    end
    if has_defaults then
      table.insert(buttons, {
        {
          text = self.default_text or _("Reset"),
          callback = function()
            return self:reset_values()
          end
        }
      })
    end
    if self.on_rotate then
      table.insert(buttons, {
        {
          text = _("Rotate 90°"),
          callback = function()
            return self:rotate()
          end
        }
      })
    end
    table.insert(buttons, {
      {
        text = self.cancel_text,
        callback = function()
          return self:onClose()
        end
      },
      {
        text = self.ok_text,
        callback = function()
          return self:apply()
        end
      }
    })
    local button_table = ButtonTable:new({
      width = self.width - 2 * Size.padding.default,
      buttons = buttons,
      zero_sep = true,
      show_parent = self
    })
    self.button_table = button_table
    self:mergeLayoutInVertical(button_table)
    local title_bar = TitleBar:new({
      width = self.width,
      align = "left",
      with_bottom_line = true,
      title = self.title_text,
      title_shrink_font_to_fit = true,
      show_parent = self
    })
    local widget_frame = FrameContainer:new({
      radius = Size.radius.window,
      padding = 0,
      margin = 0,
      background = Blitbuffer.COLOR_WHITE,
      VerticalGroup:new({
        align = "left",
        title_bar,
        CenterContainer:new({
          dimen = Geom:new({
            w = self.width,
            h = pickers:getSize().h + 4 * Size.padding.large
          }),
          pickers
        }),
        CenterContainer:new({
          dimen = Geom:new({
            w = self.width,
            h = button_table:getSize().h
          }),
          button_table
        })
      })
    })
    self.widget_frame = widget_frame
    self.movable = MovableContainer:new({
      alpha = prev_alpha,
      widget_frame
    })
    if prev_offset then
      self.movable:setMovedOffset(prev_offset)
    end
    self[1] = WidgetContainer:new({
      align = "center",
      dimen = Geom:new({
        x = 0,
        y = 0,
        w = self.screen_width,
        h = self.screen_height
      }),
      self.movable
    })
    if Device:isTouchDevice() then
      self.ges_events.TapClose = {
        GestureRange:new({
          ges = "tap",
          range = Geom:new({
            x = 0,
            y = 0,
            w = self.screen_width,
            h = self.screen_height
          })
        })
      }
    end
    self:refocusWidget()
    return UIManager:setDirty(self, function()
      return "ui", widget_frame.dimen
    end)
  end
  _with_0.onTapClose = function(self, _, ges)
    if ges.pos:notIntersectWith(self.widget_frame.dimen) then
      self:onClose()
    end
    return true
  end
  _with_0.hasMoved = function(self)
    local offset = self.movable:getMovedOffset()
    return offset.x ~= 0 or offset.y ~= 0
  end
  _with_0.onCloseWidget = function(self)
    return UIManager:setDirty(nil, function()
      return "ui", self.widget_frame.dimen
    end)
  end
  _with_0.onShow = function(self)
    UIManager:setDirty(self, function()
      return "ui", self.widget_frame.dimen
    end)
    return true
  end
  _with_0.onClose = function(self)
    UIManager:close(self)
    if self.close_callback then
      self:close_callback()
    end
    return true
  end
  _with_0.apply = function(self)
    do
      local _accum_0 = { }
      local _len_0 = 1
      local _list_0 = self.widgets
      for _index_0 = 1, #_list_0 do
        local widget = _list_0[_index_0]
        _accum_0[_len_0] = widget:getValue()
        _len_0 = _len_0 + 1
      end
      self.values = _accum_0
    end
    local cb = self.callback
    if cb then
      cb(unpack(self.values))
    end
    return self:build(self.values)
  end
  _with_0.reset_values = function(self)
    return self:build((function()
      local _accum_0 = { }
      local _len_0 = 1
      local _list_0 = self.fields
      for _index_0 = 1, #_list_0 do
        local field = _list_0[_index_0]
        _accum_0[_len_0] = field.default
        _len_0 = _len_0 + 1
      end
      return _accum_0
    end)())
  end
  _with_0.rotate = function(self)
    self:on_rotate()
    return self:build((function()
      local _accum_0 = { }
      local _len_0 = 1
      local _list_0 = self.widgets
      for _index_0 = 1, #_list_0 do
        local widget = _list_0[_index_0]
        _accum_0[_len_0] = widget:getValue()
        _len_0 = _len_0 + 1
      end
      return _accum_0
    end)())
  end
  SettingsDialog = _with_0
end
M = {
  NOTE_KEY = NOTE_KEY,
  TEXT_KEY = TEXT_KEY,
  NABC_KEY = NABC_KEY,
  ROTATION_KEY = ROTATION_KEY,
  FOOTER_KEY = FOOTER_KEY,
  STEP = STEP,
  DEFAULT = DEFAULT,
  STAFF_RED_KEY = STAFF_RED_KEY,
  STAFF_COLOR_KEY = STAFF_COLOR_KEY,
  ORTHO_KEY = ORTHO_KEY,
  DEFAULT_STAFF_COLOR = DEFAULT_STAFF_COLOR,
  BAR_BREAK_KEY = BAR_BREAK_KEY,
  MIN_BAR_BREAK = MIN_BAR_BREAK,
  MAX_BAR_BREAK = MAX_BAR_BREAK,
  DEFAULT_BAR_BREAK = DEFAULT_BAR_BREAK,
  RUBRIC_ALT_KEY = RUBRIC_ALT_KEY,
  MIN_RUBRIC_ALT = MIN_RUBRIC_ALT,
  MAX_RUBRIC_ALT = MAX_RUBRIC_ALT,
  DEFAULT_RUBRIC_ALT = DEFAULT_RUBRIC_ALT,
  DROPCAP_LINES_KEY = DROPCAP_LINES_KEY,
  DROPCAP_IMAGE_KEY = DROPCAP_IMAGE_KEY,
  MAX_DROPCAP_LINES = MAX_DROPCAP_LINES,
  MIN_NOTE = MIN_NOTE,
  MAX_NOTE = MAX_NOTE,
  MIN_TEXT = MIN_TEXT,
  MAX_TEXT = MAX_TEXT,
  MIN_NABC = MIN_NABC,
  MAX_NABC = MAX_NABC,
  NABC_STEP = NABC_STEP,
  bounds = bounds,
  min_for = function(key)
    local lo = bounds(key)
    return lo
  end,
  max_for = function(key)
    local lo, hi = bounds(key)
    return hi
  end,
  get = function(key)
    return clamp(key, (G_reader_settings:readSetting(key)))
  end,
  get_note = function()
    return M.get(NOTE_KEY)
  end,
  get_text = function()
    return M.get(TEXT_KEY)
  end,
  get_nabc = function()
    return M.get(NABC_KEY)
  end,
  get_rotation = get_rotation,
  next_rotation = next_rotation,
  save_rotation = save_rotation,
  get_footer_visible = get_footer_visible,
  save_footer_visible = save_footer_visible,
  get_staff_lines_red = get_staff_lines_red,
  save_staff_lines_red = save_staff_lines_red,
  get_orthography_1962 = get_orthography_1962,
  save_orthography_1962 = save_orthography_1962,
  get_bar_break_preference = get_bar_break_preference,
  save_bar_break_preference = save_bar_break_preference,
  get_rubric_alt = get_rubric_alt,
  save_rubric_alt = save_rubric_alt,
  rubric_alt_factor = rubric_alt_factor,
  get_staff_line_color = get_staff_line_color,
  save_staff_line_color = save_staff_line_color,
  staff_line_color = staff_line_color,
  get_dropcap_lines = get_dropcap_lines,
  save_dropcap_lines = save_dropcap_lines,
  get_dropcap_image = get_dropcap_image,
  save_dropcap_image = save_dropcap_image,
  choose_dropcap_image = choose_dropcap_image,
  save = function(key, value)
    value = clamp(key, value)
    G_reader_settings:saveSetting(key, value)
    return value
  end,
  note_factor = function()
    return M.get_note() / 100
  end,
  text_factor = function()
    return M.get_text() / 100
  end,
  nabc_factor = function()
    return M.get_nabc() / 100
  end,
  reset_sizes = function(on_change)
    local _list_0 = {
      NOTE_KEY,
      TEXT_KEY,
      NABC_KEY
    }
    for _index_0 = 1, #_list_0 do
      local key = _list_0[_index_0]
      M.save(key, DEFAULT)
    end
    if on_change then
      return on_change("layout")
    end
  end,
  show_dialog = function(on_apply, on_close, rotate_ctx)
    local fields = {
      {
        key = NOTE_KEY,
        text = _("Notes"),
        min = MIN_NOTE,
        max = MAX_NOTE,
        step = STEP,
        hold_step = STEP,
        default = DEFAULT
      },
      {
        key = TEXT_KEY,
        text = _("Text"),
        min = MIN_TEXT,
        max = MAX_TEXT,
        step = STEP,
        hold_step = STEP,
        default = DEFAULT
      },
      {
        key = NABC_KEY,
        text = _("NABC"),
        min = MIN_NABC,
        max = MAX_NABC,
        step = NABC_STEP,
        hold_step = NABC_STEP * 5,
        default = DEFAULT
      }
    }
    local values = {
      M.get(NOTE_KEY),
      M.get(TEXT_KEY),
      M.get(NABC_KEY)
    }
    local opts = {
      modal = true,
      title_text = _("Sizes"),
      fields = fields,
      values = values,
      default_text = _("Reset"),
      unit = "%",
      cancel_text = _("Close"),
      ok_text = _("Apply"),
      close_callback = on_close,
      on_rotate = rotate_ctx and rotate_ctx.on_rotate,
      callback = function(note, text, nabc)
        note = M.save(NOTE_KEY, note)
        text = M.save(TEXT_KEY, text)
        nabc = M.save(NABC_KEY, nabc)
        if on_apply then
          return on_apply(note, text, nabc)
        end
      end
    }
    local dialog = SettingsDialog:new(opts)
    UIManager:show(dialog)
    return dialog
  end,
  color_menu_items = function(on_change)
    local make
    make = function(choice)
      return {
        text = _(choice.label),
        radio = true,
        checked_func = function()
          return M.get_staff_line_color() == choice.color
        end,
        callback = function()
          M.save_staff_line_color(choice.color)
          if on_change then
            return on_change("layout")
          end
        end
      }
    end
    local items = { }
    for _index_0 = 1, #COLOR_CHOICES do
      local choice = COLOR_CHOICES[_index_0]
      items[#items + 1] = make(choice)
    end
    items[#items + 1] = {
      text = _("Custom hex…"),
      callback = function()
        return M.show_color_dialog(on_change)
      end
    }
    return items
  end,
  show_color_dialog = function(on_change)
    local InputDialog = require("ui/widget/inputdialog")
    local dialog = nil
    local apply
    apply = function()
      local color = M.save_staff_line_color(dialog:getInputText())
      UIManager:close(dialog)
      if on_change then
        on_change("layout")
      end
      return color
    end
    dialog = InputDialog:new({
      title = _("Staff line color"),
      input = M.get_staff_line_color(),
      description = _("Hex colour (6 digits), e.g. #ff0000"),
      buttons = {
        {
          {
            text = _("Cancel"),
            callback = function()
              return UIManager:close(dialog)
            end
          },
          {
            text = _("Apply"),
            is_enter_default = true,
            callback = apply
          }
        }
      }
    })
    UIManager:show(dialog)
    dialog:onShowKeyboard()
    return dialog
  end,
  menu_items = function(on_change, rotate_ctx)
    local items = {
      {
        text = _("Sizes…"),
        callback = function()
          local apply
          apply = function()
            if on_change then
              return on_change("layout")
            end
          end
          return M.show_dialog(apply, nil, rotate_ctx)
        end
      },
      {
        text = _("Reset sizes"),
        callback = function()
          return M.reset_sizes(on_change)
        end
      }
    }
    table.insert(items, {
      text = _("Rubric annotation size"),
      sub_item_table_func = function()
        local entries = { }
        for _index_0 = 1, #RUBRIC_ALT_CHOICES do
          local n = RUBRIC_ALT_CHOICES[_index_0]
          entries[#entries + 1] = {
            text = (function()
              if n == DEFAULT_RUBRIC_ALT then
                return _("100 % (lyrics)")
              else
                return string.format("%d %%", n)
              end
            end)(),
            radio = true,
            checked_func = function()
              return M.get_rubric_alt() == n
            end,
            callback = function()
              M.save_rubric_alt(n)
              if on_change then
                return on_change("layout")
              end
            end
          }
        end
        return entries
      end
    })
    table.insert(items, {
      text = _("Bar break preference"),
      sub_item_table_func = function()
        local entries = { }
        local _list_0 = {
          MIN_BAR_BREAK,
          1,
          2,
          MAX_BAR_BREAK
        }
        for _index_0 = 1, #_list_0 do
          local n = _list_0[_index_0]
          entries[#entries + 1] = {
            text = tostring(n),
            radio = true,
            checked_func = function()
              return M.get_bar_break_preference() == n
            end,
            callback = function()
              M.save_bar_break_preference(n)
              if on_change then
                return on_change("layout")
              end
            end
          }
        end
        return entries
      end
    })
    table.insert(items, {
      text = _("1962 spelling"),
      checked_func = function()
        return M.get_orthography_1962()
      end,
      callback = function()
        M.save_orthography_1962(not M.get_orthography_1962())
        if on_change then
          return on_change("layout")
        end
      end
    })
    table.insert(items, {
      text = _("Red staff lines"),
      checked_func = function()
        return M.get_staff_lines_red()
      end,
      callback = function()
        M.save_staff_lines_red(not M.get_staff_lines_red())
        if on_change then
          return on_change("layout")
        end
      end
    })
    table.insert(items, {
      text = _("Staff line color"),
      sub_item_table_func = function()
        return M.color_menu_items(on_change)
      end
    })
    table.insert(items, {
      text = _("Drop cap lines"),
      sub_item_table_func = function()
        local entries = {
          {
            text = _("From the GABC file"),
            radio = true,
            checked_func = function()
              return M.get_dropcap_lines() == nil
            end,
            callback = function()
              M.save_dropcap_lines(nil)
              if on_change then
                return on_change("layout")
              end
            end
          }
        }
        local _list_0 = {
          0,
          1,
          2,
          3,
          4,
          5,
          6
        }
        for _index_0 = 1, #_list_0 do
          local n = _list_0[_index_0]
          entries[#entries + 1] = {
            text = (function()
              if n == 0 then
                return _("None")
              else
                return tostring(n)
              end
            end)(),
            radio = true,
            checked_func = function()
              return M.get_dropcap_lines() == n
            end,
            callback = function()
              M.save_dropcap_lines(n)
              if on_change then
                return on_change("layout")
              end
            end
          }
        end
        return entries
      end
    })
    table.insert(items, {
      text = _("Drop cap image"),
      sub_item_table_func = function()
        local current = M.get_dropcap_image()
        local entries = {
          {
            text = _("None"),
            radio = true,
            checked_func = function()
              return M.get_dropcap_image() == nil
            end,
            callback = function()
              M.save_dropcap_image(nil)
              if on_change then
                return on_change("layout")
              end
            end
          },
          {
            text = _("Choose a PNG…"),
            callback = function()
              return M.choose_dropcap_image(on_change)
            end
          }
        }
        if current then
          entries[#entries + 1] = {
            text = current:match("([^/]+)$" or current),
            checked_func = function()
              return M.get_dropcap_image() == current
            end,
            callback = function()
              return nil
            end
          }
        end
        return entries
      end
    })
    table.insert(items, {
      text = _("Rotate 90°"),
      select_enabled_func = function()
        return rotate_ctx ~= nil and rotate_ctx.on_rotate ~= nil
      end,
      callback = function()
        if rotate_ctx and rotate_ctx.on_rotate then
          return rotate_ctx.on_rotate()
        end
      end
    })
    table.insert(items, {
      text = _("Show position bar"),
      checked_func = function()
        return M.get_footer_visible()
      end,
      callback = function()
        M.save_footer_visible(not M.get_footer_visible())
        if on_change then
          return on_change("visual")
        end
      end
    })
    return items
  end
}
return M
