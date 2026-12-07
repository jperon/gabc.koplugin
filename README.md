# gabc.koplugin

Plugin KOReader qui grave le chant grégorien écrit en GABC. Le port
MoonScript/LuaJIT de la bibliothèque MIT [exsurge](https://github.com/bbloomf/exsurge)
(commit épinglé `40a2f01`, v2.8.7) produit un **SVG** ; KOReader l'ouvre avec
`require("ffi/mupdf").openDocumentFromText(svg, "svg")`, comme un PDF ou un
EPUB. Le cœur est **pur** et se réutilise hors KOReader (CLI, site redbean,
générateur d'EPUB) : les dépendances sont injectées, KOReader n'est qu'une
couche.

## Installation

Copier l'arbre complet dans `~/.config/koreader/plugins/gabc.koplugin` (ou
`custom_plugins/`) : `*.lua`, `*.moon`, `*.lua.sha256` à la racine et dans
`exsurge/`, `moonscript/`, `moonscript.lua`, `main.lua`, et les données NABC
(`exsurge/nabc/`). Omettre les `.moon`, les sidecars ou `moonscript/` empêcherait
le repli quand un `.lua` est périmé.

Dans KOReader : **Outils → Plus d'outils → GABC viewer**, ou un tap sur un
`.gabc` dans le gestionnaire de fichiers ou l'historique (association
« Ouvrir avec… → Toujours »). Tap à droite / swipe à gauche : page suivante ;
tap à gauche / swipe à droite : page précédente ; zones de menu en haut et
bouton Back comme dans les autres lecteurs. En bas : « page / pages », barre de
progression, appui court pour naviguer au prorata, appui long pour masquer.

Réglages : **GABC settings → Sizes…** (notes, texte, NABC en pourcents, avec
bornes, Reset, Apply), **Rotate 90°**, **Show position bar**, **Red staff
lines** (coché par défaut) et **Staff line color** (rouge du bréviaire
`#ff0000` par défaut, tons prédéfinis ou hexadécimal libre ; seules les lignes
de portée et supplémentaires changent, notes, clés et texte restent noirs).
Valeurs mémorisées dans `gabc_note_scale`, `gabc_text_scale`, `gabc_nabc_scale`,
`gabc_rotation`, `gabc_footer_visible`, `gabc_staff_lines_red` et
`gabc_staff_line_color`. La gravure utilise la mesure FreeType de Nimbus Roman
(famille `serif`, celle que MuPDF dessine), une marge de ≈ 3 mm, et coupe les
pages entre deux portées.

## Architecture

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
`rasterize`, `can_rasterize`, `load_mupdf`, `tr`, `log`. L'API publique est
inchangée pour les plugins existants. Audit détaillé :
`docs/agents/purity.md`.

## API pour autres plugins

Ajouter explicitement le dossier du plugin à `package.path` avant le
`require` (cela ne dépend ni de l'ordre des plugins ni d'une instance `ui.gabc`) :

```lua
local dir = "/chemin/vers/gabc.koplugin"
package.path = dir .. "/?.lua;" .. dir .. "/?/init.lua;" .. package.path
local api = require "gabc_api"
assert(api.available())
local path, err = api.render_png(gabc_source, { width_px = 600 })
```

| module | API | rôle |
| --- | --- | --- |
| `gabc_norm` | `normalize_text(text)`, `text_key(normalized)`, `key_for(text)` | normalisation DO et clé sha1/16 hex |
| `gabc_lookup` | `open(db_path)`, `handle\lookup(text, genre, prefs, context)`, `handle\lookup_responsory(text, prefs, context)`, `handle\list_invitatorium_tones(mode, opts)`, `handle\lookup_invitatorium(chant_id_or_criteria)`, `handle\lookup_invitatorium_reprise(text, opts)`, `handle\lookup_invitatorium_indication(code)` (alias `handle\invitatorium_indication`), `handle\lookup_incipit(chant_id, kind)`, `handle\versions!`, `handle\meta!`, `handle\close!` | recherche par texte, répons en parties, tons d'invitatoire, variantes d'Incipit |
| `gabc_api` | `render_png(gabc, opts)`, `path_for(gabc, opts)`, `available()` | gravure PNG et cache disque |
| `gabc_latin` | `hyphenate`, `syllables`, `consonantal_j`, `add_implicit_accents`, `mark`, `segments` | syllabification latine et accents |
| `gabc_tones` | `psalm_verse(texte, ton, opts)`, `pointed_text(texte, ton)`, `parse_verse`, `resolve`, `fixed(key, opts)`, `incipit_ending(text)`, `incipit_variant(gabc, ending)`, `indication_of(gabc)`, `TONES` | psalmodie générique, texte + ton → GABC |

