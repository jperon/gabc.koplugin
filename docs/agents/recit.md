# Officium cum cantu — éléments non notés (J1 + prototype J2 + J3)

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

Module pur (aucun `require` KOReader, aucune base de données) livré avec
`gabc_tones.lua` et son sidecar. API :

- `ton, err = tones.psalm_verse(texte_DO, "8G"|"1D"|"4E", { intone = false })`
  — le texte conserve `†`, `*` et les accents aigus du DO ; la référence
  `/:ps:vers:/` et les rubriques `/:(…):/` sont retirées ; `intone = false`
  supprime l'intonation du Cantor (versets suivants, LU p. 112) ;
- `parsed = tones.parse_verse(texte_DO)` — `{syllables, flex_at, med_at}`,
  chaque syllabe portant `text` et `accent` (accent lu, jamais deviné) ;
- `gabc, gregobase_id, page = tones.fixed(key)` — formules fixes ;
- `tones.TONES[t]` — hauteurs et citation de page pour chaque ton.

### Comparaison aux tableaux imprimés (LU, « The Tones of the Psalms »)

Les hauteurs sont celles des GABC GregoBase 18352 (Tonus I), 18357 (Tonus IV)
et 18362 (Tonus VIII), qui transcrivent les tableaux imprimés du LU aux pages
ci-dessous. Versets réels du 2026-12-06, avec l'antienne qui régit le ton :

| ton | antienne (id) | verset DO | page LU | intonation / tenue | flexe | cadence finale |
| --- | --- | --- | --- | --- | --- | --- |
| **1D** | 7476 *Veniet ecce Rex* | `/:1:2:/ Sed in lege Dómini volúntas eius, * …` | **p. 113** | `Sed(f) in(gh) lege(h)` ; suite `Sed(h)` | — | `eius(f hr) meditábitur(hg) … nocte.(d)` |
| **4E** | 14188 *Gaude et lætáre* | `/:8:5:/ Quid est homo quod memor es eius? * …` | **p. 115** | `Quid(h) est(gh) homo(h)` ; suite `Quid(h)` | — | `quóniam(ih gr) vísitas(gf) eum?(e)` |
| **8G** | 1896 *Miserére mihi* | `/:4:5:/ Irascímini… peccáre: † … * …` | **p. 117** | `Irascímini,(g) et(h) nolíte(j)` ; suite `Irascímini,(j)` | `peccáre:(hr) (,)` | `cubílibus(i) vestris(j) compungímini.(h gr g)` |

