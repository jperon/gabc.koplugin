-- load_image de l'adaptateur KOReader : masque d'encre (alpha réel sinon
-- luminance) et data URI du fichier d'origine, sans fuite du BlitBuffer.
-- ui/renderimage, lfs et ffi/sha2 sont remplacés par de petits doubles.

local PNG = "\137PNG\r\n\26\n" .. "IHDR-fake"

local function pixel(r, g, b, a)
    return {
        getR = function() return r end,
        getG = function() return g end,
        getB = function() return b end,
        getAlpha = function() return a end,
    }
end

local function blitbuffer(pixels, w, h)
    local bb = { w = w, h = h, freed = false }
    function bb:getWidth() return self.w end
    function bb:getHeight() return self.h end
    function bb:getPixel(x, y) return pixels[y * w + x + 1] end
    function bb:free() self.freed = true end
    return bb
end

local last_bb
package.loaded["ui/renderimage"] = {
    renderImageFile = function(_, path, want_frames, w, h) return last_bb end,
    renderImageData = function(_, data, size, want_frames, w, h) return last_bb end,
}
local file_as_path = nil
package.loaded["libs/libkoreader-lfs"] = {
    attributes = function(path, what)
        if path == file_as_path then return "file" end
        return nil
    end,
}
package.loaded["ffi/sha2"] = {
    bin_to_base64 = function(data) return "b64:" .. #data end,
}

local load_image = require("gabc_koreader").load_image

-- (1) Image réellement transparente : alpha conservé, seuillé à 128.
last_bb = blitbuffer({
    pixel(0, 0, 0, 255), pixel(0, 0, 0, 0),
    pixel(0, 0, 0, 128), pixel(0, 0, 0, 255),
}, 2, 2)
local image = assert(load_image(PNG), "image alpha refusée")
assert(last_bb.freed, "le BlitBuffer alpha n'a pas été libéré")
assert(image.width == 2 and image.height == 2, "dimensions alpha incorrectes")
assert(image.rows[1][1] == true and image.rows[1][2] == false
    and image.rows[2][1] == true and image.rows[2][2] == true,
    "masque alpha incorrect")
assert(image.href == "data:image/png;base64,b64:" .. #PNG, "data URI alpha incorrect")

-- (2) Image opaque : 255 - luminance, le blanc est vide même si alpha = 255.
last_bb = blitbuffer({
    pixel(255, 255, 255, 255), pixel(0, 0, 0, 255),
    pixel(255, 255, 255, 255), pixel(255, 255, 255, 255),
}, 2, 2)
image = assert(load_image(PNG), "image opaque refusée")
assert(last_bb.freed, "le BlitBuffer opaque n'a pas été libéré")
assert(image.rows[1][1] == false and image.rows[1][2] == true
    and image.rows[2][1] == false and image.rows[2][2] == false,
    "masque de luminance incorrect")

-- (3) Chemin de fichier : même décodage, data URI des octets lus.
local path = os.tmpname()
local f = assert(io.open(path, "wb"))
f:write(PNG)
f:close()
file_as_path = path
last_bb = blitbuffer({ pixel(0, 0, 0, 255) }, 1, 1)
image = assert(load_image(path), "image par chemin refusée")
assert(last_bb.freed, "le BlitBuffer du chemin n'a pas été libéré")
assert(image.rows[1][1] == true and image.href == "data:image/png;base64,b64:" .. #PNG,
    "chemin : masque ou data URI incorrect")
os.remove(path)

-- (4) Décodeur qui n'arrive pas à lire l'image : nil, sans erreur.
package.loaded["ui/renderimage"] = {
    renderImageData = function() return nil end,
}
assert(load_image(PNG) == nil, "une image illisible doit rendre nil")

print("koreader_image_spec: OK")
