#!/bin/sh
# Test de fumée DANS L'ÉMULATEUR KOReader (Xvfb, jamais l'affichage de l'utilisateur).
#
# Usage : test/smoke_emulateur.sh [étape ...]
#   étape : "click X Y"  clic gauche (coordonnées écran 800x1100, +34 px en y réel)
#           "wait S"     attend S secondes
#           "shot NOM"   capture -> $OUT/NOM.png
#           "rotate"     bouton Rotate 90° du dialogue, rotation et re-rendu vérifiés
#           "rotation_reset" remet la rotation mémorisée à 0 (ouvertures droites)
#           "sizes"      sélecteurs à 60/60/150 + bouton Apply, puis retour à 100/100/100
#           "dialog"     ouvre le dialogue, capture, le referme
#           "footer"     barre (clic à 75 %), appui long (masquer), clic (réafficher)
#           "close"      tap en haut -> menu du haut, puis onglet gestionnaire
#                        de fichiers : fermeture et rotation restaurée
#           "history"    touche la première entrée de l'historique et vérifie la réouverture
#           "open_extra" ouvre test/extra.gabc (hors corpus) et vérifie le rendu
#           "open_nabc" ouvre un GABC du corpus à NABC et vérifie qu'il se rend
#           "open_invalid" ouvre test/invalid.gabc, vérifie le message d'erreur
#                         le menu ouvert par un tap en haut et le retour au
#                         gestionnaire de fichiers sans réouverture ni erreur Lua
#
# Le fichier ouvert est un .gabc du corpus, absolutisé via GABC_SMOKE_OPEN. Le
# visualiseur s'ouvre comme le ferait un tap dans le gestionnaire de fichiers
# (le plugin test appelle fm:openFile, seules les associations de DocumentRegistry
# sont utilisées). Le script teste LE WORKTREE COURANT : il crée temporairement
# le lien plugins/gabc.koplugin de l'émulateur vers lui, puis le restaure toujours.
# Il ne touche jamais au plugin score installé dans l'émulateur.
#
# Code de sortie : 0 = aucune erreur Lua, 1 = étape échouée, 2 = émulateur ou
# fichier introuvable / ouverture ou historique manquants.
# Variables : KOROOT (ou KOREADER_DIR), OUT, DISPLAY_NUM (98), SMOKE_W / SMOKE_H
# (800x1100).
set -u
HERE=$(cd "$(dirname "$0")/.." && pwd)
KOROOT=${KOROOT:-${KOREADER_DIR:-}}
if [ -z "$KOROOT" ]; then
  echo "ÉCHEC : KOROOT ou KOREADER_DIR requis (racine de KOReader)" >&2
  exit 2
fi
OUT=${OUT:-$HERE/tmp/viewer-smoke-$$}
D=${DISPLAY_NUM:-98}
CTRL="$HERE/tmp/viewer-smoke-ctrl-$$"
mkdir -p "$HERE/tmp" "$OUT" "$CTRL"

EMU="$KOROOT/koreader-emulator-x86_64-unknown-linux-gnu-debug/koreader"
LINK="$EMU/plugins/gabc.koplugin"
TESTPLUG="$EMU/plugins/zzgabctest.koplugin"
LOG="$OUT/emulateur.log"
LOCK="$HERE/tmp/viewer-smoke.lock"
HIST="$EMU/history.lua"
SETTINGS="$EMU/settings.reader.lua"
SAMPLE="$HERE/test/corpus/fixture-ad-te-domine-verse-1.gabc"

exec 9>"$LOCK"
flock 9

if [ ! -x "$EMU/luajit" ]; then
  echo "ÉCHEC : émulateur introuvable ($EMU)" >&2
  exit 2
fi
if [ ! -f "$SAMPLE" ]; then
  echo "ÉCHEC : GABC de test introuvable ($SAMPLE)" >&2
  exit 2
fi
if [ -e "$LINK" ] && [ ! -L "$LINK" ]; then
  echo "ÉCHEC : $LINK est un répertoire réel, refus de l'écraser" >&2
  exit 2
fi

HAD_LINK=0
ORIG=""
if [ -L "$LINK" ]; then
  HAD_LINK=1
  ORIG=$(readlink "$LINK")
fi
restore() {
  [ -n "${EPID:-}" ] && kill -- "-$EPID" 2>/dev/null
  if [ -f "$CTRL/settings.backup" ]; then
    cp "$CTRL/settings.backup" "$SETTINGS"
  fi
  if [ "$HAD_LINK" -eq 1 ]; then
    ln -sfn "$ORIG" "$LINK"
  else
    rm -f "$LINK"
  fi
  rm -rf "$TESTPLUG" "$CTRL"
  [ -n "${XPID:-}" ] && kill "$XPID" 2>/dev/null
}
trap restore EXIT INT TERM
ln -sfn "$HERE" "$LINK"

# Plugin DE TEST UNIQUEMENT : ouvre le GABC comme le gestionnaire de fichiers,
# et exécute les actions demandées dans $CTRL. Il disparaît avec le trap.
mkdir -p "$TESTPLUG"
cat > "$TESTPLUG/_meta.lua" <<'META'
return {
  name = "zzgabctest",
  fullname = "GABC smoke test",
  description = "Opens a corpus GABC and drives the viewer (tests only)",
}
META
cat > "$TESTPLUG/main.lua" <<'PLUG'
local Device = require("device")
local FileManager = require("apps/filemanager/filemanager")
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local Settings = require("gabc_settings")
local Engine = require("gabc_engine")
local Test = WidgetContainer:extend{ name = "zzgabctest" }
local ctrl = os.getenv("GABC_SMOKE_CTRL")
local open_path = os.getenv("GABC_SMOKE_OPEN")
local extra_path = os.getenv("GABC_SMOKE_EXTRA")
local nabc_path = os.getenv("GABC_SMOKE_NABC")
local invalid_path = os.getenv("GABC_SMOKE_INVALID")
local Screen = Device.screen

