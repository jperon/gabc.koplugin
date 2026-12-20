local Blitbuffer = require("ffi/blitbuffer")
local CenterContainer = require("ui/widget/container/centercontainer")
local Device = require("device")
local Font = require("ui/font")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local InfoMessage = require("ui/widget/infomessage")
local InputContainer = require("ui/widget/container/inputcontainer")
local RenderText = require("ui/rendertext")
local TouchMenu = require("ui/widget/touchmenu")
local UIManager = require("ui/uimanager")
local Gabc_engine = require("gabc_engine")
local Settings = require("gabc_settings")
local _ = require("gettext")
local Screen = Device.screen
local max, min
do
  local _obj_0 = math
  max, min = _obj_0.max, _obj_0.min
end
local DEFAULT_MENU_ZONE = {
  x = 0,
  y = 0,
  w = 1,
  h = 1 / 8
}
local DEFAULT_MENU_ZONE_EXT = {
  x = 1 / 4,
  y = 0,
  w = 2 / 4,
  h = 1 / 5
}
local read_menu_zone
read_menu_zone = function(key, fallback)
  local defaults = G_defaults
  if type(defaults) == "table" and type(defaults.readSetting) == "function" then
    local zone = defaults:readSetting(key)
    if type(zone) == "table" and zone.x and zone.y and zone.w and zone.h then
      return zone
    end
  end
  local ok, builtin = pcall(require, "defaults")
  if ok and type(builtin) == "table" and type(builtin[key]) == "table" then
    return builtin[key]
  end
  return fallback
end
local menu_zones
menu_zones = function()
  return {
    read_menu_zone("DTAP_ZONE_MENU", DEFAULT_MENU_ZONE),
    read_menu_zone("DTAP_ZONE_MENU_EXT", DEFAULT_MENU_ZONE_EXT)
  }
end
local dropcap_options
dropcap_options = function()
  local opts = { }
  local lines = Settings.get_dropcap_lines()
  if lines ~= nil then
    opts.dropCapLines = lines
  end
  local image = Settings.get_dropcap_image()
  if image then
    opts.dropCapImage = image
  end
  return opts
end
local render_options
render_options = function()
  local opts = dropcap_options()
  opts.bar_break_preference = Settings.get_bar_break_preference()
  local alt = Settings.rubric_alt_factor()
  if alt ~= 1 then
    opts.rubric_alt_scale = alt
  end
  return opts
