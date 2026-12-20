-- Focused host-side checks of the harmonised GABC menu and of KOReader's
-- menu tap zones.
--   timeout 30 luajit test/gabc_menu_spec.lua
--
-- No KOReader is started: the widgets are tiny stubs, the settings live in a
-- fake G_reader_settings, and the tap zones come from a fake G_defaults.
local screen = {
    DEVICE_ROTATED_UPRIGHT = 0, DEVICE_ROTATED_CLOCKWISE = 1,
    DEVICE_ROTATED_UPSIDE_DOWN = 2, DEVICE_ROTATED_COUNTER_CLOCKWISE = 3,
    getRotationMode = function() return 0 end,
    setRotationMode = function() end,
    getWidth = function() return 600 end,
    getHeight = function() return 800 end,
    getSize = function() return { w = 600, h = 800 } end,
    scaleBySize = function(x) return x end,
}
local function mod(name, value) package.loaded[name] = value end

mod("device", {
    screen = screen,
    hasKeys = function() return false end,
    isTouchDevice = function() return true end,
    hasKaleidoWfm = function() return false end,
})
mod("ui/font", { getFace = function() return { size = 12 } end })
mod("ui/geometry", { new = function(_, opts) return opts or {} end })
mod("ui/gesturerange", { new = function(_, opts) return opts or {} end })
mod("ui/rendertext", {
    sizeUtf8Text = function() return { x = 20 } end,
    renderUtf8Text = function() end,
})
mod("ffi/blitbuffer", {
    COLOR_WHITE = 1, COLOR_BLACK = 0, COLOR_DARK_GRAY = 2,
})
mod("ui/widget/container/centercontainer", { new = function(_, opts) return opts or {} end })
mod("ui/widget/container/inputcontainer", { extend = function(_, t) return t end })
mod("ui/widget/container/widgetcontainer", { extend = function(_, t) return t end })
mod("ui/widget/container/framecontainer", { new = function() return {} end })
mod("ui/widget/container/movablecontainer", { new = function() return {
    getMovedOffset = function() return nil end, setMovedOffset = function() end,
} end })
mod("ui/widget/buttontable", { new = function() return { getSize = function() return { h = 1 } end } end })
mod("ui/widget/horizontalgroup", { new = function() return { getSize = function() return { h = 1 } end } end })
mod("ui/widget/verticalgroup", { new = function() return { getSize = function() return { h = 1 } end } end })
mod("ui/widget/numberpickerwidget", { new = function() return { getValue = function() return 100 end } end })
mod("ui/widget/textwidget", { new = function() return {} end })
mod("ui/widget/titlebar", { new = function() return {} end })
mod("ui/size", { padding = { default = 1, large = 2 }, radius = { window = 1 } })
local dialog_class
mod("ui/widget/focusmanager", {
    extend = function(_, fields)
        local cls = {
            new = function(_, opts) return setmetatable(opts, { __index = cls }) end,
        }
        for k, v in pairs(fields) do cls[k] = v end
        dialog_class = cls
        return cls
    end,
})
local last_touch
mod("ui/widget/touchmenu", {
    new = function(_, opts) last_touch = opts; return { last_index = 1 } end,
})
local events = {}
mod("ui/event", {
    new = function(_, name, ...)
        return { name = name, args = { ... } }
    end,
})
mod("ui/uimanager", {
    show = function() end,
    close = function() end,
    setDirty = function() end,
    broadcastEvent = function(_, event) events[#events + 1] = event end,
})
mod("gettext", function(text) return text end)
mod("util", { getFileNameSuffix = function(path) return path:match("[^.]+$") or "" end })
mod("datastorage", { getDataDir = function() return "/tmp" end })
mod("document/documentregistry", {
    addAuxProvider = function() end, getProviders = function() end,
    setProvider = function() end,
})
mod("readhistory", { addItem = function() end, hist = {} })
mod("ui/widget/infomessage", { new = function() return {} end })
mod("ui/widget/pathchooser", { new = function() return {} end })
mod("gabc_engine", {
    version = function() return "fake" end,
    set_sizes = function() end, open = function() return 1 end,
    page = function() return nil, nil end, close = function() end,
})

local saved = {}
G_reader_settings = {
    readSetting = function(_, key, default)
        local value = saved[key]
        if value == nil then return default end
        return value
    end,
    saveSetting = function(_, key, value) saved[key] = value end,
    delSetting = function(_, key) saved[key] = nil end,
    flush = function() end,
}

-- Distinctive ratios: the extension reaches y=200, far below a 60 px strip.
local menu_zones = {
    DTAP_ZONE_MENU = { x = 0, y = 0, w = 1, h = 0.12 },
    DTAP_ZONE_MENU_EXT = { x = 0.25, y = 0, w = 0.5, h = 0.25 },
}
G_defaults = { readSetting = function(_, key) return menu_zones[key] end }

local Gabc = require("gabc_main")
local Settings = require("gabc_settings")
local Viewer = require("gabc_viewer")
-- The dialog layout is irrelevant to these checks.
dialog_class.build = function() end

-- No private settings button or dialog survives: every setting is a menu row.
assert(Viewer.get_settings_icon == nil and Viewer.icon_dimen == nil
    and Viewer.in_icon_zone == nil and Viewer.show_size_dialog == nil,
    "the bottom-right settings icon helpers still exist")
assert(Gabc.show_size_dialog == nil, "the plugin still has a private settings dialog")

local function collect(items, texts)
    for _, item in ipairs(items) do
        texts[item.text] = item
        if item.sub_item_table then collect(item.sub_item_table, texts) end
    end
    return texts
end

local settings_texts = {
    "Sizes…", "Reset sizes", "Rotate 90°", "Show position bar",
    "Red staff lines", "Staff line color", "Bar break preference",
    "Rubric annotation size", "Drop cap lines", "Drop cap image",
}
local root = {}
Gabc:addToMainMenu(root)
local plugin_items = collect(root.gabc_viewer.sub_item_table, {})
for _, text in ipairs({ "Open a GABC file…", "GABC settings", "About / version" }) do
    assert(plugin_items[text], "missing plugin menu entry: " .. text)
end
for _, text in ipairs(settings_texts) do
    assert(plugin_items[text], "missing plugin setting: " .. text)
end
assert(plugin_items["Show position bar"].checked_func,
    "the position bar is not a checkbox")
assert(plugin_items["Rotate 90°"].select_enabled_func,
    "rotation must be disabled without an open viewer")
assert(plugin_items["Rotate 90°"].select_enabled_func() == false,
    "rotation must be disabled without an open viewer")
print("OK: plugin main menu exposes every GABC setting")

-- The GABC tab of the viewer's top menu carries the same settings.
local viewer = setmetatable({
    last_top_tab = 1, w = 600, h = 800, path = "x.gabc", pages = 1,
    footer_visible = true, note_scale = 100, text_scale = 100, nabc_scale = 100,
}, { __index = Viewer })
viewer:show_top_menu()
local tab_items = collect(last_touch.tab_item_table[1], {})
for _, text in ipairs(settings_texts) do
    assert(tab_items[text], "missing GABC tab entry: " .. text)
end
assert(tab_items["Show position bar"].checked_func,
    "the GABC tab's position bar is not a checkbox")
print("OK: GABC tab exposes every GABC setting")

-- Tap zones are proportional to the screen and come from G_defaults.
viewer.menu_zones = viewer:read_menu_zones()
assert(viewer.menu_zones[1] == menu_zones.DTAP_ZONE_MENU
    and viewer.menu_zones[2] == menu_zones.DTAP_ZONE_MENU_EXT,
    "the viewer did not read DTAP_ZONE_MENU from G_defaults")
assert(viewer:in_menu_zone(300, 180) and not viewer:in_menu_zone(30, 180)
    and not viewer:in_menu_zone(400, 300),
    "the menu zones must follow the screen ratios")
local opened, turned, navigated = 0, nil, nil
function viewer:show_top_menu() opened = opened + 1; return true end
function viewer:turn(delta) turned = delta; return true end
function viewer:go_to_ratio(ratio) navigated = ratio; return true end
function viewer:in_footer_zone(_, py) return py >= 760 end
function viewer:bar_dimen() return { x = 200, y = 790, w = 360, h = 3 } end
viewer:onTap(nil, { pos = { x = 300, y = 180 } })
assert(opened == 1, "a tap in DTAP_ZONE_MENU_EXT must open the menu")
viewer:onTap(nil, { pos = { x = 30, y = 300 } })
assert(opened == 1 and turned == -1,
    "a tap outside the menu zones must still turn the page back")
viewer:onTap(nil, { pos = { x = 300, y = 790 } })
assert(navigated ~= nil and opened == 1,
    "a tap on the position bar must navigate, not open the menu")
viewer:onTap(nil, { pos = { x = 580, y = 790 } })
assert(navigated ~= nil and opened == 1,
    "the former settings-icon corner must navigate too")
viewer:onSwipe(nil, { direction = "south", start_pos = { x = 300, y = 180 } })
assert(opened == 2, "swipe down inside the menu zones must open the menu")
viewer:onSwipe(nil, { direction = "south", start_pos = { x = 30, y = 300 } })
assert(opened == 2, "swipe down outside the menu zones must not open the menu")
print("OK: KOReader menu zones preserve paging and the position bar")

-- With neither G_defaults nor a defaults module supplying the zones, the
-- viewer must fall back to KOReader's own ratios. Regression: the constants
-- were declared after menu_zones, so the generated Lua read nil globals.
local saved_defaults_module = package.loaded["defaults"]
local saved_G_defaults = G_defaults
G_defaults = nil
mod("defaults", {})
viewer.menu_zones = viewer:read_menu_zones()
local fallback = {
    { x = 0, y = 0, w = 1, h = 1 / 8 },
    { x = 1 / 4, y = 0, w = 2 / 4, h = 1 / 5 },
}
for i, zone in ipairs(viewer.menu_zones) do
    assert(type(zone) == "table", "missing fallback menu zone " .. i)
    for _, field in ipairs({ "x", "y", "w", "h" }) do
        assert(zone[field] == fallback[i][field],
            string.format("fallback zone %d.%s: got %s, expected %s",
                i, field, tostring(zone[field]), tostring(fallback[i][field])))
    end
end
assert(viewer:in_menu_zone(300, 80) and not viewer:in_menu_zone(30, 120),
    "the fallback menu zones must still cover the top band")
G_defaults = saved_G_defaults
package.loaded["defaults"] = saved_defaults_module
print("OK: menu zones fall back to KOReader defaults")

-- Menu actions persist and tell an open viewer what to refresh.
local function last_event()
    local event = events[#events]
    assert(event and event.name == "GabcSettingsChanged", "no GabcSettingsChanged event")
    return event.args[1]
end
assert(plugin_items["Show position bar"].checked_func() == true,
    "position bar must default to visible")
plugin_items["Show position bar"].callback()
assert(saved[Settings.FOOTER_KEY] == false, "the menu did not hide the footer")
assert(plugin_items["Show position bar"].checked_func() == false,
    "the checkbox did not follow the setting")
assert(last_event() == "visual", "the footer only needs a repaint")
plugin_items["Show position bar"].callback()
assert(saved[Settings.FOOTER_KEY] == true, "the menu did not restore the footer")

-- Lignes de portée : rouges par défaut, couleur réglable ; tout changement
-- demande une nouvelle gravure.
assert(plugin_items["Red staff lines"].checked_func() == true,
    "staff lines must default to red")
plugin_items["Red staff lines"].callback()
assert(saved[Settings.STAFF_RED_KEY] == false,
    "the menu did not disable red staff lines")
assert(plugin_items["Red staff lines"].checked_func() == false,
    "the staff-line checkbox did not follow the setting")
assert(Settings.staff_line_color() == "#000000",
    "a disabled staff-line red must pass black to the engine")
assert(last_event() == "layout", "the staff-line colour must re-engrave")
plugin_items["Red staff lines"].callback()
assert(saved[Settings.STAFF_RED_KEY] == true, "the menu did not restore red staff lines")

local colors = plugin_items["Staff line color"].sub_item_table_func()
assert(#colors == 5 and colors[1].checked_func(),
    "the colour submenu must offer the presets plus a custom entry")
colors[2].callback()
assert(saved[Settings.STAFF_COLOR_KEY] == "#8b0000", "the colour preset was not saved")
assert(last_event() == "layout", "the staff-line colour must re-engrave")
Settings.save_staff_line_color(Settings.DEFAULT_STAFF_COLOR)

-- Préférence de coupure aux barres : quatre valeurs entières, 1 par défaut.
local break_entries = plugin_items["Bar break preference"].sub_item_table_func()
assert(#break_entries == 4 and break_entries[2].checked_func(),
    "bar break preference must offer 0..3 with 1 checked by default")
break_entries[1].callback()
assert(Settings.get_bar_break_preference() == 0,
    "the bar break preference was not saved")
assert(last_event() == "layout", "the bar break preference must re-engrave")
Settings.save_bar_break_preference(1)

-- Taille des annotations de rubrique (<alt>) : cinq choix, 100 % par défaut.
local alt_entries = plugin_items["Rubric annotation size"].sub_item_table_func()
assert(#alt_entries == 5 and alt_entries[3].checked_func(),
    "rubric annotation size must offer five values with 100 % checked")
alt_entries[2].callback()
assert(Settings.get_rubric_alt() == 80,
    "the rubric annotation size was not saved")
assert(last_event() == "layout", "the rubric annotation size must re-engrave")
Settings.save_rubric_alt(Settings.DEFAULT_RUBRIC_ALT)

-- Lettrine : choix « depuis le GABC », aucune, N lignes ; image facultative.
local line_entries = plugin_items["Drop cap lines"].sub_item_table_func()
assert(#line_entries == 8, "the drop cap lines submenu must offer auto, none and 1..6")
assert(line_entries[1].checked_func(), "drop cap lines must default to the GABC header")
line_entries[4].callback()  -- 2 lines
assert(Settings.get_dropcap_lines() == 2, "the drop cap line count was not saved")
assert(last_event() == "layout", "the drop cap line count must re-engrave")
local image_entries = plugin_items["Drop cap image"].sub_item_table_func()
assert(#image_entries == 2, "the drop cap image submenu must offer none and choose")
Settings.save_dropcap_image("/tmp/lettrine.png")
assert(Settings.get_dropcap_image() == "/tmp/lettrine.png", "the drop cap image was not saved")
assert(#plugin_items["Drop cap image"].sub_item_table_func() == 3,
    "the chosen image must appear in the submenu")
image_entries[1].callback()
assert(Settings.get_dropcap_image() == nil, "the drop cap image was not cleared")
assert(last_event() == "layout", "clearing the drop cap image must re-engrave")
Settings.save_dropcap_lines(nil)

Settings.save(Settings.NOTE_KEY, 150)
plugin_items["Reset sizes"].callback()
assert(Settings.get_note() == 100 and Settings.get_text() == 100
    and Settings.get_nabc() == 100, "Reset sizes did not restore 100 %")
assert(last_event() == "layout", "resetting sizes must re-engrave")

local dialog = plugin_items["Sizes…"].callback()
assert(dialog.title_text == "Sizes" and #dialog.fields == 3,
    "the menu no longer opens the shared Sizes dialog")
assert(dialog.fields[1].text == "Notes" and dialog.fields[2].text == "Text"
    and dialog.fields[3].text == "NABC", "the dialog lost a size field")
dialog.callback(120, 90, 150)
assert(Settings.get_note() == 120 and Settings.get_text() == 90
    and Settings.get_nabc() == 150, "the dialog did not save all three sizes")
assert(last_event() == "layout", "applying sizes must re-engrave")

local rotated = 0
function viewer:rotate_view() rotated = rotated + 1; return true end
Gabc:register_viewer(viewer)
assert(plugin_items["Rotate 90°"].select_enabled_func() == true,
    "rotation must be enabled with an open viewer")
plugin_items["Rotate 90°"].callback()
assert(rotated == 1, "Rotate 90° did not reach the active viewer")
Gabc:unregister_viewer(viewer)
assert(plugin_items["Rotate 90°"].select_enabled_func() == false,
    "rotation must be disabled once the viewer is closed")
print("OK: menu checkboxes, dialog and Rotate 90° persist and notify the viewer")
print("OK: gabc_menu")