local function find_viewer()
  for _, entry in ipairs(UIManager._window_stack) do
    local widget = entry.widget
    if widget and widget.name == "gabc_viewer" then return widget end
  end
end

local function open_other(path)
  local viewer = find_viewer()
  if viewer then
    if viewer.top_menu then viewer:close_top_menu() end
    viewer:onClose()
  end
  local fm = FileManager.instance
  if fm then fm:openFile(path) end
end

local function write_file(name, text)
  local f = io.open(ctrl .. "/" .. name, "w")
  if f then f:write(text) f:close() end
end

-- The viewer no longer owns a settings icon/dialog: the same shared dialog is
-- opened from the GABC menu tab, with the viewer as the change target.
local last_dialog
local function open_settings(viewer)
  last_dialog = Settings.show_dialog(
    function() return viewer:onGabcSettingsChanged("layout") end,
    nil,
    { on_rotate = function() return viewer:rotate_view() end }
  )
  return last_dialog
end

local function write_close_state(viewer, before, original)
  local after = Screen:getRotationMode()
  local after_count = 0
  for _, entry in ipairs(UIManager._window_stack) do
    local w = entry.widget
    if w and w.name == "gabc_viewer" then after_count = after_count + 1 end
  end
  write_file("close_state", string.format("%d %d %d %d\n",
    original or -1, before, after, after_count))
end

local function viewer_state(viewer)
  local bb = viewer.buffer
  return string.format("%d %d %d %d %d %d %d %d %d %d",
    viewer.w or -1, viewer.h or -1, viewer.open_w or -1, viewer.open_h or -1,
    bb and bb.w or -1, bb and bb.h or -1, viewer.page or -1,
    viewer.pages or -1, Screen:getRotationMode(), viewer.margin_x or 0)
end

local ffi = require("ffi")
local C = ffi.C
require("ffi/linux_input_h")

-- Coordonnées logiques vues du visualiseur pour un point de la fenêtre Xvfb
-- (décalée de 34 px en y), après les hooks d'entrée et la rotation des gestes.
local function logical_from_root(rx, ry)
  local ex = { type = C.EV_ABS, code = C.ABS_MT_POSITION_X, value = rx }
  local ey = { type = C.EV_ABS, code = C.ABS_MT_POSITION_Y, value = ry - 34 }
  Device.input:eventAdjustHook(ex)
  Device.input:eventAdjustHook(ey)
  local ges = { ges = "tap", pos = { x = ex.value, y = ey.value } }
  Device.input.gesture_detector:adjustGesCoordinate(ges)
  return ges.pos.x, ges.pos.y
end

local function tap_point_where(accept)
  for ry = 20, 1100, 10 do
    for rx = 20, 1100, 10 do
      local gx, gy = logical_from_root(rx, ry)
      if accept(gx, gy) then return rx, ry end
    end
  end
end

local function band_point(viewer)
  local top = viewer.h - viewer:footer_height()
  return tap_point_where(function(gx, gy)
    return gx >= 10 and gx <= viewer.w - 10 and gy >= top + 5 and gy <= viewer.h - 5
  end)
end

local function top_point(viewer)
  return tap_point_where(function(gx, gy)
    return gx >= 10 and gx <= viewer.w - 10 and gy >= 5 and gy < 50
  end)
end

local function bar_point(viewer, ratio)
  local rect = viewer:bar_dimen()
  if not rect then return end
  local tx = rect.x + ratio * rect.w
  local ty = rect.y + rect.h / 2
  return tap_point_where(function(gx, gy)
    return math.abs(gx - tx) <= 4 and math.abs(gy - ty) <= 4
  end)
end

local function modal_count()
  local n = 0
  for _, entry in ipairs(UIManager._window_stack) do
    local w = entry.widget
    if w and w.modal and w.name ~= "gabc_viewer" then n = n + 1 end
  end
  return n
end

local function write_footer_state(viewer, path)
  local bx, by = band_point(viewer)
  local nx, ny = bar_point(viewer, 0.75)
  local rect = viewer:bar_dimen()
  local expected = math.floor(0.75 * (viewer.pages or 0) + 0.5)
  if expected > (viewer.pages or 1) - 1 then expected = (viewer.pages or 1) - 1 end
  if expected < 0 then expected = 0 end
  local f = io.open(path, "w")
  if f then
    f:write(string.format(
      "%s %s %s %s %s %s %s %s %s %s %s %s %s\n",
      tostring(viewer.footer_visible),
      tostring(G_reader_settings:readSetting(Settings.FOOTER_KEY)),
      tostring(viewer.page), tostring(bx or -1), tostring(by or -1),
      tostring(rect and rect.x or -1), tostring(rect and rect.w or -1),
      tostring(rect and rect.y or -1), tostring(nx or -1), tostring(ny or -1),
      tostring(expected), tostring(viewer.pages or -1), tostring(modal_count())))
    f:close()
  end
end

local function widget_in_stack(widget)
  if not widget then return 0 end
  for _, entry in ipairs(UIManager._window_stack) do
    if entry.widget == widget then return 1 end
  end
  return 0
end

