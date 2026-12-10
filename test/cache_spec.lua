-- Vérifie le cache compilé des modules d'exécution : chaque `.moon` sous la
-- racine du plugin doit avoir un `.lua` identique à `moonc -p` et un sidecar
-- `.lua.sha256` contenant exactement le sha256 du `.moon` (64 hex, pas de
-- saut de ligne). test/, tools/, moonscript/, tmp/ et le sous-module engine/
-- (qui a son propre outillage) ne sont pas concernés.
local KOROOT = os.getenv("KOROOT") or os.getenv("KOREADER_DIR")
assert(KOROOT, "KOROOT ou KOREADER_DIR requis : racine de l'arbre KOReader")
package.path = (KOROOT .. "/base/?.lua;" .. KOROOT .. "/frontend/?.lua;"
    .. "./?.lua;") .. package.path
local sha256 = require("ffi/sha2").sha256
local MOONC = os.getenv("MOONC") or "moonc"

local ROOT = (debug.getinfo(1, "S").source:match("@(.*/)") or "./"):gsub("test/$", "")
if ROOT == "" then ROOT = "./" end

local function read_file(path)
    local f = io.open(path, "rb")
    if not f then return nil end
    local content = f:read("*a")
    f:close()
    return content
end

local function shell_quote(s)
    return "'" .. s:gsub("'", "'\\''") .. "'"
end

local function compile(rel)
    local cmd = MOONC .. " -p " .. shell_quote(ROOT .. rel .. ".moon")
    local f = assert(io.popen(cmd, "r"), "cannot run " .. cmd)
    local out = f:read("*a")
    local ok, why, code = f:close()
    assert(ok, ("%s failed: %s %s"):format(cmd, tostring(why), tostring(code)))
    return out
end

local count = 0
-- find récursif : les modules d'exécution vivent aussi dans exsurge/.
-- Les exclusions sont relatives à ROOT : le worktree lui-même peut vivre
-- sous un dossier appelé tmp/, qui ne doit pas être exclu par erreur.
local cmd = "find " .. shell_quote(ROOT) .. " -type f -name '*.moon' "
    .. "! -path " .. shell_quote(ROOT .. "test/*")
    .. " ! -path " .. shell_quote(ROOT .. "tools/*")
    .. " ! -path " .. shell_quote(ROOT .. "moonscript/*")
    .. " ! -path " .. shell_quote(ROOT .. "tmp/*")
    .. " ! -path " .. shell_quote(ROOT .. "engine/*")
    .. " | LC_ALL=C sort"
local list = assert(io.popen(cmd, "r"))
for path in list:lines() do
    local rel = path:sub(#ROOT + 1):gsub("%.moon$", "")
    local lua_path = ROOT .. rel .. ".lua"
    local hash_path = lua_path .. ".sha256"
    local moon_src = assert(read_file(path), "cannot read " .. path)
    local expected = sha256(moon_src)

    local recorded = assert(read_file(hash_path), "missing sidecar: " .. hash_path)
    assert(recorded == expected, ("stale sidecar %s: got %q, expected %q")
        :format(hash_path, recorded, expected))

    local compiled = assert(read_file(lua_path), "missing compiled module: " .. lua_path)
    local fresh = compile(rel)
    assert(compiled == fresh, ("stale compiled module %s: differs from `%s -p`")
        :format(lua_path, MOONC))

    print(("OK: %s (sha256 %s)"):format(rel, expected:sub(1, 12)))
    count = count + 1
end
list:close()
assert(count > 0, "no runtime .moon found under " .. ROOT)
print(("OK: %d runtime module(s): .lua and .lua.sha256 are up to date"):format(count))
