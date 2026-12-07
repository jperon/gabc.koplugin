-- API de recherche : texte DO normalisé -> chant GregoBase.
-- SQLite en lecture seule, via le même module ljsqlite3 que KOReader.
-- Aucune UI ici : le module est utilisable depuis un sous-processus.

import normalize_text, text_key from require "gabc_norm"

SCHEMA_VERSION = "1"

CANDIDATES = [[
SELECT c.id, c.version, c.mode, c.gabc, c.proofread
FROM matches m
JOIN texts t ON t.key = m.key
JOIN chants c ON c.id = m.chant_id
WHERE m.key = ? AND t.genre = ?
]]
CANDIDATES_ANY = [[
SELECT c.id, c.version, c.mode, c.gabc, c.proofread
FROM matches m
JOIN chants c ON c.id = m.chant_id
WHERE m.key = ?
]]
-- Extension additive du schéma v1 : conditions d'usage lues dans le titre
-- GregoBase (dominica, feria, simplex, minor, major, tempus_paschale,
-- memoria). Une base sans cette table garde le comportement v1, même quand
-- l'appelant fournit un contexte.
CONDITIONS = [[
SELECT condition FROM match_conditions WHERE key = ? AND chant_id = ?
]]
-- Extension additive des répons : les tables peuvent être absentes (base v1).
PARTS = [[
SELECT ord, kind, part_key, text FROM response_parts WHERE key = ? ORDER BY ord
]]
SEGMENT_CANDIDATES = [[
SELECT sm.key, sm.chant_id, sm.idx, s.gabc, c.version, c.proofread
FROM segment_matches sm
JOIN segments s ON s.chant_id = sm.chant_id AND s.idx = sm.idx
JOIN chants c ON c.id = sm.chant_id
WHERE sm.key = ?
ORDER BY sm.chant_id, sm.idx
]]
VERSIONS = "SELECT version, count(*) AS n FROM chants GROUP BY version ORDER BY version"

-- Texte réel du `[Gloria1]` de Psalterium/Common/Prayers.txt, employé par
-- `parseResponseParts` de src/segments.coffee (le `&Gloria1` du DO n'est qu'un
-- marqueur).
CANONICAL_GLORIA = "gloria patri et filio et spiritui sancto"
META = "SELECT key, value FROM meta"

