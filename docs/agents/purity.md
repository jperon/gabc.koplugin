# Audit de pureté (J1) — état avant le découplage J2

Mesure reproductible : scan des 10 modules racine et des 25 modules `exsurge/`
(`.moon`, sources seules), extraction des `require`/`import … from require` et
des noms globaux lus (`G_reader_settings`, `G_defaults`, `DataStorage`,
`Device`, `Screen`, `UIManager`, `Trapper`, `ffi`, `lfs`, `_G`). `bit` est une
bibliothèque LuaJIT standard, pas une dépendance KOReader. Les modules sans
`require` externe ni global sont dits **purs** : ils ne savent rien de KOReader
et tournent sous un LuaJIT nu dès que `package.path` les voit.

| module | dépendances KOReader / globales | pur ? |
| --- | --- | --- |
| `gabc_main` | `datastorage`, `document/documentregistry`, `readhistory`, `ui/event`, `ui/uimanager`, `ui/widget/*`, `util`, `gettext` ; `G_reader_settings`, `DataStorage`, `UIManager` | non — couche KOReader |
| `gabc_viewer` | `device`, `apps/reader/readerui`, `ffi/blitbuffer`, `ui/font`, `ui/geometry`, `ui/gesturerange`, `ui/rendertext`, `ui/uimanager`, `ui/widget/*`, `gettext` ; `Device`, `Screen`, `G_defaults`, `G_reader_settings`, `UIManager` | non — couche KOReader |
| `gabc_settings` | `device`, `ffi/blitbuffer`, `ui/widget/*`, `ui/font`, `ui/geometry`, `ui/gesturerange`, `ui/size`, `ui/uimanager`, `gettext` ; `Device`, `Screen`, `G_reader_settings`, `UIManager` | non — couche KOReader |
| `gabc_font` | `ffi`, `ffi/freetype`, `ffi/freetype_h`, `ffi/loadlib`, `fontlist`, `os.getenv`, `io.open` ; `Device` (commentaire) | non — adaptateur de mesure |
| `gabc_engine` | `gettext`, `ffi/loadlib`, `ffi/mupdf`, `ffi/drawcontext`, `gabc_font`, `pcall(require,"device")` ; `Device.screen:scaleBySize`, `os.clock`, `io.open` | non — 5 points d'accroche |
| `gabc_api` | `ffi/sha2`, `libs/libkoreader-lfs`, `ffi/loadlib`, `ffi/mupdf`, `ffi/drawcontext`, `datastorage`, `G_reader_settings`, `_G`, `io.open` | non — 4 points d'accroche |
| `gabc_lookup` | `ffi/loadlib`, `lua-ljsqlite3/init`, `gabc_norm` ; `io` absent | non — 1 point d'accroche (SQLite) |
| `gabc_norm` | `ffi/sha2` (sha1) | non — 1 point d'accroche |
| `gabc_tones` | `gabc_latin` | **oui** |
| `gabc_latin` | aucun | **oui** |
| `exsurge/*` (29 modules) | seulement `exsurge.*`, `bit` et `math` | **oui**, y compris `exsurge/init` et le rendu SVG |

Chiffres : 35 modules au total ; 27 purs (2 racine + 25 `exsurge/`),
8 dépendant de KOReader (3 UI, 1 police, 4 cœur). Le cœur à rendre pur est
donc `gabc_engine`, `gabc_api`, `gabc_lookup`, `gabc_norm` ; `gabc_font`
reste un adaptateur de mesure FreeType et les trois modules UI forment la
couche KOReader.

Points d'accroche à injecter (J2) : `sha1`, `open_db`, `fs` (attributs et
`mkdir`), `data_dir`, `read_setting`, `load_font` + tailles de base + `scale`,
`rasterize`/`load_mupdf`, `tr`, `log`. L'adaptateur `gabc_koreader.moon` les
fournit tous en charges différées ; l'adaptateur pur `gabc_pure.moon` les
remplace hors KOReader (sha1 Lua, SQLite en sous-processus, police factice,
chemins `io`/`os`, journal sur la sortie standard).

## État après J2 — mesure

42 modules d'exécution `.moon` + `.lua` + `.sha256` (35 initiaux + 6
adaptateurs/registre + le CLI). Les 4 modules du cœur n'ont plus aucun
`require` KOReader : les seuls `require` restants sont `gabc_env`, `exsurge.*`,
`gabc_norm`/`gabc_latin` et la bibliothèque LuaJIT `bit`. `gabc_koreader` est
le seul endroit où sont chargés `ffi/sha2`, `libs/libkoreader-lfs`,
`lua-ljsqlite3/init`, `ffi/freetype`, `ffi/mupdf` et `G_reader_settings`.

Preuve hors KOReader : `test/pure_spec.lua` charge le cœur avec `gabc_pure`
(497/497 clés de normalisation, lookup via `sqlite3`, SVG avec police factice,
verset pointé) et vérifie qu'aucun module KOReader n'entre dans
`package.loaded`. `test/cli_smoke.sh` exécute `dev-tools/gabc_cli.lua` sous
LuaJIT nu et contrôle les quatre sorties.

Compatibilité breviarium (`cantus_support.moon`, lu en lecture seule) :
les appels `gabc_api.available/render_png`, `gabc_lookup.open/lookup/
lookup_responsory/versions/meta/close` et `gabc_tones.psalm_verse/
pointed_text/fixed` gardent leurs signatures. Aucun de ces appelants n'a été
modifié ; les specs `api_spec`, `lookup_spec`, `response_spec`, `tones_spec`,
`pointing_spec` exercent ces mêmes chemins sous l'adaptateur KOReader.

## Couches du plugin et contrat d'injection

| couche | modules | dépendances |
| --- | --- | --- |
| cœur pur | `gabc_latin`, `gabc_tones`, `gabc_norm`, `gabc_lookup`, `gabc_engine`, `gabc_api`, `exsurge/` | injectées ; aucune UI |
| registre | `gabc_env` | aucun `require` KOReader |
| adaptateur KOReader | `gabc_koreader`, `gabc_font` | `ffi`, `lfs`, SQLite, FreeType, MuPDF, réglages |
| adaptateur pur | `gabc_pure`, `gabc_sha1`, `gabc_sqlite_cli`, `gabc_fake` | LuaJIT + `bit`, `sqlite3` en sous-processus |
| UI KOReader | `main.lua`, `gabc_main`, `gabc_viewer`, `gabc_settings` | widgets, `UIManager`, `Device` |

`gabc_env.get!` fournit les dépendances au moment de l'appel. Par défaut il
charge `gabc_koreader` ; l'appelant hors KOReader fait
`require("gabc_env").set(require "gabc_pure")`. Contrat : `sha1`, `open_db`,
`fs`, `read_setting`, `data_dir`, `load_font`, `font_sizes`, `scale`,
`rasterize`, `can_rasterize`, `load_mupdf`, `tr`, `log`. L'API publique
(`gabc_api`, `gabc_lookup`, `gabc_tones`) est inchangée pour les plugins
existants.