end
local FOOTER_MARGIN = 14
local BAR_HEIGHT = 3
local MARGIN_DP = 15
local Viewer
do
  local _with_0 = InputContainer:extend({
    name = "gabc_viewer",
    covers_fullscreen = true
  })
  _with_0.read_menu_zones = function(self)
    return menu_zones()
  end
  _with_0.init = function(self)
    self.menu_zones = self:read_menu_zones()
    self.original_rotation = Screen:getRotationMode()
    self.rotation_restored = false
    local saved_rotation = Settings.get_rotation()
    if saved_rotation and saved_rotation ~= self.original_rotation then
      Screen:setRotationMode(saved_rotation)
    end
    self:sync_screen()
    self.page = 0
    self.pages = 0
    self.page_h = 0
    self.error = nil
    self.buffer = nil
    self.top_menu = nil
    self.top_menu_container = nil
    self.last_top_tab = 1
    self.note_scale = Settings.get(Settings.NOTE_KEY)
    self.text_scale = Settings.get(Settings.TEXT_KEY)
    self.nabc_scale = Settings.get(Settings.NABC_KEY)
    self.staff_line_color = Settings.staff_line_color()
    self.orthography_1962 = Settings.get_orthography_1962()
    self.dropcap_lines = Settings.get_dropcap_lines()
    self.dropcap_image = Settings.get_dropcap_image()
    self.footer_visible = Settings.get_footer_visible()
    Gabc_engine.set_sizes(self.note_scale / 100, self.text_scale / 100, self.nabc_scale / 100)
    Gabc_engine.set_staff_line_color(self.staff_line_color)
    Gabc_engine.set_orthography_1962(self.orthography_1962)
    local pages, err = Gabc_engine.open(self.path, self.w, self.h, self:footer_height(), self.margin_x, self.margin_y, render_options())
    if pages then
      self.pages = pages
      self:render_current()
      if self.on_opened then
        self:on_opened()
      end
    else
      self.error = err or _("Cannot open this GABC file")
    end
    self.refresh_mode = Device:hasKaleidoWfm() and "partial" or "ui"
    if Device:hasKeys() then
      self.key_events = {
        GabcClose = {
          {
            Device.input.group.Back
          }
        },
        GabcPrev = {
          {
            Device.input.group.PgBack
          }
        },
        GabcNext = {
          {
            Device.input.group.PgFwd
          }
        }
      }
    end
  end
  _with_0.sync_screen = function(self)
    self.open_w = Screen:getWidth()
    self.open_h = Screen:getHeight()
    self.w = self.open_w
    self.h = self.open_h
    self.margin_x = Screen:scaleBySize(MARGIN_DP)
    self.margin_y = self.margin_x
    self.dimen = Geom:new({
      x = 0,
      y = 0,
      w = self.w,
      h = self.h
    })
    if Device:isTouchDevice() then
      local range = Geom:new({
        x = 0,
        y = 0,
        w = self.w,
        h = self.h
      })
      self.ges_events = {
        Tap = {
          GestureRange:new({
            ges = "tap",
            range = range
          })
        },
        Swipe = {
          GestureRange:new({
            ges = "swipe",
            range = range
          })
        },
        Hold = {
          GestureRange:new({
            ges = "hold",
            range = range
          })
        }
      }
    end
  end
  _with_0.render_current = function(self)
    local bb, page_h = Gabc_engine.page(self.page, self.w, self.h)
    if bb then
      self.buffer = bb
      self.page_h = page_h
    else
      self.error = page_h or _("Cannot render this page")
    end
  end
  _with_0.reopen = function(self)
    self.staff_line_color = Settings.staff_line_color()
    self.orthography_1962 = Settings.get_orthography_1962()
    self.dropcap_lines = Settings.get_dropcap_lines()
    self.dropcap_image = Settings.get_dropcap_image()
    Gabc_engine.set_sizes(self.note_scale / 100, self.text_scale / 100, self.nabc_scale / 100)
    Gabc_engine.set_staff_line_color(self.staff_line_color)
    Gabc_engine.set_orthography_1962(self.orthography_1962)
    local pages, err = Gabc_engine.open(self.path, self.open_w, self.open_h, self:footer_height(), self.margin_x, self.margin_y, render_options())
    if not (pages) then
      self.error = err or _("Cannot open this GABC file")
      UIManager:setDirty(self, "full")
      return false
    end
    self.error = nil
    self.pages = pages
    self.page = min(self.page, pages - 1)
    self:render_current()
    UIManager:setDirty(self, "full")
    return true
  end
  _with_0.apply_sizes = function(self)
    return self:reopen()
  end
  _with_0.rotate_view = function(self)
    local mode = Settings.next_rotation(Screen:getRotationMode())
    if not (Settings.save_rotation(mode)) then
      return false
    end
    Screen:setRotationMode(mode)
    self:sync_screen()
    self:reopen()
    UIManager:setDirty(nil, "full")
    return true
  end
  _with_0.onGabcSettingsChanged = function(self, reason)
    self.note_scale = Settings.get(Settings.NOTE_KEY)
    self.text_scale = Settings.get(Settings.TEXT_KEY)
    self.nabc_scale = Settings.get(Settings.NABC_KEY)
    self.staff_line_color = Settings.staff_line_color()
    self.orthography_1962 = Settings.get_orthography_1962()
    self.dropcap_lines = Settings.get_dropcap_lines()
    self.dropcap_image = Settings.get_dropcap_image()
    self.footer_visible = Settings.get_footer_visible()
    if reason == "visual" then
      UIManager:setDirty(self, "ui")
      return true
    end
    self:apply_sizes()
    return true
  end
  _with_0.main_menu_tab = function(self)
    local ui = self.parent_ui
    if not (ui and ui.menu) then
      return nil
    end
    local menu = ui.menu
    if not (menu.tab_item_table) then
      menu:setUpdateItemTable()
    end
    local _list_0 = menu.tab_item_table
    for _index_0 = 1, #_list_0 do
      local tab = _list_0[_index_0]
      if tab.id == "main" then
        return tab
      end
    end
    return nil
  end
  _with_0.show_top_menu = function(self)
    if self.top_menu then
      return true
    end
    local viewer = self
    local settings = Settings.menu_items((function(reason)
      return viewer:onGabcSettingsChanged(reason)
    end), {
      on_rotate = function()
        return viewer:rotate_view()
      end
    })
    local gabc_tab = {
      icon = "appbar.settings",
      text = _("GABC")
    }
    for _index_0 = 1, #settings do
      local item = settings[_index_0]
      table.insert(gabc_tab, item)
    end
    local tab_item_table = {
      gabc_tab,
      {
        icon = "appbar.filebrowser",
        text = _("File manager"),
        remember = false,
        callback = function()
          return viewer:on_file_browser()
        end
      }
    }
    local main_tab = self:main_menu_tab()
    if main_tab then
      table.insert(tab_item_table, main_tab)
    end
    local container = CenterContainer:new({
      covers_header = true,
      ignore = "height",
      dimen = Screen:getSize()
    })
    local menu = TouchMenu:new({
      width = Screen:getWidth(),
      last_index = self.last_top_tab,
      tab_item_table = tab_item_table,
      show_parent = container
    })
    menu.close_callback = function()
      return viewer:close_top_menu()
    end
    container[1] = menu
    self.top_menu = menu
    self.top_menu_container = container
    UIManager:show(container)
    return true
  end
  _with_0.close_top_menu = function(self)
    if not (self.top_menu) then
      return false
    end
    local menu = self.top_menu
    local container = self.top_menu_container
    if menu.last_index then
      self.last_top_tab = menu.last_index
    end
    self.top_menu = nil
    self.top_menu_container = nil
    if container then
      UIManager:close(container)
    end
    UIManager:setDirty(self, "full")
    return true
  end
  _with_0.on_file_browser = function(self)
    self:close_top_menu()
    self:onClose()
    local ReaderUI = require("apps/reader/readerui")
    ReaderUI:showFileManager(self.path)
    return true
  end
  _with_0.turn = function(self, delta)
    if self.error or self.pages <= 0 then
      return false
    end
    local wanted = self.page + delta
    if wanted < 0 or wanted >= self.pages then
      return false
    end
    self.page = wanted
    self:render_current()
    UIManager:setDirty(self, self.refresh_mode)
    return true
  end
  _with_0.go_to_ratio = function(self, ratio)
    if self.pages <= 0 or self.error then
      return false
    end
    ratio = max(0, min(1, ratio))
    local page = math.floor(ratio * self.pages + 0.5)
    page = min(self.pages - 1, page)
    if page == self.page then
      return false
    end
    self.page = page
    self:render_current()
    UIManager:setDirty(self, self.refresh_mode)
    return true
  end
  _with_0.footer_height = function(self)
    return Font:getFace("smallinfofont").size + FOOTER_MARGIN
  end
  _with_0.indicator_text = function(self)
    return tostring(self.page + 1) .. " / " .. tostring(self.pages)
  end
  _with_0.bar_dimen = function(self, x, y)
    if x == nil then
      x = 0
    end
    if y == nil then
      y = 0
    end
    local face = Font:getFace("smallinfofont")
    local width = math.floor((RenderText:sizeUtf8Text(0, self.w, face, self:indicator_text(), true)).x)
    local left = math.floor(x + width + 2 * FOOTER_MARGIN + 5)
    local right = math.floor(x + self.w - FOOTER_MARGIN)
    local bar_w = right - left
    if bar_w < 8 then
      return nil
    end
    local bar_h = max(2, Screen:scaleBySize(BAR_HEIGHT))
    return Geom:new({
      x = left,
      y = math.floor(y + self.h - FOOTER_MARGIN - bar_h / 2),
      w = bar_w,
      h = bar_h
    })
  end
  _with_0.draw_indicator = function(self, target, x, y)
    local face = Font:getFace("smallinfofont")
    local text = self:indicator_text()
    local width = math.floor((RenderText:sizeUtf8Text(0, self.w, face, text, true)).x)
    local left = x + FOOTER_MARGIN
    local top = y + self.h - face.size - FOOTER_MARGIN
    target:paintRect(left - 5, top - 3, width + 10, face.size + 8, Blitbuffer.COLOR_WHITE)
    RenderText:renderUtf8Text(target, left, top + face.size, face, text, true, false, Blitbuffer.COLOR_BLACK)
    local rect = self:bar_dimen(x, y)
    if not (rect) then
      return 
    end
    local fraction = 0
    if self.pages > 0 then
      fraction = (self.page + 1) / self.pages
    end
    return self:draw_progress(target, rect, (max(0, min(1, fraction))))
  end
  _with_0.draw_progress = function(self, target, rect, fraction)
    target:paintRect(rect.x, rect.y, rect.w, rect.h, Blitbuffer.COLOR_BLACK)
    target:paintRect(rect.x + 1, rect.y + 1, rect.w - 2, rect.h - 2, Blitbuffer.COLOR_WHITE)
    local fill_w = math.floor((rect.w - 2) * fraction)
    if fill_w > 0 then
      return target:paintRect(rect.x + 1, rect.y + 1, fill_w, rect.h - 2, Blitbuffer.COLOR_DARK_GRAY)
    end
  end
  _with_0.in_menu_zone = function(self, px, py)
    if not (px ~= nil and py ~= nil) then
      return false
    end
    local _list_0 = self.menu_zones
    for _index_0 = 1, #_list_0 do
      local zone = _list_0[_index_0]
      local left = zone.x * self.w
      local top = zone.y * self.h
      local right = left + zone.w * self.w
      local bottom = top + zone.h * self.h
      if px >= left and px < right and py >= top and py < bottom then
        return true
      end
    end
    return false
  end
  _with_0.menu_gesture = function(self, g)
    if not (g and g.direction == "south" and g.start_pos) then
      return false
    end
    local pos = g.start_pos
    local x = pos.x or pos[1]
    local y = pos.y or pos[2]
    return self:in_menu_zone(x, y)
  end
  _with_0.in_footer_zone = function(self, px, py)
    return py >= self.h - self:footer_height()
  end
  _with_0.toggle_footer = function(self)
    self.footer_visible = Settings.save_footer_visible((not self.footer_visible))
    local band = Geom:new({
      x = 0,
      y = self.h - self:footer_height(),
      w = self.w,
      h = self:footer_height()
    })
    UIManager:setDirty(self, "ui", band)
    return true
  end
  _with_0.error_lines = function(self, text, face, max_w)
    local words
    do
      local _accum_0 = { }
      local _len_0 = 1
      for w in tostring(text):gmatch("%S+") do
        _accum_0[_len_0] = w
        _len_0 = _len_0 + 1
      end
      words = _accum_0
    end
    local lines = { }
    local current = ""
    for _index_0 = 1, #words do
      local word = words[_index_0]
      local candidate
      if current == "" then
        candidate = word
      else
        candidate = current .. " " .. word
      end
      local width = RenderText:sizeUtf8Text(0, max_w, face, candidate, true).x
      if width > max_w and current ~= "" then
        lines[#lines + 1] = current
        current = word
      else
        current = candidate
      end
    end
    if current ~= "" then
      lines[#lines + 1] = current
    end
    if #lines > 0 then
      lines[#lines + 1] = _("Tap the top of the screen for the menu.")
      lines[#lines + 1] = _("Tap elsewhere to try again.")
    end
    return lines
  end
  _with_0.draw_error = function(self, target, x, y)
    local face = Font:getFace("smallinfofont")
    local max_w = math.max(120, self.w - 40)
    local lines = self:error_lines(self.error, face, max_w)
    local line_h = face.size + 4
    local box_h = #lines * line_h + 24
    target:paintRect(x + 10, y + 40, self.w - 20, box_h, Blitbuffer.COLOR_WHITE)
    local top = y + 40 + 12 + face.size
    for i, line in ipairs(lines) do
      local color
      if i > #lines - 2 then
        color = Blitbuffer.COLOR_DARK_GRAY
      else
        color = Blitbuffer.COLOR_BLACK
      end
      RenderText:renderUtf8Text(target, x + 20, top + (i - 1) * line_h, face, line, true, false, color)
    end
  end
  _with_0.paintTo = function(self, target, x, y)
    if x == nil then
      x = 0
    end
    if y == nil then
      y = 0
    end
    if self.error then
      target:paintRect(x, y, self.w, self.h, Blitbuffer.COLOR_WHITE)
      self:draw_error(target, x, y)
      return 
    end
    if not (self.buffer) then
      return 
    end
    target:paintRect(x, y, self.w, self.h, Blitbuffer.COLOR_WHITE)
    local mx = self.margin_x or 0
    local my = self.margin_y or 0
    local limit = max(0, self.h - my)
    local visible_h = min(limit, max(0, self.page_h))
    if visible_h > 0 then
      target:blitFrom(self.buffer, x + mx, y + my, 0, 0, self.buffer.w, visible_h)
    end
    if self.pages > 0 and self.footer_visible then
      return self:draw_indicator(target, x, y)
    end
  end
  _with_0.onShow = function(self)
    UIManager:setDirty(self, "full")
    return true
  end
  _with_0.onSuspend = function(self)
    return true
  end
  _with_0.onResume = function(self)
    return true
  end
  _with_0.onExit = function(self)
    return Gabc_engine.close()
  end
  _with_0.onShowingReader = function(self)
    if self.top_menu then
      self:close_top_menu()
    end
    return self:onClose()
  end
  _with_0.restore_rotation = function(self)
    if not (self.original_rotation) then
      return false
    end
    if self.rotation_restored then
      return false
    end
    if Screen:getRotationMode() == self.original_rotation then
      return false
    end
    self.rotation_restored = true
    Screen:setRotationMode(self.original_rotation)
    return UIManager:setDirty(nil, "full")
  end
  _with_0.onClose = function(self)
    self:restore_rotation()
    if self.on_closed then
      self:on_closed()
    end
    UIManager:close(self)
    return true
  end
  _with_0.onCloseWidget = function(self)
    self:restore_rotation()
    self.ges_events = { }
    if self.top_menu then
      self:close_top_menu()
    end
    self.buffer = nil
    Gabc_engine.close()
    UIManager:setDirty(nil, "full")
    collectgarbage()
    return true
  end
  _with_0.onTap = function(self, _, g)
    local pos = g.pos
    local px = pos.x or pos[1]
    local py = pos.y or pos[2]
    if self:in_menu_zone(px, py) then
      self:show_top_menu()
      return true
    end
    if self.error then
      return self:reopen()
    end
    if self:in_footer_zone(px, py) then
      if not (self.footer_visible) then
        return self:toggle_footer()
      end
      local rect = self:bar_dimen()
      local ratio = 0
      if rect and rect.w > 0 then
        ratio = (px - rect.x) / rect.w
      end
      self:go_to_ratio(max(0, min(1, ratio)))
      return true
    end
    if px < self.w / 2 then
      return self:turn(-1)
    end
    return self:turn(1)
  end
  _with_0.onSwipe = function(self, _, g)
    if self:menu_gesture(g) then
      return self:show_top_menu()
    end
    local _exp_0 = g.direction
    if "west" == _exp_0 then
      self:turn(1)
    elseif "east" == _exp_0 then
      self:turn(-1)
    end
    return true
  end
  _with_0.onHold = function(self, _, g)
    if g and g.pos then
      local pos = g.pos
      local px = pos.x or pos[1]
      local py = pos.y or pos[2]
      if self.footer_visible and self:in_footer_zone(px, py) then
        return self:toggle_footer()
      end
    end
    return true
  end
  _with_0.onGabcClose = function(self)
    return self:onClose()
  end
  _with_0.onGabcPrev = function(self)
    return self:turn(-1)
  end
  _with_0.onGabcNext = function(self)
    return self:turn(1)
  end
  Viewer = _with_0
end
return Viewer
