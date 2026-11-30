# Portage d'exsurge vers gabc.koplugin

Document de travail pour les agents : décisions arrêtées, outils, et plan des
modules. Rien ici ne doit être rediscuté sauf demande explicite.

## Décisions

- **Stratégie SVG + MuPDF.** Le port MoonScript/LuaJIT s'arrête à la chaîne SVG
  produite par exsurge. KOReader l'ouvre avec
  `require("ffi/mupdf").openDocumentFromText(svg, "svg")` ; vérifié sur
  l'émulateur : neumes, portée et texte sont dessinés. Aucun dessin Lua de
  neumes, aucun PNG intermédiaire.
- **Oracle.** Le SVG produit par exsurge sous Node (sans navigateur, via
  `dist/esm` déjà compilé et commité amont) est comparé **au caractère près**
  à celui du port. `test/reference/<nom>.svg` contient les attendus, générés à
  largeur 400. Toute exécution de node sur le corpus est bornée par
  `timeout 30` par fichier.
- **Contrat de police factice.** La mesure du texte est remplacée, dans
  l'oracle comme dans le port, par :
  `unitsPerEm = 1000` ; `layout(text).advanceWidth = 500 * text.length` où
  `text.length` est en unités UTF-16 (un caractère astral compte pour 2, le
  port Lua doit compter de même) ; `bbox = { minX = 0, maxY = 700, height = 900 }` ;
  enregistrement `setFont('Fake', 16, {}, { Regular = font })`.
- **Référence épinglée.** `https://github.com/bbloomf/exsurge.git`, commit
  `40a2f0188c3fcec956c5e74916899068df1b0f35` (v2.8.7). Seul du code MIT entre
  dans le dépôt. `LICENSE` conserve la mention originale et ajoute les
  contributeurs et ce port.
- **Hors périmètre.** NABC (`src/Exsurge.Nabc.ts`, `src/nabc/*`, polices OFL) ;
  stratégies de mesure DOM/Canvas (fontkit réel, opentype.js, DOM `getBBox`,
  canvas) ; options de rendu particulières (canvas, svg-measured, opentype,
  tree, editable, insertion-cursor, async, paginated, id-prefix, scoped, zoom,
  edits, largeur autre que 400, drop cap, hooks de contexte/score). Aucun
  fichier OFL n'est committé : le clone amont dans `tmp/` est ignoré et ses
  polices/fonts ne sont pas copiées dans le port.
- **Style : jamais `class`.** Les classes TypeScript deviennent des tables à
  métatable construites par `exsurge/oop.moon` :
  `extend(base, methods)` → table de classe avec `__index`, `new` appelant
  `init`, et `super` accessible explicitement par `Base.method(self, …)` (pas
  de sucre implicite). Deux cas sont testés dans `test/oop_spec`.

## Commandes

```
tools/fetch-exsurge.sh                  # clone idempotent, épinglé, dans tmp/exsurge
tools/ref/svg.mjs in.gabc width out.svg # oracle Node (NODE_NO_WARNINGS=1 conseillé)
tools/ref/svg.sh in.gabc width out.svg  # lanceur nix-shell, avertissements silencieux
tools/ref/extract-corpus.mjs            # régénère test/corpus (84 cas + 2 fixtures)
tools/ref/refresh.sh                    # régénère test/reference/*.svg à 400
tools/ref/gen-glyphs.mjs                # régénère exsurge/glyphs.lua (82 glyphes)
moonc <fichier>.moon                    # produit le .lua à côté (comme score.koplugin)
test/run.sh                             # tous les test/*_spec.lua sous luajit
```

`tools/fetch-exsurge.sh` ne retélécharge rien si `tmp/exsurge` est déjà au bon
commit. Les entrées/sorties relatives sont résolues depuis le répertoire
courant ; les chemins des outils sont calculés depuis le script.

## Corpus

`test/corpus` contient 86 fichiers : les cas de `test/golden/cases.ts` qui ne
sont que du GABC avec réglages par défaut, plus les deux GABC de
`test/fixtures`. Sur 219 cas amont, 84 sont retenus et 135 écartés (1 NABC,
le reste pour une option de rendu : drop cap, largeur, stratégie, hooks,
outputs, zoom, etc.). `tools/ref/extract-corpus.mjs` imprime le détail des
raisons et supprime les fichiers devenus obsolètes. Les en-têtes GABC avant
`%%` sont conservés tels quels.

