-- render_png doit créer un cache_dir imbriqué inexistant sans shell :
-- os.execute est neutralisé (il lève) pour imiter l'enfant de fork Android.
local lfs = require "libs/libkoreader-lfs"
local api = require "gabc_api"

local root = arg[0]:match("^(.*)/[^/]+$") or "."
root = root:match("^(.*)/test$") or "."

local function rmtree(path)
    local mode = lfs.attributes(path, "mode")
    if not mode then return end
    if mode == "directory" then
        for entry in lfs.dir(path) do
            if entry ~= "." and entry ~= ".." then
                rmtree(path .. "/" .. entry)
            end
        end
        lfs.rmdir(path)
    else
        os.remove(path)
    end
end

local base = root .. "/tmp/api-mkdir"
local nested = base .. "/a/b/c"
rmtree(base)

local gabc = "(c4) Al(f)le(f)lu(fg)ia.(g.) (::)\n"
local real_execute = os.execute
os.execute = function(...)
    error("os.execute appelé par le rendu : " .. tostring((...)))
end
local ok, path, err = pcall(api.render_png, gabc, {
    width_px = 320, cache_dir = nested,
})
os.execute = real_execute

assert(ok, path)
assert(path and path:sub(1, #nested + 1) == nested .. "/",
    "chemin inattendu: " .. tostring(path) .. " / " .. tostring(err))
assert(lfs.attributes(nested, "mode") == "directory",
    "cache_dir imbriqué non créé")
assert(lfs.attributes(path, "mode") == "file", "PNG absent")
print("mkdir: cache_dir imbriqué créé sans os.execute")
