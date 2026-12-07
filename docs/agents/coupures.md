# Coupures de ligne dans une syllabe

Règles qui empêchent une coupure de ligne au milieu d'un groupe de notes, et
leurs options. Implémentées dans `exsurge/chantline.moon`
(`isUnbreakableBefore`, `noteCounts`), utilisées par le découpeur glouton
(`buildFromChantNotationIndex`) et par le découpeur optimal
(`exsurge/linebreaking.moon`, `isBlocked`).

## Unisson insécable (gregorio#1504)

Proposition de fiat96, acceptée par henryso : interdire une coupure entre deux
notes consécutives qui sont

- à la même hauteur,
- dans une même syllabe,
- sans barre entre elles.

Raison citée : selon la méthode de Solesmes, deux notes qui se rencontrent à la
même hauteur forment un *pressus* (ou un oriscus) et se chantent liées ; une
coupure de ligne entre elles fait perdre le pressus au chanteur. Exemples de
l'issue : `ghhg`, `jvIHhg`, `ghh` ; `ghggf` garde le `gg`.

Exception citée dans l'issue : la distropha et la tristropha (notes en strophæ,
`s` en GABC, p. ex. `gssss`) ne forment pas de pressus et pourraient être
coupées (`ggggh`, `fggg`). L'ictus, lui, ne change pas la hauteur : `hgg'f`
reste insécable.

Précision du projet (elle prime sur cette exception) : les strophæ ne sont
pas une exception en soi. Un espace neumatique explicite (`/`, `//`, un blanc,
`/[n]` avec `n > 0`) reste un point de coupure permis, sauf s'il est précédé de
`!` (`!/`, `!//`, `! `) : en GABC, `!` devant un espace rend cet espace
insécable. Sans espace explicite, deux notes à la même hauteur restent
insécables, strophæ comprises. `/!`, `/0` et `/[n <= 0]` collent aussi.
`unisonBreakBehavior = "breakable"` rétablit l'ancien comportement (coupure
permise) ; c'est le défaut de gregorio, alors que ce port décide l'inverse par
défaut (`"unbreakable"`).

## Nombre de notes d'une syllabe (\gresetunbreakablesyllablenotes)

Documentation de gregorio (`doc/Command_Index_User.tex`, macro décrite avec
trois arguments) : « The minimum number of notes in the syllable before the
syllable may be broken across lines » (#1), « the minimum number of notes at
the start of a syllable that must be kept together » (#2), « at the end »
(#3). `tex/gregoriotex-syllable.tex` définit
`\gresetunbreakablesyllablenotes#1#2#3` et l'initialise à `{10}{4}{4}` ;
`\GreEndOfElement` bloque la coupure si le total de la syllabe est inférieur à
#1, si le nombre de notes déjà émises est inférieur à #2, ou s'il en reste
moins de #3.

Le texte de l'issue parle de `\gresetunbreakablesyllablenotes{4}` : c'est le
`4` des débuts et fins de syllabe. Ce port expose les trois valeurs
(`unbreakableSyllableNotes`, `unbreakableInitialNotes`,
`unbreakableFinalNotes`), aux défauts de gregorio 10/4/4. Les mêmes exclusions
que le port amont s'appliquent : clé suivante, barre avant ou après, première
notation de la syllabe suivante.

## Comportement des découpeurs

- Glouton : à une borne insécable, la coupure recule à la dernière borne
  sécable précédente (le groupe passe à la ligne suivante) ; la boucle de
  repli des barres ne franchit pas une borne insécable et l'heuristique de
  débordement (`maxNumNotationsOnLine`) ne la rétablit pas. Si le groupe
  entier est plus large que la ligne, repli sur l'ancien comportement (la
  syllabe est coupée), comme TeX avec une boîte trop large.
- Optimal : `isBlocked` refuse la borne. Si aucun point de coupure n'est
  faisable, le plan retombe sur le glouton.

## Oracle

Le corpus `test/reference` est le SVG d'exsurge 40a2f01, qui n'a pas ces
règles (il n'a que les seuils de notes, codés en dur, dans le découpeur
optimal). `test/svg_spec` et `test/viewer_spec` épinglent donc explicitement
l'ancien comportement (`unisonBreakBehavior = "breakable"`, seuils à 0 en mode
glouton) pour continuer à comparer le port à l'original au caractère près. Les
nouveaux défauts sont couverts par `test/line_break_spec`.
