# Orthographe de 1962 à l'affichage

Conversion purement visuelle des paroles GABC vers l'orthographe des livres de
1962 (« ejus » -> « eius », « eúmdem » -> « eúndem », « cœna » -> « cena »).
Le GABC sur disque, la base et `gabc_norm.text_key` ne changent jamais : la
recherche dans la base garde ses clés, seule la gravure convertit le texte.

## Module `gabc_ortho` (pur)

- `convert_word(w)` : conversion d'un mot, éventuellement balisé
  (`<i>ejus</i>` -> `<i>eius</i>`). Les balises, traductions `<alt>`/`[...]`,
  `<sp>`, `<v>` et commentaires sont conservés tels quels.
- `convert_syllables(texts)` : reconstitue le mot à partir de ses syllabes, le
  convertit, puis redistribue sur le même nombre de syllabes. Une substitution
  reste dans sa syllabe ; une lettre insérée va dans la syllabe du caractère qui
  la précède dans la sortie (`quatuor` -> `quat-tu-or`) ; une lettre supprimée
  disparaît de sa syllabe (`ejícere` -> `e-í-ce-re`). Les `|` (versets) sont
  traités séparément.
- `apply(source)` : en-tête (avant la première ligne `%%`) intact, corps GABC
  converti mot par mot. Les groupes de notes `(...)`, commentaires `%`, échappements
  `$` et barres sont recopiés tels quels.

La comparaison se fait sur une forme canonique d'un octet par caractère
(`æ`/`ǽ`, `œ`, `ë` ont leurs marqueurs). Les règles tolèrent les voyelles
accentuées aiguës (á é í ó ú ý, ǽ) ; la casse et l'accent aigu sont reportés sur
la lettre de remplacement.

## Règles

Elles sont celles fournies avec la tâche (composés `-jic-`, `eumdem`/`quemdam`,
`numquam`/`tamquam`/`quamquam`/`umquam`, préverbes `in-`/`ad-`/`con-`/`sub-`/
`ob-`, `cœl`/`cœn`/`pœnit`/`mœr`, `intellig`/`neglig`, `charit`, `sepulchr`,
`lachrym`/`lacrym`, `inclyt`, `syder`, `sylv`, `hyem`, `quatuor`, `solenn`,
`redemt`, `temtat`, `contemt`, `sumt`, `autorit`, `connubi`, trémas des noms
hébreux). `adsum` ne devient `assum` que devant `p` ou `e` ; `cœnum` reste
`cœnum` ; `quatuor` ne change qu'en mot entier.

**Source liturgique** : aucune page de l'édition de 1962 n'était disponible
dans le dépôt pour vérifier ces règles une à une ; elles viennent de la consigne
et sont à confronter aux éditions (Liber Usualis 1961 / Graduale 1962) avant
d'en ajouter ou d'en retirer. Aucune règle musicale ou liturgique n'a été
inventée ici.

## Intégration

- `gabc_engine.render` applique `Gabc_ortho.apply` avant exsurge quand
  `render_opts.orthography_1962` ou `M.orthography_1962` est vrai.
- Réglage `gabc_settings` : clé `gabc_orthography_1962`, activée par défaut,
  désactivable dans le menu GABC (« 1962 spelling »). Le visualiseur la relit à
  chaque réouverture ; `gabc_api` accepte `opts.orthography_1962` (défaut : le
  réglage, sinon activé) et l'inclut dans l'empreinte du cache PNG.
- `svg_spec` (chemin oracle exsurge direct) reste identique : 117/117.

## Mesures

Sur le corpus de référence (115 GABC), `apply` change le texte de 59 sources.
Les 59 rendues avec les options de l'oracle produisent toutes un SVG différent
de la référence ; les 56 autres restent identiques. Mesure ponctuelle (6,6 s),
pas un test : le corpus complet n'est jamais rejoué en boucle.

## Limites connues

- La conversion est faite sur le flux GABC, pas dans exsurge : les champs
  `lyric-line` de l'en-tête ne sont pas convertis.
- Un mot est délimité comme dans exsurge (espace après un groupe de notes) ; un
  `_` (espace interne) ou une césure de ligne ne permet pas aux motifs de
  traverser, ce qui est voulu.
- Les règles qui traversent une balise de style fonctionnent (`e<i>j</i>us` ->
  `e<i>i</i>us`), mais un contenu protégé (`<alt>`, `<sp>`, `<v>`, `[...]`) est
  laissé intact et ne participe pas au mot.
- Seuls les trémas des mots listés sont retirés ; `ë` n'est toléré comme `e`
  que par ces règles.
- L'alignement ancien/nouveau est un LCS complété position par position : une
  lettre insérée peut aller à la syllabe précédente ou suivante selon la plus
  longue sous-séquence commune (documenté par le test `quat-tu-or`).

## Test

`test/ortho1962_spec.lua` : table de cas (une par règle, pièges `adsum`,
`cœnum`, `numquam`, `Jesu`, majuscule initiale), redistribution syllabique,
application GABC et rendu désactivé/activé. Ciblé :

```
(ulimit -v 3000000; KOREADER_DIR=<koreader> GABC_LUA=luajit \
  timeout 60 nice sh test/run.sh test/ortho1962_spec.lua)
```