`render_png` renvoie un **chemin de fichier**, jamais un widget : utilisable
dans `Trapper:dismissableRunInSubprocess(...)`. Le sous-processus doit recevoir
`FONTDIR` (dossier KOReader contenant `urw/`). `opts` : `width_px`
(obligatoire), `note_scale`, `text_scale`, `nabc_scale`, `text_size_px`,
`cache_dir`, `split_lines`, `mode`, `staff_line_red` (booléen, défaut vrai),
`staff_line_color` (hex, défaut `#ff0000`) et `text_font` (nom de famille, ou
`{ family, faces = { Regular = { path, index }, … }, key }` : police du texte
lyrique, gravée en tracés puisque MuPDF ignore les polices nommées d'un SVG).
`text_size_px` demande une taille
de texte lyrique en px écran (celle du texte courant de l'office) : les trois
échelles sont multipliées par le même facteur pour l'atteindre, sans changer
le rapport notes/texte. Sans `split_lines`, une image pour
tout le score ; avec `split_lines = true`, une liste ordonnée d'images, une par
système. Le PNG est en niveaux de gris sur fond blanc quand les lignes sont
noires, en RGB(A) sinon (le rouge des lignes doit survivre à la
rastérisation) ; il est nommé d'après
`sha1(gabc, largeur, échelles, mode, découpe, couleur des lignes, police du
texte, version du moteur)` : un second appel identique ne regrave rien.

`gabc_lookup.open` lit la base en **lecture seule** (`meta.schema_version = 1`,
tables `chants`, `texts`, `matches`, `segments`, `response_parts`,
`match_conditions`). `lookup` choisit le premier candidat dont la version est
dans `prefs`, puis `proofread=1`, puis le plus petit `id`. Le quatrième
argument `context` est un ensemble de conditions vraies fourni par l'appelant
(`{dominica = true}`) : avec `match_conditions`, le rang d'usage précède les
autres critères. `lookup_responsory` rend les parties chantables d'un répons
(`corpus`, `versus`, `repetitio`, `gloria`) d'un même chant. Les trois
fonctions d'invitatoire lisent les tables additionnelles en lecture seule :
`list_invitatorium_tones(mode, opts)` filtre par mode et, dans `opts`, par
`label`/`difference` et `prefs` (versions ordonnées) ; `lookup_invitatorium`
rend les segments ordonnés d'un ton (`idx` 0–4 strophes, 5 Gloria, 6 Sicut),
avec ses métadonnées dans `tone` ; `lookup_invitatorium_reprise(text, opts)`
rend la reprise partielle d'une antienne (`opts.chant_id` départage les
textes identiques). `lookup_invitatorium_indication(code)` rend
`{chant_id, source_book, source_page, note}` pour un code `H###`/`W###`
résolu, `nil` sinon (table absente ou code non résolu) ;
`tones.indication_of(gabc)` lit ce code dans le champ d'en-tête `commentary:`
(ex. `H450` pour l'antienne 16902), sans rien inférer du mode. Aucune règle
d'Office n'est inférée : le choix du ton selon l'antienne du jour appartient
à l'appelant. Sans ces tables (base v1), ces fonctions rendent vide sans
erreur.

### Psalmodie

Décision d'affichage : **jamais un psaume entièrement noté**. Le premier verset
porte l'intonation et la formule du ton ; les suivants restent en texte, avec
en option les syllabes d'accent en gras et les préparatoires en italique
(`pointed_text`). Les cantiques évangéliques emploient la médiation solennelle.

```lua
local tones = require "gabc_tones"
local gabc, err = tones.psalm_verse(texte_DO, "8G", { intone = true })
-- opts : intone (défaut true), difference (ex. "8e"), solemn, mediant_alt
local segments = assert(tones.pointed_text(texte_DO, "8G"))
-- segments[i] = { text = "...", role = "accent" | "prep" | nil }
```

`TONES` couvre les tons 1–8, `per`, `in_dir`, les variantes usuelles et les
alias historiques (`1D`, `4E`, `8G`, `8e`, `7c`, `4f`…). Les différences
absentes des tables de démonstration ont été mesurées sur la base de l'Office
: 6 030 antiennes, 74 paires mode/finale, 25 différences fréquentes ajoutées,
chacune avec sa source (LU pp. 112–117, GregoBase 18352–18366, jgabc). Voir
`docs/agents/tone-finales.md` et `docs/agents/recit.md`.

## Usage hors KOReader

Le CLI `dev-tools/gabc_cli.moon` (compilé en `.lua`) tourne sous LuaJIT nu :
SHA1 pur, SQLite en sous-processus `sqlite3`, police factice d'exsurge, aucun
FFI ni MuPDF. Il fait une recherche, écrit le GABC et le SVG d'une pièce, puis
le pointage, le GABC et le SVG d'un verset de psaume :

```
luajit dev-tools/gabc_cli.lua --db BASE.sqlite \
    --texte "Prope est iam Dominus, * Veníte, adorémus." \
    --verset "Sed in lege Dómini volúntas eius, * ..." --ton 8G \
    --sortie tmp/cli
```

Sorties : `piece.gabc`, `piece.svg`, `verset.gabc`, `verset.svg`. Preuve
rejouable : `sh test/cli_smoke.sh` (avec `GABC_LUA` si nécessaire).

Pour un autre hôte (redbean, EPUB, service web), injecter l'adaptateur avant
tout appel, puis utiliser l'API inchangée :

```lua
package.path = dir .. "/?.lua;" .. dir .. "/?/init.lua;" .. package.path
require("gabc_env").set(require "gabc_pure")
local tones = require "gabc_tones"   -- pur
local norm = require "gabc_norm"     -- sha1 injecté
local lookup = require "gabc_lookup" -- sqlite injecté
local svg = require("gabc_engine").render(tones.psalm_verse(texte, "8G"), 600)
```

L'adaptateur peut aussi être remplacé pièce par pièce (propre `sha1`,
`open_db`, `load_font`, `rasterize`, `log`), par exemple pour utiliser un
autre moteur SVG ou une police réelle côté serveur.

## Tests et développement

```
tools/refresh-lua.sh                 # recompile .lua + sidecars après un .moon
GABC_LUA=<luajit> sh test/run.sh     # toutes les specs
GABC_LUA=<luajit> sh test/run.sh pure_spec.lua finales_spec.lua  # ciblées
GABC_LUA=<luajit> sh test/cli_smoke.sh
```

Specs notables : `norm_spec` (497/497 clés), `latin_spec` (43/43),
`tones_spec` (182/182, dont les balises `<b>`/`<i>` du verset noté aux mêmes
syllabes que `pointed_text` et leur passage jusqu'au SVG, 29 GABC gravés),
`pointing_spec` (34 versets jgabc, 862 segments, 1 831 assertions),
`finales_spec` (74 paires mesurées, 25 GABC gravés), `invitatorium_spec`
(tons, segments et reprises sur la base d'export, repli v1), `svg_spec` (113
SVG de référence identiques), `viewer_spec`, `cache_spec` (tous les
`.lua`/`.sha256` à jour). `test/run.sh` accepte des noms de specs ; utiliser
`nice` et `timeout`. Décisions de portage et pièges : `docs/agents/port.md`.

## Licence

MIT, voir [`LICENSE`](LICENSE) : copyright exsurge conservé, mentions des
contributeurs et de ce port. Données NABC (`exsurge/nabc/*`) sous SIL OFL 1.1,
voir [`LICENSE-OFL.txt`](LICENSE-OFL.txt). Le port de psalmodie suit
[bbloomf/jgabc](https://github.com/bbloomf/jgabc) (Unlicense, domaine public).
