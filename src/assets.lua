-- Cinderline 17 asset cache: fonts, textures, shared model templates, UI images.
local g3d = require("g3d")
local U = require("src.util")

local A = {}
A._fonts = {}
A._images = {}
A._verts = {}
A._bounds = nil
A._white = nil

local FONT_FILES = {
    title = "assets/fonts/BarlowCondensed-Bold.ttf",
    cond = "assets/fonts/BarlowCondensed-SemiBold.ttf",
    cond_med = "assets/fonts/BarlowCondensed-Medium.ttf",
    cond_reg = "assets/fonts/BarlowCondensed-Regular.ttf",
    ui = "assets/fonts/BeVietnamPro-Regular.ttf",
    ui_med = "assets/fonts/BeVietnamPro-Medium.ttf",
    ui_semi = "assets/fonts/BeVietnamPro-SemiBold.ttf",
    ui_bold = "assets/fonts/BeVietnamPro-Bold.ttf",
    mono = "assets/fonts/ShareTechMono-Regular.ttf",
    tech = "assets/fonts/Rajdhani-SemiBold.ttf",
    oswald = "assets/fonts/Oswald[wght].ttf",
}

function A.init()
    love.graphics.setDefaultFilter("linear", "linear", 4)
    love.graphics.setLineStyle("smooth")
end

function A.font(kind, size)
    size = math.max(6, math.floor((size or 20) + 0.5))
    local file = FONT_FILES[kind] or FONT_FILES.ui
    local key = file .. "|" .. size
    local f = A._fonts[key]
    if not f then
        if not love.filesystem.getInfo(file) then file = FONT_FILES.ui end
        f = love.graphics.newFont(file, size)
        f:setFilter("linear", "linear")
        A._fonts[key] = f
    end
    return f
end

function A.exists(path)
    return love.filesystem.getInfo(path) ~= nil
end

function A.image(path, opts)
    opts = opts or {}
    local key = path .. "|" .. (opts.tile and "r" or "c")
    local img = A._images[key]
    if img == nil then
        if not love.filesystem.getInfo(path) then
            A._images[key] = false
            return nil
        end
        img = love.graphics.newImage(path)
        if opts.tile then img:setWrap("repeat", "repeat") else img:setWrap("clamp", "clamp") end
        A._images[key] = img
    end
    return img or nil
end

-- Resolve a short texture name ("concrete", "poster_silence_1", "sign_q1") from assets/textures.
function A.tex(name, tile)
    local key = name .. "|" .. (tile and "r" or "c")
    local cached = A._images[key]
    if cached ~= nil then return cached or nil end
    for _, ext in ipairs({ ".jpg", ".png", ".jpeg" }) do
        local path = "assets/textures/" .. name .. ext
        if love.filesystem.getInfo(path) then
            local img = love.graphics.newImage(path)
            if tile then img:setWrap("repeat", "repeat") else img:setWrap("clamp", "clamp") end
            A._images[key] = img
            return img
        end
    end
    A._images[key] = false
    return nil
end

function A.ui(name)
    return A.image("assets/ui/" .. name, { tile = false })
end

function A.white()
    if not A._white then
        local d = love.image.newImageData(2, 2)
        for y = 0, 1 do for x = 0, 1 do d:setPixel(x, y, 1, 1, 1, 1) end end
        A._white = love.graphics.newImage(d)
    end
    return A._white
end

-- Fallback texture if a requested file is missing: solid neutral color.
function A.fallbackImage(r, g, b)
    local key = string.format("__fallback_%.2f_%.2f_%.2f", r or 0.5, g or 0.5, b or 0.5)
    if A._images[key] then return A._images[key] end
    local d = love.image.newImageData(4, 4)
    for y = 0, 3 do for x = 0, 3 do d:setPixel(x, y, r or 0.5, g or 0.5, b or 0.5, 1) end end
    local img = love.graphics.newImage(d)
    A._images[key] = img
    return img
end

function A.bounds()
    if not A._bounds then
        local ok, m = pcall(require, "assets.models.manifest")
        A._bounds = ok and m or {}
    end
    return A._bounds
end

function A.objPath(pack, name)
    return "assets/models/" .. pack .. "/" .. name .. ".obj"
