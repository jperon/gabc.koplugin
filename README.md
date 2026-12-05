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
page précédente ; appui long ailleurs : dialogue de réglages. Un tap dans la
bande du haut ouvre le menu du haut de KOReader, comme dans les autres lecteurs
: onglet GABC (« Sizes… », « Show/hide position bar »),
gestionnaire de fichiers et menu général ; c'est aussi la sortie en cas d'erreur,
où un tap ailleurs relance l'ouverture. La touche Back ferme le visualiseur. Les
systèmes ne se recouvrent pas et il n'y a pas de tailles par partie.

Le bas de l'écran affiche « page / pages », une barre de progression et
l'icône de réglages. Un appui court sur la bande navigue au prorata de la
position visée ; un appui long la masque (réglage mémorisé dans
`gabc_footer_visible`) et un appui court la réaffiche. L'icône ouvre le
dialogue « Sizes » : tailles des notes, du texte et des neumes NABC en
pourcents, chacune avec ses bornes et son pas, **Reset**, **Rotate 90°**,
**Close** et **Apply**. Les valeurs sont mémorisées dans `gabc_note_scale`,
`gabc_text_scale` et `gabc_nabc_scale` ; **Apply** rouvre le chant aux trois
échelles. La rotation est mémorisée dans `gabc_rotation` et KOReader
retrouve son mode d'origine à la fermeture.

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
toute autre valeur vaut `1`. Un GABC invalide affiche un message lisible au lieu
de planter.

Tests : `sh test/run.sh` (pagination, moteur, messages d'erreur),
`luajit test/cache_spec.lua` (sidecars et `.lua` à jour, `moonc` requis) et
`test/loader_fallback.sh` (repli dans `/tmp`, luajit de l'émulateur), puis
`test/smoke_emulateur.sh` (Xvfb, jamais l'affichage de l'utilisateur). Le
smoke ouvre le corpus, un GABC hors corpus (`test/extra.gabc`), un GABC à NABC
et un GABC invalide (`test/invalid.gabc`). Ses captures sont recadrées sur la
fenêtre de l'émulateur (800×1100) et les ouvertures repartent en rotation 0
pour refléter ce que voit l'utilisateur.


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