-- État du menu du haut, point de tap en haut et point sur l'icône du
-- gestionnaire de fichiers, calculés depuis les widgets réellement à l'écran.
local function write_top_menu_state(viewer, path)
  local menu = viewer and viewer.top_menu
  local container = viewer and viewer.top_menu_container
  local icons = {}
  for i, tab in ipairs(menu and menu.tab_item_table or {}) do
    table.insert(icons, tab.icon or "?")
  end
  local top_x, top_y = -1, -1
  if viewer then top_x, top_y = top_point(viewer) end
  local file_x, file_y
  if menu then
    for i, tab in ipairs(menu.tab_item_table) do
      if tab.icon == "appbar.filebrowser" then
        local button = menu.bar and menu.bar.icon_widgets and menu.bar.icon_widgets[i]
        local d = button and button.dimen
        if d then
          local cx, cy = d.x + d.w / 2, d.y + d.h / 2
          file_x, file_y = tap_point_where(function(gx, gy)
            return math.abs(gx - cx) <= 6 and math.abs(gy - cy) <= 6
          end)
        end
      end
    end
  end
  local fm = FileManager.instance
  local f = io.open(path, "w")
  if f then
    f:write(string.format("%d %d %d %s %s %s %s %s %d %d %d\n",
      container and widget_in_stack(container) or 0,
      widget_in_stack(viewer), #icons,
      tostring(top_x or -1), tostring(top_y or -1),
      tostring(file_x or -1), tostring(file_y or -1),
      #icons > 0 and table.concat(icons, ",") or "-",
      viewer and viewer.error and 1 or 0, fm and widget_in_stack(fm) or 0,
      viewer and viewer.parent_ui and viewer.parent_ui.menu and 1 or 0))
    f:close()
  end
end

local function rotate_via_dialog(viewer)
  local before = viewer_state(viewer)
  local dlg = open_settings(viewer)
  local clicked = false
  local buttons = dlg and dlg.button_table and dlg.button_table.buttons
  if buttons then
    for _, row in ipairs(buttons) do
      for _, cell in ipairs(row) do
        if type(cell.text) == "string" and cell.text:find("Rotate", 1, true)
          and cell.callback then
          cell.callback()
          clicked = true
          break
        end
      end
    end
  end
  write_file("rotation_state", before .. "|" .. viewer_state(viewer) .. "|"
    .. (clicked and "clicked" or "missing") .. "\n")
  if dlg then dlg:onClose() end
end

local function set_picker(dlg, index, value)
  local picker = dlg.widgets and dlg.widgets[index]
  if not picker then return false end
  picker.value = value
  picker:update()
  -- update() reconstruit le dialogue : relire le sélecteur courant.
  picker = dlg.widgets and dlg.widgets[index]
  return picker ~= nil and picker:getValue() == value
end

local function click_apply(dlg)
  local buttons = dlg and dlg.button_table and dlg.button_table.buttons
  if buttons then
    for _, row in ipairs(buttons) do
      for _, cell in ipairs(row) do
        if cell.text == "Apply" and cell.callback then
          cell.callback()
          return true
        end
      end
    end
  end
  return false
end

local function sizes_via_dialog(viewer)
  local before_buffer = viewer.buffer
  local before_pages = viewer.pages or -1
  local dlg = open_settings(viewer)
  local note_ok = set_picker(dlg, 1, 60)
  local text_ok = set_picker(dlg, 2, 60)
  local nabc_ok = set_picker(dlg, 3, 150)
  local clicked = click_apply(dlg)
  local function value(index)
    return dlg.widgets and dlg.widgets[index]
      and tostring(dlg.widgets[index]:getValue()) or "-1"
  end
  write_file("sizes_state", string.format(
    "clicked=%s pickers=%d title=%s note=%s text=%s nabc=%s saved=%s/%s/%s scales=%s/%s/%s pages=%s/%s reengraved=%s\n",
    tostring(clicked and note_ok and text_ok and nabc_ok),
    dlg.widgets and #dlg.widgets or -1, tostring(dlg.title_text),
    value(1), value(2), value(3),
    tostring(G_reader_settings:readSetting(Settings.NOTE_KEY)),
    tostring(G_reader_settings:readSetting(Settings.TEXT_KEY)),
    tostring(G_reader_settings:readSetting(Settings.NABC_KEY)),
    tostring(viewer.note_scale), tostring(viewer.text_scale),
    tostring(viewer.nabc_scale),
    tostring(before_pages), tostring(viewer.pages),
    tostring(before_buffer ~= nil and viewer.buffer ~= nil
      and viewer.buffer ~= before_buffer)))
  set_picker(dlg, 1, 100)
  set_picker(dlg, 2, 100)
  set_picker(dlg, 3, 100)
  click_apply(dlg)
  if dlg then dlg:onClose() end
end

local function write_history_xy(path)
  local fm = FileManager.instance
  local menu = fm and fm.history and fm.history.booklist_menu
  if not menu or not menu.item_dimen or not menu.item_group[1] then return end
  local header_h = 0
  if not menu.no_title and menu.title_bar then
    header_h = menu.title_bar:getHeight()
  end
  local top = menu.dimen.y + menu.border_size + header_h
  local first = menu.item_group[1]
  if not first.entry then top = top + first:getSize().h end
  local item_h = menu.item_dimen.h
  local y = top + math.floor(item_h / 2)
  local x
  if menu.display_mode_type == "mosaic" then
    x = menu.dimen.x + menu.border_size + (menu.item_margin or 0)
      + math.floor((menu.item_width or menu.item_dimen.w) / 2)
  else
    x = menu.dimen.x + menu.border_size + math.floor(menu.inner_dimen.w / 2)
  end
  local f = io.open(path, "w")
  if f then f:write(x, " ", y, "\n") f:close() end
end

