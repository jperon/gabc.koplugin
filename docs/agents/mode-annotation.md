# Annotation du mode au-dessus de la lettrine

## J1 — `annotation:` chez exsurge, Gregorio et dans la base

**exsurge de référence** (`tmp/exsurge`, commit `40a2f01`). L'en-tête est
analysé dans `GabcHeader` : les champs répétés vont dans `annotationArray`
(`src/Exsurge.Gabc.ts:1900`, même code dans `dist/esm/Exsurge.Gabc.js` et
`exsurge.min.js`). Mais rien n'est appliqué tout seul : c'est
`Gabc.applyHeader(score, ctxt, header, options)` qui pose l'annotation
(`:1894-1923`) :

- les deux premières lignes `annotation:` deviennent une `Annotation` (une
  ligne) ou des `Annotations` (deux lignes) au-dessus de la lettrine ;
- sans `annotation:`, et sauf `options.mode == false`, le mode est écrit par
  `modeText` à partir de `mode:`, `mode-modifier:` et `mode-differentia:` ;
- le chiffre d'un mode 1–8 suit `ctxt.modeNumberSystem`
  (`roman-majuscule` par défaut, `roman-minuscule` ou `arabic`).

Le SVG de l'oracle (`tools/ref/svg.mjs`) ne l'appelle pas : l'en-tête est lu
mais jamais appliqué. Le port avait bien porté `applyHeader` dans
`exsurge/gabc.moon`, mais ne l'appelait nulle part ; `gabc_engine.moon` ne
lisait ni `annotation:` ni `mode:`, d'où l'absence d'annotation jusqu'ici.

**Gregorio.** `annotation:` accepte deux lignes, centrées au-dessus de
l'initiale (`MAX_ANNOTATIONS`, `src/struct.h:704` ; `score.y:831-839` ;
`tex/gregoriotex-main.tex:451-547`). Sans annotation, `mode`,
`mode-modifier` et `mode-differentia` sont composés à la place ; un chiffre
1–8 devient un numéro romain par défaut, réglable par
`\gresetmodenumbersystem` (`score.y:800-814` ;
`src/gregoriotex/gregoriotex-write.c:4717-4729`). Sources locales :
`docs/gregorio-feature-gap.md` §1.

**Base Gregobase office** (`sqlite3 -readonly
/home/jacques/Musique/Gregorien/gabc/data/export/gregobase-office.sqlite`) :

| mesure | valeur |
| --- | ---: |
| chants | 4361 |
| `annotation:` dans le premier bloc d'en-tête (avant `%%`) | 0 |
| `annotation:` dans un second bloc d'en-tête après un premier `%%` | 2 (id 11421 `8g`, id 15456 `4`), tous deux avec `mode:` dans le premier bloc |
| `mode:` dans le premier bloc d'en-tête | 4257 |
| `chants.mode` renseigné | 4257 (104 vides) |

Les valeurs de `mode:` sont `1` à `8`, plus `p` (5), `e` (4), `d` (1) ; pour
les 4257 chants renseignés, `chants.mode` est identique à l'en-tête. Formes
réelles : `mode:8;`, `mode: 1;`, `mode:7;`… Les deux annotations trouvées
après `%%` sont dans des exports à deux blocs d'en-tête, une forme non
standard que Gregorio ne lit pas au-delà du premier `%%`.

**Forme retenue : chiffres arabes.** Dans le corpus grégorien local issu des
éditions de Solesmes, l'annotation au-dessus de l'initiale est un chiffre
arabe suivi de la différentia : `annotation: 8g` (756 fois), `1g` (252),
`1f` (236), `2d` (212), `3.b`, `4e`… (fichiers
`/home/jacques/Musique/Gregorien/gabc/arborescence_par_office/...`, p. ex.
`10678_sitivit_in_te.gabc`). Gregorio sait écrire les deux formes, mais son
défaut est le romain ; pour ressembler aux livres de Solesmes, le port règle
`modeNumberSystem = "arabic"`.

## J2 — Rendu

- `gabc_engine` : `header_values` lit les champs du premier bloc d'en-tête ;
  `annotation_mode` n'accepte qu'un mode commençant par 1–8 (`8`, `8g`,
  `1. f`) et rejette `p`, `e`, `d`, vide. `annotation_for` renvoie d'abord les
  lignes `annotation:` (deux au plus), sinon le mode de l'en-tête, sinon
  `render_opts.mode` (le repli venu de `chants.mode`). Rien quand
  `initial-style: 0`.
- `exsurge/init.moon` : `place_annotation` crée l'`Annotation` ou les
  `Annotations` après `ChantScore.new` et avant `performLayout` ;
  `applyOptions` transmet `mode_number_system`.
- `gabc_api` : `render_png(gabc, opts)` passe `opts.mode` au moteur et
  l'ajoute à `cache_name`/`path_for`, donc à l'empreinte du cache.
- L'annotation est centrée sur l'initiale (`x = staffLeft / 2`) et placée
  au-dessus par la mise en page exsurge, sans déplacer la lettrine ni la
  portée : pour un mode court, `lineExtent` garde la largeur de la lettrine.
- Couleur : quand `render_svg` reçoit `staff_line_color`, l'annotation prend
  cette couleur (même source que les lignes de portée) ; sans option elle
  reste noire, et en noir elle est noire. La couleur est posée sur chaque
  span, pas sur le `<text>` extérieur : MuPDF ne lit que les tspans.

## J3 — Vérification

`test/annotation_spec.lua` vérifie : annotation « 8 » présente et centrée
au-dessus de la lettrine, lettrine et portée immobiles, pas de chevauchement ;
`annotation:` prioritaire sur `mode:` ; rien avec `initial-style: 0` ; rien
pour `p`, `e`, vide ; repli `opts.mode` ; empreinte de cache distincte par
mode. `test/staff_accent_spec.lua` vérifie que l'annotation, `<c>` et
`*`/`**` suivent `staff_line_color` (et passent en noir quand il est noir),
SVG et PNG à l'appui (`tmp/rouge-report/`).

`sh test/run.sh test/annotation_spec.lua svg_spec.lua viewer_spec.lua
api_spec.lua cache_spec.lua` : annotation OK, `svg_spec: 117/117 identical`,
viewer/api/cache OK.

Rendu réel de l'antienne *Cum angelis* (id 173, mode 7) à 772 px :
`tmp/mode-apres.png`, PNG 8 bits niveaux de gris 772 × 166. On voit la
lettrine `C` à gauche, le « 7 » petit et centré juste au-dessus, puis la
portée de quatre lignes et le texte. Comparé au même chant sans mode
(`tmp/mode-avant.png`), la différence ne fait que 23 pixels dans la zone
x 26–31, y 10–18 : seule l'annotation a été ajoutée, la lettrine et la
portée sont identiques au pixel près.


