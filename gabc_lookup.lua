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
local VERSIONS = "SELECT version, count(*) AS n FROM chants GROUP BY version ORDER BY version"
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
local better
better = function(a, b)
  for i = 1, 3 do
    if a[i] < b[i] then
      return true
    end
    if a[i] > b[i] then
      return false
    end
  end
  return false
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
  local handle = {
    lookup = function(self, text, genre, prefs)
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
        local candidate_rank = rank_of(candidate, prefs)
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
      db:close()
      return true
    end
  }
  return handle, nil
end
return M
