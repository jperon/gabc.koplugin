# API publique et usage hors KOReader

Modules destinés aux autres plugins KOReader et aux hôtes non-KOReader
(redbean, générateur d'EPUB, service web, CLI). Le contrat d'injection des
dépendances est décrit dans `purity.md` ; les décisions de psalmodie dans
`recit.md`.

## Chargement

Ajouter explicitement le dossier du plugin à `package.path` avant le
`require` (cela ne dépend ni de l'ordre des plugins ni d'une instance
`ui.gabc`) :

```lua
local dir = "/chemin/vers/gabc.koplugin"
package.path = dir .. "/?.lua;" .. dir .. "/?/init.lua;" .. package.path
local api = require "gabc_api"
assert(api.available())
local path, err = api.render_png(gabc_source, { width_px = 600 })
```

## Modules et fonctions

| module | API | rôle |
| --- | --- | --- |
| `gabc_norm` | `normalize_text(text)`, `text_key(normalized)`, `key_for(text)` | normalisation DO et clé sha1/16 hex |
| `gabc_lookup` | `open(db_path)`, `handle\lookup(text, genre, prefs, context)`, `handle\lookup_responsory(text, prefs, context)`, `handle\list_invitatorium_tones(mode, opts)`, `handle\lookup_invitatorium(chant_id_or_criteria)`, `handle\lookup_invitatorium_reprise(text, opts)`, `handle\lookup_invitatorium_indication(code)` (alias `handle\invitatorium_indication`), `handle\lookup_incipit(chant_id, kind)`, `handle\versions!`, `handle\meta!`, `handle\close!` | recherche par texte, répons en parties, tons d'invitatoire, variantes d'Incipit |
| `gabc_api` | `render_png(gabc, opts)`, `path_for(gabc, opts)`, `available()` | gravure PNG et cache disque |
| `gabc_latin` | `hyphenate`, `syllables`, `consonantal_j`, `add_implicit_accents`, `mark`, `segments` | syllabification latine et accents |
| `gabc_tones` | `psalm_verse(texte, ton, opts)`, `pointed_text(texte, ton)`, `parse_verse`, `resolve`, `fixed(key, opts)`, `incipit_ending(text)`, `incipit_variant(gabc, ending)`, `indication_of(gabc)`, `TONES` | psalmodie générique, texte + ton → GABC |

## `gabc_api.render_png`

`render_png` renvoie un **chemin de fichier**, jamais un widget : utilisable
dans `Trapper:dismissableRunInSubprocess(...)`. Le sous-processus doit recevoir
`FONTDIR` (dossier KOReader contenant `urw/`).

`opts` accepte :

- `width_px` (obligatoire) ;
- `note_scale`, `text_scale`, `nabc_scale` ;
- `text_size_px` : taille du texte lyrique en px écran (celle du texte courant
  de l'office). Les trois échelles sont multipliées par le même facteur pour
  l'atteindre, sans changer le rapport notes/texte ;
- `cache_dir` ;
- `split_lines` ;
- `mode` ;
- `staff_line_red` (booléen, défaut vrai) ;
- `staff_line_color` (hex, défaut `#ff0000`) ;
- `text_font` : nom de famille, ou
  `{ family, faces = { Regular = { path, index }, … }, key }`. C'est la police
  du texte lyrique, gravée en tracés puisque MuPDF ignore les polices nommées
  d'un SVG.

Sans `split_lines`, une image pour tout le score ; avec `split_lines = true`,
une liste ordonnée d'images, une par système. Le PNG est en niveaux de gris
sur fond blanc quand les lignes sont noires, en RGB(A) sinon (le rouge des
lignes doit survivre à la rastérisation) ; il est nommé d'après
`sha1(gabc, largeur, échelles, mode, découpe, couleur des lignes, police du
texte, version du moteur)` : un second appel identique ne regrave rien.
`path_for` calcule ce chemin sans graver ; `available()` vérifie que le moteur
et la rastérisation sont disponibles.

## Base de chants (`gabc_lookup`)

`gabc_lookup.open` lit la base en **lecture seule** (`meta.schema_version = 1`,
tables `chants`, `texts`, `matches`, `segments`, `response_parts`,
`match_conditions`, plus `segment_matches` et `segment_texts` pour les répons).
`lookup` choisit le premier candidat dont la version est dans `prefs`, puis
`proofread=1`, puis le plus petit `id`. Le quatrième argument `context` est un
ensemble de conditions vraies fourni par l'appelant (`{dominica = true}`) :
avec `match_conditions`, le rang d'usage précède les autres critères.

`lookup_responsory` rend les parties chantables d'un répons (`corpus`,
`versus`, `repetitio`, `gloria`) d'un même chant.

Les trois fonctions d'invitatoire lisent les tables additionnelles en lecture
seule :

- `list_invitatorium_tones(mode, opts)` filtre par mode et, dans `opts`, par
  `label`/`difference` et `prefs` (versions ordonnées) ;
- `lookup_invitatorium` rend les segments ordonnés d'un ton (`idx` 0–4
  strophes, 5 Gloria, 6 Sicut), avec ses métadonnées dans `tone` ;
- `lookup_invitatorium_reprise(text, opts)` rend la reprise partielle d'une
  antienne (`opts.chant_id` départage les textes identiques) ;
- `lookup_invitatorium_indication(code)` rend
  `{chant_id, source_book, source_page, note}` pour un code `H###`/`W###`
  résolu, `nil` sinon (table absente ou code non résolu).

`tones.indication_of(gabc)` lit ce code dans le champ d'en-tête `commentary:`
(ex. `H450` pour l'antienne 16902), sans rien inférer du mode. Aucune règle
d'Office n'est inférée : le choix du ton selon l'antienne du jour appartient à
l'appelant. Sans ces tables (base v1), ces fonctions rendent vide sans erreur.

## Psalmodie (`gabc_tones`)

Décision d'affichage : **jamais un psaume entièrement noté**. Le premier
verset porte l'intonation et la formule du ton ; les suivants restent en
texte, avec en option les syllabes d'accent en gras et les préparatoires en
italique (`pointed_text`). Les cantiques évangéliques emploient la médiation
solennelle. Détails et sources : `recit.md`.

```lua
local tones = require "gabc_tones"
local gabc, err = tones.psalm_verse(texte_DO, "8G", { intone = true })
-- opts : intone (défaut true), difference (ex. "8e"), solemn, mediant_alt
local segments = assert(tones.pointed_text(texte_DO, "8G"))
-- segments[i] = { text = "...", role = "accent" | "prep" | nil }
```

`TONES` couvre les tons 1–8, `per`, `in_dir`, les variantes usuelles et les
alias historiques (`1D`, `4E`, `8G`, `8e`, `7c`, `4f`…). Les différences
absentes des tables de démonstration ont été mesurées sur la base de l'Office,
chacune avec sa source ; voir `tone-finales.md`.

## Ligne de commande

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

## Autres hôtes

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
