# Tables de tons — différences d'antiennes (J3 corrigé)

## Où est stockée la différence

La différence d'une antienne n'est **pas** sa dernière note : c'est le label
imprimé à côté du psaume, stocké dans la **clef `annotation:` de l'en-tête
GABC** (`chants.gabc`), en général dans le second bloc d'en-tête, après le
premier `%%`. Le mode vient de la colonne `chants.mode`. Exemples relevés dans
`gregobase-office.sqlite` (lecture seule) :

| id | mode | en-tête | différence |
| ---: | ---: | :--- | :--- |
| 10704 | 7 | `annotation: 7c;` | `7c` |
| 14387 | 1 | `annotation: 1g2;` | `1g2` |
| 10703 | 8 | `annotation: 8g;` | `8g` |
| 10752 | 2 | `annotation: 2*a;` | `2a` (Tonus II*) |

Il n'existe pas de colonne dédiée à la différence. `office-part`
(ex. `office-part: Laudes Ant 3`) numérote l'antienne dans l'office ; ce n'est
pas une différence. Les chiffres seuls (`annotation: 8;`), `Ant`, `Resp`,
`Psall.` et les chiffres romains sont des rubriques, pas des différences.

## Mesure

`luajit dev-tools/differences.lua [base] [sortie.tsv]` (MoonScript compilé,
`gabc_sqlite_cli` en `mode=ro`, `hex(gabc)` pour éviter l'emballage `unistr`
de `sqlite3 -quote` sur les noms non ASCII). Résultat versionné dans
`test/fixtures/differences.tsv` : `mode`, différence, occurrences, id
d'exemple, annotation brute, présence dans `gabc_tones`.

- 6 243 chants au total, 6 030 en mode 1–8, **520 portant une `annotation:`** ;
- **481** annotés d'une différence canonique (`mode + lettre + suffixe`) ;
- **28 valeurs distinctes**, dont **25 déjà couvertes** par `gabc_tones`
  (comparaison insensible à la casse : `8g` = `8G`, `4e` = `4E`) ;
- **3 valeurs absentes**, sur 4 chants : `1g4`, `6c`, `7at` ;
- 39 annotations non canoniques : 15 combinaisons `2*-4a` (13) et `2*-4d` (2),
  24 rubriques ou numéros de mode seuls, sans formule imprimée correspondante.

La table complète des 28 valeurs lue par `test/differences_spec.lua` :

| mode | différences (occurrences) |
| ---: | :--- |
| 1 | a (6), a2 (7), d (5), d2 (13), f (43), g (48), g2 (2), g3 (2), **g4 (1)** |
| 2 | **a (25)**, **c (1)**, d (33) |
| 3 | a (17), a2 (3), b (1), g (3) |
| 4 | e (25) |
| 5 | a (16) |
| 6 | **c (2)**, f (13) |
| 7 | **at (1)**, a (31), c (12), c2 (7), d (9) |
| 8 | c (20), g (123), **g2 (12)** |

## Ajouts (formule imprimée dans une source citée)

Trois seulement ont été ajoutés ; chaque `source` de `gabc_tones.moon` porte
l'id ou la page de la source imprimée.

| différence | occ. | annotation | formule | source imprimée |
| :--- | ---: | :--- | :--- | :--- |
| `2a` | 25 | `2*a` | `ir h i j 'h fr f.` | GregoBase **18355**, *Tonus II\**, alt **a [d]** (Antiphonale Romanum II, 2009, p. 739) |
| `2c` | 1 | `2*c` | `i i i 'ihr h.` | GregoBase **18354**, *Tonus II\**, alt **c [f]** (Antiphonale Romanum II, 2009, p. 739) |
| `8g2` | 12 | `8g2` | `jr i j 'h gr ghg.` | GregoBase **18362**, *Tonus VIII*, alt **g2** (finale `ghg`) ; LU p. 117 |

