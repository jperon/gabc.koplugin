-- Les tables optionnelles de gabc_lookup ne sont préparées qu'au premier
-- usage : ouvrir une base ne doit pas payer les requêtes d'invitatoire, de
-- répons ni d'incipit. Une base factice enregistre chaque prepare.
local env = require "gabc_env"
local lookup = require "gabc_lookup"

local META = "SELECT key, value FROM meta"
local prepared = {}

local function new_stmt(sql)
    local served = false
    return {
        reset = function() end,
        bind = function() end,
        step = function()
            if sql == META and not served then
                served = true
                return { "schema_version", "1" }
            end
            return nil
        end,
        close = function() end,
    }
end

local db = {
    prepare = function(_, sql)
        prepared[#prepared + 1] = sql
        return new_stmt(sql)
    end,
    close = function() end,
}

env.set({ open_db = function() return db end })
local handle, err = lookup.open("memoire.sqlite")
assert(handle, err)

local function was_prepared(fragment)
    for _, sql in ipairs(prepared) do
        if sql:find(fragment, 1, true) then
            return true
        end
    end
    return false
end

assert(not was_prepared("invitatorium_tones"),
    "la table des tons ne doit pas être préparée à l'ouverture")
assert(not was_prepared("response_parts"),
    "les parties de répons ne doivent pas être préparées à l'ouverture")

local tones = handle:list_invitatorium_tones()
assert(type(tones) == "table" and #tones == 0)
assert(was_prepared("invitatorium_tones"),
    "le premier usage doit préparer la requête des tons")

local count = #prepared
handle:list_invitatorium_tones()
assert(#prepared == count, "la requête doit rester préparée une seule fois")

assert(handle:close())
env.reset()
print("lookup: requêtes optionnelles préparées à la demande")
