-- GABC viewer plugin: KOReader's "Open with" entry, file association and
-- history integration, plus a menu entry. The viewer itself lives in
-- gabc_viewer.moon and the engine in gabc_engine.moon.

DataStorage = require "datastorage"
DocumentRegistry = require "document/documentregistry"
Event = require "ui/event"
InfoMessage = require "ui/widget/infomessage"
PathChooser = require "ui/widget/pathchooser"
ReadHistory = require "readhistory"
UIManager = require "ui/uimanager"
WidgetContainer = require "ui/widget/container/widgetcontainer"
util = require "util"
_ = require "gettext"
Gabc_engine = require "gabc_engine"
Settings = require "gabc_settings"

EXTENSIONS = {
  gabc: true
}

-- KOReader's PluginLoader restaure package.path après avoir chargé chaque
-- main.lua : les chemins du sous-module engine/ posés par main.lua disparaissent
-- avant les require différés du moteur (exsurge n'est chargé qu'au premier
-- rendu). On les rétablit à l'initialisation, une seule fois par chemin.
ensure_engine_path = (root) ->
  return unless root
  marker = root .. "/engine/?.lua"
  unless package.path\find marker, 1, true
    package.path = marker .. ";" .. root .. "/engine/?/init.lua;" .. package.path

-- The open viewer is the target of the menu's "Rotate 90°" entry and is
-- cleared when it closes, so a stale widget is never reused after the engine
-- has stopped.
active_viewer = nil

is_supported = (path) ->
  return false unless path
  suffix = util.getFileNameSuffix(path)\lower!
  EXTENSIONS[suffix] == true

Gabc = with WidgetContainer\extend
  name: "gabc"
  is_doc_only: false
  fullname: _("GABC viewer")

  .init = =>
    ensure_engine_path @path
    @ui.menu\registerToMainMenu @
    DocumentRegistry\addAuxProvider
      provider_name: @fullname
      provider: @name
      order: 42 -- distinct from archiveviewer (40), score (41), gabc (42)
      disable_file: false
      disable_type: false
    -- Same "Open with… → Always" association as score.koplugin, for .gabc.
    for suffix in pairs EXTENSIONS
      unless DocumentRegistry\getProviders "file." .. suffix
        @associate_type suffix

  .isFileTypeSupported = (file) => is_supported file

  .openFile = (file) => @open_gabc file

  .open_gabc = (path) =>
    plugin = @
    Viewer = require "gabc_viewer"
    viewer = Viewer\new
      path: path
      -- The top menu's general tab is built from the UI that opened the
      -- viewer: FileManager and ReaderUI register their main-menu widgets
      -- with `ui = self`, so history/favorites callbacks keep working.
      parent_ui: @ui
      on_opened: -> plugin\record_opened path
      on_closed: -> plugin\unregister_viewer viewer
    @register_viewer viewer
    UIManager\show viewer

  .get_active_viewer = => active_viewer

  .register_viewer = (viewer) => active_viewer = viewer

  .unregister_viewer = (viewer) =>
    active_viewer = nil if active_viewer == viewer

  -- The same key and shape as the global choice of "Open with…".
  .associate_type = (suffix) =>
    providers = G_reader_settings\readSetting "provider", {}
    return if providers[suffix]
    providers[suffix] = @name
    G_reader_settings\saveSetting "provider", providers
    G_reader_settings\flush!

  .associate_file = (path) =>
    return unless DocumentRegistry\getProviders path
    DocumentRegistry\setProvider path, {provider: @name}, false

  -- Record the GABC in KOReader's history like a book, but leave lastfile on
  -- the last ordinary document (reader.lua would not use an auxiliary provider).
  .record_opened = (path) =>
    @associate_file path
    ReadHistory\addItem path
    return unless is_supported G_reader_settings\readSetting "lastfile"
    last = nil
    for entry in *ReadHistory.hist
      if entry.select_enabled and not is_supported entry.file
        last = entry.file
        break
    if last
      G_reader_settings\saveSetting "lastfile", last
    else
      G_reader_settings\delSetting "lastfile"
    G_reader_settings\flush!

  .choose_file = =>
    UIManager\show PathChooser\new
      select_directory: false
      select_file: true
      path: DataStorage\getDataDir!
      file_filter: is_supported
      onConfirm: (file_path) -> @open_gabc file_path

  .onExit = => Gabc_engine.close!

  .about = =>
    UIManager\show InfoMessage\new
      text: "GABC viewer — #{Gabc_engine.version!}"
      modal: true
      timeout: 10

  -- Menu changes are written to G_reader_settings by gabc_settings; a viewer
  -- that is open reloads them from the broadcast. Without a viewer the event
  -- reaches nobody and the value is ready for the next file.
  .notify_settings = (reason) =>
    UIManager\broadcastEvent Event\new "GabcSettingsChanged", reason

  .rotate_gabc = =>
    viewer = @get_active_viewer!
    viewer\rotate_view! if viewer

  .addToMainMenu = (menu_items) =>
    plugin = @
    settings = Settings.menu_items ((reason) -> plugin\notify_settings reason),
      {on_rotate: -> plugin\rotate_gabc!}
    -- Rotation needs an open viewer; the viewer's own GABC tab always has one.
    for item in *settings
      item.select_enabled_func = -> plugin\get_active_viewer! != nil if item.text == _("Rotate 90°")
    menu_items.gabc_viewer =
      text: @fullname
      sorting_hint: "more_tools"
      sub_item_table: {
        {text: _("Open a GABC file…"), callback: -> @choose_file!}
        {text: _("GABC settings"), sub_item_table: settings}
        {text: _("About / version"), callback: -> @about!}
      }

return Gabc
