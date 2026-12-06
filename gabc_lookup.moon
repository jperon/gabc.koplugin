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
VERSIONS = "SELECT version, count(*) AS n FROM chants GROUP BY version ORDER BY version"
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

better = (a, b) ->
  for i = 1, 3
    return true if a[i] < b[i]
    return false if a[i] > b[i]
  false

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

  handle = {
    lookup: (text, genre, prefs) =>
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
        candidate_rank = rank_of candidate, prefs
        if not best_rank or better candidate_rank, best_rank
          best = candidate
          best_rank = candidate_rank
      {
        id: best.id
        version: best.version
        mode: best.mode
        gabc: best.gabc
      }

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
      db\close!
      true
  }
  handle, nil

M
