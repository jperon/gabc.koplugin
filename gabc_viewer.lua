local Blitbuffer = require("ffi/blitbuffer")
local CenterContainer = require("ui/widget/container/centercontainer")
local Device = require("device")
local Font = require("ui/font")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local IconWidget = require("ui/widget/iconwidget")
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
local TOP_STRIP = 60
local ICON_SIZE = 32
local ICON_NAME = "appbar.settings"
local ICON_MARGIN = 14
local ICON_TAP_FACTOR = 1.5
local BAR_HEIGHT = 3
local MARGIN_DP = 15
local Viewer
do
  local _with_0 = InputContainer:extend({
    name = "gabc_viewer",
    covers_fullscreen = true
  })
  _with_0.init = function(self)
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
    self.footer_visible = Settings.get_footer_visible()
    Gabc_engine.set_sizes(self.note_scale / 100, self.text_scale / 100, self.nabc_scale / 100)
    local pages, err = Gabc_engine.open(self.path, self.w, self.h, self:footer_height(), self.margin_x, self.margin_y)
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
    Gabc_engine.set_sizes(self.note_scale / 100, self.text_scale / 100, self.nabc_scale / 100)
    local pages, err = Gabc_engine.open(self.path, self.open_w, self.open_h, self:footer_height(), self.margin_x, self.margin_y)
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
  _with_0.show_size_dialog = function(self)
    local viewer = self
    local on_apply
    on_apply = function(note, text)
      viewer.note_scale = note
      viewer.text_scale = text
      return viewer:apply_sizes()
    end
    local rotate_ctx = {
      on_rotate = function()
        return viewer:rotate_view()
      end
    }
    self.size_dialog = Settings.show_dialog(on_apply, (function()
      self.size_dialog = nil
    end), rotate_ctx)
    return true
  end
  _with_0.show_nabc_dialog = function(self)
    local viewer = self
    local on_apply
    on_apply = function(nabc)
      viewer.nabc_scale = nabc
      return viewer:apply_sizes()
    end
    self.nabc_dialog = Settings.show_nabc_dialog(on_apply, (function()
      self.nabc_dialog = nil
    end))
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
    local tab_item_table = {
      {
        icon = "appbar.settings",
        text = _("GABC"),
        {
          text = _("Note and text size…"),
          callback = function()
            return viewer:show_size_dialog()
          end
        },
        {
          text = _("NABC neume size…"),
          callback = function()
            return viewer:show_nabc_dialog()
          end
        },
        {
          text = _("Show/hide position bar"),
          callback = function()
            return viewer:toggle_footer()
          end
        }
      },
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
    local size = max(Screen:scaleBySize(ICON_SIZE), Font:getFace("smallinfofont").size)
    return size + ICON_MARGIN
  end
  _with_0.get_settings_icon = function(self)
    if not (self.settings_icon) then
      self.settings_icon = IconWidget:new({
        icon = ICON_NAME,
        width = Screen:scaleBySize(ICON_SIZE),
        height = Screen:scaleBySize(ICON_SIZE)
      })
    end
    return self.settings_icon
  end
  _with_0.icon_dimen = function(self)
    local size = Screen:scaleBySize(ICON_SIZE)
    return Geom:new({
      x = self.w - size - ICON_MARGIN,
      y = self.h - size - ICON_MARGIN,
      w = size,
      h = size
    })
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
    local icon = self:icon_dimen()
    local left = math.floor(x + width + 2 * ICON_MARGIN + 5)
    local right = math.floor(x + icon.x - ICON_MARGIN)
    local bar_w = right - left
    if bar_w < 8 then
      return nil
    end
    local bar_h = max(2, Screen:scaleBySize(BAR_HEIGHT))
    return Geom:new({
      x = left,
      y = math.floor(y + icon.y + icon.h / 2 - bar_h / 2),
      w = bar_w,
      h = bar_h
    })
  end
  _with_0.draw_indicator = function(self, target, x, y)
    local face = Font:getFace("smallinfofont")
    local text = self:indicator_text()
    local width = math.floor((RenderText:sizeUtf8Text(0, self.w, face, text, true)).x)
    local left = x + ICON_MARGIN
    local top = y + self.h - face.size - ICON_MARGIN
    target:paintRect(left - 5, top - 3, width + 10, face.size + 8, Blitbuffer.COLOR_WHITE)
    RenderText:renderUtf8Text(target, left, top + face.size, face, text, true, false, Blitbuffer.COLOR_BLACK)
    local icon = self:get_settings_icon()
    local dimen = self:icon_dimen()
    icon:paintTo(target, x + dimen.x, y + dimen.y)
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
  _with_0.in_icon_zone = function(self, px, py)
    local dimen = self:icon_dimen()
    local half = dimen.w * ICON_TAP_FACTOR / 2
    local cx = dimen.x + dimen.w / 2
    local cy = dimen.y + dimen.h / 2
    return math.abs(px - cx) <= half and math.abs(py - cy) <= half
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
    UIManager:close(self)
    return true
  end
  _with_0.onCloseWidget = function(self)
    self:restore_rotation()
    self.ges_events = { }
    if self.top_menu then
      self:close_top_menu()
    end
    if self.size_dialog then
      UIManager:close(self.size_dialog)
      self.size_dialog = nil
    end
    if self.nabc_dialog then
      UIManager:close(self.nabc_dialog)
      self.nabc_dialog = nil
    end
    self.buffer = nil
    if self.settings_icon then
      self.settings_icon:free()
      self.settings_icon = nil
    end
    Gabc_engine.close()
    UIManager:setDirty(nil, "full")
    collectgarbage()
    return true
  end
  _with_0.onTap = function(self, _, g)
    local pos = g.pos
    local px = pos.x or pos[1]
    local py = pos.y or pos[2]
    if py < TOP_STRIP then
      self:show_top_menu()
      return true
    end
    if self.error then
      return self:reopen()
    end
    if self.footer_visible and self.pages > 0 and self:in_icon_zone(px, py) then
      self:show_size_dialog()
      return true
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
    self:show_size_dialog()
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
