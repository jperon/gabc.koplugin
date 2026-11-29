# gabc.koplugin

Plugin KOReader qui grave le chant grégorien écrit en GABC. Il porte en
MoonScript/LuaJIT la bibliothèque MIT [exsurge](https://github.com/bbloomf/exsurge)
(commit épinglé `40a2f01`, v2.8.7) jusqu'à la production du SVG ; KOReader
affiche ce SVG avec `require("ffi/mupdf").openDocumentFromText(svg, "svg")`.
Le rendu final n'est donc pas un dessin Lua mais un document MuPDF, comme pour
un PDF ou un EPUB.

## Licence

MIT, voir [`LICENSE`](LICENSE) : copyright exsurge conservé intégralement, avec
les mentions des contributeurs et de ce port. Aucun fichier sous OFL (NABC,
polices) n'entre dans ce dépôt.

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
tools/ref/extract-corpus.mjs                   # régénère test/corpus depuis tmp/exsurge/test/golden/cases.ts
tools/ref/refresh.sh                            # régénère test/reference/*.svg (largeur 400)
tools/ref/gen-glyphs.mjs                        # régénère exsurge/glyphs.lua depuis dist/esm
test/run.sh                                     # tous les test/*_spec.lua sous luajit
```

Le corpus ne contient que du GABC avec les réglages par défaut, sans NABC ni
option de rendu particulière ; `test/reference/` en est l'attendu SVG, à
largeur 400. Toute exécution de node sur le corpus est limitée à 30 s par
fichier. Voir `docs/agents/port.md` pour les décisions de portage détaillées.

Vérification locale complète : `tools/fetch-exsurge.sh`, `tools/ref/refresh.sh`,
puis `test/run.sh`.
