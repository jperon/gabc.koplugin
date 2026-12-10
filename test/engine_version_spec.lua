-- L'empreinte du moteur (version + sha256 du sidecar) est mémorisée : deux
-- appels à path_for dans le même processus ne doivent pas relire le sidecar.
local api = require "gabc_api"
local env = require "gabc_env"
env.set(require "gabc_pure")

local root = arg[0]:match("^(.*)/[^/]+$") or "."
root = root:match("^(.*)/test$") or "."
local dir = root .. "/tmp/version-probe"
os.execute("rm -rf '" .. dir .. "'; mkdir -p '" .. dir .. "'")

local old_path = package.path
package.path = dir .. "/?.lua;" .. old_path
local f = assert(io.open(dir .. "/gabc_engine.lua", "w"))
f:write('return { version = function() return "probe" end }\n')
f:close()

local function sidecar(hash)
    local s = assert(io.open(dir .. "/gabc_engine.lua.sha256", "w"))
    s:write(hash)
    s:close()
end

sidecar("aaaa")
local first = api.path_for("(c4) A(g)", { width_px = 100, cache_dir = dir })
sidecar("bbbb")
local second = api.path_for("(c4) A(g)", { width_px = 100, cache_dir = dir })

package.path = old_path
os.remove(dir .. "/gabc_engine.lua")
os.remove(dir .. "/gabc_engine.lua.sha256")
os.execute("rmdir '" .. dir .. "' 2>/dev/null")

assert(first and second, "path_for doit nommer un cache")
assert(first == second,
    "engine_version doit être mémorisée : " .. first .. " ≠ " .. second)
print("engine_version: sidecar lu une seule fois par processus")
