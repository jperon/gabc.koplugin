# Tables de tons — finales de l’Office mesurées (J3)

Mesure : `python3 tools/finales.py` (base lue en `mode=ro`), résultat commité dans
`test/fixtures/finales.tsv` (74 lignes : mode, finale, occurrences, id d’exemple).
6 030 chants sur 6 243 portent un `mode:` 1–8 et une finale lisible ;
la finale est celle que lit `breviarium` (`lastNote` dans `psalmodia.moon`) :
dernière lettre `a–m` du corps avant le premier `(::)`, hors Euouae et hors `[…]`.
C’est cette lettre qui est comparée aux clés de `gabc_tones.TONES[mode].terminations`
(comparaison insensible à la casse : `8g` / `8G`).

## Décision

Les 25 finales absentes des tables et rencontrées au moins 10 fois dans la base
sont ajoutées comme différences avec une cadence **mesurée** : les quatre
dernières notes les plus fréquentes sous cette finale, accent sur
l’avant-avant-dernière note (structure des cadences du LU). Chaque entrée porte
une `source` citant la page du LU, le ton de GregoBase 18352–18366, la ligne de
jgabc et l’antienne relevée. Ce sont des **inférences**, au même titre que `8e`
(antienne 14194) : à vérifier sur partition pour un usage liturgique strict.
`7c` était déjà dans la table (jgabc 7.c, GregoBase 18361, LU p. 116) : un test
de non-régression le couvre. Sur les 57 paires absentes avant J3, 32 restent
rares (1–9 occurrences) : ce sont des transcriptions atypiques, pas des
différences ; 40 paires au total ont moins de 10 occurrences (dont 8 déjà
couvertes). Toutes sont mesurées dans la fixture, mais seules les 25 fréquentes
sont ajoutées aux tables.

## Récapitulatif par mode

| mode | chants | finales présentes | finales absentes ajoutées | page LU | ton de référence |
| ---: | ---: | --- | --- | ---: | ---: |
| 1 | 1346 | a d f g | c (22) e (14) h (70) | 113 | 18352 |
| 2 | 562 | d | e (10) f (489) h (44) | 114 | 18353 |
| 3 | 417 | b g | c (13) e (343) h (12) j (25) | 114 | 18356 |
| 4 | 653 | e g | f (214) h (19) i (34) | 115 | 18357 |
| 5 | 255 | a | d (204) f (25) h (18) | 115 | 18359 |
| 6 | 394 | f | h (13) | 116 | 18360 |
| 7 | 811 | a b c d | e (656) f (19) g (28) h (16) i (49) | 116 | 18361 |
| 8 | 1592 | e g | a (13) f (50) h (45) | 117 | 18362 |

## Mesure complète (74 paires)

`✓` = clé déjà présente (ou ajoutée) dans la table ; `—` = finale atypique non retenue.

| mode | finale | occ. | ex. | table |
| ---: | :---: | ---: | ---: | :---: |
| 1 | a | 5 | 15083 | ✓ |
| 1 | b | 1 | 20094 | — |
| 1 | c | 22 | 5210 | ✓ |
| 1 | d | 1136 | 376 | ✓ |
| 1 | e | 14 | 5271 | ✓ |
| 1 | f | 65 | 4413 | ✓ |
| 1 | g | 28 | 4715 | ✓ |
| 1 | h | 70 | 1911 | ✓ |
| 1 | i | 2 | 4882 | — |
| 1 | j | 2 | 5446 | — |
| 1 | l | 1 | 15060 | — |
| 2 | a | 4 | 4427 | — |
| 2 | c | 1 | 20052 | — |
| 2 | d | 4 | 4382 | ✓ |
| 2 | e | 10 | 5150 | ✓ |
| 2 | f | 489 | 513 | ✓ |
| 2 | g | 6 | 4711 | — |
| 2 | h | 44 | 1905 | ✓ |
| 2 | i | 3 | 5741 | — |
| 2 | l | 1 | 10542 | — |
| 3 | b | 1 | 9352 | ✓ |
| 3 | c | 13 | 2732 | ✓ |
| 3 | d | 3 | 8355 | — |
| 3 | e | 343 | 1823 | ✓ |
| 3 | f | 8 | 5837 | — |
| 3 | g | 7 | 5713 | ✓ |
| 3 | h | 12 | 4805 | ✓ |
| 3 | i | 5 | 5559 | — |
| 3 | j | 25 | 4705 | ✓ |
| 4 | a | 1 | 20150 | — |
| 4 | c | 1 | 6290 | — |
| 4 | d | 8 | 6432 | — |
| 4 | e | 362 | 770 | ✓ |
| 4 | f | 214 | 1957 | ✓ |
| 4 | g | 14 | 2134 | ✓ |
| 4 | h | 19 | 4128 | ✓ |
| 4 | i | 34 | 4698 | ✓ |
| 5 | a | 1 | 20177 | ✓ |
| 5 | c | 1 | 18435 | — |
| 5 | d | 204 | 1824 | ✓ |
| 5 | e | 2 | 6811 | — |
| 5 | f | 25 | 5202 | ✓ |
| 5 | g | 2 | 6188 | — |
| 5 | h | 18 | 5007 | ✓ |
| 5 | i | 1 | 4903 | — |
| 5 | k | 1 | 16470 | — |
| 6 | a | 2 | 20056 | — |
| 6 | c | 6 | 5679 | — |
| 6 | e | 1 | 15071 | — |
| 6 | f | 366 | 1883 | ✓ |
| 6 | g | 3 | 11501 | — |
| 6 | h | 13 | 4089 | ✓ |
| 6 | i | 2 | 4954 | — |
| 6 | j | 1 | 6126 | — |
| 7 | a | 6 | 19541 | ✓ |
| 7 | b | 2 | 9724 | ✓ |
| 7 | c | 29 | 1927 | ✓ |
| 7 | d | 4 | 9629 | ✓ |
| 7 | e | 656 | 173 | ✓ |
| 7 | f | 19 | 4151 | ✓ |
| 7 | g | 28 | 4886 | ✓ |
| 7 | h | 16 | 5597 | ✓ |
| 7 | i | 49 | 4972 | ✓ |
| 7 | j | 2 | 4991 | — |
| 8 | a | 13 | 14224 | ✓ |
| 8 | b | 3 | 5338 | — |
| 8 | d | 5 | 5349 | — |
| 8 | e | 308 | 1822 | ✓ |
| 8 | f | 50 | 3153 | ✓ |
| 8 | g | 1156 | 53 | ✓ |
| 8 | h | 45 | 4785 | ✓ |
| 8 | i | 7 | 4723 | — |
| 8 | j | 4 | 5215 | — |
| 8 | l | 1 | 18314 | — |

## Sources

- *Liber Usualis* 1961/1962, « The Eight Tones of the Psalms », pp. 112–117 ;
  cadences des modes citées sur chaque entrée de `gabc_tones.moon`.
- GregoBase, *Toni Communes* 18352–18366 (`gregobase.sqlite`, lecture seule),
  tableaux à différences multiples reproduits dans `TONES` ; finale des antiennes
  mesurée sur `data/export/gregobase-office.sqlite` (lecture seule).
- [bbloomf/jgabc](https://github.com/bbloomf/jgabc), `psalmtone.js`, table
  `g_tones` l. 100–276 (licence Unlicense) : `7.c`, `4.E`, `8.G` etc.
- `8e` : antienne GregoBase 14194 « María dixit », déjà transposée de `8.G`.
