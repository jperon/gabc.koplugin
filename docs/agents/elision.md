# Élision `<e>` : voyelle géante dans le SVG

## Symptôme

Hymne « Jesu Redemptor omnium » (Vêpres de Noël) : les voyelles élidées
sortent en italique à la taille de la lettrine et chevauchent le texte
(« ant[e] originem », « Sacrát[a] ab », « Patr[e] et »). Capture de référence :
`/home/jacques/programmes/liturgia/verif-office/tmp/u-ui-cantus-4/vesperae-hymnus-91.png`.

## Chant et GABC

La capture correspond à `chants.id = 3001` (version `Solesmes 1961`,
`Liber Usualis` 1961, p. 365). Les élisions y sont écrites `<e>…</e>` dans des
accolades :

```
(c4) JE(c)su(d) Red(eg)ém(gf)ptor(ede) ó(f')mni(e)um,(d.) (;)
Quem(ce) lu(g')cis(h) an(h)t{<e>e</e>}(g) o(g)rí(h!iwj)gi(ivHG)nem,(h.) (:)
...
Sa(hi)rá(g)t{<e>a</e>}(g) ab(fg) al(e)vo(dc) Vír(d)gi(de)nis(e.) (;)
...
Cum(hi) Pa(g)tr{<e>e</e>}(g) et(fg) al(e)mo(dc) Spí(d)ri(de)tu,(e.) (;)
```

Deux autres versions du même hymne existent : `id = 12894`
(`<i>e</i>`, `italicMeansElision`) et `id = 16510` (`<e>` avec NABC).

## Cause

Exsurge rend `<e>` comme `font-style: italic; font-size: 90%` (la même table
`fontStyleDictionary` dans `src/Exsurge.Drawing.ts` et `dist/exsurge.min.js`) :
le pourcentage est relatif à la taille du `<text>` parent, donc la voyelle
reste à la taille du lyrique. C'est correct dans un navigateur et dans le SVG
de référence de l'oracle.

MuPDF, lui, analyse la valeur d'un `style` inline avec `fz_strtof` sans traiter
le `%` (`source/svg/svg-parse.c`, `svg_parse_number_from_style`) : `90%`
devient **90 unités absolues**, soit ≈ 4 × la taille du lyrique (21,6 dans le
viewer) et l'ordre de grandeur de la lettrine (96). Le `%` n'est correctement
interprété que dans l'attribut `font-size`, via `svg_parse_length` — chemin que
le port n'emprunte pas pour les `<tspan>`.

Le shim `gabc_engine.inline_text_styles` ne recopiait que la taille de la
classe sur les `<text>` ; il laissait le `style` des `<tspan>` tel quel.

## Correctif

`inline_text_styles` résout désormais les pourcentages des styles inline des
`<tspan>` en taille absolue (`90%` de 21,6 → `19.44px`), après avoir recopié la
taille du `<text>` parent. Le SVG de l'oracle n'est pas touché : le shim ne
sert qu'au visualiseur.

## Balises voisines dans la base (4 361 chants)

| balise | chants | occurrences | remarque |
| --- | ---: | ---: | --- |
| `<e>` | 96 | 275 | corrigée ici (italique 90 %, MuPDF lisait 90 absolu) |
| `<i>` | 126 | 298 | italique sans `%`, déjà correcte |
| `<sp>` | 486 | 603 | petites capitales / rubrication, hors défaut |
| `<v>` | 216 | 227 | traduction, hors défaut |
| `<c>` | 45 | 59 | rubric, hors défaut |
| `<sc>` | 5 | 23 | `font-variant` non géré par MuPDF |
| `<b>` | 1 | 1 | gras, hors défaut |
| `<alt>` | 5 | 5 | texte alternatif |
| `<nlba>` | 13 | 22 | NABC |
| `<eu>` | 1 346 | 1 346 | NABC |
| `<tt>`, `<u>`, `<ul>`, `<font>` | 0 | 0 | — |

Seul `<e>` combine un pourcentage avec l'analyse de style de MuPDF ; c'est le
seul cas de ce défaut.

## Vérification visuelle

Rendus `gabc_api.render_png` du chant 3001 à 772 px de large (mêmes réglages,
même police) :

- `tmp/elision-avant.png` (master) : les trois élisions (`ante`, `Sacráta`,
  `Patre`) sont des italiques géantes de la hauteur de la lettrine, posées sur
  la portée et le texte voisin.
- `tmp/elision-apres.png` (ce correctif) : `ante`, `Sacráta`, `Patre` gardent
  une petite italique à la taille du lyrique, alignée sur la syllabe ; la
  lettrine `J` reste unique et à sa taille. Les portées, les coupures de ligne
  et le reste du texte sont identiques.

La spec `test/elision_spec` vérifie sur le SVG : une seule lettrine, une seule
élision italique, taille = 90 % du lyrique (12,96 px pour un lyrique à
14,4 px), aucun `%` laissé dans un style, positions x/y et nombre de
`<text>`/`<tspan>` inchangés. `svg_spec` reste à 117/117 identique à l'oracle
(le SVG d'exsurge n'est pas modifié).

Contre-épreuve : le SVG de référence produit par exsurge sous Node pour le même
chant (`tmp/elision-ref.svg`, mêmes `style="font-size: 90%"`) rendu par le même
MuPDF (`tmp/elision-ref-mupdf.png`) montre exactement les mêmes élisions
géantes. Le défaut est donc l'interprétation du `%` par MuPDF, pas une
divergence du port.
