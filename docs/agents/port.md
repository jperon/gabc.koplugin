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
- **NABC et OFL.** `src/Exsurge.Nabc.ts` et `src/nabc/*` sont portés :
  `exsurge/nabc.moon` pour l'analyse et la mise en page, et les données de
  `src/nabc/*` converties en `exsurge/nabc/<font>.lua` par
  `tools/ref/gen-nabc.mjs`. Ces données sont sous SIL OFL 1.1 (texte intégral
  dans `LICENSE-OFL.txt`, copyrights des polices en tête de chaque fichier) ;
  le reste du dépôt reste sous MIT. Les noms de police sont ceux de Gregorio :
  les fichiers générés ne sont pas renommés.
- **Hors périmètre.** Stratégies de mesure DOM/Canvas (fontkit réel,
  opentype.js, DOM `getBBox`, canvas) ; options de rendu particulières (canvas,
  svg-measured, opentype, tree, editable, insertion-cursor, async, paginated,
  id-prefix, scoped, zoom, edits, hooks de contexte/score). Le corpus porte
  seulement les options que le port implémente : largeur, lettrine, relayout,
  NABC, saut de ligne optimal, réglages de contexte utilisés par les cas.
- **Style : jamais `class`.** Les classes TypeScript deviennent des tables à
  métatable construites par `exsurge/oop.moon` :
  `extend(base, methods)` → table de classe avec `__index`, `new` appelant
  `init`, et `super` accessible explicitement par `Base.method(self, …)` (pas
  de sucre implicite). Deux cas sont testés dans `test/oop_spec`.

## Commandes

```
tools/fetch-exsurge.sh                  # clone idempotent, épinglé, dans tmp/exsurge
tools/ref/svg.mjs in.gabc width out.svg [options] # oracle Node (JSON des options)
tools/ref/svg.sh in.gabc width out.svg [options]  # lanceur nix-shell, silencieux
tools/ref/extract-corpus.mjs            # régénère test/corpus et options.{lua,tsv}
tools/ref/refresh.sh [noms…]            # régénère test/reference/*.svg
tools/ref/gen-glyphs.mjs                # régénère exsurge/glyphs.lua (82 glyphes)
tools/ref/gen-nabc.mjs                  # régénère exsurge/nabc/<font>.lua (OFL)
moonc <fichier>.moon                    # produit le .lua à côté (comme score.koplugin)
test/run.sh                             # tous les test/*_spec.lua sous luajit
test/perf.lua 800 1100 60 <fichier...>  # render_svg + MuPDF page 1, en ms (depuis la racine de l'émulateur)
```

`tools/fetch-exsurge.sh` ne retélécharge rien si `tmp/exsurge` est déjà au bon
commit. Les entrées/sorties relatives sont résolues depuis le répertoire
courant ; les chemins des outils sont calculés depuis le script.

## Corpus

`test/corpus` contient 113 fichiers : 84 cas de `test/golden/cases.ts` en GABC
par défaut, les deux GABC de `test/fixtures`, les 10 cas NABC et les 17 cas
`*-optimal` que le port sait rendre. Sur 219 cas amont, les autres sont
écartés pour une option non portée (stratégie, hooks, sorties, pagination,
zoom, etc.) ou parce que leur `setupContext`/`setupScore` demande autre chose
que les réglages connus ; `tools/ref/extract-corpus.mjs` imprime le détail des
raisons et supprime les fichiers devenus obsolètes. Les en-têtes GABC avant
`%%` sont conservés tels quels. Chaque cas a une ligne dans
`test/corpus/options.lua` et `options.tsv` (largeur 400 et aucune option par
défaut) ; `svg.mjs` reçoit le JSON de la ligne `options.tsv` comme 4e argument.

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
compare les 113 SVG du corpus au caractère près — **113/113 identiques**.
L'API `gabc.render_svg(source, width, opts)` est exposée par
`exsurge/init.moon` ; `opts` reprend les options de `svg.mjs` (police NABC,
`lineBreaking = "optimal"`, largeur, lettrine, relayout, réglages de contexte).
NABC, ses trois polices et le saut de ligne optimal de `LineBreaking.ts` sont
portés. `updateMappingsFromSource` et la sérialisation ne sont pas portés
(hors rendu).

### Intégration au visualiseur

