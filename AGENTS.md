# AGENTS — gabc.koplugin

## Rôle et périmètre

Plugin KOReader qui grave du chant grégorien GABC en SVG, affiché par MuPDF.
Le cœur est réutilisable hors KOReader : modules purs, dépendances injectées
via `gabc_env`. KOReader n'est qu'une couche mince (`gabc_main`,
`gabc_viewer`, `gabc_settings`, `gabc_font`, `gabc_koreader`). Ne jamais
remettre un `require` KOReader dans le cœur (`gabc_norm`, `gabc_lookup`,
`gabc_engine`, `gabc_api`, `gabc_tones`, `gabc_latin`, `exsurge/`) ni dans un
adaptateur pur (`gabc_pure`, `gabc_sha1`, `gabc_sqlite_cli`, `gabc_fake`).

## Commandes

```
tools/refresh-lua.sh                      # recompile .moon -> .lua + .lua.sha256
GABC_LUA=<luajit> sh test/run.sh [spec…]  # specs ciblées (jamais la suite en boucle)
GABC_LUA=<luajit> sh test/cli_smoke.sh    # preuve CLI hors KOReader
luajit dev-tools/differences.lua          # mesure les différences d'antiennes (base ro)
```

Pour un `.moon` modifié :

```
moonc -p X.moon > X.lua
printf %s "$(sha256sum X.moon | cut -c1-64)" > X.lua.sha256
```

`GABC_LUA` pointe vers un LuaJIT compatible quand l'ELF de l'émulateur ne
démarre plus. Utiliser `nice` et `timeout` pour toute commande de test.

## Règles de code

- MoonScript : jamais `end` explicite, jamais `class` ; `(a\match "x") or b`
  (parenthéser les expressions) ; `\` pour les appels de méthode, pas `:`.
- Chaque `.moon` d'exécution est livré avec son `.lua` compilé et son
  `.lua.sha256` (sha256 du `.moon`, 64 hex, sans saut de ligne). Commiter les
  trois ensemble ; `test/cache_spec.lua` le vérifie.
- `exsurge/` est un port épinglé d'exsurge `40a2f01` : le contrat est l'oracle
  SVG (`test/reference/`, comparaison au caractère près). Ne pas « améliorer »
  le port sans régénérer l'oracle.
- Aucune écriture dans les bases de données externes : `gregobase*.sqlite` et
  la base de breviarium sont lues en `mode=ro`.
- API publique inchangée pour breviarium : `gabc_api`, `gabc_lookup`,
  `gabc_tones`. Vérifier `cantus_support.moon` en lecture seule.
- Aucune donnée générée (sqlite, GABC exporté, HTML) modifiée à la main : une
  règle de rendu va dans le code, générable depuis les sources.
- Aucune règle liturgique ou musicale inventée : citer la source (LU page,
  fichier:ligne) ; sans preuve, signaler au lieu de coder.

## Documentation

Les récits, mesures et procédures vont dans `docs/agents/`, jamais dans ce
fichier ni dans `README.md` (destiné aux humains). Une ligne par document :

- `docs/agents/port.md` — portage d'exsurge : décisions, corpus, oracle, intégration au visualiseur, réglages, specs, pièges. Lire avant de toucher `exsurge/` ou le rendu.
- `docs/agents/purity.md` — audit des dépendances, couches du plugin, contrat d'injection `gabc_env`. Lire avant d'ajouter un `require` ou une dépendance au cœur.
- `docs/agents/api.md` — API publique (`gabc_api`, `gabc_lookup`, `gabc_tones`, `gabc_latin`), options de `render_png`, base de chants, CLI, hôtes hors KOReader. Lire avant de modifier une signature publique.
- `docs/agents/recit.md` — Office avec chant : éléments non notés, formules fixes, tables de tons, API de psalmodie, décisions d'affichage. Lire avant de toucher `gabc_tones` ou la psalmodie.
- `docs/agents/tone-finales.md` — différences d'antiennes : mesure, sources imprimées, valeurs absentes. Lire avant de modifier une terminaison de ton.
- `docs/agents/elision.md` — rendu des élisions `<e>` (voyelle géante). Lire avant de toucher le traitement des élisions.
- `docs/agents/mode-annotation.md` — annotation du mode au-dessus de la lettrine. Lire avant de toucher `annotation:` ou la couleur des rubriques.
- `docs/agents/police.md` — métriques des polices OTF/TTF, taille du texte, gras de repli, signes ℣/℟. Lire avant de toucher `gabc_font` ou la mesure du texte.
- `docs/agents/coupures.md` — coupures de ligne dans une syllabe (unisson, seuils de notes). Lire avant de toucher `chantline`/`linebreaking`.