`2a`, `2c` et `2d*` sont les terminaisons du **Tonus II\***, autre position du
2e ton publiée dans `TONES["2*"]` (ténor `i`, intonation `i hi`, médiante
`i hi hr h i 'j ir i.` transcrite du GABC de GregoBase 18354/18355) ; le 2
ordinaire garde son ténor `h`, son intonation `e f` et sa médiante de jgabc
`'2.'`. `2d*` est le `d [g]` du II*, renommé pour ne pas masquer le `d`
ordinaire (`h g e f`). `8g2` transcrit l'alternative `g2` de GregoBase 18362 ;
`--monasticus` (`hr g er 'ef f.`) et `G*` (`jr i j 'h gr gh..`) restent les
formules distinctes de jgabc. Les noms `2a`, `2c`, `2d*`, `8g2` sont acceptés
par `gabc_tones.resolve` et `psalm_verse` (suffixe numérique inclus).

## Non trouvés — repli actuel, sans formule

Ces valeurs restent **absentes** de `gabc_tones` : aucune formule imprimée
n'a été trouvée sous ce nom dans les sources consultées. Un appel avec une de
ces différences renvoie `différence inconnue` (repli explicite), pas une
cadence inventée.

| différence | occ. | id | annotation | recherche négative |
| :--- | ---: | ---: | :--- | :--- |
| `1g4` | 1 | 11681 | `1g4` | GregoBase 18352 et LU p. 113 publient `g`, `g2`, `g3` (jgabc `1.g`, `1.g2`, `1.g3`) ; pas de `g4` |
| `6c` | 2 | 14679 | `6c` | GregoBase 18360 et LU p. 116 ne publient que `f [c]`, où `[c]` est la hauteur, pas une différence `c` |
| `7at` | 1 | 11482 | `7at` | GregoBase 18361 et LU p. 116 publient `a`, `b`, `c`, `c2`, `d` ; pas de `at` |
| `2*-4a` | 13 | 11415 | `2*-4a` | combinaison de tons, pas un label de différence isolé ; aucune formule imprimée sous ce nom |
| `2*-4d` | 2 | — | `2*-4d` | idem |

## Sources

- *Liber Usualis*, 1961/1962, « The Eight Tones of the Psalms », pp. 112–117,
  `~/Musique/Gregorien/liber-usualis-1961.pdf` (couche texte, lecture seule) :
  pages PDF 224–229 vérifiées pour les rubriques « First Tone » à « Eighth
  Tone » ; les hauteurs des notes ne sont pas extractibles de la couche texte.
- GregoBase, *Toni Communes* 18352–18366 (`~/Musique/Gregorien/gabc/data/gregobase.sqlite`,
  lecture seule) : les `<alt><c><b>…</b>` des chants 18352–18362 portent les
  noms imprimés des différences et leurs notes GABC ; `sources` donne les pages
  de l'*Antiphonale Romanum II* (p. 738–740) et de l'*Antiphonale monasticum I*
  (p. 510–511).