- **Mesure réelle.** `gabc_font.moon` charge les quatre visages
  `fonts/urw/NimbusRomNo9L-Reg/RegIta/Med/MedIta.cff` avec `ffi/freetype` et
  interroge FreeType en `FT_LOAD_NO_SCALE + FT_LOAD_NO_HINTING` : les métriques
  sont en unités de la police, sans arrondi de pixels. `layout(text)` rend
  `advanceWidth` (somme des avances, sans crénage) et
  `bbox = { minX, maxY, height }` (union des boîtes d'encre), le même contrat
  que la police factice. Le `FT_Face` reste référencé par sa `FT_Size` : sans
  cela, le ramasse-miettes libère le visage et FreeType provoque un
  segfault.
- **Pourquoi Nimbus Roman et pas Noto Serif.** `source/svg/svg-run.c`
  (`svg_load_font`) n'utilise pas le nom de `font-family` : il ne teste que
  `monospace`/`Courier`, `sans-serif`/`Arial`/`Helvetica`, et prend
  `Times-Roman` par défaut. KOReader construit MuPDF avec `NOBUILTINFONT` et
  `fz_lookup_base14_font_from_file` résout `Times-Roman` vers
  `fonts/urw/NimbusRomNo9L-Reg.cff` (`Times-Italic` → `RegIta`, gras → `Med`,
  gras italique → `MedIta`). C'est donc ce fichier qu'il faut mesurer ; le SVG
  reçoit `font-family: serif`. MuPDF ne sait pas charger une police nommée
  arbitraire en SVG : Noto Serif obligerait à embarquer la police, ce qui n'est
  pas le chemin retenu.
- **Tailles.** `gabc_font.BASE_STAFF_INTERVAL = 12` et
  `BASE_TEXT_SIZE = 18` sont des tailles en dp : `gabc_engine` les passe par
  `Device.screen:scaleBySize` (≈ 16 et 24 px en 800×1100 dans l'émulateur, 12 et
  18 en 600×800 ; le facteur suit le plus petit côté). Le lyrique vaut
  0.9 × la taille de base, soit ≈ 1,35 fois l'interligne de portée. Attention :
  exsurge nomme `staffInterval` la moitié de l'écart entre deux lignes ; le
  moteur divise donc `staff_interval` par deux avant `setGlyphScaling`, sinon
  les neumes sont deux fois trop gros par rapport au texte.
  `render_svg` applique `setFont(family, text_size * text_scale, …)` puis
  `setGlyphScaling(staff_interval * note_scale / (2 * glyphPunctumWidth))` ; les
  deux réglages du dialogue sont donc transmis au moteur. Sans ces options, le
  rendu par défaut est inchangé (contrat de l'oracle).
- **Marges et largeur.** Le visualiseur réserve `MARGIN_DP = 15` dp de chaque
  côté (≈ 20 px dans l'émulateur, soit ≈ 3 mm) ; `gabc_engine.open` grave à
  `w − 2 × marge` et le visualiseur blitte le tampon de page à `(marge, marge)`,
  la capacité de pagination étant réduite d'autant en haut et en bas. Le zoom
  reste 1 : les unités SVG sont des pixels écran.
- **CSS ignoré par MuPDF.** MuPDF ne lit pas la feuille `<style>` produite par
  exsurge : chaque `<text>` sort à la taille par défaut, d'où des syllabes
  minuscules décalées par rapport à la mesure FreeType. `gabc_engine` recopie
  donc `font-size` et `font-family` de chaque classe CSS sur les éléments
  `<text>` (`inline_text_styles`) ; le SVG de l'oracle n'est pas modifié.
- **Couleur des lignes de portée.** Extension locale : `render_svg` accepte
  `staff_line_color`, appliqué à `ctxt.staffLineColor` (lignes de portée et
  supplémentaires ; neumes et clés gardent `neumeLineColor`). La même
  couleur est la source unique des accents rouges : `ctxt\setAccentColor`
  colore les rubriques `<c>` (et caractères spéciaux), les astérisques de
  chœur `*`/`**` et l'annotation du mode. En noir ces accents deviennent
  noirs ; sans option ils gardent les défauts de l'oracle (`#d00` pour les
  rubriques, noir ailleurs). Le défaut du contexte reste `#000`, donc sans
  option le SVG de l'oracle est inchangé. La rastérisation PNG demande
  `setColorRendering true` (MuPDF, BlitBuffer RGB32 → PNG RGB) quand la
  couleur n'est pas noire, et garde le gris 8 bpp sinon : le rouge survit donc
  au PNG, alors qu'en gris il ne serait qu'un gris clair. En niveaux de gris
  (luminance), `#ff0000` reste un gris moyen visible sur blanc, jamais noir
  (mesuré : pixels de ligne 154–213, notes à 0). `gabc_api` met la couleur
  effective et le format (`/rgb` ou `/gray`) dans l'empreinte du cache.
- **Espace avant les barres.** Extension locale (`minimumDividerSpace`,
  activée par `gabc_engine` dans `exsurge/chantline.moon`) : une barre de
  division garde au moins l'espace d'une grande coupure neumatique « // »
  (2 `intraNeumeSpacing` = un demi-interligne de portée) après la notation
  précédente, justification comprise. La double barre finale garde en plus
  l'espace de la divisio finalis de Gregorio, `bar@finalfinalis` =
  0.29169 cm (`gregoriotex-gsp-default.tex`), soit 1,0157 interligne de
  portée (`interstafflinedistance` = 0.28718 cm au facteur 17,
  `gregoriotex-spaces.tex`) = 2,0314 × « // ». Mesuré à `staffInterval` 6 :
  7,5 px avant, 12,19 px après (0,625 → 1,016 interligne) ; les barres
  simples et demi-barres gardent leur espace. Vérifié par
  `test/divider_spacing_spec.lua`.
- **NABC.** `gabc_engine.render` lit l'en-tête `nabc-lines` et passe
  `nabcFont = "gregall"` à `render_svg` : exsurge ne dessine le NABC que si une
  police est fournie, et le GABC ne nomme pas la sienne (Gregorio la choisit
  par `\gresetnabcfont`). Les données `exsurge/nabc/*` sont sous SIL OFL 1.1.
  Le visualiseur affiche donc le NABC, et `viewer_spec` vérifie le SVG et
  l'absence d'`ERR` ; le smoke ouvre `nabc-st-gall-basic.gabc` et contrôle que
  le SVG rendu contient bien un groupe `nabc`.
- **Pagination.** `render_svg` renvoie en deuxième valeur une liste
  `{top, bottom}` par ChantLine, en unités SVG : `top = line.bounds.y +
  notationBounds.y`, `bottom = top + notationBounds.height`.
  `gabc_engine.line_page_bounds` remplit les pages avec ces bornes et place la
  frontière dans le blanc entre deux lignes (au plus tôt à la fin de la
  dernière ligne retenue, au plus tard à la capacité) ; une ligne plus haute
  qu'une page déborde seule plutôt que d'être coupée. Le repli par
  `line_positions` (analyse des groupes `chantLine`) ne sert plus qu'aux SVG
  sans bornes.
- **Erreurs.** `gabc_engine.readable_error` retire les préfixes
  `fichier:ligne:` et traduit une erreur d'exécution en message court ; le
  visualiseur efface l'écran et affiche le message sur plusieurs lignes. Le
  NABC n'est plus une erreur : il est rendu.
- **Bug d'en-tête corrigé.** `GabcHeader.init` faisait `continue unless cm`
  dans une boucle `while` avec `i += 1` après le `continue` : une ligne vide
  (fin d'en-tête) bouclait à l'infini. Le corps est maintenant un `if`
  ordinaire et `i` avance toujours. Les 113 SVG de référence restent inchangés
  (les cas NABC, qui ont un en-tête `nabc-lines` et `%%`, en dépendent).
- **Mesures de performance** (LuaJIT de l'émulateur, écran 800×1100, réserve
  60 px, marge 20 px donc gravure 760 px, staff 16 / texte 24, `test/perf.lua`) :
  - `fixture-ad-te-domine-verse-1.gabc` (1 080 octets, le plus long du
    corpus) : police 6,5 ms, `render_svg` 137,5 ms, ouverture totale 155,4 ms,
    MuPDF page 1 10,3 ms, SVG 760×710, 1 page ;
  - `fixture-dextera-domini-verse-1.gabc` : `render_svg` 112,0 ms, ouverture
    112,1 ms, MuPDF page 1 8,1 ms, SVG 760×621, 1 page.
  Aucun point chaud au-delà du budget de 2 s ; rien n'a été optimisé.


### Réglages persistés et navigation

Clés `G_reader_settings` (entiers en pourcent, bornés) :

- `gabc_note_scale` (10–400), `gabc_text_scale` (10–300),
  `gabc_nabc_scale` (50–200) : tailles notes/texte/NABC, pas de 10 (1 pour
  NABC), défaut 100 ; le bouton « Reset » les remet à 100 ;
- `gabc_rotation` : un des quatre modes de rotation de `Screen` ;
- `gabc_footer_visible` : absent = pied de page visible ;
- `gabc_staff_lines_red` : absent = lignes rouges ; `false` explicite = noires ;
- `gabc_staff_line_color` : défaut `#ff0000` (rouge du bréviaire), tons
  proposés Breviary red / Dark red `#8b0000` / Sepia `#704214` / Black, ou
  hexadécimal 6 chiffres libre.

Les lignes de portée et supplémentaires prennent cette couleur ; notes et clés
gardent celle des neumes, et le texte lyrique reste noir. Les accents
(rubriques `<c>`, astérisques de chœur `*`/`**`, annotation du mode) suivent
aussi cette couleur (voir plus haut).

Navigation : tap à droite / swipe vers l'ouest = page suivante ; tap à gauche /
swipe vers l'est = page précédente ; les zones de menu en haut ouvrent le menu ;
bouton Back. Le pied de page affiche « page / pages » et une barre de
progression : appui court pour naviguer au prorata, appui long pour le masquer.
Sur les appareils à touches : `GabcClose`, `GabcPrev`, `GabcNext`.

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
- **`continue` dans un `while` avec incrément en fin de corps.** MoonScript
  saute le reste du corps, donc aussi `i += 1` : la boucle tourne sans fin. Vu
  dans `findHeaderEnd` (`%%`) et `fitLineEnds` ; incrémenter *avant* le
  `continue`, ou supprimer le `continue`.
- **`var` JS hissé, local MoonScript par bloc.** Un `var x;` dans une boucle
  n'est pas remis à `nil` à chaque tour, contrairement à un `x = nil` dans le
  corps ; `firstOnLine` de `ChantLine.buildFromChantNotationIndex` en dépend
  (largeur des lignes de texte supplémentaires). Déclarer ces variables avant
  la boucle.
- **Portée conditionnelle des locales.** Une variable affectée seulement dans
  une branche (`badness`, `rightEdge`) est locale à cette branche ; la déclarer
  avant le `if`, sinon la lecture suivante est `nil`.

## Specs et preuves ciblées

`GABC_LUA=<luajit> sh test/run.sh` lance toutes les `test/*_spec.lua` ;
avec des arguments, seulement celles nommées (avec ou sans `.lua`) :
`GABC_LUA=<luajit> sh test/run.sh tones_spec.lua latin_spec.lua`. Utiliser
`nice` et `timeout`.

Specs notables (les totaux affichés par chaque spec font foi ; ceux-ci datent
du 2026-12-09) :

- `norm_spec` : normalisation DO, 497/497 clés (vecteurs `norm_vectors.tsv`) ;
- `latin_spec` : syllabification et accents latins, 43/43 ;
- `tones_spec` : versets par ton, formules fixes, balises `<b>`/`<i>` du
  verset noté aux mêmes syllabes que `pointed_text` et leur passage jusqu'au
  SVG ; 225/225 ;
- `pointing_spec` : 34 versets jgabc, 862 segments, 1 831 assertions ;
- `differences_spec` : différences d'antiennes (fixture
  `test/fixtures/differences.tsv`) : 28 valeurs, 481 chants annotés, 25
  couvertes ; remplace l'ancienne `finales_spec`, qui n'existe plus ;
- `invitatorium_spec` : tons, segments et reprises sur la base d'export,
  repli v1 ;
- `svg_spec` : SVG de `test/reference/` comparés au caractère près (117
  fichiers au 2026-12-09 ; le corpus GABC en compte 115) ;
- `viewer_spec` : ouverture du visualiseur et rendu ;
- `cache_spec` : tous les `.lua` et `.lua.sha256` à jour (43 modules
  d'exécution au 2026-12-09).

Les specs qui gravent du texte (`pointing_spec`, `differences_spec`, …)
chargent `ffi/freetype` : les lancer avec le LuaJIT de l'émulateur
(`test/run.sh` sans `GABC_LUA`), sinon elles échouent à la gravure
(`loop or previous error loading module 'ffi/freetype'`), pas sur la logique
testée.

