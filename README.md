# gabc.koplugin

Plugin KOReader qui grave le chant grégorien écrit en GABC. Il porte en
MoonScript/LuaJIT la bibliothèque MIT [exsurge](https://github.com/bbloomf/exsurge)
(commit épinglé `40a2f01`, v2.8.7) jusqu'à la production du SVG ; KOReader
affiche ce SVG avec `require("ffi/mupdf").openDocumentFromText(svg, "svg")`.
Le rendu final n'est donc pas un dessin Lua mais un document MuPDF, comme pour
un PDF ou un EPUB.

## Utilisation

Dans KOReader : **Outils → Plus d'outils → GABC viewer**, ou un tap sur un
fichier `.gabc` dans le gestionnaire de fichiers ou l'historique. Le plugin se
déclare fournisseur auxiliaire de `.gabc` ; l'association « Ouvrir avec… →
Toujours » route ces fichiers vers lui, exactement comme pour score.koplugin.
Les fichiers ouverts avec succès entrent dans l'historique de KOReader et s'y
rouvrent dans le visualiseur.

Tap à droite / swipe à gauche : page suivante ; tap à gauche / swipe à droite :
page précédente. Un tap (ou un swipe vers le bas depuis la zone concernée) dans
les zones de menu de KOReader ouvre le menu du haut, comme dans les autres
lecteurs : onglet GABC, gestionnaire de fichiers et menu général. Ces zones
viennent de `G_defaults` (`DTAP_ZONE_MENU` : bande haute pleine largeur,
`DTAP_ZONE_MENU_EXT` : extension centrale plus haute), avec repli sur les
valeurs par défaut de KOReader : elles sont proportionnelles à l'écran et
suivent les réglages personnalisés de « Paramètres avancés ». C'est aussi la
sortie en cas d'erreur, où un tap ailleurs relance l'ouverture. La touche Back
ferme le visualiseur. Les systèmes ne se recouvrent pas et il n'y a pas de
tailles par partie.

Le bas de l'écran affiche « page / pages » et une barre de progression, sans
icône de réglages. Un appui court sur la bande navigue au prorata de la
position visée ; un appui long la masque (réglage mémorisé dans
`gabc_footer_visible`) et un appui court la réaffiche.

Tous les réglages sont dans le menu, plus dans le sous-menu « GABC settings »
de **Outils → Plus d'outils → GABC viewer** : **Sizes…**, **Reset sizes**,
**Rotate 90°** (uniquement avec un chant ouvert) et **Show position bar** (case
à cocher). « Sizes… » ouvre le dialogue commun : tailles des notes, du texte
et des neumes NABC en pourcents, chacune avec ses bornes et son pas, **Reset**,
**Rotate 90°**, **Close** et **Apply**. Les valeurs sont mémorisées dans
`gabc_note_scale`, `gabc_text_scale` et `gabc_nabc_scale` ; **Apply** rouvre le
chant aux trois échelles. La rotation est mémorisée dans `gabc_rotation` et
KOReader retrouve son mode d'origine à la fermeture. Un changement fait depuis
le menu principal est diffusé au visualiseur ouvert, qui recharge les valeurs
et réimprime ou regrave la page courante.

Le moteur d'exsurge est porté dans `exsurge/` et le visualiseur grave le SVG à
la largeur utile de l'écran — largeur moins les marges (≈ 3 mm en haut, en bas
et sur les côtés) —, avec la mesure FreeType de la police que MuPDF dessine
pour la famille `serif` (Nimbus Roman No9 L, le Times de KOReader). La
pagination coupe entre deux lignes de chant à partir des bornes fournies par le
moteur : aucune portée n'est tranchée en bas de page. Les trois tailles du
dialogue de réglages sont transmises à la gravure (`staff_interval`,
`text_size` et `nabc_scale`) ; le texte lyrique fait ≈ 1,35 fois
l'interligne de portée, comme dans un livre de chant. Comme MuPDF ignore la
feuille `<style>` d'un SVG, la taille et la famille de chaque classe de texte
sont recopiées en attributs sur les éléments `<text>` avant le rendu (sans cela
les syllabes sortent minuscules). Le NABC de Gregorio est rendu avec ses
polices (`exsurge/nabc/*`, SIL OFL 1.1) au-dessus et au-dessous de la portée ;
les sauts de ligne peuvent être gloutons ou optimaux ; quand un GABC a des
groupes de notes avec `|` mais pas d'en-tête `nabc-lines:`, le visualiseur ajoute
`nabc-lines: 1;` avant la gravure pour que ce NABC soit dessiné. L'en-tête GABC
`initial-style:` commande la lettrine comme dans Gregorio : `0` la supprime,
`1` (défaut, y compris sans en-tête) et `2` la gravent sur une ou deux lignes ;
toute autre valeur vaut `1`. Au-dessus de la lettrine, le visualiseur écrit
l'annotation du GABC (`annotation:`, deux lignes au plus) ou, à défaut, le
mode (`mode:`) en chiffres arabes comme dans les livres de Solesmes ; l'API
`render_png` accepte `opts.mode` pour les GABC sans en-tête. Rien n'est écrit
sans lettrine (`initial-style: 0`) ni pour un mode inconnu (`p`, `e`, `d`,
vide). Un GABC invalide affiche un message lisible au lieu de planter.

