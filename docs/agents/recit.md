# Officium cum cantu — éléments non notés (J1 + prototype J2)

Jalon d'étude : repérer, dans l'Office, tout ce qui est chanté mais que
l'« Officium cum cantu » actuel laisse en texte, et donner la source mélodique
de chaque élément. Aucune intégration dans breviarium dans ce worktree.

Sources vérifiées (lecture seule) :

- texte réel du 2026-12-06 (dimanche II de l'Avent, I cl.), toutes les heures,
  généré exactement comme `plugin.moon:showOfficeForDate` par
  `dev-tools/cantus_probe.moon` (`breviarium.office_hours.office`, base
  `~/programmes/liturgia/verif-office/brevdata/data/current.sqlite3`, version
  `Rubrics 1960 - 1960`) : `tmp/recit-office-2026-12-06.txt`, 1 441 lignes ;
- `Liber Usualis` 1961/1962, texte local
  `~/Musique/Gregorien/liber-usualis-1961.pdf` (pages citées ci-dessous) ;
- GregoBase : `~/Musique/Gregorien/gabc/data/gregobase.sqlite` (21 086 chants,
  table `gabc_files`) et export office
  `data/export/gregobase-office.sqlite` (4 555 chants) ;
- `breviarium.koplugin/lib/breviarium/render/cantus.moon` : ne découpe
  aujourd'hui que antienne, hymne, répons, invitatoire, antienne finale B.M.V.

## J1 — inventaire mesuré du 2026-12-06

### Elements chantables déjà notés (hors périmètre)

63 lignes `Ant.` (38 textes distincts), 8 marqueurs d'hymne et 5 répons
passent par `gabc_lookup` et sont gravés quand une
partition existe. La sonde `cantus_probe.moon --dates 2026-12-06` donne la
couverture : voir `tmp/recit-j1-probe.log`.

### Elements chantés non notés — fréquences

Mesures reproductibles : `tmp/recit-j1-summary.py`, `tmp/recit-j1-versets.py`,
`tmp/recit-j1-count.py` (temporaires `tmp/recit-*` du worktree).

| élément | occurrences | ventilation par heure | source mélodique |
| --- | ---: | --- | --- |
| versets de psaumes | 420 (29 psaumes/divisions) | Mat 9, Laud 4, Prime 3, Tierce 3, Sexte 3, None 3, Vêp 5, Complies 3 | génératif : ton = mode + différence de l'antienne appariée ; LU pp. 112–117 |
| versets de cantiques | 46 | Benedicatus 12, Magnificat 10, Nunc dimittis 4, Trois Enfants 20 | idem, avec intonation répétée à chaque verset (LU p. 113) |
| `Glória Patri…` (verset) | 52 (`V.` 45, `v.` 7) + 1 ligne nue | Mat 12, Laud 6, Prime 6, Tierce 5, Sexte 5, None 5, Vêp 7, Complies 6 | ton du psaume/cantique, ou formules fixes `Gloria Patri I…VIII` (GregoBase 8199, 8200, 4318, 4536, 4500, 4332, 4652, 4624 ; LU pp. 113–117, 124) |
| `Sicut erat…` (réponse) | 47 | — | même ton que le `Glória Patri` |
| `V. Deus in adjutórium…` + `R. Dómine, ad adjuvándum…` | 11 `V.` (8 avec `+`, 3 à Prime sans signe) | 1 par heure, 4 à Prime | fixe : festif GregoBase **7417** (LU p. 250) ; simple **8235** (LU p. 263) ; solennel **7402** (LU pp. 112, 250) |
| `V. Dómine, lábia ++ mea apéries.` + `R.` | 1 | Matines | fixe : GregoBase **9173** (LU p. 368) |
| `V. [I\|J]ube, Dómine, benedícere.` | 5 | Matines 3, Prime 1, Complies 1 | tonus lectionum / formule de bénédiction : GregoBase **20919** (ton férial des leçons, p. de référence Ant. Rom. II 2009 p. 756) ; LU p. 124 « Tones for the Prayers » |
| `V. Convérte nos +++ Deus…` + `R.` | 1 | Complies | fixe : GregoBase **8208** (Sandhofe) / formulaires SOLESMES ; LU p. 263 (ton simple) |
| `V. Adjutórium nostrum +…` + `R.` | 2 | Prime, Complies | fixe : GregoBase **2426** / **12339** (LU p. 285) |
| `V. Benedicámus Dómino.` + `R. Deo grátias.` | 8 | 1 par heure | fixe selon rang/temps : **9841** « Sundays of Advent And Lent » (LU p. 127) ; **9847** « Minor Hours » (LU p. 240) ; I cl. **4567**/**4568** (LU pp. 124–125), II cl. **7866**/**8245** (p. 125), III cl. **15698** (p. 126), temps pascal **8121** (p. 127) |
| `V. Fidélium ánimæ…` + `R. Amen.` | 6 | Laudes, Matines, None, Sexte, Tierce, Vêp | fixe : **9847** (même GABC que le Benedicamus des heures mineures, LU p. 240) ; Complies le remplace par |
| `V. Divínum auxílium + máneat…` | 1 | Complies | même tonus benedictionis, LU p. 124 |
| `V. Dómine, exáudi oratiónem meam.` + `R. Et clamor meus…` | 16 (8 paires) | 2 par heure | tonus orationum : festif **4487** (LU p. 98) ; férial A/B, antique solennel/simple **4488**, **4489** (LU pp. 99–101) |
| `v. Allelúja.` (ou `Laus tibi…`) | 8 | 1 par heure | fixe : GregoBase **16062–16065** ; LU p. 112 (formule de « Deus in adjutorium ») |
| `v. Orémus.` | 8 | 1 par heure (2 à Complies) | tonus orationum, LU p. 124 |
| versicules `V./R.` propres du jour | 29 | Mat 8, Prime 8, Complies 5, Tierce/Sexte/None 2 each, Laudes/Vêp 1 | génératif : ton de versicule = intonation, tenue, médiation, terminaison ; LU pp. 117–124 (`Toni communes`, « Tones for the Prayers »), GregoBase **20918** (`De Cantus Versus Ad Horas Minores`) |
| `V. Dóminus vobíscum.` | 0 | — | fixe : **4487**, **4488**, **4489**, **4490–4492** (LU pp. 98–101) ; absent du rendu Rubrics 1960 de cette date |

Restent en texte, comme demandé : oraisons (`v. Orémus` + collecte + conclusion),
leçons/capitules (y compris `V. Iube…`,`Benedictio.`) et martyrologe. Ils ne
sont pas des éléments de psalmodie et ne reçoivent pas de ton ici (sauf le ton
férial des leçons, cité ci-dessus comme référence optionnelle).

### Comment connaître le ton et la différence d'un psaume

Le ton ne se déduit pas du texte du psaume mais de l'antienne qui l'encadre.
Dans le GABC de l'antienne (base GregoBase export office) :

1. `mode:` du premier bloc d'en-tête donne le mode 1–8 (4257/4361 chants ;
   valeurs aussi `p`, `e`, `d`, non chantables ici) ;
