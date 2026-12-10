local root = (debug.getinfo(1, "S").source:match("^@(.*)/dev%-tools/")) or "./"
package.path = root .. "/?.lua;" .. root .. "/?/init.lua;" .. root .. "/engine/?.lua;" .. root .. "/engine/?/init.lua;" .. package.path
local sqlite = require("gabc_sqlite_cli")
local tones = require("gabc_tones")
local db_path = arg[1] or os.getenv("GABC_DB")
if not (db_path) then
  error("base absente : donnez un chemin en argument ou définissez GABC_DB")
end
local out_path = arg[2] or "test/fixtures/differences.tsv"
local known = { }
for mode, tone in pairs(tones.TONES) do
  local _continue_0 = false
  repeat
    if not (mode:match("^[1-8]$")) then
      _continue_0 = true
      break
    end
    for key in pairs(tone.terminations) do
      local _continue_1 = false
      repeat
        if key:match("^%-%-") then
          _continue_1 = true
          break
        end
        known[mode .. ":" .. (key:lower())] = true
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
local counts = { }
local examples = { }
local raw = { }
local ignored = { }
local total = 0
local with_mode = 0
local with_annotation = 0
local db, db_err = sqlite.open(db_path)
assert(db, db_err)
local stmt = db:prepare("select id, mode, hex(gabc) from chants")
while true do
  local _continue_0 = false
  repeat
    local row = stmt:step()
    if not (row) then
      break
    end
    total = total + 1
    local mode = tostring(row[2] or "")
    if not (mode:match("^[1-8]$")) then
      _continue_0 = true
      break
    end
    with_mode = with_mode + 1
    local gabc = (tostring(row[3] or ""):gsub("..", function(h)
      return string.char(tonumber(h, 16))
    end))
    local annotation = nil
    for line in (gabc:gmatch("[^\n]+")) do
      local value = line:match("^%s*[Aa]nnotation%s*:%s*(.-)%s*$")
      if value then
        annotation = value
        break
      end
    end
    if not (annotation) then
      _continue_0 = true
      break
    end
    with_annotation = with_annotation + 1
    local value = (annotation:gsub("[%s;%*%-]", "")):lower()
    local key = value:match("^([1-8][a-z]+%d*)$")
    if not (key) then
      ignored[value] = (ignored[value] or 0) + 1
      _continue_0 = true
      break
    end
    local diff
    mode, diff = key:sub(1, 1), key:sub(2)
    local id = tostring(row[1])
    local k = mode .. ":" .. diff
    counts[k] = (counts[k] or 0) + 1
    if not (examples[k]) then
      examples[k] = id
      raw[k] = annotation
    end
    _continue_0 = true
  until true
  if not _continue_0 then
    break
  end
end
local keys = { }
for k in pairs(counts) do
  keys[#keys + 1] = k
end
table.sort(keys, function(a, b)
  local ma, da = a:match("^(%d):(.*)$")
  local mb, db_diff = b:match("^(%d):(.*)$")
  if ma ~= mb then
    return ma < mb
  end
  return da < db_diff
end)
local f = assert(io.open(out_path, "w"))
for _index_0 = 1, #keys do
  local k = keys[_index_0]
  local mode, diff = k:match("^(%d):(.*)$")
  local present = known[k] and "o" or "n"
  f:write(tostring(mode) .. "\t" .. tostring(diff) .. "\t" .. tostring(counts[k]) .. "\t" .. tostring(examples[k]) .. "\t" .. tostring(raw[k]) .. "\t" .. tostring(present) .. "\n")
end
f:close()
assert(db:close())
local present_n, absent_n, absent_chants = 0, 0, 0
for _index_0 = 1, #keys do
  local k = keys[_index_0]
  if known[k] then
    present_n = present_n + 1
  else
    absent_n = absent_n + 1
    absent_chants = absent_chants + counts[k]
  end
end
print("différences : source = chants.gabc, en-tête `annotation:` ; mode = chants.mode")
print("différences : " .. tostring(total) .. " chants, " .. tostring(with_mode) .. " en mode 1–8, " .. tostring(with_annotation) .. " avec annotation")
print("différences : " .. tostring(#keys) .. " valeurs canoniques, " .. tostring(present_n) .. " déjà dans gabc_tones, " .. tostring(absent_n) .. " absentes (" .. tostring(absent_chants) .. " chants) -> " .. tostring(out_path))
local absent = { }
for _index_0 = 1, #keys do
  local k = keys[_index_0]
  if not (known[k]) then
    absent[#absent + 1] = k
  end
end
table.sort(absent)
for _index_0 = 1, #absent do
  local k = absent[_index_0]
  print("absente: " .. tostring(k) .. "\t" .. tostring(counts[k]) .. " chants\tex. " .. tostring(examples[k]) .. "\tannotation " .. tostring(raw[k]))
end
local ignored_keys = { }
for k in pairs(ignored) do
  ignored_keys[#ignored_keys + 1] = k
end
table.sort(ignored_keys)
for _index_0 = 1, #ignored_keys do
  local k = ignored_keys[_index_0]
  print("autre: " .. tostring(k) .. "\t" .. tostring(ignored[k]) .. " chants")
end