- [bbloomf/jgabc](https://github.com/bbloomf/jgabc), `psalmtone.js`, table
  `g_tones` l. 100–240 (licence Unlicense) : `1.g2`, `2. monasticus`,
  `8.G*`, `7.c` etc.
- *Antiphonale Monasticum*, `~/Musique/Gregorien/AntiphonaleMonasticum.pdf` :
  les toni communes y sont imprimés p. 510–511 (mention repris par GregoBase
  18352–18353) ; aucune différence supplémentaire n'a pu y être lue.

**Règle retenue** : la dernière note d'une antienne n'est pas la cadence finale
du psaume. Seule une formule imprimée, citée avec un id ou une page, peut entrer
dans `gabc_tones` ; sinon la différence reste absente et est listée ici.

## EUOUAE : mesure de `difference_of`

`gabc_tones.difference_of` lit la terminaison notée dans l'EUOUAE de l'antienne
et la compare au contour des terminaisons de `TONES[mode]` (et de l'autre
position `4alt` pour le 4e ton). Sur `gregobase-office.sqlite` (7 722 chants,
**3 178** portant un EUOUAE) :

| état | appariées | non appariées |
| :--- | ---: | ---: |
| avant (4A/A\*/c/d sous des clés internes `--alt*`) | 2 804 | 374 |
| `4alt` publié | 2 947 | 231 |
| + `2a`, `8g2` et clefs à bémol `cb3`/`cb4` | 3 080 | 98 |
| + `2*` (Tonus II\*) | **3 087** | **91** |

Restent 91 : 28 modes hors 1–8 (mode vide, `E`, `e`, `p`), 57 dont l'EUOUAE a
le contour d'une formule d'un autre ton (mode de l'antienne douteux ou formule
courte ambiguë), 5 sans formule connue (8194, 16888, 17089, 20706, 20946) et
1 GABC sans chiffre de clef (20825).

## Terminaison gravée = terminaison de l'EUOUAE

**Règle** : l'EUOUAE imprimée à la fin de l'antienne *est* la terminaison du
psaume ; le verset doit la chanter avec les mêmes notes, à la même hauteur,
donc dans la clef du ton (LU pp. 112–117, « The Eight Tones of the Psalms » :
chaque ton imprime ses différentiæ, et l'antienne les reprend en EUOUAE,
E-u-o-u-a-e = voyelles de « sæculórum amen »).

`gabc_tones.euouae_termination(gabc, mode)` construit cette terminaison :
l'EUOUAE est transposée dans la clef du ton (`height_of`/`letter_of`), puis
appariée aux jetons de la formule imprimée de la différence. Chaque jeton
garde son accent et son `r`, reçoit les notes de l'EUOUAE qui lui reviennent
(réductions appariées) ; un jeton sans note restante est retiré, sauf
l'accent. `psalm_verse` l'emploie quand on lui passe `opts.euouae` (le GABC de
l'antienne) :

```lua
local tone = psalmodia.tone(tones, hit.gabc, hit.mode)
tones.psalm_verse(text, tone.name, { intone = true, difference = tone.difference,
                                    euouae = hit.gabc })
```

**Cas réel du 07-12-2026** (Immaculée Conception, 1res Vêpres) : antienne
« Tota pulchra es María », GregoBase **2922** (mode 1, clef c4, LU 1961
p. 1320 ; même EUOUAE à l'id **9075**), puis Ps 109 v. 1 « Dixit Dóminus
Dómino meo * Sede a dextris meis ».

| syllabe EUOUAE | E | u | o | u | a | e |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| notes | h | h | g | f | g | ghg |

`difference_of` choisit `g` (contour de `hr g f 'gh gr g.`). Avant correctif,
le verset 1g donnait `... dex(g) tris(f) me(gh) is(g)` : le jeton ouvert `gr`
après l'accent était perdu faute de syllabe, soit **g f g h g**. Après,
`dex(g) tris(f) me(ggh) is(g)` : **g f g g h g**, la fin exacte de l'EUOUAE
(`h h` initiaux = récitation du ténor).

**Mesure** sur `gregobase-office.sqlite` (3 087 chants dont l'EUOUAE est
appariée à un ton 1–8, verset fixe Ps 109 v. 1, EUOUAE transposée dans la clef
du ton, comparaison exacte de la fin de la seconde moitié) :

| mode | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | total |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| avant | 639 | 66 | 0 | 119 | 0 | 122 | 444 | 909 | **2 299** |
| après | 728 | 191 | 0 | 120 | 0 | 122 | 444 | 909 | **2 514** |

452 cas n'ont pas d'alignement exact (l'EUOUAE et la formule diffèrent d'une
transposition non octaviée, modes 3 et 5 notamment) : `euouae_termination`
renvoie nil et `psalm_verse` garde la formule de la table, sans invention.
Les modes 3 et 5 restent donc à 0 dans cette mesure : leur EUOUAE est notée
dans une autre clef que le ton, et l'écart de hauteur n'est pas une octave.

## Tonus III : forme romaine (dominante do) et variante monastique (si)

La table du 3e ton mélangeait deux transcriptions : les lettres de jgabc
`g_tones['3.']` (clef **c4**) étaient posées sous une clef **c3**, et le ténor
était fixé à `i` alors que jgabc tire le ténor du jeton ouvert `jr`, soit `j`.
Sous c3, le même `i` vaut ré au lieu de si ; sous c4 et avec `j`, on obtient
la forme romaine : intonation `g hj` = sol-la-do, ténor do, médiante
`g hj jr 'k jr jr 'ih j.` (LU p. 114 ; GregoBase 18356 pour comparaison).

- `TONES["3"]` : forme romaine par défaut, clef c4, ténor `j`, différence
  par défaut `a` (3a est la plus fréquente), `alt: "3m"`.
- `TONES["3m"]` : variante monastique à dominante si, clef c4, ténor `i`,
  intonation `g hi`, d'après jgabc `g_tones['3. antiquo']`. L'Office romain
  ne l'emploie qu'aux Matines de Noël (Antiphonale de Noël) : breviarium doit
  passer explicitement le nom `3m` (par ex. `psalm_verse(texte, "3m")`) pour
  ce cas ; aucune sélection liturgique n'est faite ici.
- Les terminaisons `a2` et `g` de jgabc (`jr ji hi…`) portent un `i` en trop :
  les EUOUAE des antiennes 3a2/3g donnent do la si la sol la / do la si la sol,
  soit `jr h i 'h gr gh..` / `jr h i 'h gr g.`. Avec la correction, les 25
  antiennes annotées 3a/3b/3a2/3g de `gregobase-office.sqlite` sont toutes
  appariées et leur terminaison exacte est reproduite ; les formes de jgabc
  n'en reproduisent que 19.

Mesure sur `gregobase-office.sqlite`, chants de mode 3 portant un EUOUAE
(210), avec `alt: "3m"` :

| état | difference_of | euouae_termination exacte |
| :--- | ---: | ---: |
| avant (clef c3, ténor i, a2/g de jgabc) | 188 | **0** |
| après (clef c4, ténor j, a2/g corrigés, alt 3m) | 182 | **173** |

Le mode 5, lui, était déjà couvert par `euouae_termination` (119 EUOUAE,
113 exactes, inchangé) : le 0 du tableau précédent pour les modes 3 et 5
venait de la comparaison du verset fixe, pas de l'appariement EUOUAE.

## Corrections des tons 1, 2\*, 6, 7, in directum et deus_festal (07-12-2026)

Sources retenues : GregoBase 18352 (ton 1), 18354 (2\*), 18360 (6),
18361 (7) et 7417 (deus_festal) ; Vesperale Romanum (MRoth1910) pour
recouper 1, 6, 7 et in directum ; jgabc `in dir. romanus` (clone 7fc73cc,
`hr f.`) ; LU p. 118 pour le ton in directum.

| ton | correction | contrôle note à note |
| :--- | :--- | :--- |
| 1 | `D` = 18352 `d3`, `D-` = `d2`, `D2` = aucun `d` (cadence dactylique du LU) ; `g3` = `h g f h g g` (et non `h g f g g g`) | suffixes `h g f g h g g f e d` (d3), `h g f g g g f e d` (d2), `h g f h g g` (g3) |
| 2\* | médiante complétée depuis la flexe : `h h i i h i j i i` | 18354 |
| 6 | médiante par défaut à 1 accent + 1 préparation (`h g h f f`), variante 2 accents dans `mediant_alt` | 18360 (AR II), Vaticana VI |
| 7 | `j` manquant après le premier `jr` : `k j j i j j` | 18361, Vesperale |
| in_dir | terminaison `h f` (`hr f.`), page LU p. 118 (et non 124) | jgabc 7fc73cc, MRoth1910, LU p. 118 |
| deus_festal | `gló(h')ri(h)ae.(g.)` (et non `ri(g)ae`) | GregoBase 7417, LU p. 250 |
| 3 | vérifié : médiante `k j j i h j` et terminaison `b` = `j h j j i` conformes au Vesperale ; `a2`/`g` restent celles des antiphons (Vesperale en désaccord) | Vesperale, 18356, EUOUAE 3a2/3g |

Remesure de l'appariement EUOUAE par mode (`gregobase-office.sqlite`,
`difference_of` / `euouae_termination`) :

| mode | EUOUAE | appariés avant → après | exactes avant → après |
| ---: | ---: | :--- | :--- |
| 1 | 749 | 739 → **738** | 735 → **734** |
| 2 | 266 | 264 → 264 | 191 → 191 |
| 3 | 210 | 182 → 182 | 173 → 173 |
| 4 | 293 | 281 → 281 | 121 → 121 |
| 5 | 119 | 113 → 113 | 113 → 113 |
| 6 | 131 | 130 → 130 | 122 → 122 |
| 7 | 454 | 450 → 450 | 444 → 444 |
| 8 | 929 | 922 → 922 | 909 → 909 |

Seul le mode 1 bouge : `g3` corrigé apparie les deux antiennes annotées
`1g3` ; une antienne `1g4` (différence absente de la table) et une antienne
non annotée se détachent, d'où −1 net. Les corrections de médiantes (2\*, 6,
7) ne changent pas l'appariement EUOUAE, qui ne lit que les terminaisons ;
in directum n'a pas de mode.


## Neume final de l'EUOUAE : aucune note comptée deux fois (09-12-2026)

- **Ton II d** (antienne 14199, LU p. 114) : quand le dernier groupe de
  l'EUOUAE a la même hauteur que la fin du précédent (`a(ef)` puis `e.(f)`),
  la réduction des répétitions les soude. La consolidation du dernier neume
  retirait les positions antérieures au dernier jeton puis les lui
  réajoutait : « Dé-us » donnait `De(e) us(ff)`. Le dernier jeton reçoit
  désormais exactement le neume final : `us(f)`, et `Dó(e) mi(fr) nus(f)`
  pour un dactylique (la note creuse ne se chante que s'il y a une syllabe
  à porter). Audit des 10 dates : (b) 328/11 → **334/5**, aucun cas nouveau.
- Les 4 autres écarts « dernière syllabe plus longue » de l'audit (tons
  **1**, **1D**, **3**, **3m**) ont l'EUOUAE **non appariée** : `psalm_verse`
  emploie la formule imprimée telle quelle et son dernier jeton est lui-même
  un neume à plusieurs notes (`gvFED` pour 1/1D, `ih` pour 3/3m). Ce n'est
  pas le jeton ouvert reporté sur la finale ; rien à corriger.