Tests ciblés : `sh test/run.sh test/viewer_spec.lua test/gabc_menu_spec.lua`
(zones de menu proportionnelles, menu sans bouton, chaque réglage présent dans
le menu), `luajit test/cache_spec.lua` (sidecars et `.lua` à jour, `moonc`
requis) et
`test/loader_fallback.sh` (repli dans `/tmp`, luajit de l'émulateur), puis
`test/smoke_emulateur.sh` (Xvfb, jamais l'affichage de l'utilisateur). Le
smoke ouvre le corpus, un GABC hors corpus (`test/extra.gabc`), un GABC à NABC
et un GABC invalide (`test/invalid.gabc`). Ses captures sont recadrées sur la
fenêtre de l'émulateur (800×1100) et les ouvertures repartent en rotation 0
pour refléter ce que voit l'utilisateur.


## API pour autres plugins

Trois modules sans UI sont fournis à côté du visualiseur :

| module | signature | rôle |
| --- | --- | --- |
| `gabc_norm` | `normalize_text(text)`, `text_key(normalized)`, `key_for(text)` | normalisation DO et clé sha1/16 hex (port de `lyrics.coffee`) |
| `gabc_lookup` | `open(db_path)`, `handle\lookup(text, genre, prefs, context)`, `handle\lookup_responsory(text, prefs, context)`, `handle\versions!`, `handle\meta!`, `handle\close!` | recherche d'un chant par texte, ou d'un répons en parties ; `context` (optionnel) = conditions d'usage vraies |
| `gabc_api` | `render_png(gabc, opts)`, `path_for(gabc, opts)`, `available()` | gravure PNG complète et cache disque |
| `gabc_latin` | `hyphenate(word)`, `syllables(text)`, `consonantal_j(parts)`, `add_implicit_accents(syls)`, `mark(syls, accents, prep, after)`, `segments(syls)` | syllabification latine (`la_VA`), accents, marquage accent/préparation |
| `gabc_tones` | `psalm_verse(texte, ton, opts)`, `pointed_text(texte, ton)`, `parse_verse`, `resolve`, `fixed` | psalmodie générique : texte + ton → GABC, ou segments pointés |

### Psalmodie générique (`gabc_latin`, `gabc_tones`)

Ces deux modules sont purs : aucun `require` KOReader, aucune base de
données, **aucune règle d'Office**. Rang, jour, heure, antienne appariée et
choix d'une formule fixe restent des paramètres explicites de l'appelant.

Décision d'affichage retenue : **jamais un psaume entièrement noté**. Le
premier verset porte l'intonation et la formule du ton (une seule gravure),
les versets suivants restent en texte ; `pointed_text` fournit en option les
syllabes d'accent (à mettre en gras) et de préparation (en italique).

```lua
package.path = dir .. "/?.lua;" .. dir .. "/?/init.lua;" .. package.path
local tones = require "gabc_tones"
local gabc, err = tones.psalm_verse(texte_DO, "8G", { intone = true })
-- opts : intone (défaut true, LU p. 112), difference (ex. "8e"),
--        solemn (médiation ornée des cantiques, LU pp. 113, 213–218),
--        mediant_alt (autre position du même ton)
local segments = assert(tones.pointed_text(texte_DO, "8G"))
-- segments[i] = { text = "...", role = "accent" | "prep" | nil }
```

`TONES` contient les tons 1–8, `per` (tonus peregrinus) et `in_dir`
(tonus in directum), plus les variantes usuelles (`2*`, 3 antiquo,
4 « another position », 6 alt, `per` alt, in directum romanus/monasticus/
T.P./ad Horas) et les alias historiques (`1D`, `4E`, `8G`, `8e`, `P`…).
Chaque ton et chaque terminaison porte son `source` : pages du
*Liber Usualis* (pp. 112–117, 213–218, 124), identifiants GregoBase
(18352–18366) et lignes du `g_tones` de jgabc. La différence `8e`, absente
des tables de démonstration, est relevée sur l'antienne 14194.

Sources du port : *Psalm Tone Tool* de Source & Summit, dépôt
[bbloomf/jgabc](https://github.com/bbloomf/jgabc) (licence **Unlicense**,
domaine public) — `psalmtone.js` (accents implicites, monosyllabes, mots
hébreux, cadences à un ou deux accents, `addBoldItalic`), `gabc-latin-syllables.js`,
`gabc-latin-accents.js`, `jquery.hypher.js` et `patterns/la-hypher.js`
(modèle `la_VA`). Le texte DO garde ses accents : rien n'est deviné quand
l'accent y est déjà marqué. Les accents par défaut et implicites suivent
`Syl.syllabify('la')` (`psalmtone.js:493–514`), appliqués séparément à chaque
membre du verset ; les cadences (accents, préparatoires et syllabes laissées
romaines après le dernier accent) sont relevées par `getGabcTones`
(`psalmtone.js:1079–1172`), et non à la main.

### Appel depuis un autre plugin

Le chemin le plus robuste est d'ajouter **explicitement** le dossier du plugin
à `package.path` avant le `require`. Il ne dépend ni de l'ordre de chargement
des plugins, ni de `PluginLoader`, ni de l'existence d'une instance `ui.gabc`
(qui n'existe que si le visualiseur est activé et déjà instancié). Les `.lua`
étant commités avec leurs sidecars, le chercheur ordinaire suffit ; si l'on
veut aussi le chercheur à empreintes du plugin (repli sur un `.lua` périmé),
on peut exécuter son `main.lua` une fois avec `dofile` avant les `require`.

```lua
-- Depuis breviarium.koplugin : dir = chemin configuré vers gabc.koplugin
package.path = dir .. "/?.lua;" .. dir .. "/?/init.lua;" .. package.path
local api = require "gabc_api"
assert(api.available())
local path, err = api.render_png(gabc_source, { width_px = 600 })
```

`render_png` renvoie un **chemin de fichier**, jamais un widget ni un
blitbuffer : il est donc utilisable tel quel dans
`Trapper:dismissableRunInSubprocess(function() return api.render_png(...) end)`.
Le sous-processus doit recevoir `FONTDIR` (dossier KOReader contenant `urw/`)
comme le fait l'émulateur. `gabc_lookup` ouvre une connexion SQLite : ouvrir
la base **dans** le sous-processus si celui-ci doit faire la recherche, ou
faire la recherche dans le parent et n'envoyer que le GABC au rendu.

`opts` : `width_px` (obligatoire), `note_scale`, `text_scale`, `nabc_scale`
(facteurs, `1.0` = 100 % ; défaut : `gabc_note_scale`, `gabc_text_scale` et
`gabc_nabc_scale` de `G_reader_settings`, ramenés à `100` s'ils sont absents),
`cache_dir` (défaut : `<DataStorage:getDataDir()>/cache/gabc`) et
`split_lines` (défaut : `false`). Sans `split_lines`, la page MuPDF entière est
rendue à `width_px`, à la hauteur du SVG, sans pagination. Avec
`split_lines = true`, `render_png` renvoie la **liste ordonnée** des PNG, une
image par système (ligne de portée) : même largeur et même zoom que le rendu
entier, frontière au milieu du blanc entre deux systèmes, annotation, lettrine
et numéro de mode sur la première image, rien de rogné, et la somme des
hauteurs vaut la hauteur entière (à l'arrondi près). L'appelant peut ainsi
insérer une `<img>` par ligne et laisser crengine paginer entre les systèmes
au lieu de réduire une partition trop haute.

Le PNG est en niveaux de gris sur fond blanc. Le nom du fichier est
`sha1(gabc, largeur, échelles, mode, entier|découpé, empreinte du
moteur).png` : un second appel identique ne refait pas le rendu. Pour la
découpe, un manifeste `.split` liste les tranches `…-01.png`, `…-02.png`, etc. ;
sa présence et des fichiers non vides valent cache.

### Recherche

La base attendue est celle de l'autre chantier : `meta(key, value)` avec
`schema_version=1`, `chants(id, version, mode, proofread, gabc)`,
`texts(key, genre)` et `matches(key, chant_id)`. `open` est en lecture seule
et refuse toute autre version de schéma. `lookup` normalise le texte, calcule
sa clé, puis choisit le premier candidat dont la version figure dans `prefs`
(dans l'ordre de `prefs`) ; à égalité, `proofread=1` puis le plus petit `id`.
Sans candidat dans `prefs`, le meilleur selon les mêmes critères est pris parmi
tous. Le `genre` filtre via `texts.genre`. Le résultat est
`{id, version, mode, gabc}` ou `nil`. `versions!` renvoie une liste de
`{version, count}` et `meta!` la table des métadonnées.

Le module reste générique : **aucune règle d'Office**. Le quatrième argument
`context` est un ensemble de conditions vraies fourni par l'appelant, p. ex.
`{dominica = true}`. Quand la table additive `match_conditions` existe, le rang
d'usage précède tous les autres critères : chant dont une condition est vraie
(`0`) > chant sans condition (`1`) > chant dont toutes les conditions sont
fausses (`2`) ; viennent ensuite préférence de version, `proofread`, `id`. Un
`context = nil` **et** une base sans `match_conditions` laissent le classement
v1 strictement inchangé (aucune requête supplémentaire). `lookup_responsory`
applique la même règle en consultants les clés du répons entier et de ses
parties, avant la couverture des segments.

```lua
local lookup = require "gabc_lookup"
local db, err = lookup.open(db_path)
local chant = db:lookup("Prope est iam Dominus", "invitatorium",
  {"Solesmes 2000s"}, {dominica = true})  -- #14108, pas #15747
db:close()
```

### Répons découpés

`handle\lookup_responsory(text, prefs)` prend le **texte BRUT DO** d'un répons
(lignes `R.br.` / `R.` / `V.` / `&Gloria`, astérisque de reprise inclus) et rend
la liste ordonnée des parties chantables, dans l'ordre liturgique :

```lua
{
  {kind = "corpus", text = "christe fili dei uiui miserere nobis",
   gabc = "...", chant_id = 13127},
  {kind = "versus", text = "qui natus es de maria uirgine",
   gabc = "...", chant_id = 13127},
  {kind = "repetitio", text = "miserere nobis", gabc = "...", chant_id = 13127},
  {kind = "gloria", text = "gloria patri et filio et spiritui sancto",
   gabc = "...", chant_id = 13127},
  {kind = "corpus", text = "christe fili dei uiui miserere nobis",
   gabc = "...", chant_id = 13127},
}
```

`kind` vaut `corpus`, `versus`, `repetitio` ou `gloria` (le corps final est une
seconde partie `corpus`) ; `text` est toujours le texte normalisé. Une partie
sans segment est rendue avec `gabc = nil` et `chant_id = nil` : c'est le texte
à afficher tel quel (verset propre non noté, reprise non concordante). Aucune
partie n'est cherchée à nouveau chez un autre chant : un **même chant** est
choisi pour tout le répons. Seule la première partie garde lettrine et
annotation de mode : les suivantes (en pratique le corps final) reçoivent un
GABC dont l'en-tête force `initial-style: 0;` (valeur existante remplacée sans
doublon, avant le `%%`) ; le moteur ne grave alors ni lettrine ni annotation.

La clé est calculée comme pour `lookup` (`text_key(normalize_text(text))`,
genre `responsorium`). Si `response_parts` contient cette clé, son plan ordonné
est utilisé ; sinon le texte brut est découpé avec la même règle que
`parseResponseParts` de `src/segments.coffee` (le `&Gloria1` du DO est remplacé
par le texte réel du Gloria, et l'astérisque disparaît avec la ponctuation).
Parmi les chants ayant un segment pour chaque partie, celui qui en couvre le
plus est retenu ; à couverture égale s'appliquent les critères de `lookup` —
première version de `prefs`, puis `proofread=1`, puis plus petit `id`. Si aucune
partie n'est trouvée, la liste des textes est quand même rendue.

Les tables `segments`, `segment_texts`, `segment_matches` et `response_parts`
sont **optionnelles** et additives au schéma `1`. Sur une base v1 sans ces
tables, `lookup_responsory` renvoie `nil` sans erreur : l'appelant replie sur
`lookup`. Comme le reste du module, la fonction n'utilise ni `os.execute` ni
`io.popen` (Android interdit le fork).

```lua
local parts = db:lookup_responsory(raw_do_text, {"Solesmes 1961"})
if parts then
    for _, part in ipairs(parts) do
        if part.gabc then
            -- graver part.gabc (segment autonome, initial-style: 0; sauf le premier)
        else
            -- afficher part.text
        end
    end
else
    local chant = db:lookup(raw_do_text, "responsorium", {"Solesmes 1961"})
end
```

### Normalisation

`normalize_text` porte à l'identique `normalizeDo`/`normalizeText` de
`src/lyrics.coffee` : NFD sans diacritiques (table explicite pour les
précomposés latins, pas de bibliothèque NFD), `æ`/`œ`, `j→i`, `v→u`,
`xpist→christ`, rubriques, `{:…:}`, `V.`/`R.`, `;;…`, ponctuation, enclitique
`-que`, espaces et minuscules. `text_key` est
`require("ffi/sha2").sha1(normalisé):sub(1, 16)`. Les vecteurs
`test/norm_vectors.tsv` (300 textes `do_texts` de la base réelle, 197 textes
bruts portant `{:H-`, `;;`, `æ`, `œ` ou `V.`, clés de référence calculées par
le CoffeeScript) donnent **497/497 clés retrouvées**. Le format est
`clé<TAB>texte en hex UTF-8<TAB>norm` (déjà normalisé, clé = sha1 direct) ou
`raw` (à normaliser avant sha1).

### Tests

`sh test/run.sh [spec...]` accepte un ou plusieurs noms de specs ; sans
argument, il lance toutes les `test/*_spec.lua`. Les specs ciblées de
psalmodie sont `test/latin_spec.lua` (30 vecteurs Hypher `la_VA` relevés sur
jgabc, 43 assertions), `test/tones_spec.lua` (un verset réel par ton
1–8 + peregrinus, 182 assertions, dont les balises `<b>`/`<i>` du verset noté
aux mêmes syllabes que `pointed_text` et leur passage jusqu'au SVG, 29 GABC
gravés sans erreur) et
`test/pointing_spec.lua` (34 versets réels dont les huit du Ps. 109, le Gloria
Patri et le Magnificat, au moins trois par ton 1–8 et peregrinus : 862 segments
comparés **exactement** — texte et rôle — aux vecteurs de
`test/fixtures/pointing_vectors.lua` relevés en exécutant `psalmtone.js` sous
Node ; 1 831 assertions, 35 GABC gravés sans erreur). `test/conditions_spec.lua`
vérifie le rang d'usage sur `test/fixtures/conditions_mini.sqlite`, miniature
de la base exportée : #14108/#14109 (Avent III), #14106/#14107,
`simplex`/`minor`/`major`/`tempus_paschale`, repli v1 et répons.
`test/response_spec.lua` vérifie `lookup_responsory` sur
`test/fixtures/response_mini.sqlite` (86 ko),
miniature construite à partir de GABC et de textes DO réels (Noël « Qui natus
es de María Vírgine », Complies « In manus tuas », répons ordinaire « Qui
sedes ») ; la base ancienne de `test/fixtures/office_mini.sql` sert au repli.
`GABC_LUA` peut remplacer
l'interpréteur (utile si l'ELF de l'émulateur référence un glibc absent du
store Nix courant). Les specs d'API utilisent des temporaires dans `tmp/api-*`
du worktree ; `tmp/api-exemple.png` est un PNG 640×77 en niveaux de gris
produit par `test/api_spec.lua` (3725 pixels sombres, fond blanc).

## Licence

MIT, voir [`LICENSE`](LICENSE) : copyright exsurge conservé intégralement, avec
les mentions des contributeurs et de ce port. Les données de glyphes NABC
(`exsurge/nabc/*`) sont sous SIL OFL 1.1, voir [`LICENSE-OFL.txt`](LICENSE-OFL.txt)
(texte intégral repris de l'amont, avec les copyrights des polices) ; le reste
est sous MIT.

## Architecture prévue

1. `exsurge/gabc.moon` analyse le GABC (en-têtes inclus) en mappings.
2. `exsurge/chant.moon` et les modules Neumes, Markings, Signs construisent la notation.
3. `exsurge/chant_line.moon` et `exsurge/line_breaking.moon` calculent la mise en page et les portées.
4. `exsurge/drawing.moon` sérialise le tout en chaîne SVG (QuickSvg, textes, titres, glyphes).
5. `gabc_font.moon` mesure le texte avec FreeType et la police serif que MuPDF dessine.
6. `gabc_engine.moon` grave à la largeur de l'écran, pagine entre les lignes de chant et fait rendre chaque tranche par MuPDF.
7. Le plugin affiche ce rendu dans KOReader.

Sources `.moon` et `.lua` compilés sont fournis côte à côte, y compris dans
`exsurge/`. Chaque module d'exécution a son `.lua.sha256` : le sha256 de son
`.moon`, en 64 caractères hexadécimaux sans saut de ligne. `main.lua`, écrit à
la main, installe un chercheur générique en tête de `package.loaders` : pour un
nom `a.b`, il teste `a/b.moon` puis `a/b/init.moon`. Quand le sidecar confirme
le `.lua`, il charge ce dernier ; sinon il compile le `.moon` avec la
bibliothèque MoonScript embarquée (`moonscript.lua` et `moonscript/`, chargée
seulement dans ce cas) et réécrit au mieux le `.lua` et le sidecar. Un `.lua`
périmé ou absent ne fait donc jamais échouer le lancement ; les modules sans
`.moon` (dont `_meta.lua`) sont laissés aux chercheurs suivants. `moonc`
n'est nécessaire qu'au développement, et `lpeg` est fourni par KOReader. Les
classes TypeScript deviennent des tables à métatable via `exsurge/oop.moon`
(jamais `class`).

Après avoir modifié un `.moon`, compiler puis rafraîchir les empreintes :

```
moonc exsurge/truc.moon         # ou : moonc -p exsurge/truc.moon > exsurge/truc.lua
tools/refresh-lua.sh            # recompile TOUS les modules d'exécution + sidecars
```

`tools/refresh-lua.sh` traite tous les `.moon` de la racine et des sous-dossiers
du plugin (notamment `exsurge/`), jamais `test/`, `tools/`, `moonscript/` ni
`tmp/` ; les `.lua` et `.lua.sha256` réécrits doivent être commités avec le
`.moon`.

`test/cache_spec.lua` échoue si un sidecar manque ou ne correspond pas, ou si
un `.lua` diffère de `moonc -p`. `test/loader_fallback.sh` modifie un `.moon`
dans une copie jetable sous `/tmp`, vérifie que le module chargé contient la
modification, que le sidecar est réécrit, que des modules sans `.lua` (à la
racine et dans `exsurge/`) rechargent, et que MoonScript vient du plugin, pas
d'une installation système.

Pour installer le plugin sur une liseuse, copier l'arbre complet : `*.lua`,
`*.moon`, `*.lua.sha256` (racine et `exsurge/`) et `moonscript/`, en plus des
données NABC. Omettre les `.moon`, les sidecars ou `moonscript/` empêcherait le
repli quand un `.lua` est périmé ou absent.

## Développement

L'oracle de test est le SVG produit par exsurge sous Node, comparé au caractère
près à celui du port Lua. Pour que la comparaison soit reproductible sans
navigateur ni polices, la mesure du texte utilise une **police factice qui
constitue le contrat du port** :

- `unitsPerEm = 1000` ;
- `layout(text).advanceWidth = 500 * text.length`, avec la longueur UTF-16 de
  JavaScript (le port Lua doit compter de la même manière : un astral vaut 2) ;
- `bbox = { minX = 0, maxY = 700, height = 900 }` ;
- enregistrée par `setFont('Fake', 16, {}, { Regular = font })`.

Le rendu par défaut de `exsurge.render_svg(source, width)` utilise cette police
factice et reste identique à l'oracle (86/86). Le visualiseur, lui, passe
`opts.font`/`opts.font_dictionary` : des mesures FreeType des quatre fichiers
`fonts/urw/NimbusRomNo9L-*.cff`. MuPDF ne retient en SVG que les familles
génériques (`serif`, `sans-serif`, `monospace`) et dessine `serif` avec
Times-Roman, résolu par KOReader vers Nimbus Roman No9 L ; mesurer une autre
police (Noto Serif par exemple) ferait chevaucher texte mesuré et texte dessiné.


Outils (tous rejouables, le référentiel n'est jamais modifié) :

```
tools/fetch-exsurge.sh                         # clone épinglé dans tmp/exsurge (idempotent)
tools/ref/svg.sh in.gabc width out.svg          # SVG de référence exsurge (nix-shell + node, sans avertissement)
tools/ref/svg.mjs in.gabc width out.svg         # le même script, appel direct
tools/ref/extract-corpus.mjs                   # régénère test/corpus et ses options
tools/ref/refresh.sh [noms…]                    # régénère test/reference/*.svg
tools/refresh-lua.sh                            # recompile .lua + sidecars des modules d'exécution
tools/ref/gen-glyphs.mjs                        # régénère exsurge/glyphs.lua depuis dist/esm
tools/ref/gen-nabc.mjs                          # régénère exsurge/nabc/<font>.lua (OFL)
test/run.sh                                     # tous les test/*_spec.lua sous luajit
test/perf.lua                                   # gravure + MuPDF page 1, en ms (émulateur)
```

Le corpus contient le GABC par défaut, les cas NABC (police, alignement et
visibilité) et les cas `*-optimal` (sauts de ligne choisis pour tout le score,
avec leur largeur, leur lettrine et leurs réglages de contexte). Chaque cas a
sa largeur et ses options dans `test/corpus/options.lua` (pour le test) et
`test/corpus/options.tsv` (pour `refresh.sh`, qui les passe à `svg.mjs`) ;
`test/reference/` en est l'attendu SVG. Toute exécution de node sur le corpus
est limitée à 30 s par fichier. Voir `docs/agents/port.md` pour les décisions de
portage détaillées.

Vérification locale complète : `tools/fetch-exsurge.sh`, `tools/ref/refresh.sh`,
puis `test/run.sh`.