## Modules TS → Moon prévus

Tailles : `wc -l src/*.ts` à `40a2f01` (hors `index.ts`, point d'entrée).

| TypeScript | MoonScript | Lignes |
| --- | --- | ---: |
| `Exsurge.Core.ts` | `exsurge/core.moon` | 375 |
| `Exsurge.Glyphs.ts` | `exsurge/glyphs.moon` (données générées dans `exsurge/glyphs.lua` + fonctions à porter à la main) | 1362 |
| `Exsurge.Gabc.ts` | `exsurge/gabc.moon` | 4598 |
| `Exsurge.Chant.ts` | `exsurge/chant.moon` | 2309 |
| `Exsurge.Chant.Neumes.ts` | `exsurge/neumes.moon` | 2034 |
| `Exsurge.Chant.Markings.ts` | `exsurge/markings.moon` | 922 |
| `Exsurge.Chant.Signs.ts` | `exsurge/signs.moon` | 523 |
| `Exsurge.Chant.ChantLine.ts` | `exsurge/chantline.moon` | 3179 |
| `Exsurge.Chant.LineBreaking.ts` | `exsurge/linebreaking.moon` | 1306 |
| `Exsurge.Drawing.ts` (ChantContext, QuickSvg, Lyric…) | `exsurge/drawing.moon` | 6126 |
| `Exsurge.Text.ts` | `exsurge/text.moon` | 902 |
| `Exsurge.Titles.ts` | `exsurge/titles.moon` | 229 |
| `ledgerLines.ts` | `exsurge/ledgerlines.moon` | 271 |
| `texLengths.ts` | `exsurge/texlengths.moon` | 39 |
| `gabcEscapes.ts` | `exsurge/gabcescapes.moon` | 31 |
| `addAccent.ts` | `exsurge/addaccent.moon` | 20 |
| `makeLigature.ts` | `exsurge/makeligature.moon` | 10 |
| `greextraGlyphs.ts` | `exsurge/grextraglyphs.moon` | 82 |

`exsurge/oop.moon` est l'utilitaire d'héritage (pas de TS correspondant).
`exsurge/glyphs.lua` est généré : il contient `svgSrc`, `paths`, `bounds`,
`origin` et `align` pour les 82 glyphes ; les fonctions comme
`porrectusSwash`/`porrectusSwashWidth` seront ajoutées à la main, pas générées.

## État

Le port est complet pour le rendu : `sh test/run.sh` passe, et `test/svg_spec`
compare les 86 SVG du corpus au caractère près — **86/86 identiques**. L'API
`gabc.render_svg(source, width, opts)` est exposée par `exsurge/init.moon`.
NABC lève « NABC non porté » ; `LineBreaking` n'a que le mode « greedy » et
`updateMappingsFromSource`/la sérialisation ne sont pas portés (hors rendu).

### Pièges rencontrés (à garder en tête)

- **Véracité JS sur les nombres.** `0` est faux en JS mais vrai en Lua. Tout
  `if x then` dont `x` peut être un nombre (compteur retourné par
  `positionEpisemata`, `porrectusNoteDiff`, `leftPoint`/`rightPoint`) doit
  passer par `js.truthy`. Trois familles de bugs venaient de là :
  `HorizontalEpisema.performLayout` prenait la branche porrectus quand
  `porrectusNoteDiff` valait `0` (largeur 6.25 au lieu de 15), les épisémas de
  clivis étaient posées au-dessus au lieu d'en dessous, et
  `centerDividers` centrait une barre avec `rightPoint = 0`.
- **Tableaux JS et `nil`.** `arr.push(undefined)` crée un emplacement ; en Lua,
  affecter `nil` ne l'ajoute pas. `toJustify` doit contenir un emplacement
  (`false`) quand `this.custos` est absent, sinon la justification divise
  l'espace par le mauvais nombre d'éléments.
- **Sémantique JS numérique** (`numstr`, `tofixed`, `jsmod`, `jsround`,
  `jscbrt`) et chaînes UTF-16 : passer par `exsurge/js.moon` et
  `exsurge/regex.moon`, jamais par les opérateurs Lua bruts quand le résultat
  est sérialisé.

