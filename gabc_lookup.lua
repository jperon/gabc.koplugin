local normalize_text, text_key
do
  local _obj_0 = require("gabc_norm")
  normalize_text, text_key = _obj_0.normalize_text, _obj_0.text_key
end
local env = require("gabc_env")
local SCHEMA_VERSION = "1"
local CANDIDATES = [[SELECT c.id, c.version, c.mode, c.gabc, c.proofread
FROM matches m
JOIN texts t ON t.key = m.key
JOIN chants c ON c.id = m.chant_id
WHERE m.key = ? AND t.genre = ?
]]
local CANDIDATES_ANY = [[SELECT c.id, c.version, c.mode, c.gabc, c.proofread
FROM matches m
JOIN chants c ON c.id = m.chant_id
WHERE m.key = ?
]]
local CONDITIONS = [[SELECT condition FROM match_conditions WHERE key = ? AND chant_id = ?
]]
local PARTS = [[SELECT ord, kind, part_key, text FROM response_parts WHERE key = ? ORDER BY ord
]]
local SEGMENT_CANDIDATES = [[SELECT sm.key, sm.chant_id, sm.idx, s.gabc, c.version, c.proofread
FROM segment_matches sm
JOIN segments s ON s.chant_id = sm.chant_id AND s.idx = sm.idx
JOIN chants c ON c.id = sm.chant_id
WHERE sm.key = ?
ORDER BY sm.chant_id, sm.idx
]]
local VERSIONS = "SELECT version, count(*) AS n FROM chants GROUP BY version ORDER BY version"
local CANONICAL_GLORIA = "gloria patri et filio et spiritui sancto"
local META = "SELECT key, value FROM meta"
local TONES = [[SELECT chant_id, mode, label, version, source_book, source_page, note
FROM invitatorium_tones
ORDER BY label, version, chant_id
]]
local TONES_BY_MODE = [[SELECT chant_id, mode, label, version, source_book, source_page, note
FROM invitatorium_tones
WHERE mode = ?
ORDER BY label, version, chant_id
]]
local TONE_BY_ID = [[SELECT chant_id, mode, label, version, source_book, source_page, note
FROM invitatorium_tones
WHERE chant_id = ?
]]
local TONE_SEGMENTS = [[SELECT s.idx, s.kind, s.key, st.text, s.gabc
FROM segments s
JOIN invitatorium_tones it ON it.chant_id = s.chant_id
LEFT JOIN segment_texts st ON st.key = s.key
WHERE s.chant_id = ?
ORDER BY s.idx
]]
local REPRISE = [[SELECT sm.key, sm.chant_id, s.gabc, st.text
FROM segment_matches sm
JOIN segments s ON s.chant_id = sm.chant_id AND s.idx = sm.idx
JOIN segment_texts st ON st.key = sm.key
WHERE sm.key = ? AND st.genre = 'invitatorium_repetitio'
ORDER BY sm.chant_id, sm.idx
]]
local INDICATION = [[SELECT chant_id, source_book, source_page, note
FROM invitatorium_indications
WHERE code = ?
]]
local INCIPIT = [[SELECT s.chant_id, s.idx, s.kind, s.key, st.text, s.gabc
FROM segments s
LEFT JOIN segment_texts st ON st.key = s.key
WHERE s.chant_id = ? AND s.kind = ?
ORDER BY s.idx
]]
local rows_of
rows_of = function(stmt, bind)
  stmt:reset()
  if bind and #bind > 0 then
    stmt:bind(unpack(bind))
  end
  local out = { }
  local row = stmt:step()
  while row do
    out[#out + 1] = row
    row = stmt:step()
  end
  return out
end
local rank_of
rank_of = function(candidate, prefs)
  local pref = math.huge
  if prefs then
    for i, version in ipairs(prefs) do
      if candidate.version == version then
        pref = i
        break
      end
    end
  end
  return {
    pref,
    candidate.proofread == 1 and 0 or 1,
    candidate.id
  }
end
local condition_rank
condition_rank = function(stmt, keys, chant_id, context)
  if not (context and stmt) then
    return 1
  end
  local seen = false
  for _index_0 = 1, #keys do
    local _continue_0 = false
    repeat
      local key = keys[_index_0]
      if not (key) then
        _continue_0 = true
        break
      end
      local _list_0 = rows_of(stmt, {
        key,
        tonumber(chant_id)
      })
      for _index_1 = 1, #_list_0 do
        local _continue_1 = false
        repeat
          local row = _list_0[_index_1]
          local condition = row[1]
          if not (condition) then
            _continue_1 = true
            break
          end
          seen = true
          if context[condition] then
            return 0
          end
          _continue_1 = true
        until true
        if not _continue_1 then
          break
        end
      end
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  return seen and 2 or 1
end
local better
better = function(a, b)
  for i = 1, math.max(#a, #b) do
    if a[i] < b[i] then
      return true
    end
    if a[i] > b[i] then
      return false
    end
  end
  return false
end
local pref_rank
pref_rank = function(version, prefs)
  if not (prefs) then
    return math.huge
  end
  for i, pref in ipairs(prefs) do
    if version == pref then
      return i
    end
  end
  return math.huge
end
local tone_of
tone_of = function(row)
  if not (row) then
    return nil
  end
  return {
    chant_id = tonumber(row[1]),
    mode = row[2],
    label = row[3],
    version = row[4],
    source_book = row[5],
    source_page = row[6],
    note = row[7]
  }
end
local raw_parts
raw_parts = function(text)
  local entries = { }
  local corpus = nil
  local seen_verse = false
  local gloria = false
  local push
  push = function(role, value)
    entries[#entries + 1] = {
      role = role,
      text = tostring(value)
    }
  end
  for line0 in tostring(text or ""):gmatch("[^\n]*") do
    local _continue_0 = false
    repeat
      local line = (line0:match("^%s*(.-)%s*$"))
      if line == "" then
        _continue_0 = true
        break
      end
      local lower = line:lower()
      if lower:match("^%(%s*sed%f[%W]" or line:match("^[$@_]")) then
        _continue_0 = true
        break
      end
      if lower:match("^&gloria") then
        if not (gloria) then
          push("gloria", CANONICAL_GLORIA)
          gloria = true
        end
        _continue_0 = true
        break
      end
      local prefix = (lower:match("^v%.%s+"))
      if prefix then
        local body = line:sub(#prefix + 1)
        if (normalize_text(body)):match("^gloria patri") then
          if not (gloria) then
            push("gloria", body)
            gloria = true
          end
        elseif not seen_verse then
          push("versus", body)
          seen_verse = true
        end
        _continue_0 = true
        break
      end
      if line:sub(1, 1) == "*" then
        local last = entries[#entries]
        if last then
          last.text = last.text .. " " .. line
        end
        _continue_0 = true
        break
      end
      prefix = (lower:match("^r%.br%.%s+")) or (lower:match("^r%.%s+"))
      if prefix then
        local part = line:sub(#prefix + 1)
        if corpus == nil then
          corpus = part
          push("corpus", part)
        elseif seen_verse then
          push("reponse", part)
        end
        _continue_0 = true
        break
      end
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  local corpus_norm = nil
  for _index_0 = 1, #entries do
    local entry = entries[_index_0]
    if entry.role == "corpus" then
      corpus_norm = normalize_text(entry.text)
      break
    end
  end
  if corpus_norm == nil and corpus then
    corpus_norm = normalize_text(corpus)
  end
  local parts = { }
  local add
  add = function(kind, value)
    if value == nil then
      return 
    end
    local normalized = normalize_text(value)
    if normalized == "" then
      return 
    end
    parts[#parts + 1] = {
      kind = kind,
      text = normalized,
      key = text_key(normalized)
    }
  end
  for _index_0 = 1, #entries do
    local entry = entries[_index_0]
    local kind = entry.role
    if entry.role == "reponse" then
      kind = (normalize_text(entry.text) == corpus_norm) and "corpus" or "repetitio"
    end
    add(kind, entry.text)
  end
  return parts
end
local without_initial
without_initial = function(gabc)
  local source = tostring(gabc)
  local out = { }
  local pos = 1
  local in_header = true
  local replaced = false
  while pos <= #source do
    local nl = source:find("\n", pos, true)
    local stop = nl or (#source + 1)
    local line = source:sub(pos, stop - 1)
    if in_header and line:match("^[ \t]*%%+[ \t\r]*$") then
      if not (replaced) then
        out[#out + 1] = "initial-style: 0;"
      end
      out[#out + 1] = line
      replaced = true
      in_header = false
    elseif in_header and line:match("^[ \t]*initial%-style[ \t]*:") then
      if not (replaced) then
        out[#out + 1] = "initial-style: 0;"
        replaced = true
      end
    else
      out[#out + 1] = line
    end
    if not (nl) then
      break
    end
    pos = nl + 1
  end
  if not (replaced) then
    table.insert(out, 1, "initial-style: 0;")
  end
  return table.concat(out, "\n")
end
local segment_rank
segment_rank = function(candidate, prefs, condition)
  local base = rank_of(candidate, prefs)
  return {
    condition,
    -candidate.covered,
    base[1],
    base[2],
    base[3]
  }
end
local M = { }
M.open = function(db_path)
  local deps = env.get()
  local ok, db = pcall(deps.open_db, db_path)
  if not (ok) then
    return nil, "SQLite indisponible : " .. tostring(db)
  end
  if not (ok) then
    return nil, "impossible d'ouvrir " .. tostring(db_path .. " : " .. tostring(db))
  end
  local meta
  ok, meta = pcall(rows_of, db:prepare(META))
  if not (ok) then
    db:close()
    return nil, "base illisible : " .. tostring(meta)
  end
  local version = nil
  for _index_0 = 1, #meta do
    local row = meta[_index_0]
    if row[1] == "schema_version" then
      version = row[2]
    end
  end
  if not (version == SCHEMA_VERSION) then
    db:close()
    return nil, "schema_version " .. tostring(version) .. " (attendu " .. SCHEMA_VERSION .. ")"
  end
  local prepared
  ok, prepared = pcall(function()
    return {
      db:prepare(CANDIDATES),
      db:prepare(CANDIDATES_ANY),
      db:prepare(VERSIONS)
    }
  end)
  if not (ok) then
    db:close()
    return nil, "base incomplète : " .. tostring(prepared)
  end
  local by_genre, any_genre, versions_stmt = unpack(prepared)
  local meta_stmt = db:prepare(META)
  local optional_sql = {
    conditions = CONDITIONS,
    parts = PARTS,
    segment = SEGMENT_CANDIDATES,
    tones = TONES,
    tones_mode = TONES_BY_MODE,
    tone = TONE_BY_ID,
    tone_segments = TONE_SEGMENTS,
    reprise = REPRISE,
    indication = INDICATION,
    incipit = INCIPIT
  }
  local optional_cache = { }
  local optional
  optional = function(name)
    local cached = optional_cache[name]
    if cached ~= nil then
      return cached or nil
    end
    local stmt
    ok, stmt = pcall(function()
      return db:prepare(optional_sql[name])
    end)
    optional_cache[name] = ok and stmt or false
    return optional_cache[name] or nil
  end
  local handle = {
    lookup = function(self, text, genre, prefs, context)
      local key = text_key(normalize_text(text))
      local stmt = genre and by_genre or any_genre
      local found = rows_of(stmt, genre and {
        key,
        genre
      } or {
        key
      })
      if #found == 0 then
        return nil
      end
      local best = nil
      local best_rank = nil
      for _index_0 = 1, #found do
        local row = found[_index_0]
        local candidate = {
          id = row[1],
          version = row[2],
          mode = row[3],
          gabc = row[4],
          proofread = row[5]
        }
        local condition = condition_rank(optional("conditions"), {
          key
        }, candidate.id, context)
        local candidate_rank = rank_of(candidate, prefs)
        table.insert(candidate_rank, 1, condition)
        if not best_rank or better(candidate_rank, best_rank) then
          best = candidate
          best_rank = candidate_rank
        end
      end
      return {
        id = best.id,
        version = best.version,
        mode = best.mode,
        gabc = best.gabc
      }
    end,
    lookup_responsory = function(self, text, prefs, context)
      local parts_stmt = optional("parts")
      local segment_stmt = parts_stmt and optional("segment")
      if not (parts_stmt and segment_stmt) then
        return nil
      end
      local key = text_key(normalize_text(text))
      local plan = rows_of(parts_stmt, {
        key
      })
      local parts = { }
      if #plan > 0 then
        for _index_0 = 1, #plan do
          local row = plan[_index_0]
          parts[#parts + 1] = {
            kind = row[2],
            text = row[4],
            key = row[3]
          }
        end
      else
        parts = raw_parts(text)
      end
      if #parts == 0 then
        return parts
      end
      local keys = {
        key
      }
      for _index_0 = 1, #parts do
        local part = parts[_index_0]
        if not (part.key == key) then
          keys[#keys + 1] = part.key
        end
      end
      local candidates = { }
      for i, part in ipairs(parts) do
        local _list_0 = rows_of(segment_stmt, {
          part.key
        })
        for _index_0 = 1, #_list_0 do
          local row = _list_0[_index_0]
          local id = tonumber(row[2])
          local candidate = candidates[id]
          if not (candidate) then
            candidate = {
              id = id,
              version = row[5],
              proofread = tonumber(row[6]),
              covered = 0,
              segments = { }
            }
            candidates[id] = candidate
          end
          if not (candidate.segments[i]) then
            candidate.segments[i] = {
              gabc = row[4]
            }
            candidate.covered = candidate.covered + 1
          end
        end
      end
      local best = nil
      local best_rank = nil
      for _, candidate in pairs(candidates) do
        local rank = segment_rank(candidate, prefs, condition_rank(optional("conditions"), keys, candidate.id, context))
        if not best_rank or better(rank, best_rank) then
          best = candidate
          best_rank = rank
        end
      end
      local out = { }
      for i, part in ipairs(parts) do
        local entry = {
          kind = part.kind,
          text = part.text
        }
        if best and best.segments[i] then
          entry.gabc = best.segments[i].gabc
          if not (i == 1) then
            entry.gabc = without_initial(entry.gabc)
          end
          entry.chant_id = best.id
        end
        out[#out + 1] = entry
      end
      return out
    end,
    list_invitatorium_tones = function(self, mode, opts)
      if type(mode) == "table" then
        opts = mode
        mode = opts.mode
      end
      local tones_stmt = optional("tones")
      local tones_mode_stmt = optional("tones_mode")
      local stmt = mode ~= nil and tones_mode_stmt or tones_stmt
      if not (stmt) then
        stmt = tones_stmt
      end
      if not (stmt) then
        return nil
      end
      local needle = opts and (opts.label or opts.difference)
      if needle then
        needle = (tostring(needle)):lower()
      end
      local rows
      if mode ~= nil and stmt == tones_mode_stmt then
        rows = rows_of(stmt, {
          tostring(mode)
        })
      else
        rows = rows_of(stmt)
      end
      local tones = { }
      for _index_0 = 1, #rows do
        local _continue_0 = false
        repeat
          local row = rows[_index_0]
          local tone = tone_of(row)
          if mode ~= nil and tone.mode ~= tostring(mode) then
            _continue_0 = true
            break
          end
          if needle then
            local label = (tostring(tone.label)):lower()
            if not (label:find(needle, 1, true)) then
              _continue_0 = true
              break
            end
          end
          tones[#tones + 1] = tone
          _continue_0 = true
        until true
        if not _continue_0 then
          break
        end
      end
      local prefs = opts and opts.prefs
      if prefs and #prefs > 0 then
        table.sort(tones, function(a, b)
          local ap = pref_rank(a.version, prefs)
          local bp = pref_rank(b.version, prefs)
          if not (ap == bp) then
            return ap < bp
          end
          if not (a.label == b.label) then
            return a.label < b.label
          end
          return a.chant_id < b.chant_id
        end)
      end
      return tones
    end,
    lookup_invitatorium = function(self, criteria)
      local tone_segments_stmt = optional("tone_segments")
      if not (tone_segments_stmt) then
        return nil
      end
      local chant_id = criteria
      if type(criteria) == "table" then
        local candidates = self:list_invitatorium_tones(criteria)
        if not (candidates and #candidates > 0) then
          return nil
        end
        chant_id = candidates[1].chant_id
      end
      if not (chant_id) then
        return nil
      end
      local rows = rows_of(tone_segments_stmt, {
        tonumber(chant_id)
      })
      if #rows == 0 then
        return nil
      end
      local out = { }
      for _index_0 = 1, #rows do
        local row = rows[_index_0]
        out[#out + 1] = {
          idx = tonumber(row[1]),
          kind = row[2],
          key = row[3],
          text = row[4],
          gabc = row[5]
        }
      end
      local tone_stmt = optional("tone")
      if tone_stmt then
        local tone_rows = rows_of(tone_stmt, {
          tonumber(chant_id)
        })
        out.tone = tone_of(tone_rows[1])
      end
      return out
    end,
    lookup_invitatorium_reprise = function(self, text, opts)
      local reprise_stmt = optional("reprise")
      if not (reprise_stmt) then
        return nil
      end
      local key = text_key(normalize_text(text))
      local rows = rows_of(reprise_stmt, {
        key
      })
      local wanted = opts and opts.chant_id
      for _index_0 = 1, #rows do
        local _continue_0 = false
        repeat
          do
            local row = rows[_index_0]
            if wanted and tonumber(row[2]) ~= tonumber(wanted) then
              _continue_0 = true
              break
            end
            return {
              gabc = row[3],
              text = row[4],
              key = row[1],
              chant_id = tonumber(row[2])
            }
          end
          _continue_0 = true
        until true
        if not _continue_0 then
          break
        end
      end
      return nil
    end,
    lookup_invitatorium_indication = function(self, code)
      local indication_stmt = optional("indication")
      if not (indication_stmt and code) then
        return nil
      end
      local rows = rows_of(indication_stmt, {
        tostring(code)
      })
      local row = rows[1]
      if not (row) then
        return nil
      end
      return {
        chant_id = tonumber(row[1]),
        source_book = row[2],
        source_page = row[3],
        note = row[4]
      }
    end,
    invitatorium_indication = function(self, code)
      return self:lookup_invitatorium_indication(code)
    end,
    lookup_incipit = function(self, chant_id, kind)
      local incipit_stmt = optional("incipit")
      if not (incipit_stmt and chant_id and kind) then
        return nil
      end
      local name = tostring(kind)
      if not (name:match("^incipit_")) then
        name = "incipit_" .. name
      end
      local row = (rows_of(incipit_stmt, {
        tonumber(chant_id),
        name
      }))[1]
      if not (row) then
        return nil
      end
      return {
        chant_id = tonumber(row[1]),
        idx = tonumber(row[2]),
        kind = row[3],
        key = row[4],
        text = row[5],
        gabc = row[6]
      }
    end,
    versions = function(self)
      local out = { }
      local _list_0 = rows_of(versions_stmt)
      for _index_0 = 1, #_list_0 do
        local row = _list_0[_index_0]
        out[#out + 1] = {
          version = row[1],
          count = row[2]
        }
      end
      return out
    end,
    meta = function(self)
      local values = { }
      local _list_0 = rows_of(meta_stmt)
      for _index_0 = 1, #_list_0 do
        local row = _list_0[_index_0]
        values[row[1]] = row[2]
      end
      return values
    end,
    close = function(self)
      by_genre:close()
      any_genre:close()
      versions_stmt:close()
      meta_stmt:close()
      for _, stmt in pairs(optional_cache) do
        if stmt then
          stmt:close()
        end
      end
      db:close()
      return true
    end
  }
  return handle, nil
end
return M
