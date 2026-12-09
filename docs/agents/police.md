# Police du texte lyrique : mesures et défaut de taille

Concerne `gabc_font.moon` (mesure et tracé du texte) et
`inline_text_styles` dans `gabc_engine.moon`.

## Symptôme

Sur Android, avec la famille « Linux Libertine Display O » : texte lyrique
beaucoup plus petit qu'attendu, syllabes tassées, lettrine quasi invisible.

## Mesures (2026-12-07)

Les métriques de `gabc_font` sont exactement celles de FreeType, en unités de
police, pour l'OTF/CFF comme pour la TTF (`test/font_probe.lua`) :

| police | units_per_em | avance « Dóminus » | bbox minX/maxY/height | largeur à 20 px |
|---|---|---|---|---|
| LinLibertine_DR.otf (CFF) | 1000 | 3631 | 14 / 658 / 671 | 72,62 px |
| LinLibertine_DRah.ttf | 2048 | 7433 | 33 / 1348 / 1374 | 72,59 px |

Les deux dessins donnent la même largeur à 0,04 % près : la hauteur d'em
(1000 ou 2048) est donc correctement prise en compte. Les hypothèses
« contours cubiques CFF », « avance en 26.6 », « glyphes composites » et
« FT_Set_Char_Size » sont également écartées : les avances sans échelle
égalent `FT_Get_Advance`, et les bbox les métriques FreeType après
`FT_Load_Glyph` (décomposition des composites comprise).

## Cause

La taille du texte n'était pas lue là où elle est écrite :

1. `inline_text_styles` recopie la taille des classes CSS sur chaque
   `<text>` avec le motif `%.([%w_%-]+)%{([^}]*)}`. La famille exsurge vaut
   `… O{}` : l'accolade du gabarit ferme la règle avant `font-size`, donc
   aucune classe n'était recopiée.
2. `gabc_font.font_size` ne lisait que l'attribut (jamais `font-size:
   84.7px` d'un style inline, qui contient un suffixe) et donnait la priorité
   à l'attribut sur le style, contrairement à SVG/CSS.

Résultat : tout `<text>` sans attribut `font-size` était tracé à 16 px, la
taille par défaut héritée, quelle que soit la taille demandée. Sur un écran à
grande échelle (texte de base multiplié par `scaleBySize`) le lyrique paraît
~3× trop petit, et la lettrine, ajustée à sa taille de lignes (style inline),
retombe à 16 px.

## Seconde cause : attributs lus dans `source-index` (2026-12-07, après 1be7bce)

La taille était bonne, mais le texte restait faux (syllabes superposées,
lettrine « D » réduite à sa moitié droite « ) », « R/ » chevauchant le mot
suivant).

`attribute(attrs, name)` cherchait `name="…"` n'importe où dans la chaîne
d'attributs. `x="…"` se trouvait donc dans `source-index="…"` :

1. pour `<text source-index="6" x="-6.98">`, x valait 6 ;
2. pour chaque `<tspan source-index="0">`, x valait 0, ce qui remettait le
   stylo à zéro : toutes les syllabes étaient gravées au même x, et la
   lettrine centrée (`text-anchor="middle"`) débordait à gauche du cadre.

La lecture énumère maintenant les paires nom/valeur complètes.

Dans la même foulée, `layout` et `outline` appliquent le crénage de la face
(`FT_Get_Kerning`, non mis à l'échelle) : la largeur mesurée pour la mise en
page est celle du dessin gravé, glyphes et crénage compris.

## Avant / après

Texte de base 60 px, `initial-style: 2`, LinLibertine_DR.otf :

| | avant | après |
|---|---|---|
| hauteur du tracé de la lettrine | 10,48 px | 80,55 px |
| hauteur du tracé de « ó » | 10,69 px | 36,07 px |

## Signes d'office ℣/℟ (2026-12-09)

`<sp>V/</sp>.`/`<sp>R/</sp>.` (notation GABC standard) et les ℣/℟ littéraux
(y compris via l'échappement `$`) sont dessinés par `gabc_font` : la police
du texte les dessine quand elle a U+2123/U+211F (Noto Serif les a, plage
2100-215f). Sinon leur contour vient de la police de repli d'office, Noto
Serif (`noto/NotoSerif-Regular.ttf`, livrée avec KOReader sur Kobo comme sur
Android ; FreeSerif, NotoSans puis FreeSans si elle manque), chargée par le
même mécanisme FreeType que le texte, mise à l'échelle de la police du texte
et posée sur la ligne de base comme une lettre. Aucune barre n'est dessinée à
la main. L'avance est celle du glyphe de repli à l'échelle. La police de
signes d'exsurge (« Exsurge Characters »), qui n'est pas livrée avec le
plugin, écrit `v`/`r` : `map_office_sign` les ramène à ℣/℟ avant la mesure et
le tracé. Le signe ne prend jamais la place d'une lettrine.

Vérification : `test/office_signs_spec.lua` (glyphe réel, police de repli,
`<sp>V/</sp>`/`<sp>R/</sp>` et `a/` inchangé).

## Vérification

- `test/font_scale_spec.lua` : métriques OTF/TTF contre FreeType, largeur du
  mot cohérente entre OTF et TTF du même dessin (±5 %), avances croissantes
  sans recouvrement, style inline et « px » respectés, lettrine présente.
- `test/text_outline_spec.lua` : après conversion du texte en tracés, deux
  syllabes successives ne se recouvrent pas et la lettrine centrée reste dans
  son cadre, avec Libertine OTF et Noto Serif TTF.
- `test/font_probe.lua` : table des métriques ci-dessus.
  `GABC_PROBE_OTF=…/LinLibertine_DR.otf GABC_PROBE_TTF=…/LinLibertine_DRah.ttf
  sh test/run.sh test/font_probe.lua`

## Gras absent : face sœur puis gras synthétique (2026-12-08)

Sur la HiBreak, la famille de lecture « Linux Libertine Display O » n'a ni
Bold ni Italic dans FontList : le gras des intonations psalmodiques (`<b>`
du GABC généré) retombait en romain, alors que « Linux Libertine O »
(Kobo) a un Bold.

`gabc_font.load` complète donc Bold/BoldItalic :

1. face sœur de la famille de base, si FontList lui connaît réellement un
   Bold. La famille de base est le nom demandé sans un mot de variante
   optique (« Display », « Text », « Caption »), en mot entier :
   « X Display O » → « X O ». Rien n'est pris si la sœur n'a pas de Bold ;
2. sinon gras synthétique : même contour, doublé d'un trait de la même
   couleur, d'épaisseur 2 % de l'em (`SYNTHETIC_BOLD`), jointures rondes.

La mesure suit le dessin : avec la face sœur, c'est sa mesure ; avec le gras
synthétique, l'avance de chaque glyphe est élargie d'une épaisseur de trait
(et la bbox d'autant), sinon le gras mange la syllabe suivante.

Vérification : `test/bold_fallback_spec.lua` (gras synthétique et face sœur,
FontList factice).