function Test:init()
  -- "Ouvrir avec… → Toujours" pour .gabc, comme le ferait l'utilisateur.
  -- Écrit ici (et non au chargement du module) car les plugin inits, score
  -- compris, s'exécutent ensuite et écrivent le fournisseur du format.
  local providers = G_reader_settings:readSetting("provider", {})
  providers.gabc = "gabc"
  G_reader_settings:saveSetting("provider", providers)
  self.opened = false
  self.closed_once = false
  self.marked = false
  self.poll = function()
    -- Provider effectivement retenu pour .gabc (association "Open with").
    local viewer = find_viewer()
    if self.pending_path and viewer and viewer.path == self.pending_path then
      write_file(self.pending_name .. "_state", string.format("%s|%s|%s\n",
        tostring(viewer.pages or -1), tostring(viewer.page or -1),
        tostring(viewer.error or "")))
      if self.pending_name == "nabc" then
        local has_nabc = Engine.svg and Engine.svg:find('class="nabc', 1, true)
        write_file("nabc_has_nabc", (has_nabc and "yes" or "no") .. "\n")
      end
      if self.pending_name == "invalid" then
        self.invalid_rotation = viewer.original_rotation or -1
      end
      self.pending_path = nil
      self.pending_name = nil
    end
    if viewer and not self.marked then
      self.marked = true
      self.original_rotation = viewer.original_rotation or -1
      local p = G_reader_settings:readSetting("provider", {})
      write_file("provider_state", tostring(p.gabc) .. "\n")
    end
    -- Le visualiseur se ferme désormais par l'onglet gestionnaire de fichiers :
    -- on note sa disparition pour l'étape "history".
    if self.marked and not viewer and not self.closed_once then
      self.closed_once = true
    end
    if self.closed_once and viewer and not self.reopened then
      self.reopened = true
      write_file("reopened", "yes\n")
    end
    for _, name in ipairs({ "rotate", "rotation_reset", "sizes", "close_check",
      "dialog", "dialog_close", "footer_reset", "footer_state", "footer_park",
      "topmenu_state", "history", "open_extra", "open_nabc", "open_invalid" }) do
      local path = ctrl .. "/" .. name
      local f = io.open(path, "r")
      if f then
        f:close()
        os.remove(path)
        if name == "rotate" then
          if viewer then rotate_via_dialog(viewer) end
        elseif name == "rotation_reset" then
          -- La rotation reste mémorisée par le visualiseur : on la remet à 0
          -- pour que les ouvertures suivantes (captures) soient droites.
          Settings.save_rotation(Screen.DEVICE_ROTATED_UPRIGHT)
        elseif name == "sizes" then
          if viewer then sizes_via_dialog(viewer) end
        elseif name == "close_check" then
          -- Vérifie la fermeture déjà faite par l'onglet gestionnaire de
          -- fichiers du menu du haut (en cas d'erreur, on a mémorisé la
          -- rotation d'origine à l'ouverture du GABC invalide).
          local original = self.invalid_rotation or -1
          if original < 0 then original = self.original_rotation or -1 end
          write_close_state(viewer, Screen:getRotationMode(), original)
        elseif name == "topmenu_state" then
          write_top_menu_state(viewer, ctrl .. "/topmenu_state_out")
        elseif name == "dialog" then
          if viewer then open_settings(viewer) end
        elseif name == "dialog_close" then
          if last_dialog then last_dialog:onClose() last_dialog = nil end
        elseif name == "footer_reset" then
          if viewer then
            viewer.footer_visible = Settings.save_footer_visible(true)
            UIManager:setDirty(viewer, "ui")
          end
        elseif name == "footer_state" then
          if viewer then write_footer_state(viewer, ctrl .. "/footer_state_out") end
        elseif name == "footer_park" then
          local fp = io.open(ctrl .. "/footer_park_arg", "r")
          local avoid = fp and tonumber(fp:read("*n")) or -1
          if fp then fp:close() os.remove(ctrl .. "/footer_park_arg") end
          if viewer then
            local target = avoid > 0 and avoid - 1 or (viewer.pages or 1) - 1
            if target == avoid and target > 0 then target = 0 end
            local guard = 0
            while viewer.page > target and guard < 20 do
              viewer:turn(-1) guard = guard + 1
            end
            while viewer.page < target and guard < 20 do
              viewer:turn(1) guard = guard + 1
            end
          end
        elseif name == "history" then
          local fm = FileManager.instance
          if fm then
            local old = fm.history.booklist_menu
            if old then old:onClose() end
            fm.history:onShowHist()
            write_history_xy(ctrl .. "/history_xy")
          end
        elseif name == "open_extra" then
          if extra_path then
            self.pending_name = "extra"
            self.pending_path = extra_path
            open_other(extra_path)
          end
        elseif name == "open_nabc" then
          if nabc_path then
            self.pending_name = "nabc"
            self.pending_path = nabc_path
            open_other(nabc_path)
          end
        elseif name == "open_invalid" then
          if invalid_path then
            self.pending_name = "invalid"
            self.pending_path = invalid_path
            open_other(invalid_path)
          end
        end
      end
    end
    local fm = FileManager.instance
    if open_path and not self.opened and fm and fm["gabc"] then
      self.opened = true
      fm:openFile(open_path)
    end
    UIManager:scheduleIn(0.2, self.poll)
  end
  UIManager:scheduleIn(0.2, self.poll)
end
return Test
PLUG

# L'émulateur garde parfois "start_with = history" (et un score en première
# entrée) : il ouvrirait score_viewer avant nous. On démarre sur le gestionnaire
# de fichiers, comme pour un utilisateur qui tap dans un dossier ; réglage
# restauré par le trap.
if [ -f "$SETTINGS" ]; then
  cp "$SETTINGS" "$CTRL/settings.backup"
  python3 - "$SETTINGS" <<'PY'
import re, sys
p = sys.argv[1]
s = open(p, encoding="utf-8").read()
s = re.sub(r'(\["start_with"\]\s*=\s*)"[^"]*"', r'\1"filemanager"', s)
s = re.sub(r'(\["gabc_rotation"\]\s*=\s*)\d+', r'\g<1>0', s)
open(p, "w", encoding="utf-8").write(s)
PY
fi

