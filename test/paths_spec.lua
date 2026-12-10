-- Aucun chemin personnel codé en dur dans les fichiers suivis : les scripts
-- lisent leur racine d'une variable d'environnement ou d'un chemin relatif au
-- dépôt. Les motifs sont découpés pour que ce fichier ne se dénonce pas lui-même.
local ROOT = arg[0]:match("^(.*)/test/[^/]+$") or "."
local patterns = {
    "/home/" .. "jacques",
    "~/" .. "Musique",
    "claude-" .. "1000",
}

local files = {}
local f = assert(io.popen("git -C '" .. ROOT .. "' ls-files -z"))
local data = f:read("*a")
f:close()
for name in data:gmatch("([^%z]+)") do files[#files + 1] = name end
assert(#files > 0, "aucun fichier suivi trouvé sous " .. ROOT)

local bad = {}
for _, name in ipairs(files) do
    local file = io.open(ROOT .. "/" .. name, "rb")
    if file then
        local content = file:read("*a")
        file:close()
        -- Un sous-module est un gitlink : io.open ouvre le répertoire mais
        -- la lecture ne rend rien, et son contenu a son propre dépôt.
        if content then
            for _, pattern in ipairs(patterns) do
                if content:find(pattern, 1, true) then
                    bad[#bad + 1] = name .. " : " .. pattern
                end
            end
        end
    end
end
assert(#bad == 0, "chemins personnels dans les fichiers suivis :\n"
    .. table.concat(bad, "\n"))
print("paths: aucun chemin personnel dans les fichiers suivis OK")
