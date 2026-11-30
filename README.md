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
page précédente ; bande du haut ou touche Back : fermeture ; appui long ailleurs
: dialogue de réglages. Les systèmes ne se recouvrent pas et il n'y a pas de
tailles par partie.

Le bas de l'écran affiche « page / pages », une barre de progression et
l'icône de réglages. Un appui court sur la bande navigue au prorata de la
position visée ; un appui long la masque (réglage mémorisé dans
`gabc_footer_visible`) et un appui court la réaffiche. L'icône ouvre le
dialogue « Note and text size » : tailles des notes et du texte en pourcents,
**Reset**, **Rotate 90°**, **Close** et **Apply**. Les valeurs sont mémorisées
dans `gabc_note_scale` et `gabc_text_scale` ; **Apply** rouvre le chant à la
nouvelle échelle. La rotation est mémorisée dans `gabc_rotation` et KOReader
retrouve son mode d'origine à la fermeture.

Le moteur d'exsurge est porté : `exsurge/init.moon` rend le GABC lui-même
(notes, NABC de Gregorio au-dessus et au-dessous de la portée, sauts de ligne
gloutons ou optimaux) et produit le SVG. Le visualiseur ne parle qu'à
`gabc_engine.moon`.

Tests : `sh test/run.sh` (pagination), puis `test/smoke_emulateur.sh` (Xvfb,
jamais l'affichage de l'utilisateur).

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
5. Le plugin ouvre cette chaîne avec MuPDF et l'affiche dans KOReader.

Sources `.moon` et `.lua` compilés sont fournis côte à côte ; KOReader charge
les `.lua`. Les classes TypeScript deviennent des tables à métatable via
`exsurge/oop.moon` (jamais `class`).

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

Outils (tous rejouables, le référentiel n'est jamais modifié) :

```
tools/fetch-exsurge.sh                         # clone épinglé dans tmp/exsurge (idempotent)
tools/ref/svg.sh in.gabc width out.svg          # SVG de référence exsurge (nix-shell + node, sans avertissement)
tools/ref/svg.mjs in.gabc width out.svg         # le même script, appel direct
tools/ref/extract-corpus.mjs                   # régénère test/corpus et ses options
tools/ref/refresh.sh [noms…]                    # régénère test/reference/*.svg
tools/ref/gen-glyphs.mjs                        # régénère exsurge/glyphs.lua depuis dist/esm
tools/ref/gen-nabc.mjs                          # régénère exsurge/nabc/<font>.lua (OFL)
test/run.sh                                     # tous les test/*_spec.lua sous luajit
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