2. `annotation:` (quasi absente de l'export : 0 dans le premier bloc, 2 après
   un `%%`) donne dans les éditions Solesmes la forme `8g`, `1d`, `4e`… ;
3. à défaut, la **note finale** du GABC — dernière note avant `(::)`, ou dernière
   note du bloc `<eu>…</eu>` — donne la différence (lettre de hauteur). C'est
   cette mesure qui est utilisée ci-dessous.

Dix exemples réels du 2026-12-06 (id de la base exportée, texte, en-tête,
final mesuré dans le GABC) :

| id | antienne | `mode:` | final GABC | ton déduit | psaume régi |
| ---: | --- | ---: | --- | --- | --- |
| 8225 | Regem ventúrum Dóminum (invitatoire) | 5 | `d` (`mus.(ed..)`) | 5d | Ps. 94 |
| 7476 | Véniet ecce Rex | 1 | `d` (`gentes,(ec)`) | **1d** | Ps. 1 |
| 8168 | Confortáte manus dissolútas | 2 | `f` (`álle(f)lú(f)ja.(f)`) | 2f | Ps. 2 |
| 14185 | Gaudéte omnes | 3 | `h` (`<eu>…E.(ih)</eu>`) | 3.der. (h) | Ps. 3 |
| 14188 | Gaude et lætáre, fília Jerúsalem | 4 | `e` (`tu(e)a.(e)`) | **4e** | Ps. 8 |
| 7477 | In advéntu summi Regis | 4 | `e` (`tá(e.)bit.(e.)`) | 4e | Ps. 9 (div.) |
| 14190 | Rex noster advéniet | 5 | `f` (`<eu>…E.(f)</eu>`) | 5f | Ps. 109–113 |
| 1896 | Miserére mihi, Dómine | 8 | `g` (`<eu>…e.(g.)</eu>`) | **8g** | Ps. 4, 90, 133 (Complies) |
| 2504 | Tu es, qui ventúrus es | 8 | `g` (`<eu>…e.(g.)</eu>`) | 8g | Ps. 148 (Vêp) |
| 14194 | María dixit | 8 | `e` (`<eu>…E.(e)</eu>`) | 8e (hors table de démonstration) | Ps. 62 (Laudes) |