end

function A.verts(pack, name)
    local key = pack .. "/" .. name
    local v = A._verts[key]
    if v == nil then
        local path = A.objPath(pack, name)
        if not love.filesystem.getInfo(path) then
            A._verts[key] = false
            return nil
        end
        local ok, loaded = pcall(g3d.loadObj, path)
        if not ok then
            print("[Assets] failed to load " .. path .. ": " .. tostring(loaded))
            A._verts[key] = false
            return nil
        end
        v = loaded
        A._verts[key] = v
    end
    return v or nil
end

function A.colormap(pack)
    local path = "assets/models/" .. pack .. "/colormap.png"
    local img = A.image(path, { tile = false })
    if not img then img = A.fallbackImage(0.6, 0.6, 0.62) end
    return img
end

-- New g3d model instance from a Kenney pack. opts.colormapIndex/colormap image optional.
function A.model(pack, name, image)
    local v = A.verts(pack, name)
    if not v then return nil end
    local tex = image or A.colormap(pack)
    return g3d.newModel(v, tex)
end

function A.modelFromVerts(verts, image, opts)
    opts = opts or {}
    local tex = image or A.fallbackImage(0.5, 0.5, 0.5)
    -- g3d's vertex format stores VertexColor as 4 bytes; 0..1 floats must be scaled to 0..255.
    local fixed
    for i = 1, #verts do
        local v = verts[i]
        if v[12] ~= nil then
            local r, g, b, a = v[9] or 1, v[10] or 1, v[11] or 1, v[12] or 1
            if r <= 1.001 and g <= 1.001 and b <= 1.001 and a <= 1.001 then
                r, g, b, a = math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5), math.floor(a * 255 + 0.5)
            end
            if not fixed then fixed = {} end
            fixed[i] = { v[1], v[2], v[3], v[4], v[5], v[6], v[7], v[8], r, g, b, a }
        end
    end
    local m = g3d.newModel(fixed or verts, tex)
    return m
end

-- Spawn a pack model with base-centre placement. opts: height (default 2), scale, yaw, rx, ry, rz.
-- Returns model, scale.
function A.spawn(pack, name, x, y, z, opts)
    opts = opts or {}
    local m = A.model(pack, name, opts.image)
    if not m then return nil end
    local b = A.bounds()[pack .. "/" .. name]
    local s = opts.scale
    if not s then
        local h = b and (b.maxz - b.minz) or 1
        if h < 1e-4 then h = 1 end
        s = (opts.height or 2) / h
    end
    local cx = b and (b.minx + b.maxx) * 0.5 or 0
    local cy = b and (b.miny + b.maxy) * 0.5 or 0
    local cz = b and b.minz or 0
    local yaw = opts.yaw or 0
    local rx, ry = opts.rx or 0, opts.ry or 0
    local lx, ly, lz = cx * s, cy * s, cz * s
    -- apply optional X/Y tilt around anchor first, then yaw around Z (simple approximations good enough for decor)
    if rx ~= 0 then local c, sn = math.cos(rx), math.sin(rx); ly, lz = ly * c - lz * sn, ly * sn + lz * c end
    if ry ~= 0 then local c, sn = math.cos(ry), math.sin(ry); lx, lz = lx * c + lz * sn, -lx * sn + lz * c end
    local wx, wy = 0, 0
    if rx == 0 and ry == 0 then
        local c, sn = math.cos(yaw), math.sin(yaw)
        wx = lx * c - ly * sn
        wy = lx * sn + ly * c
    else
        local c, sn = math.cos(yaw), math.sin(yaw)
        wx = lx * c - ly * sn
        wy = lx * sn + ly * c
    end
    m:setTranslation(x - wx, y - wy, z - lz)
    if rx ~= 0 or ry ~= 0 then
        m:setRotation(rx, ry, yaw)
    else
        m:setRotation(0, 0, yaw)
    end
    m:setScale(s, s, s)
    return m, s
end

function A.heightOf(pack, name)
    local b = A.bounds()[pack .. "/" .. name]
    if not b then return 1 end
    return math.max(0.001, b.maxz - b.minz)
end

return A;