Sorties complètes : `tmp/recit-j2-sorties.txt`. Chaque ton respecte la
terminaison `1 accent + 2 préparatoires` décrite dans le LU pour le mode
considéré ; le cas 8G montre la flexe (LU p. 113, abaissement d'une tierce)
et l'intonation au 1er verset seulement (LU p. 112).

### Vérification

`GABC_LUA=<luajit-ok> sh test/run.sh tones_spec.lua` : **33/33 OK**, dont
14 GABC (6 versets × 2 modes d'intonation + 8 formules fixes) gravés **sans
erreur par `gabc_engine.render(source, 400, {})`** ; `cache_spec.lua` confirme
le `.lua` et son `.sha256` à jour. Aucun test long, aucune suite complète.

### Proposition d'API pour breviarium (à valider, non intégrée)

Le module breviarium garderait son `cantus.units(text)` et son callback
`chant(unit)` ; un adaptateur « tons » ajouterait, avant le `gabc_lookup`
usuel, un genre de pièce supplémentaire :

| `unit` (ou ligne repérée) | appel prototype | GABC envoyé à `gabc_api.render_png` |
| --- | --- | --- |
| `V. Deus in adjutórium…` | `fixed("deus_festal"/"deus_simple"/"deus_simple")` | formule complète selon heure/rang |
| `V. Dómine, lábia…` | `fixed "domine_labia"` | formule complète |
| `V. [I\|J]ube, Dómine…` | `fixed "versus_minor"` ou ton leçon | formule / `tonus lectionum` |
| `V. Convérte nos…` | `fixed "adjutorium_nostrum"` (ton simple) | formule complète |
| `V. Benedicámus Dómino…` | `fixed "benedicamus_advent"` / `"benedicamus_minor"` | formule selon rang/temps/heure |
| `Glória Patri` / `Sicut erat` | `fixed "gloria_patri_8"` (ou ton du psaume) | formule du mode |
| verset `/:ps:vers:/` sous une antienne | `psalm_verse(ligne, ton_de_l_antienne, { intone = i == 1 })` | un GABC par verset |
| cantique (Benedictus/Magnificat/Nunc dimittis) | `psalm_verse(ligne, ton, {})` | `intone` **à chaque** verset (LU p. 113) |
| `V./R.` sans formule | `psalm_verse(ligne, ton_usuel)` | ton de versicule courant |

Le ton d'un psaume se lit dans l'unité antienne déjà appariée par
`gabc_lookup` : `mode:` de l'en-tête + dernière note du GABC (ou `<eu>`),
comme dans les 10 exemples ci-dessus. Le choix de la formule de `Deus in
adjutorium` / `Benedicamus` reste une décision d'heure et de rang, donc un
paramètre explicite, jamais une inférence du texte.

### Affichage — proposition (à trancher par l'utilisateur)

- **A. Psaume entier noté.** Un GABC par verset gravé avec
  `split_lines: true`, donc une image par système comme pour les hymnes.
  Fidèle à la partition, mais 420 versets de psaumes + 46 de cantiques sur
  cette seule journée : coût de gravure et nombre d'images très élevés.
- **B. Premier verset noté + texte pointé.** Le premier verset porte
  l'intonation et le ton ; les suivants restent en texte avec l'accent DO et
  les signes `*` / `†`, éventuellement une légende « ton 8G ». Léger, mais le
  chanteur doit reconstruire les cadences de médiante/terminaison.
- **C. Hybride (recommandé).** B par défaut, avec A sur demande pour un
  psaume ou un cantique donné (réglage « Noter tous les versets »), et
  indentation des formules fixes (Deus in adjutorium, Benedicamus) toujours
  notées : elles sont courtes et ne dépendent pas du ton de l'antienne.

Le prototype ne choisit pas : il fournit les GABC pour A comme pour B, avec
`opts.intone` pour distinguer le premier verset des suivants.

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

## J3 — tables complètes, syllabification, API de texte pointé

Décision utilisateur appliquée : **jamais de psaume entièrement noté**. Un
seul GABC par psaume porte l'intonation et la formule du ton (1er verset) ;
les autres versets sont affichés en texte, avec en option les syllabes
d'accent en gras et les préparatoires en italique.

### Fait

1. **Tables complètes** (`gabc_tones.moon`, `TONES`, 24 entrées avec alias)
   : tons 1–8, `per`, `in_dir`, plus 2*, 3 antiquo, 4 « another position »,
   6 alt, per alt et les quatre `in directum`. 39 terminaisons/différences
   sont enregistrées avec leur `source` : LU pp. 112–117, 213–218, 124 ;
   GregoBase 18352–18366 (id conservé sur chaque ton) ; jgabc `g_tones`
   (lignes 101–241). Le cas manquant du J2 est traité : `8e` est relevé sur
   l'antienne 14194 (GregoBase) et transposé de la cadence 8.G à 1 accent +
   2 préparatoires, avec mention explicite de l'inférence dans sa `source`.
   Les huit tons portent `solemn` (médiation des cantiques évangéliques,
   LU pp. 213–218 ; intonation ornée des cantiques p. 113).
2. **Syllabification latine** (`gabc_latin.moon`) : port du « Psalm Tone
   Tool » de Source & Summit, [bbloomf/jgabc](https://github.com/bbloomf/jgabc),
   URL vérifiée par `git ls-remote` (`ae42fa8`) et licence **Unlicense**
   (`LICENSE`, domaine public), mis en cache une seule fois dans
   `tmp/recit-src/jgabc`. Fichiers portés et cités en tête du module :
   `jquery.hypher.js` + `patterns/la-hypher.js` (modèle `la_VA`, trie et
   points impairs), `gabc-latin-syllables.js` (`removeAcuteAccents`,
   `consonantalJ`), `gabc-latin-accents.js`, `psalmtone.js` (`getWords`,
   `_getSyllables` l. 1203–1214, `addBoldItalic` l. 1257–1352,
   `g_tones` l. 100–276). Les accents implicites (tous les deux syllabes),
   les monosyllabes, les mots hébreux à voyelle unique dans les trois
   dernières syllabes et les cadences à 1 ou 2 accents sont portés.
3. **API** : `psalm_verse(texte, ton, opts)` garde `intone` et ajoute
   `difference` et `solemn` ; `pointed_text(texte, ton) -> {text, role}`
   marque les accents (`"accent"`) et les préparatoires (`"prep"`) de
   chaque membre du verset ; `parse_verse` expose les syllabes, `flex_at` et
   `med_at`. Aucune règle de rang/jour n'est inférée.
4. **Specs ciblées** : `test/latin_spec.lua` **43/43** (dont 30 vecteurs
   Hypher `la_VA` relevés sur le dépôt jgabc) ; `test/tones_spec.lua`
   **166/166**, avec un verset réel par ton 1–8 et peregrinus comparé aux
   pages LU et aux formules jgabc ; **27 GABC** (9 versets intonés, 9
   versets suivants, tonus in directum, 8 formules fixes) gravés sans
   erreur par `gabc_engine.render`. `test/cache_spec.lua` confirme 35
   modules `.lua` + `.sha256` à jour.

Commandes rejouables : `GABC_LUA=<luajit-ok> sh test/run.sh tones_spec.lua
latin_spec.lua cache_spec.lua`.

### Non fait (hors périmètre J3)

- Intégration dans `breviarium.koplugin` : le choix de la formule selon
  l'heure et le rang (`Deus in adjutorium`, `Benedicamus`) reste à faire
  côté Office ; ici ces formules sont de simples clés de `fixed()`.
- Gravure effective du premier verset dans un rendu d'Office, réglage
  « texte pointé » et mise en forme gras/italique dans crengine.
- Vérification des 30 différences sur des partitions imprimées
  physiquement : les hauteurs viennent des GABC GregoBase et des formules
  jgabc, les pages LU citées décrivent les cadences (1/2 accents,
  préparatoires) mais les notes y sont en notation image.

### Correctif J4 — pointage conforme à jgabc (2026-12-07)

L'écart mesuré dans
`/tmp/breviarium-worktrees/psalmi/docs/agents/cantus.md` (« Pointage des
versets », 10 versets sur 10 en divergence) est corrigé dans gabc.koplugin.
Chaque cause a été revérifiée dans jgabc (commit `ae42fa8`) :

- accents par défaut : `psalmtone.js:493–504` donne un accent qu'aux mots de
  deux syllabes (première syllabe) et, au-delà, à la seule des trois
  dernières syllabes contenant `[AEIOUYÆŒæœ]` ; les monosyllabes `et`, `ex`,
  `A`, `te` restent romains. Le port accentuait ces monosyllabes et prenait
  la première voyelle du mot ;
- accents implicites : `psalmtone.js:505–514` pose l'accent tous les deux
  syllabes en remontant de la fin, **par membre de verset** : jgabc appelle
  `addBoldItalic` séparément sur les deux moitiés (`propers.js:2785–2786`).
  Le port calculait cette passe sur le verset entier ;
- `mark` : `psalmtone.js:1289–1348` ne lit que `s.accent`, applique
  `sylsAfterBold` (issu de `getGabcTones`) et n'exige pas `accent == false`
  pour mettre une syllabe en italique. Le port lisait `accent or implicit`,
  ignorait `sylsAfterBold` et laissait une syllabe accentuée romaine au lieu
  de la mettre en italique ;
- cadences : `getGabcTones` (`psalmtone.js:1079–1172`) lit `prep=0` aux
  médiances 1, 2, 3, 5, 6, 7, 8, `prep=3` au peregrinus, et un `after`
  non nul à la médiation 3 et à la terminaison 4. Le port avait relevé ces
  nombres à la main ;
- `segments` : `*` est un séparateur unique (`* `), pas deux espaces après
  la marque.

Fait : `test/pointing_spec.lua` compare 34 versets réels (huit du Ps. 109,
Gloria Patri, Sicut erat, Magnificat, trois versets minimum pour chacun des
huit tons et le peregrinus), soit 862 segments, aux vecteurs générés en
exécutant `psalmtone.js` sous Node (harnais `tmp/pointage-oracle/`). Résultat
**0 écart**, 1 831 assertions dont 35 GABC gravés sans erreur. `psalm_verse`
produit une sortie **octet pour octet identique** sur ces 34 versets avant et
après le correctif ; `latin_spec` 43/43, `tones_spec` 166/166, `cache_spec`
35 modules `.lua`/`.sha256` à jour.

### Correctif J5 — gras/italique dans le premier verset noté (2026-12-07)

Dans le verset gravé par `psalm_verse`, les syllabes d'accent et de
préparation sortaient en romain. `pointed_text` calculait bien les rôles,
mais `psalm_verse` construisait le GABC avec le texte brut des syllabes :
jgabc, lui, entoure la syllabe de `<b>`/`</b>` (accent) ou `<i>`/`</i>`
(préparation) avant la note (`addBoldItalic`, `psalmtone.js` l. 1257–1352,
formats de `bi_formats.gabc` l. 50–52 ; `formatPsalmSyllable` l. 672–675).
La cause était donc dans `gabc_tones.psalm_verse`, pas dans le moteur : le
parseur exsurge accepte `<b>`/`<i>` dans les paroles et `drawing.moon` les
traduit en `font-weight: bold` / `font-style: italic` dans le SVG.

Fait : `mark_roles` (gabc_tones.moon) est désormais l'unique calcul des
rôles, appelé par `pointed_text` et par `psalm_verse` ; le GABC du verset
noté porte les mêmes balises, aux mêmes syllabes. Aucune note ne bouge
(positions `translate(x,0)` identiques avec et sans balises, à la police
factice comme avec la police FreeType réelle). `test/tones_spec.lua` passe à
**182/182** : comparaison balise par balise aux rôles de `pointed_text` pour
les neuf versets de la table, cas 8G « Dixit Dóminus… », présence de
`font-weight: bold` et `font-style: italic` dans le SVG, alignement inchangé.
PNG de contrôle : `tmp/intgras-avant.png`, `tmp/intgras-apres.png` (700×77).

### Incipit « Deus in adjutorium » : variante du jour (2026-12-07)

Défaut signalé à Matines : l'Incipit rendait **les deux fins** (Alleluia et
Laus tibi) avec la rubrique de temps. Le chant est porté par
`gabc_tones.FIXED.deus_festal` (#7417, LU p. 250) ou `deus_simple` (#8235,
LU p. 263) ; breviarium choisit la clé dans `psalmodia.fixedKey` (rang,
temps) puis grave `psalmodia.fixed → tones.fixed`.

Texte DO disponible : la ligne `V. Deus in adjutorium…` est suivie, dans le
même bloc, de `R. Dómine…`, `v. Glória Patri…`, `Sicut erat…` et de
`v. Allelúja.` (Avent, temps ordinaire) ou `v. Laus tibi, Dómine, Rex
ætérnæ glóriæ.` (Septuagésime–Carême). L'unité `fixed` ne porte que la
première ligne ; la fin est sur la ligne déjà retirée comme `extra`
(`psalmodia.moon`, boucle sur `i+2..i+4`).

API ajoutée (aucune API existante changée) :

- `gabc_lookup.handle\lookup_incipit(chant_id, kind)` : segment du même
  chant (`kind` = `alleluia`/`laus`, ou `incipit_alleluia`/`incipit_laus`),
  `nil` sur une base v1 sans ces tables ;
- `gabc_tones.incipit_ending(text)` : « alleluia » ou « laus » lu dans le
  texte DO (nil sinon) ;
- `gabc_tones.incipit_variant(gabc, ending)` : retire la rubrique et l'autre
  fin ; nil si le GABC ne porte pas les deux fins ;
- `gabc_tones.fixed(key, opts)` : `opts.ending` applique la variante
  (nil si elle n'est pas découpable, pour laisser la pièce en texte).

Mesures (`test/incipit_spec.lua`, fixture `test/fixtures/incipit_mini.sql`
copiée de l'export `office-deusin.sqlite`, do_commit `d1daf59`) : les deux
variantes existent pour #7417 et #8235 (segments 640/687 et 579/630
octets) ; Avent = Alleluia seul, Carême = Laus seul, jamais de rubrique ;
base v1 = repli local découpé. PNG 772 px : `tmp/incipitlec-avent.png`
(772×163, 20 537 pixels sombres), `tmp/incipitlec-careme.png` (772×248,
25 256 pixels sombres), trois systèmes chacun.

Modification exacte à faire dans breviarium (non faite ici) :

1. `lib/breviarium/render/psalmodia.moon`, `units` : dans la boucle
   `for j = i + 2, …` qui retire les lignes de l'Incipit, poser
   `incipit_ending = "alleluia"` si `nxt\match "^[vr]%. Allelúja"`, `"laus"`
   si `nxt\match "^[vr]%. Laus tibi"`, et ajouter `:incipit_ending` à la
   table de l'unité `fixed`.
2. `cantus_support.moon`, `makePsalmChant`, branche `fixed` : après
   `gabc = psalmodia.fixed u.key, tones`,
   `if gabc and u.incipit_ending and type(db.lookup_incipit) == "function"`
   → `entry = tones.FIXED[u.key]`,
   `seg = entry and db\lookup_incipit entry.id, u.incipit_ending`,
   `gabc = (seg and seg.gabc) or tones.fixed u.key, { ending: u.incipit_ending }`.
   Un `tones.fixed` nil laisse la pièce en texte, comme aujourd'hui.

### Correctif J6 — notes creuses des versets psalmodiques (2026-12-07)

Dans le GABC de `psalm_verse`, `r` (punctum cavum) sortait sur toutes les
occurrences des jetons ouverts de la médiante et de la terminaison, y compris
la note obligatoire et le ténor répété : Ps 14 v. 1 en 4E donnait
`quis(hr) ha(hr)… ná(hr)` et `mon(hr)`, en 8G `quis(jr)… mon(jr)`.
`apply_cadence` ne garde `r` que sur une syllabe de la cadence qui n'est pas
une préparation fixe de la formule : la note flexible voisine de l'accent
(rôle accent) ou la syllabe post-accent surnuméraire d'un proparoxyton
(dactyle), selon la convention des livres de Solesmes où la syllabe ajoutée
est la creuse (jgabc marque de même `[ocba]` sur `pár(gr)` de `párvulis` 4E,
`psalmtone.js` l. 833/905). La récitation (rôle ténor), les préparations fixes,
l'intonation, la flexe et la note finale restent pleines (`note_of`,
`in_cadence`). Spécs dans `test/euouae_spec.lua` : spondaïque (aucune creuse),
Ps 112 v. 1 en 8G (`Dóminum` médiante → `mi(jr)`, `Dómini` terminaison →
`mi(gr)`), `párvulis` 4E (`pár(gr)`), `fília Dóminus` 4g (une creuse, sur Dó,
pas sur les préparations), Ps 14 v. 1 en 4E et 8G (aucune creuse).
`euouae_spec` 64/64, `tones_spec` 182/182.

### Complies du 2026-12-08, Ps 90 v. 1 et Ps 133 v. 1 : le gr manquant venait d'un office en cache

Contexte réel de l'office de l'Immaculée Conception : l'antienne des Complies
est « Miserére mihi », GregoBase **1896** (mode 8, clef c4, EUOUAE
`j j i j h g`, différence `G`, terminaison `jr i j 'h gr g.`, LU 1961 p. 264 &
266, Lib. ant. 1960 p. 56 & 58). `gabc_lookup` l'apparie sur
`gregobase-office.sqlite` ; `psalmodia.tone` en tire `8G` (différence `G`,
EUOUAE appariée) et `cantus_support.makePsalmChant` appelle
`psalm_verse(texte, "8G", { intone, difference = "G", euouae = GABC de
l'antienne })`.

Mesure de la chaîne réelle (`psalmodia.cleanVerse`, `psalmodia.tone`,
`gabc_tones`, textes de l'office du jour) :

| verset | avant (954bdee) | après (e8db317) |
| --- | --- | --- |
| Ps 90 v. 1, « commorábitur » | `com(i) mo(j) rá(h) bi(j) tur.(g)` | `com(i) mo(j) rá(h) bi(gr) tur.(g)` |
| Ps 133 v. 1, « Dómini » | `ser(i) vi(j) Dó(h) mi(j) ni.(g)` | `ser(i) vi(j) Dó(h) mi(gr) ni.(g)` |

La capture de la liseuse est exactement la colonne « avant ». Aucun cache de
tons persistant n'existe dans breviarium (`tones_cache` est local à un rendu)
et l'unique chemin des versets de psaume passe bien par `psalm_verse` avec
`euouae` : le `gr` sort de `euouae_termination` dès que le code de
gabc.koplugin est celui d'e8db317. Si l'affichage reste ancien, c'est l'office
HTML déjà généré qui est réutilisé : la clé de cache de
`cantus_support.cacheKey` contient la méta de la base gabc, les réglages et la
police, mais pas l'identité du code de gabc.koplugin, et
`office_cache.pluginFingerprint` n'empreinte que les sources de breviarium.
Régénérer l'office (ou supprimer `breviarium/office/<date>-cantus.html` puis le
rouvrir) suffit ; une correction durable serait d'ajouter une empreinte de
gabc.koplugin à cette clé, côté breviarium. Vérifier aussi la copie déployée de
gabc.koplugin : une version antérieure à e8db317 donne le même symptôme sans
cache.

### Correctif J7 — cadences à deux accents (2026-12-08)

Audit `psalm_audit.moon` (10 dates, 364 versets) : la médiante du ton 7
perdait son premier accent (`Dó(i)mi(i)no(i)` au lieu de `Dó(k)mi(jr)no(j)`)
et la terminaison 5a perdait le jeton `gr` (`né(i) runt(h) nos(h)` au lieu de
`né(i) runt(gr) nos(g)`). Cause commune dans `apply_cadence` : la
répartition arrière n'ancrait que le **dernier** accent de la formule ; les
jetons intermédiaires d'une cadence à deux accents cherchaient des rôles
« préparatoire » inexistants et traversaient le premier accent, un jeton
ouvert entre deux accents ne se répétait pas, et un jeton ouvert pouvait
prendre la syllabe du premier accent.

Correction : entre deux accents, les jetons se répartissent sur les
syllabes intermédiaires (borne = accent le plus proche à gauche), un jeton
ouvert y absorbe les surnuméraires (creuse seulement sur la voisine de
l'accent précédent), un jeton sans préparation consomme la syllabe courante,
et un jeton ouvert sans place n'en consomme aucune (jgabc, `++si`).

Mesure avant (e8ab09b) / après, mêmes 10 dates : (a) 305 ok / 19 écarts →
**321 / 3** ; (b) 328 / 11 → **328 / 11** (inchangé : 1 dernière plus courte,
10 plus longues) ; (c) 285 / 79 → **353 / 11** ; EUOUAE non appariée 40 et
tons en repli 22 inchangés. Aucun cas nouveau. Restent en (a) deux préfixes
non chantés et une note manquante (1D2) ; en (c) des médiantes de cantiques
dont le membre est plus court que la formule (Magnificat, Benedictus).

### Intonation ornée des cantiques (2026-12-09)

`psalm_verse` avec `opts.solemn` appliquait la médiante ornée mais gardait
`tone.intonation` : le préfixe orné de `tone.solemn` était écarté par
`intro = #(parse_notes tone.intonation)`. Désormais, quand la formule
solennelle est employée, la coupe intonation/médiante est lue dans
`tone.solemn` elle-même : aucun jeton ouvert dans l'intonation, le premier
jeton ouvert est la note de récitation qui ouvre la médiante. Mesure sur les
huit tons : **2 3 2 2 2 2 2 3** jetons, identique au décompte `intonation` de
jgabc `getGabcTones` (vérifié sous Node). Magnificat 8 solennel :
`Ma(g) gní(hg) fi(gj) cat(j)` (intonation `g hg gj`, comme GregoBase 20651 et
8149), médiante ornée à partir de la récitation `jr` ; l'intonation se répète
à chaque verset (`Et(g) ex(hg) sul(gj) tá(j)`), et `intone = false` part sur
la tenue. `tones_spec` **225/225** (coupe vérifiée pour les huit tons),
`euouae_spec` **94/94**, `cache_spec` 43 modules `.lua`/`.sha256` à jour.
