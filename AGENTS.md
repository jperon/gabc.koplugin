# AGENTS — gabc.koplugin

## Rôle et périmètre

Plugin KOReader qui grave du GABC. Le cœur est réutilisable hors KOReader :
modules purs, dépendances injectées via `gabc_env`. KOReader est une couche
mince (`gabc_main`, `gabc_viewer`, `gabc_settings`, `gabc_font`,
`gabc_koreader`). Ne jamais remettre un `require` KOReader dans le cœur
(`gabc_norm`, `gabc_lookup`, `gabc_engine`, `gabc_api`, `gabc_tones`,
`gabc_latin`, `exsurge/`) ni dans un adaptateur pur (`gabc_pure`,
`gabc_sha1`, `gabc_sqlite_cli`, `gabc_fake`).

## Commandes

```
tools/refresh-lua.sh                      # recompile .moon -> .lua + .lua.sha256
GABC_LUA=<luajit> sh test/run.sh [spec…]  # specs ciblées (jamais la suite en boucle)
GABC_LUA=<luajit> sh test/cli_smoke.sh    # preuve CLI hors KOReader
luajit dev-tools/differences.lua          # mesure les différences d'antiennes (base ro)
```

`GABC_LUA` pointe vers un LuaJIT compatible quand l'ELF de l'émulateur ne
démarre plus. Utiliser `nice` et `timeout` pour toute commande de test.

## Règles de code

- MoonScript : jamais `end` explicite, jamais `class` ; `(a\match "x") or b`
  (parenthéser les expressions); `\` pour les appels de méthode, pas `:`.
- Chaque `.moon` d'exécution est livré avec son `.lua` compilé et son
  `.lua.sha256` (sha256 du `.moon`, 64 hex, sans saut de ligne). Commiter les
  trois ensemble. `test/cache_spec.lua` le vérifie.
- `exsurge/` est un port épinglé d'exsurge 40a2f01 : le contrat est l'oracle
  SVG (`test/reference/`, comparaison au caractère près). Ne pas « améliorer »
  le port sans régénérer l'oracle.
- Aucune écriture dans les bases de données externes : `gregobase*.sqlite` et
  la base de breviarium sont lues en `mode=ro`.
- API publique inchangée pour breviarium : `gabc_api`, `gabc_lookup`,
  `gabc_tones`. Vérifier `cantus_support.moon` en lecture seule.

## Décisions et détails

Lire le document associé avant de toucher au sujet :

- `docs/agents/port.md` — décisions du port exsurge, corpus, oracle, pièges ;
- `docs/agents/purity.md` — audit J1 des dépendances, contrat d'injection ;
- `docs/agents/recit.md` — Office avec chant, formules fixes, API de psalmodie ;
- `docs/agents/tone-finales.md` — mesure des différences, sources imprimées, absents ;
- `docs/agents/elision.md`, `docs/agents/mode-annotation.md` — rendu.
- `docs/agents/police.md` — métriques des polices OTF/TTF et taille du texte.
- `docs/agents/coupures.md` — coupures de syllabe (unisson, seuils de notes).

Les récits et mesures vont dans `docs/agents/`, jamais dans ce fichier ni dans
`README.md` (destiné aux humains).