rows_of = (stmt, bind) ->
  stmt\reset!
  if bind and #bind > 0
    stmt\bind unpack bind
  out = {}
  row = stmt\step!
  while row
    out[#out + 1] = row
    row = stmt\step!
  out

rank_of = (candidate, prefs) ->
  pref = math.huge
  if prefs
    for i, version in ipairs prefs
      if candidate.version == version
        pref = i
        break
  {pref, candidate.proofread == 1 and 0 or 1, candidate.id}

-- 0 = au moins une condition vraie, 1 = aucune condition (repli), 2 = toutes
-- les conditions fausses. Sans contexte, ou sur une base sans table de
-- conditions, tout le monde vaut 1 : le classement v1 est inchangé. Une clé
-- peut être passée pour chaque partie du chant (répons en parties) : une seule
-- condition satisfaite suffit à départager le chant.
condition_rank = (stmt, keys, chant_id, context) ->
  return 1 unless context and stmt
  seen = false
  for key in *keys
    continue unless key
    for row in *rows_of stmt, {key, tonumber chant_id}
      condition = row[1]
      continue unless condition
      seen = true
      return 0 if context[condition]
  seen and 2 or 1

better = (a, b) ->
  for i = 1, math.max(#a, #b)
    return true if a[i] < b[i]
    return false if a[i] > b[i]
  false

-- Port de parseResponseParts (src/segments.coffee) : le texte DO des répons
-- n'est pas le texte indexé, il garde les lignes R./V./&Gloria.
raw_parts = (text) ->
  corpus = nil
  versus = nil
  reprise = nil
  final = nil
  seen_verse = false
  gloria = false
  for line0 in tostring(text or "")\gmatch "[^\n]*"
    line = (line0\match "^%s*(.-)%s*$")
    continue if line == ""
    lower = line\lower!
    if lower\match "^&gloria"
      gloria = true
      continue
    prefix = (lower\match "^v%.%s+")
    if prefix
      if versus == nil
        versus = line\sub(#prefix + 1)
      seen_verse = true
      continue
    prefix = (lower\match "^r%.br%.%s+") or (lower\match "^r%.%s+")
    if prefix
      part = line\sub(#prefix + 1)
      if corpus == nil
        corpus = part
      elseif seen_verse
        if reprise == nil
          reprise = part
        else
          final = part
  parts = {}
  add = (kind, value) ->
    return if value == nil
    normalized = normalize_text value
    return if normalized == ""
    parts[#parts + 1] = {kind: kind, text: normalized, key: text_key(normalized)}
  add "corpus", corpus
  add "versus", versus
  add "repetitio", reprise
  add "gloria", CANONICAL_GLORIA if gloria
  add "corpus", final or corpus
  parts

-- Une seule lettrine par pièce : toute partie après la première reprend le
-- corps avec `initial-style: 0;` (ce qui supprime aussi l'annotation de mode).
-- La valeur existante est remplacée sur place avant le %% ; sinon l'en-tête
-- est inséré juste avant le %%. Une valeur en trop est écartée, jamais
-- doublée.
without_initial = (gabc) ->
  source = tostring gabc
  out = {}
  pos = 1
  in_header = true
  replaced = false
  while pos <= #source
    nl = source\find "\n", pos, true
    stop = nl or (#source + 1)
    line = source\sub pos, stop - 1
    if in_header and line\match "^[ \t]*%%+[ \t\r]*$"
      out[#out + 1] = "initial-style: 0;" unless replaced
      out[#out + 1] = line
      replaced = true
      in_header = false
    elseif in_header and line\match "^[ \t]*initial%-style[ \t]*:"
      unless replaced
        out[#out + 1] = "initial-style: 0;"
        replaced = true
    else
      out[#out + 1] = line
    break unless nl
    pos = nl + 1
  table.insert out, 1, "initial-style: 0;" unless replaced
  table.concat out, "\n"

-- Couverture d'abord, puis la règle du lookup v1 (préférence, proofread, id).
-- Le rang de condition précède la couverture : un chant dont l'usage convient
-- au jour gagne, même s'il couvre moins de parties. Sans contexte il vaut 1
-- pour tous et l'ordre d'avant est conservé.
segment_rank = (candidate, prefs, condition) ->
  base = rank_of candidate, prefs
  {condition, -candidate.covered, base[1], base[2], base[3]}

M = {}

M.open = (db_path) ->
  ok, loaded = pcall ->
    require "ffi/loadlib"
    require "lua-ljsqlite3/init"
  unless ok
    return nil, "SQLite indisponible : " .. tostring loaded
  ok, db = pcall loaded.open, db_path, "ro"
  unless ok
    return nil, "impossible d'ouvrir " .. tostring db_path .. " : " .. tostring db
  ok, meta = pcall rows_of, db\prepare(META)
  unless ok
    db\close!
    return nil, "base illisible : " .. tostring meta
  version = nil
  for row in *meta
    version = row[2] if row[1] == "schema_version"
  unless version == SCHEMA_VERSION
    db\close!
    return nil, "schema_version " .. tostring(version) ..
      " (attendu " .. SCHEMA_VERSION .. ")"
  ok, prepared = pcall ->
    { db\prepare(CANDIDATES), db\prepare(CANDIDATES_ANY), db\prepare(VERSIONS) }
  unless ok
    db\close!
    return nil, "base incomplète : " .. tostring prepared
  by_genre, any_genre, versions_stmt = unpack prepared
  meta_stmt = db\prepare(META)
  conditions_stmt = nil
  ok, conditions_stmt = pcall -> db\prepare CONDITIONS
  conditions_stmt = nil unless ok
  -- Les tables de répons sont optionnelles : une base v1 garde le lookup
  -- simple et lookup_responsory renvoie nil (repli à l'appelant).
  parts_stmt = nil
  segment_stmt = nil
  ok, parts_stmt = pcall -> db\prepare(PARTS)
  unless ok
    parts_stmt = nil
  else
    ok, segment_stmt = pcall -> db\prepare(SEGMENT_CANDIDATES)
    unless ok
      parts_stmt\close!
      parts_stmt = nil

  handle = {
    lookup: (text, genre, prefs, context) =>
      key = text_key normalize_text text
      stmt = genre and by_genre or any_genre
      found = rows_of stmt, genre and {key, genre} or {key}
      return nil if #found == 0
      best = nil
      best_rank = nil
      for row in *found
        candidate = {
          id: row[1]
          version: row[2]
          mode: row[3]
          gabc: row[4]
          proofread: row[5]
        }
        condition = condition_rank conditions_stmt, {key}, candidate.id, context
        candidate_rank = rank_of candidate, prefs
        table.insert candidate_rank, 1, condition
        if not best_rank or better candidate_rank, best_rank
          best = candidate
          best_rank = candidate_rank
      {
        id: best.id
        version: best.version
        mode: best.mode
        gabc: best.gabc
      }

    lookup_responsory: (text, prefs, context) =>
      return nil unless parts_stmt
      key = text_key normalize_text text
      plan = rows_of parts_stmt, {key}
      parts = {}
      if #plan > 0
        for row in *plan
          parts[#parts + 1] = {kind: row[2], text: row[4], key: row[3]}
      else
        parts = raw_parts text
      return parts if #parts == 0

      -- Les conditions sont enregistrées sur la clé du texte entier et/ou sur
      -- celle d'une partie : les deux sont consultées pour un même chant.
      keys = {key}
      for part in *parts
        keys[#keys + 1] = part.key unless part.key == key

      -- Un seul chant pour tout le répons : on ne revient pas en arrière
      -- chercher un autre chant pour la partie manquante.
      candidates = {}
      for i, part in ipairs parts
        for row in *rows_of segment_stmt, {part.key}
          -- ljsqlite3 renvoie les entiers non-rowid sous forme de cdata :
          -- tonumber les rend stables comme clés de table et comme ids.
          id = tonumber row[2]
          candidate = candidates[id]
          unless candidate
            candidate = {
              id: id
              version: row[5]
              proofread: tonumber row[6]
              covered: 0
              segments: {}
            }
            candidates[id] = candidate
          unless candidate.segments[i]
            candidate.segments[i] = {gabc: row[4]}
            candidate.covered += 1
      best = nil
      best_rank = nil
      for _, candidate in pairs candidates
        rank = segment_rank candidate, prefs,
          condition_rank(conditions_stmt, keys, candidate.id, context)
        if not best_rank or better rank, best_rank
          best = candidate
          best_rank = rank

      out = {}
      for i, part in ipairs parts
        entry = {kind: part.kind, text: part.text}
        if best and best.segments[i]
          entry.gabc = best.segments[i].gabc
          entry.gabc = without_initial(entry.gabc) unless i == 1
          entry.chant_id = best.id
        out[#out + 1] = entry
      out

    versions: =>
      out = {}
      for row in *rows_of versions_stmt
        out[#out + 1] = {version: row[1], count: row[2]}
      out

    meta: =>
      values = {}
      for row in *rows_of meta_stmt
        values[row[1]] = row[2]
      values

    close: =>
      by_genre\close!
      any_genre\close!
      versions_stmt\close!
      meta_stmt\close!
      conditions_stmt\close! if conditions_stmt
      if parts_stmt
        parts_stmt\close!
        segment_stmt\close!
      db\close!
      true
  }
  handle, nil

M