# On NE passe PAS par `make run` : l'étape « Install plugins » ferait rm -rf plugins
# et écraserait notre lien. On reprend l'environnement du wrapper nix.
WRAPPER=$(ls -t /nix/store/*-koreader-run-custom-plugins/bin/koreader-run-custom-plugins 2>/dev/null | head -1)
SDL_LIB=""
WPATH=""
if [ -r "$WRAPPER" ]; then
  SDL_LIB=$(grep -o '/nix/store/[^:]*sdl3-[^:]*-lib/lib' "$WRAPPER" | head -1)
  WPATH=$(grep '^export PATH=' "$WRAPPER" | head -1 | sed 's/^export PATH=//; s/^"//; s/"$//; s/:\$PATH$//')
else
  DRV=$(ls -t /nix/store/*-koreader-run-custom-plugins.drv 2>/dev/null | head -1)
  if [ -r "$DRV" ]; then
    VALUES=$(python3 - "$DRV" <<'PY'
import re, sys
s = open(sys.argv[1]).read()
for key in ("PATH", "LD_LIBRARY_PATH"):
    m = re.search(r"export " + key + r'=\\?"([^"]*)', s)
    print(m.group(1) if m else "")
PY
)
    WPATH=$(printf '%s\n' "$VALUES" | sed -n '1p' | sed 's/:\$PATH$//')
    SDL_LIB=$(printf '%s\n' "$VALUES" | sed -n '2p' | sed 's/\${.*//')
  fi
fi
[ -n "$SDL_LIB" ] || SDL_LIB="$(find /nix/store -maxdepth 1 -type d -name '*sdl3-3.2.20-lib' | head -1)/lib"

nice -n 19 ionice -c3 Xvfb ":$D" -screen 0 1100x1500x24 -nolisten tcp >"$OUT/xvfb.log" 2>&1 &
XPID=$!
sleep 2
export DISPLAY=":$D"
unset WAYLAND_DISPLAY

: > "$OUT/launch.stamp"
setsid nice -n 19 ionice -c3 prlimit --as=3000000000 env PATH="$WPATH:$PATH" LC_MESSAGES=C SDL_VIDEODRIVER=x11 \
  EMULATE_READER_W=${SMOKE_W:-800} EMULATE_READER_H=${SMOKE_H:-1100} EMULATE_READER_DPI=160 \
  LD_LIBRARY_PATH="$SDL_LIB:${LD_LIBRARY_PATH:-}" \
  GABC_SMOKE_CTRL="$CTRL" GABC_SMOKE_OPEN="$SAMPLE" \
  GABC_SMOKE_EXTRA="$HERE/test/extra.gabc" \
  GABC_SMOKE_NABC="$HERE/test/corpus/nabc-st-gall-basic.gabc" \
  GABC_SMOKE_INVALID="$HERE/test/invalid.gabc" \
  sh -c 'cd "$1" && exec ./luajit reader.lua -d "$2"' sh "$EMU" "$HERE/test/corpus" >"$LOG" 2>&1 &
EPID=$!

i=0
while [ $i -lt 120 ]; do
  grep -q "refresh on logical rectangle" "$LOG" 2>/dev/null && break
  grep -q "luajit:" "$LOG" 2>/dev/null && break
  sleep 1; i=$((i+1))
done
sleep 3
if ! grep -q "refresh on logical rectangle" "$LOG"; then
  echo "ÉCHEC : l'émulateur n'a pas démarré (journal : $LOG)" >&2
  tail -15 "$LOG"; exit 2
fi
if grep -q "luajit:" "$LOG"; then
  echo "ÉCHEC : erreur Lua au démarrage (journal : $LOG)" >&2
  tail -20 "$LOG"; exit 2
fi

# L'ouverture doit entrer dans l'historique de KOReader, comme un livre.
i=0
while [ $i -lt 30 ]; do
  [ -f "$HIST" ] && [ "$HIST" -nt "$OUT/launch.stamp" ] \
    && grep -qF "fixture-ad-te-domine-verse-1.gabc" "$HIST" && break
  sleep 1; i=$((i+1))
done
if ! { [ -f "$HIST" ] && [ "$HIST" -nt "$OUT/launch.stamp" ] \
       && grep -qF "fixture-ad-te-domine-verse-1.gabc" "$HIST"; }; then
  echo "ÉCHEC : le GABC n'est pas entré dans l'historique ($HIST)" >&2
  tail -20 "$LOG"; exit 2
fi
if [ ! -s "$CTRL/provider_state" ]; then
  echo "ÉCHEC : association .gabc non vérifiée" >&2; exit 2
fi
if [ "$(cat "$CTRL/provider_state")" != "gabc" ]; then
  echo "ÉCHEC : fournisseur .gabc = $(cat "$CTRL/provider_state")" >&2; exit 2
fi
echo "OK : GABC ouvert, associé à gabc et présent dans l'historique"

for w in $(xdotool search --onlyvisible --name . 2>/dev/null); do xdotool windowmove $w 0 34; done
sleep 2
SHOT_W=${SMOKE_W:-800}
SHOT_H=${SMOKE_H:-1100}
# Capture de la fenêtre de l'émulateur seulement (elle est déplacée en 0,34) :
# l'image reflète exactement ce que voit l'utilisateur, sans les bandes noires
# de la racine Xvfb. La fenêtre garde sa taille 800x1100 dans toutes les
# rotations, le contenu tourne à l'intérieur.
shot() {
  import -window root "$OUT/$1.png" 2>/dev/null
  convert "$OUT/$1.png" -crop "${SHOT_W}x${SHOT_H}+0+34" +repage "$OUT/$1.png" 2>/dev/null
}
shot start

click() {
  xdotool mousemove "$1" "$2" click 1
  sleep 2
  NAV=$(( ${NAV:-0} + 1 ))
  shot "nav$NAV"
}
topmenu_read() {
  rm -f "$CTRL/topmenu_state_out"
  touch "$CTRL/topmenu_state"
  i=0
  while [ ! -s "$CTRL/topmenu_state_out" ] && [ $i -lt 10 ]; do sleep 1; i=$((i+1)); done
  cat "$CTRL/topmenu_state_out" 2>/dev/null
}
footer_read() {
  rm -f "$CTRL/footer_state_out"
  touch "$CTRL/footer_state"
  i=0
  while [ ! -s "$CTRL/footer_state_out" ] && [ $i -lt 10 ]; do sleep 1; i=$((i+1)); done
  cat "$CTRL/footer_state_out" 2>/dev/null
}

# Contrôle partagé par "close" et "open_invalid", tous deux fermés via l'onglet
# gestionnaire de fichiers du menu du haut.
check_closed() {
  if [ ! -s "$CTRL/close_state" ]; then
    echo "ÉCHEC : fermeture non confirmée" >&2; exit 1
  fi
  set -- $(cat "$CTRL/close_state")
  if [ "$1" = "-1" ] || [ "$3" != "$1" ] || [ "$4" != "0" ]; then
    echo "ÉCHEC : rotation d'origine non restaurée ($*)" >&2; exit 1
  fi
  echo "OK : visualiseur fermé, rotation $2 -> $3 restaurée ($1)"
}

run_step() {
  set -- $1
  case "$1" in
    click) click "$2" "$3" ;;
    wait)  sleep "$2" ;;
    shot)  shot "$2" ;;
    dialog)
      touch "$CTRL/dialog"; sleep 2
      shot dialog
      touch "$CTRL/dialog_close"; sleep 1
      ;;
    rotate)
      rm -f "$CTRL/rotation_state"
      touch "$CTRL/rotate"; sleep 4
      if [ ! -s "$CTRL/rotation_state" ]; then
        echo "ÉCHEC : rotation non déclenchée" >&2; exit 1
      fi
      STATE=$(cat "$CTRL/rotation_state")
      BEFORE=${STATE%%|*}; REST=${STATE#*|}
      AFTER=${REST%%|*}; CLICKED=${REST##*|}
      if [ "$CLICKED" != "clicked" ]; then
        echo "ÉCHEC : bouton Rotate introuvable" >&2; exit 1
      fi
      set -- $BEFORE
      BW=$1; BH=$2; BOW=$3; BOH=$4; BBW=$5; BBH=$6; BP=$7; BPG=$8; BROT=$9; BM=${10}
      set -- $AFTER
      AW=$1; AH=$2; AOW=$3; AOH=$4; ABW=$5; ABH=$6; AP=$7; APG=$8; AROT=$9; AM=${10}
      NEXT=$(( (BROT + 1) % 4 ))
      if [ "$AW" != "$BOH" ] || [ "$AH" != "$BW" ] || \
         [ "$AOW" != "$BOH" ] || [ "$AOH" != "$BW" ] || \
         [ "$ABW" != "$(( AW - 2 * AM ))" ] || [ "$BM" != "$AM" ] || \
         [ "$AROT" != "$NEXT" ] || [ "$APG" -lt 1 ]; then
        echo "ÉCHEC : rotation non répercutée ($BEFORE -> $AFTER)" >&2; exit 1
      fi
      echo "OK : rotation ${BROT} -> ${AROT}, page regravée ${AW}x${ABH} (avant ${BW}x${BBH})"
      shot rotation
      ;;
    rotation_reset)
      # La rotation mémorisée ne doit pas fuir vers les ouvertures suivantes.
      touch "$CTRL/rotation_reset"; sleep 1
      ;;
    sizes)
      rm -f "$CTRL/sizes_state"
      touch "$CTRL/sizes"; sleep 5
      if [ ! -s "$CTRL/sizes_state" ]; then
        echo "ÉCHEC : dialogue de réglages non déclenché" >&2; exit 1
      fi
      STATE=$(cat "$CTRL/sizes_state")
      CLICKED=${STATE#clicked=}; CLICKED=${CLICKED%% *}
      PICKERS=$(echo "$STATE" | sed -n 's/.* pickers=\([0-9-]*\).*/\1/p')
      TITLE=$(echo "$STATE" | sed -n 's/.* title=\([^ ]*\).*/\1/p')
      NOTE=$(echo "$STATE" | sed -n 's/.* note=\([0-9-]*\).*/\1/p')
      TEXT=$(echo "$STATE" | sed -n 's/.* text=\([0-9-]*\).*/\1/p')
      NABC=$(echo "$STATE" | sed -n 's/.* nabc=\([0-9-]*\).*/\1/p')
      SAVED=$(echo "$STATE" | sed -n 's/.* saved=\([^ ]*\).*/\1/p')
      SCALES=$(echo "$STATE" | sed -n 's/.* scales=\([^ ]*\).*/\1/p')
      REENGRAVED=$(echo "$STATE" | sed -n 's/.* reengraved=\([^ ]*\).*/\1/p')
      if [ "$CLICKED" != "true" ] || [ "$PICKERS" != "3" ] \
         || [ "$TITLE" != "Sizes" ] || [ "$NOTE" != "60" ] \
         || [ "$TEXT" != "60" ] || [ "$NABC" != "150" ] \
         || [ "$SAVED" != "60/60/150" ] || [ "$SCALES" != "60/60/150" ] \
         || [ "$REENGRAVED" != "true" ]; then
        echo "ÉCHEC : Apply ou tailles incorrectes ($STATE)" >&2; exit 1
      fi
      echo "OK : 60/60/150 appliqué via Apply dans Sizes, enregistré et page regravée"
      shot sizes
      ;;
    footer)
      touch "$CTRL/footer_reset"; sleep 1
      BEFORE=$(footer_read)
      [ -n "$BEFORE" ] || { echo "ÉCHEC : état du pied illisible" >&2; exit 1; }
      set -- $BEFORE
      if [ "$1" != "true" ] || [ "$2" != "true" ]; then
        echo "ÉCHEC : pied initial masqué ($BEFORE)" >&2; exit 1
      fi
      FX=$4; FY=$5; NX=$9; NY=${10}; EXP=${11}; PAGES=${12}
      case "$FX$FY$NX$NY$EXP$PAGES" in
        *-*) echo "ÉCHEC : géométrie du pied introuvable ($BEFORE)" >&2; exit 1 ;;
      esac
      echo "$EXP" > "$CTRL/footer_park_arg"
      if [ "$PAGES" -gt 1 ]; then
        touch "$CTRL/footer_park"; sleep 2
        PARKED=$(footer_read); set -- $PARKED; PARKPAGE=$3
        if [ "$PARKPAGE" = "$EXP" ]; then
          echo "ÉCHEC : page de départ égale à la cible ($PARKED)" >&2; exit 1
        fi
        xdotool mousemove "$NX" "$NY" click 1; sleep 2
        NAV=$(footer_read); set -- $NAV; NAVPAGE=$3
        if [ "$NAVPAGE" != "$EXP" ] || [ "$NAVPAGE" = "$PARKPAGE" ]; then
          echo "ÉCHEC : navigation à 75 % : $PARKPAGE -> $NAVPAGE, attendu $EXP" >&2; exit 1
        fi
        echo "OK : clic à 75 % de la barre -> page $PARKPAGE à $NAVPAGE / $PAGES"
        shot footer_nav
      else
        # Un chant gravé à la largeur réelle peut tenir sur une seule page :
        # la navigation au prorata n'a alors pas de cible distincte.
        NAVPAGE=$3
        echo "OK : chant d'une page, navigation au prorata sans objet"
      fi
      xdotool mousemove "$FX" "$FY" mousedown 1; sleep 1.5; xdotool mouseup 1; sleep 2
      HIDDEN=$(footer_read); set -- $HIDDEN
      if [ "$1" != "false" ] || [ "$2" != "false" ] || [ "$3" != "$NAVPAGE" ] \
         || [ "${13}" != "0" ]; then
        echo "ÉCHEC : appui long n'a pas masqué le pied ($HIDDEN)" >&2; exit 1
      fi
      echo "OK : appui long dans la bande -> masqué, aucun dialogue"
      shot footer_hidden
      xdotool mousemove "$FX" "$FY" click 1; sleep 2
      SHOWN=$(footer_read); set -- $SHOWN
      if [ "$1" != "true" ] || [ "$2" != "true" ] || [ "$3" != "$NAVPAGE" ] \
         || [ "${13}" != "0" ]; then
        echo "ÉCHEC : clic n'a pas réaffiché le pied ($SHOWN)" >&2; exit 1
      fi
      echo "OK : clic dans la bande masquée -> visible, page inchangée"
      shot footer_visible
      ;;
    close)
      rm -f "$CTRL/close_state"
      BEFORE=$(topmenu_read)
      [ -n "$BEFORE" ] || { echo "ÉCHEC : état du menu illisible" >&2; exit 1; }
      set -- $BEFORE
      if [ "$1" != "0" ] || [ "$2" != "1" ] || [ "$4" = "-1" ] || [ "$5" = "-1" ]; then
        echo "ÉCHEC : état avant ouverture du menu du haut ($BEFORE)" >&2; exit 1
      fi
      TX=$4; TY=$5
      xdotool mousemove "$TX" "$TY" click 1; sleep 2
      OPEN=$(topmenu_read)
      set -- $OPEN
      if [ "$1" != "1" ] || [ "$2" != "1" ] || [ "$3" != "3" ] \
         || [ "$6" = "-1" ] || [ "$7" = "-1" ] \
         || [ "$8" != "appbar.settings,appbar.filebrowser,appbar.menu" ] \
         || [ "${11}" != "1" ]; then
        echo "ÉCHEC : tap en haut n'a pas ouvert le menu à 3 onglets ($OPEN)" >&2
        exit 1
      fi
      echo "OK : tap en haut -> menu du haut à 3 onglets, vue conservée"
      shot menu_haut
      xdotool mousemove "$6" "$7" click 1; sleep 3
      touch "$CTRL/close_check"; sleep 2
      check_closed
      AFTER=$(topmenu_read)
      set -- $AFTER
      if [ "$1" != "0" ] || [ "$2" != "0" ] || [ "${10}" != "1" ]; then
        echo "ÉCHEC : retour au gestionnaire de fichiers après fermeture ($AFTER)" >&2
        exit 1
      fi
      if grep -q "Traceback\|attempt to\|luajit:\|stack traceback" "$LOG"; then
        echo "ÉCHEC : erreur Lua après retour au gestionnaire de fichiers" >&2
        grep -n -B1 -A8 "luajit:\|attempt to\|stack traceback" "$LOG" | head -40
        exit 1
      fi
      echo "OK : onglet gestionnaire de fichiers -> vue fermée, rotation restaurée, FM actif"
      shot menu_haut_filemanager
      ;;
    history)
      rm -f "$CTRL/history_xy" "$CTRL/reopened"
      touch "$CTRL/history"; sleep 3
      shot historique
      if [ ! -s "$CTRL/history_xy" ]; then
        echo "ÉCHEC : première entrée de l'historique introuvable" >&2; exit 1
      fi
      set -- $(cat "$CTRL/history_xy")
      xdotool mousemove "$1" "$(( $2 + 34 ))" click 1; sleep 4
      if [ ! -s "$CTRL/reopened" ]; then
        echo "ÉCHEC : le GABC ne se rouvre pas depuis l'historique" >&2
        tail -20 "$LOG"; exit 1
      fi
      echo "OK : GABC rouvert depuis l'historique"
      shot historique_rouverte
      ;;
    open_extra)
      rm -f "$CTRL/extra_state"
      touch "$CTRL/open_extra"; sleep 5
      if [ ! -s "$CTRL/extra_state" ]; then
        echo "ÉCHEC : GABC hors corpus non ouvert" >&2; exit 1
      fi
      IFS='|' read -r PAGES PAGE ERR < "$CTRL/extra_state"
      if [ "$PAGES" -lt 1 ] 2>/dev/null || [ -n "$ERR" ]; then
        echo "ÉCHEC : hors corpus pages=$PAGES erreur=$ERR" >&2; exit 1
      fi
      echo "OK : GABC hors corpus ouvert ($PAGES page(s), aucune erreur)"
      shot hors_corpus
      ;;
    open_nabc)
      rm -f "$CTRL/nabc_state" "$CTRL/nabc_has_nabc"
      touch "$CTRL/open_nabc"; sleep 5
      if [ ! -s "$CTRL/nabc_state" ]; then
        echo "ÉCHEC : GABC à NABC non ouvert" >&2; exit 1
      fi
      IFS='|' read -r PAGES PAGE ERR < "$CTRL/nabc_state"
      case "${PAGES:-}" in
        ''|*[!0-9]*|0) echo "ÉCHEC : NABC pages=$PAGES erreur=$ERR" >&2; exit 1 ;;
      esac
      if [ -n "$ERR" ]; then
        echo "ÉCHEC : NABC pages=$PAGES erreur=$ERR" >&2; exit 1
      fi
      if [ "$(cat "$CTRL/nabc_has_nabc" 2>/dev/null)" != "yes" ]; then
        echo "ÉCHEC : le SVG rendu ne contient pas de NABC" >&2; exit 1
      fi
      echo "OK : GABC à NABC rendu ($PAGES page(s), NABC présent, aucune erreur)"
      shot nabc
      ;;
    open_invalid)
      rm -f "$CTRL/invalid_state" "$CTRL/close_state"
      touch "$CTRL/open_invalid"; sleep 5
      if [ ! -s "$CTRL/invalid_state" ]; then
        echo "ÉCHEC : GABC invalide non traité" >&2; exit 1
      fi
      IFS='|' read -r PAGES PAGE ERR < "$CTRL/invalid_state"
      if [ "${PAGES:-0}" -ne 0 ] || ! printf '%s' "$ERR" | grep -q "GABC invalide"; then
        echo "ÉCHEC : message invalide inattendu (pages=$PAGES, erreur=$ERR)" >&2; exit 1
      fi
      echo "OK : GABC invalide -> message lisible, pas de plantage"
      shot invalide
      # En erreur, un tap dans la bande du haut ouvre le menu du haut : on en
      # sort par l'onglet gestionnaire de fichiers, sans relancer l'ouverture.
      INV=$(topmenu_read)
      set -- $INV
      if [ "$1" != "0" ] || [ "$2" != "1" ] || [ "$9" != "1" ] \
         || [ "$4" = "-1" ] || [ "$5" = "-1" ]; then
        echo "ÉCHEC : visualiseur en erreur avant le menu du haut ($INV)" >&2
        exit 1
      fi
      xdotool mousemove "$4" "$5" click 1; sleep 2
      INVOPEN=$(topmenu_read)
      set -- $INVOPEN
      if [ "$1" != "1" ] || [ "$2" != "1" ] || [ "$3" != "3" ] \
         || [ "$6" = "-1" ] || [ "$7" = "-1" ] \
         || [ "$8" != "appbar.settings,appbar.filebrowser,appbar.menu" ] \
         || [ "$9" != "1" ]; then
        echo "ÉCHEC : tap en haut en erreur n'a pas ouvert le menu ($INVOPEN)" >&2
        exit 1
      fi
      echo "OK : erreur + tap en haut -> menu à 3 onglets, pas de réouverture"
      shot invalide_menu
      xdotool mousemove "$6" "$7" click 1; sleep 3
      touch "$CTRL/close_check"; sleep 2
      check_closed
      AFTER=$(topmenu_read)
      set -- $AFTER
      if [ "$1" != "0" ] || [ "$2" != "0" ] || [ "${10}" != "1" ]; then
        echo "ÉCHEC : retour au gestionnaire de fichiers depuis l'erreur ($AFTER)" >&2
        exit 1
      fi
      if grep -q "Traceback\|attempt to\|luajit:\|stack traceback" "$LOG"; then
        echo "ÉCHEC : erreur Lua après retour au gestionnaire de fichiers" >&2
        grep -n -B1 -A8 "luajit:\|attempt to\|stack traceback" "$LOG" | head -40
        exit 1
      fi
      echo "OK : onglet gestionnaire de fichiers -> fermé, pas de réouverture, FM actif"
      shot invalide_filemanager
      ;;
    *) echo "étape inconnue : $*" >&2 ;;
  esac
}

if [ "$#" -eq 0 ]; then
  set -- "click 650 600" "shot page_suivante" "click 150 600" "shot page_precedente" \
       "rotate" "shot apres_rotation" "rotation_reset" "dialog" "sizes" "footer" \
       "close" "history" "open_extra" "open_nabc" "open_invalid"
fi
for etape in "$@"; do run_step "$etape"; done

sleep 3
shot final 2>/dev/null
if grep -q "Traceback\|attempt to\|luajit:\|stack traceback" "$LOG"; then
  echo "ÉCHEC : erreur dans l'émulateur (journal : $LOG)"
  grep -n -B1 -A8 "luajit:\|attempt to\|stack traceback" "$LOG" | head -40
  exit 1
fi
echo "OK : aucune erreur dans le journal ($LOG ; captures dans $OUT)"
exit 0