Les trois tons retenus pour le prototype J2 sont donc des cas réels du jour :
**8g** (id 1896), **1d** (id 7476), **4e** (id 14188).

### Références mélodiques des formules (à ne pas générer)

| formule | GregoBase id | page LU citée par le GABC / le LU |
| --- | --- | --- |
| Deus in adjutorium, ton festif | 7417 | LU p. 250 |
| Deus in adjutorium, ton simple | 8235 | LU p. 263 |
| Deus in adjutorium, ton solennel | 7402 | LU pp. 112, 250 |
| Domine labia mea aperies | 9173 | LU p. 368 |
| Adjutorium nostrum | 2426, 12339 | LU p. 285 |
| Gloria Patri I / III / IV / V / VI / VII / VIII | 8199, 8200, 4318, 4332, 4500, 4652, 4624 | Graduel 1961 pp. correspondantes ; LU pp. 113–117 |
| Dominus vobiscum (festif / solennel / simple / évangile) | 4487, 4488, 4489, 4490, 4491, 4492 | LU pp. 98–101 |
| Benedicamus Domino, dimanche d'Avent/Carême | 9841 | LU p. 127 |
| Benedicamus Domino, heures mineures + Fidelium animae | 9847 | LU p. 240 |
| Benedicamus Domino, I / II / III cl. | 4567/4568, 7866/8245, 15698 | LU pp. 124–126 |
| Vers des heures mineures | 20918 | Ant. monasticum I, 2005, p. 532 |
| Ton férial des leçons | 20919 | Ant. Romanum II, 2009, p. 756 |
| Tons de psaumes I–VIII, C, D, E, Peregrinus | 18352–18366 | Ant. Romanum II 2009 pp. 738–740 (mêmes mélodies que LU pp. 112–117) |

## J2 — prototype `gabc_tones.moon`

Voir le module, ses specs `test/tones_spec.lua` et le compte rendu en fin de
ce document. Périmètre : module pur, sans KOReader, sans intégration
breviarium.

## Ambiguïtés à trancher avant intégration

- **Différences** : la finale de l'antienne donne la différence, mais les tables
  de démonstration GregoBase 18352–18366 n'épuisent pas toutes les-finales
  (ex. 8e ci-dessus) ; il faut une table complète par mode avant l'intégration.
- **Solennel / férial** : le même texte (`Deus in adjutorium`, `Benedicamus`)
  a plusieurs mélodies selon le rang et l'heure ; le choix est une règle
  liturgique, pas une propriété du texte. Le prototype prend le ton en argument.
- **Intonation au 1er verset seulement** : LU p. 112 ; exception des cantiques
  (intonation à chaque verset, LU p. 113) et des psaumes divisés sous une même
  antienne avec un seul `Gloria Patri` (pas de répétition).
- **Tonus in directum** : le `Glória Patri` et les versicules qui n'ont pas de
  formule propre se chantent sur le ton courant ; un prototype ne peut pas
  deviner quel ton est « courant » sans contexte d'heure + antienne.
- Les accents DO (`†`, `*`, accents aigus) sont déjà dans le texte de
  `office_hours` : le prototype les consomme, il ne les invente pas.