- **Magnificat 7a du 2027-01-24** (antienne 11729) : l'EUOUAE finit par
  `e[ll:1]d`. `[ll:1]` est une annotation de ligne supplémentaire (exsurge
  `gabc.moon`, `processInstructionForNote`, cmd « ll » →
  `note.lowLedgerLine`), pas deux notes : la lecture de `gabc_tones` est
  `e d` (2 notes), portée entière par la finale `gf`. L'audit de breviarium
  compte `e l l d` (son `letters_of` ne retire pas les crochets) et signale
  à tort « dernière syllabe plus courte ».

## Récitation répétée de l'EUOUAE : jamais un neume d'une syllabe (09-12-2026)

Magnificat 4c du 2026-12-09 (antienne **2752**, EUOUAE
`E(i) u(i) o(i) u(i) a(i) e.(h)`, formule imprimée `ir 'i hr h.`, LU p. 115) :
la série des cinq `i` traverse cinq syllabes distinctes de l'EUOUAE et était
attribuée entière au jeton accentué, d'où `<b>Dó</b>(iiiii) mi(hr) num.(h)`
au lieu de `Dó(i) mi(hr) num(h)` (et de même `<b>me</b>(iiiii)o.(h)`).

`euouae_termination` répartit désormais une répétition immédiate qui traverse
plusieurs groupes E-u-o-u-a-e entre les jetons propriétaires de la formule,
un groupe de l'EUOUAE par jeton, dans l'ordre ; les notes en trop sont la
récitation du ténor. Les répétitions d'un même groupe (strophae « hh »)
restent entières sur un seul jeton : la distinction se fait sur les groupes
de l'EUOUAE (`eu_token`), pas sur une règle de hauteur inventée.

Audit breviarium des 10 dates du rapport + 2026-12-09 (400 versets), avant →
après : **totaux inchangés** ((a) 349 ok / 4 écarts, (b) 363 / 6,
(c) 388 / 12, EUOUAE non appariée 47, tons en repli 26). 6 terminaisons
changent, toutes de `iiiii`/`hhhhh` à une note sur l'accent : 4g des
2027-01-20 (Ps 45), 2027-01-23 (Ps 144), 2027-01-24 (Ps 111) et 2026-12-09
(Ps 45) ; 4c des 2027-01-20 (Psalmi) et 2026-12-09 (Magnificat, 2752).

