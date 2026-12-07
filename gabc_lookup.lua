local normalize_text, text_key
do
  local _obj_0 = require("gabc_norm")
  normalize_text, text_key = _obj_0.normalize_text, _obj_0.text_key
end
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
local raw_parts
raw_parts = function(text)
  local corpus = nil
  local versus = nil
  local reprise = nil
  local final = nil
  local seen_verse = false
  local gloria = false
  for line0 in tostring(text or ""):gmatch("[^\n]*") do
    local _continue_0 = false
    repeat
      local line = (line0:match("^%s*(.-)%s*$"))
      if line == "" then
        _continue_0 = true
        break
      end
      local lower = line:lower()
      if lower:match("^&gloria") then
        gloria = true
        _continue_0 = true
        break
      end
      local prefix = (lower:match("^v%.%s+"))
      if prefix then
        if versus == nil then
          versus = line:sub(#prefix + 1)
        end
        seen_verse = true
        _continue_0 = true
        break
      end
      prefix = (lower:match("^r%.br%.%s+")) or (lower:match("^r%.%s+"))
      if prefix then
        local part = line:sub(#prefix + 1)
        if corpus == nil then
          corpus = part
        elseif seen_verse then
          if reprise == nil then
            reprise = part
          else
            final = part
          end
        end
      end
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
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
  add("corpus", corpus)
  add("versus", versus)
  add("repetitio", reprise)
  if gloria then
    add("gloria", CANONICAL_GLORIA)
  end
  add("corpus", final or corpus)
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
  local ok, loaded = pcall(function()
    require("ffi/loadlib")
    return require("lua-ljsqlite3/init")
  end)
  if not (ok) then
    return nil, "SQLite indisponible : " .. tostring(loaded)
  end
  local db
  ok, db = pcall(loaded.open, db_path, "ro")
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
  local conditions_stmt = nil
  ok, conditions_stmt = pcall(function()
    return db:prepare(CONDITIONS)
  end)
  if not (ok) then
    conditions_stmt = nil
  end
  local parts_stmt = nil
  local segment_stmt = nil
  ok, parts_stmt = pcall(function()
    return db:prepare(PARTS)
  end)
  if not (ok) then
    parts_stmt = nil
  else
    ok, segment_stmt = pcall(function()
      return db:prepare(SEGMENT_CANDIDATES)
    end)
    if not (ok) then
      parts_stmt:close()
      parts_stmt = nil
    end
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
        local condition = condition_rank(conditions_stmt, {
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
      if not (parts_stmt) then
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
        local rank = segment_rank(candidate, prefs, condition_rank(conditions_stmt, keys, candidate.id, context))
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
      if conditions_stmt then
        conditions_stmt:close()
      end
      if parts_stmt then
        parts_stmt:close()
        segment_stmt:close()
      end
      db:close()
      return true
    end
  }
  return handle, nil
end
return M
