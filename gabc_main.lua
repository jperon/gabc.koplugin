local DataStorage = require("datastorage")
local DocumentRegistry = require("document/documentregistry")
local Event = require("ui/event")
local InfoMessage = require("ui/widget/infomessage")
local PathChooser = require("ui/widget/pathchooser")
local ReadHistory = require("readhistory")
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local util = require("util")
local _ = require("gettext")
local Gabc_engine = require("gabc_engine")
local Settings = require("gabc_settings")
local EXTENSIONS = {
  gabc = true
}
local ensure_engine_path
ensure_engine_path = function(root)
  if not (root) then
    return 
  end
  local marker = root .. "/engine/?.lua"
  if not (package.path:find(marker, 1, true)) then
    package.path = marker .. ";" .. root .. "/engine/?/init.lua;" .. package.path
  end
end
local active_viewer = nil
local is_supported
is_supported = function(path)
  if not (path) then
    return false
  end
  local suffix = util.getFileNameSuffix(path):lower()
  return EXTENSIONS[suffix] == true
end
local Gabc
do
  local _with_0 = WidgetContainer:extend({
    name = "gabc",
    is_doc_only = false,
    fullname = _("GABC viewer")
  })
  _with_0.init = function(self)
    ensure_engine_path(self.path)
    self.ui.menu:registerToMainMenu(self)
    DocumentRegistry:addAuxProvider({
      provider_name = self.fullname,
      provider = self.name,
      order = 42,
      disable_file = false,
      disable_type = false
    })
    for suffix in pairs(EXTENSIONS) do
      if not (DocumentRegistry:getProviders("file." .. suffix)) then
        self:associate_type(suffix)
      end
    end
  end
  _with_0.isFileTypeSupported = function(self, file)
    return is_supported(file)
  end
  _with_0.openFile = function(self, file)
    return self:open_gabc(file)
  end
  _with_0.open_gabc = function(self, path)
    local plugin = self
    local Viewer = require("gabc_viewer")
    local viewer = Viewer:new({
      path = path,
      parent_ui = self.ui,
      on_opened = function()
        return plugin:record_opened(path)
      end,
      on_closed = function()
        return plugin:unregister_viewer(viewer)
      end
    })
    self:register_viewer(viewer)
    return UIManager:show(viewer)
  end
  _with_0.get_active_viewer = function(self)
    return active_viewer
  end
  _with_0.register_viewer = function(self, viewer)
    active_viewer = viewer
  end
  _with_0.unregister_viewer = function(self, viewer)
    if active_viewer == viewer then
      active_viewer = nil
    end
  end
  _with_0.associate_type = function(self, suffix)
    local providers = G_reader_settings:readSetting("provider", { })
    if providers[suffix] then
      return 
    end
    providers[suffix] = self.name
    G_reader_settings:saveSetting("provider", providers)
    return G_reader_settings:flush()
  end
  _with_0.associate_file = function(self, path)
    if not (DocumentRegistry:getProviders(path)) then
      return 
    end
    return DocumentRegistry:setProvider(path, {
      provider = self.name
    }, false)
  end
  _with_0.record_opened = function(self, path)
    self:associate_file(path)
    ReadHistory:addItem(path)
    if not (is_supported(G_reader_settings:readSetting("lastfile"))) then
      return 
    end
    local last = nil
    local _list_0 = ReadHistory.hist
    for _index_0 = 1, #_list_0 do
      local entry = _list_0[_index_0]
      if entry.select_enabled and not is_supported(entry.file) then
        last = entry.file
        break
      end
    end
    if last then
      G_reader_settings:saveSetting("lastfile", last)
    else
      G_reader_settings:delSetting("lastfile")
    end
    return G_reader_settings:flush()
  end
  _with_0.choose_file = function(self)
    return UIManager:show(PathChooser:new({
      select_directory = false,
      select_file = true,
      path = DataStorage:getDataDir(),
      file_filter = is_supported,
      onConfirm = function(file_path)
        return self:open_gabc(file_path)
      end
    }))
  end
  _with_0.onExit = function(self)
    return Gabc_engine.close()
  end
  _with_0.about = function(self)
    return UIManager:show(InfoMessage:new({
      text = "GABC viewer — " .. tostring(Gabc_engine.version()),
      modal = true,
      timeout = 10
    }))
  end
  _with_0.notify_settings = function(self, reason)
    return UIManager:broadcastEvent(Event:new("GabcSettingsChanged", reason))
  end
  _with_0.rotate_gabc = function(self)
    local viewer = self:get_active_viewer()
    if viewer then
      return viewer:rotate_view()
    end
  end
  _with_0.addToMainMenu = function(self, menu_items)
    local plugin = self
    local settings = Settings.menu_items((function(reason)
      return plugin:notify_settings(reason)
    end), {
      on_rotate = function()
        return plugin:rotate_gabc()
      end
    })
    for _index_0 = 1, #settings do
      local item = settings[_index_0]
      item.select_enabled_func = function()
        if item.text == _("Rotate 90°") then
          return plugin:get_active_viewer() ~= nil
        end
      end
    end
    menu_items.gabc_viewer = {
      text = self.fullname,
      sorting_hint = "more_tools",
      sub_item_table = {
        {
          text = _("Open a GABC file…"),
          callback = function()
            return self:choose_file()
          end
        },
        {
          text = _("GABC settings"),
          sub_item_table = settings
        },
        {
          text = _("About / version"),
          callback = function()
            return self:about()
          end
        }
      }
    }
  end
  Gabc = _with_0
end
return Gabc
