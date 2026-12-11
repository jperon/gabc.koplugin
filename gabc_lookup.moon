-- API de recherche : texte DO normalisé -> chant GregoBase.
-- SQLite en lecture seule, via le même module ljsqlite3 que KOReader.
-- Aucune UI ici : le module est utilisable depuis un sous-processus.

import normalize_text, text_key from require "gabc_norm"

env = require "gabc_env"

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

-- Extension additive des tons d'invitatoire (tables optionnelles, base v1).
-- Un chant n'est un ton que s'il figure dans invitatorium_tones. Les strophes
-- sont cherchées par chant_id : dix tons ont une clé de texte qui diffère du
-- DO, la table des tons est donc la source d'ordre fiable.
TONES = [[
SELECT chant_id, mode, label, version, source_book, source_page, note
FROM invitatorium_tones
ORDER BY label, version, chant_id
]]
TONES_BY_MODE = [[
SELECT chant_id, mode, label, version, source_book, source_page, note
FROM invitatorium_tones
WHERE mode = ?
ORDER BY label, version, chant_id
]]
TONE_BY_ID = [[
SELECT chant_id, mode, label, version, source_book, source_page, note
FROM invitatorium_tones
WHERE chant_id = ?
]]
TONE_SEGMENTS = [[
SELECT s.idx, s.kind, s.key, st.text, s.gabc
FROM segments s
JOIN invitatorium_tones it ON it.chant_id = s.chant_id
LEFT JOIN segment_texts st ON st.key = s.key
WHERE s.chant_id = ?
ORDER BY s.idx
]]
REPRISE = [[
SELECT sm.key, sm.chant_id, s.gabc, st.text
FROM segment_matches sm
JOIN segments s ON s.chant_id = sm.chant_id AND s.idx = sm.idx
JOIN segment_texts st ON st.key = sm.key
WHERE sm.key = ? AND st.genre = 'invitatorium_repetitio'
ORDER BY sm.chant_id, sm.idx
]]
-- Une ligne par code H###/W### résolu, jamais par antienne ; `chant_id`
-- désigne le ton complet. Table optionnelle (absente d'un export v1).
INDICATION = [[
SELECT chant_id, source_book, source_page, note
FROM invitatorium_indications
WHERE code = ?
]]
-- Extension additive de l'Incipit « Deus in adjutorium » : un même chant
-- porte deux variantes découpées (incipit_alleluia, incipit_laus), sans
-- rubrique ni fin en double. Tables optionnelles (absentes d'un export v1).
INCIPIT = [[
SELECT s.chant_id, s.idx, s.kind, s.key, st.text, s.gabc
FROM segments s
LEFT JOIN segment_texts st ON st.key = s.key
WHERE s.chant_id = ? AND s.kind = ?
ORDER BY s.idx
]]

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

pref_rank = (version, prefs) ->
  return math.huge unless prefs
  for i, pref in ipairs prefs
    return i if version == pref
  math.huge

tone_of = (row) ->
  return nil unless row
  {
    chant_id: tonumber row[1]
    mode: row[2]
    label: row[3]
    version: row[4]
    source_book: row[5]
    source_page: row[6]
    note: row[7]
  }

-- Port de parseResponseParts (src/segments.coffee) : le texte DO des répons
-- n'est pas le texte indexé, il garde les lignes R./V./&Gloria. Le premier
-- R. ouvre le corps ; chacun des suivants, après le verset, est une reprise
-- (y compris la reprise finale après le Gloria). Une reprise dont le texte
-- est celui du corps garde le kind « corpus » : le lecteur revient au corps.
raw_parts = (text) ->
  entries = {}
  corpus = nil
  seen_verse = false
  gloria = false
  push = (role, value) ->
    entries[#entries + 1] = {role: role, text: tostring value}
  for line0 in tostring(text or "")\gmatch "[^\n]*"
    line = (line0\match "^%s*(.-)%s*$")
    continue if line == ""
    lower = line\lower!
    -- Rubriques, renvois non résolus, contrôles de mise en page : pas des
    -- paroles.
    continue if lower\match "^%(%s*sed%f[%W]" or line\match "^[$@_]"
    if lower\match "^&gloria"
      unless gloria
        push "gloria", CANONICAL_GLORIA
        gloria = true
      continue
    prefix = (lower\match "^v%.%s+")
    if prefix
      body = line\sub #prefix + 1
      -- « V. Glória Patri » est la doxologie, pas le verset.
      if (normalize_text body)\match "^gloria patri"
        unless gloria
          push "gloria", body
          gloria = true
      elseif not seen_verse
        push "versus", body
        seen_verse = true
      continue
    if line\sub(1, 1) == "*"
      -- Suite d'un corps long : elle appartient à la partie précédente.
      last = entries[#entries]
      last.text = last.text .. " " .. line if last
      continue
    prefix = (lower\match "^r%.br%.%s+") or (lower\match "^r%.%s+")
    if prefix
      part = line\sub #prefix + 1
      if corpus == nil
        corpus = part
        push "corpus", part
      elseif seen_verse
        push "reponse", part
      -- Avant le verset, c'est la répétition du corps : déjà présente.
      continue
  corpus_norm = nil
  for entry in *entries
    if entry.role == "corpus"
      corpus_norm = normalize_text entry.text
      break
  corpus_norm = normalize_text corpus if corpus_norm == nil and corpus
  parts = {}
  add = (kind, value) ->
    return if value == nil
    normalized = normalize_text value
    return if normalized == ""
    parts[#parts + 1] = {kind: kind, text: normalized, key: text_key(normalized)}
  for entry in *entries
    kind = entry.role
    if entry.role == "reponse"
      kind = (normalize_text(entry.text) == corpus_norm) and "corpus" or "repetitio"
    add kind, entry.text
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
  deps = env.get!
  ok, db = pcall deps.open_db, db_path
  unless ok
    return nil, "SQLite indisponible : " .. tostring db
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
  -- Les tables optionnelles (répons, conditions, invitatoire, incipit) ne
  -- sont préparées qu'au premier usage : ouvrir la base ne paie plus une
  -- dizaine de requêtes que la plupart des appelants ne liront jamais. Un
  -- échec est mémorisé (false) et vaut nil, comme avant.
  optional_sql = {
    conditions: CONDITIONS
    parts: PARTS
    segment: SEGMENT_CANDIDATES
    tones: TONES
    tones_mode: TONES_BY_MODE
    tone: TONE_BY_ID
    tone_segments: TONE_SEGMENTS
    reprise: REPRISE
    indication: INDICATION
    incipit: INCIPIT
  }
  optional_cache = {}
  optional = (name) ->
    cached = optional_cache[name]
    return cached or nil if cached ~= nil
    ok, stmt = pcall -> db\prepare optional_sql[name]
    optional_cache[name] = ok and stmt or false
    optional_cache[name] or nil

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
        condition = condition_rank optional("conditions"), {key}, candidate.id, context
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
      parts_stmt = optional "parts"
      segment_stmt = parts_stmt and optional "segment"
      return nil unless parts_stmt and segment_stmt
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
          condition_rank(optional("conditions"), keys, candidate.id, context)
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

    -- Filtre et tri génériques, aucune règle d'Office : l'appelant fournit
    -- le mode, un libellé/différence et des versions préférées. Le choix du
    -- ton pour une antienne donnée reste à breviarium.
    list_invitatorium_tones: (mode, opts) =>
      if type(mode) == "table"
        opts = mode
        mode = opts.mode
      tones_stmt = optional "tones"
      tones_mode_stmt = optional "tones_mode"
      stmt = mode != nil and tones_mode_stmt or tones_stmt
      stmt = tones_stmt unless stmt
      return nil unless stmt
      needle = opts and (opts.label or opts.difference)
      needle = (tostring needle)\lower! if needle
      rows = if mode != nil and stmt == tones_mode_stmt
        rows_of stmt, {tostring mode}
      else
        rows_of stmt
      tones = {}
      for row in *rows
        tone = tone_of row
        continue if mode != nil and tone.mode ~= tostring mode
        if needle
          label = (tostring tone.label)\lower!
          continue unless label\find needle, 1, true
        tones[#tones + 1] = tone
      prefs = opts and opts.prefs
      if prefs and #prefs > 0
        table.sort tones, (a, b) ->
          ap = pref_rank a.version, prefs
          bp = pref_rank b.version, prefs
          return ap < bp unless ap == bp
          return a.label < b.label unless a.label == b.label
          a.chant_id < b.chant_id
      tones

    -- Le chant ou les critères fournis désignent le ton ; le résultat porte
    -- ses segments ordonnés (idx 0–4 strophes, 5 Gloria, 6 Sicut) et, en
    -- plus, ses métadonnées dans `tone`. nil si le chant n'est pas un ton.
    lookup_invitatorium: (criteria) =>
      tone_segments_stmt = optional "tone_segments"
      return nil unless tone_segments_stmt
      chant_id = criteria
      if type(criteria) == "table"
        candidates = self\list_invitatorium_tones criteria
        return nil unless candidates and #candidates > 0
        chant_id = candidates[1].chant_id
      return nil unless chant_id
      rows = rows_of tone_segments_stmt, {tonumber chant_id}
      return nil if #rows == 0
      out = {}
      for row in *rows
        out[#out + 1] = {
          idx: tonumber row[1]
          kind: row[2]
          key: row[3]
          text: row[4]
          gabc: row[5]
        }
      tone_stmt = optional "tone"
      if tone_stmt
        tone_rows = rows_of tone_stmt, {tonumber chant_id}
        out.tone = tone_of tone_rows[1]
      out

    -- Reprise partielle d'une antienne : clé du texte après le premier '*',
    -- même normalisation que gabc_norm. Un chant_id peut départager les
    -- antiennes qui chantent la même reprise.
    lookup_invitatorium_reprise: (text, opts) =>
      reprise_stmt = optional "reprise"
      return nil unless reprise_stmt
      key = text_key normalize_text text
      rows = rows_of reprise_stmt, {key}
      wanted = opts and opts.chant_id
      for row in *rows
        continue if wanted and tonumber(row[2]) ~= tonumber wanted
        return {
          gabc: row[3]
          text: row[4]
          key: row[1]
          chant_id: tonumber row[2]
        }
      nil

    -- Indication H###/W### résolue vers un ton complet. Sans table, base v1
    -- ou code non résolu : nil, sans erreur (repli vers le choix par mode).
    lookup_invitatorium_indication: (code) =>
      indication_stmt = optional "indication"
      return nil unless indication_stmt and code
      rows = rows_of indication_stmt, {tostring code}
      row = rows[1]
      return nil unless row
      {
        chant_id: tonumber row[1]
        source_book: row[2]
        source_page: row[3]
        note: row[4]
      }

    -- Alias court, même contrat que lookup_invitatorium_indication.
    invitatorium_indication: (code) =>
      self\lookup_invitatorium_indication code

    -- Variante découpée de l'Incipit d'un chant : `kind` vaut « alleluia »
    -- ou « laus » (ou le nom complet « incipit_alleluia » / « incipit_laus »).
    -- nil sur une base sans ces segments : l'appelant garde alors sa formule
    -- fixe, découpée localement par gabc_tones.incipit_variant.
    lookup_incipit: (chant_id, kind) =>
      incipit_stmt = optional "incipit"
      return nil unless incipit_stmt and chant_id and kind
      name = tostring kind
      name = "incipit_" .. name unless name\match "^incipit_"
      row = (rows_of incipit_stmt, {tonumber(chant_id), name})[1]
      return nil unless row
      {
        chant_id: tonumber row[1]
        idx: tonumber row[2]
        kind: row[3]
        key: row[4]
        text: row[5]
        gabc: row[6]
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
      for _, stmt in pairs optional_cache
        stmt\close! if stmt
      db\close!
      true
  }
  handle, nil

M
