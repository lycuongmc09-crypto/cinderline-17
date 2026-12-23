-- Cinderline 17 renderer: low-res 3D scene with depth buffer, bloom chain, composite grading, sky.
local A = require("src.assets")
local Gfx = {}

Gfx.SW, Gfx.SH = 960, 540
Gfx.WW, Gfx.WH = 1280, 720
Gfx.shaders = {}
Gfx.env = nil

local WHITE = { 1, 1, 1, 1 }
local function shaderFromFile(name)
    local path = "src/shaders/" .. name .. ".glsl"
    local src, err = love.filesystem.read(path)
    if not src then
        local f = io.open(path, "r")
        if f then src = f:read("*a"); f:close() end
    end
    assert(src, "shader missing: " .. path .. " (" .. tostring(err) .. ")")
    return love.graphics.newShader(src)
end

local function newCanvas(w, h, filter)
    local c = love.graphics.newCanvas(w, h)
    c:setFilter(filter or "linear", filter or "linear")
    return c
end

function Gfx.init()
    Gfx.WW, Gfx.WH = love.graphics.getDimensions()
    Gfx.sw, Gfx.sh = 960, 540
    Gfx.scene = newCanvas(Gfx.SW, Gfx.SH)
    Gfx.depth = love.graphics.newCanvas(Gfx.SW, Gfx.SH, { format = "depth24" })
    Gfx.bw, Gfx.bh = 480, 270
    Gfx.bloomA = newCanvas(Gfx.bw, Gfx.bh)
    Gfx.bloomB = newCanvas(Gfx.bw, Gfx.bh)
    Gfx.shaders.world = shaderFromFile("world")
    Gfx.shaders.unlit = shaderFromFile("unlit")
    Gfx.shaders.sky = shaderFromFile("sky")
    Gfx.shaders.bright = shaderFromFile("bright")
    Gfx.shaders.blur = shaderFromFile("blur")
    Gfx.shaders.composite = shaderFromFile("composite")
    Gfx.overlayCanvas = newCanvas(Gfx.WW, Gfx.WH)

    Gfx.env = {
        fogColor = { 0.055, 0.085, 0.105 },
        fogDensity = 0.030,
        fogStart = 3.0,
        ambient = { 0.36, 0.42, 0.48 },
        sunDir = { 0.45, 0.25, 0.85 },
        sunColor = { 0.55, 0.46, 0.36 },
        camPos = { 0, 0, 1.7 },
        flashPos = { 0, 0, 2 },
        flashDir = { 1, 0, 0 },
        flashOn = 0,
        flashColor = { 1.0, 0.87, 0.68 },
    }
    Gfx.flash = { 0, 0, 0 }

    -- fallback sky if panorama is not generated yet
    local sky = A.tex("sky_panorama")
    if not sky then
        local d = love.image.newImageData(4, 64)
        for y = 0, 63 do
            local t = y / 63
            local r = 0.03 + 0.10 * (1 - t) * (1 - t)
            local g = 0.05 + 0.13 * (1 - t) * (1 - t)
            local b = 0.07 + 0.15 * (1 - t) * (1 - t)
            for x = 0, 3 do d:setPixel(x, y, r, g, b, 1) end
        end
        sky = love.graphics.newImage(d)
        sky:setWrap("repeat", "clamp")
    end
    Gfx.sky = sky
    return Gfx
end

function Gfx.applyEnv(env, cam)
    if env then Gfx.env = env end
    local e = Gfx.env
    local w = Gfx.shaders.world
    w:send("fogColor", e.fogColor)
    w:send("fogDensity", e.fogDensity)
    w:send("fogStart", e.fogStart)
    w:send("ambient", e.ambient)
    w:send("sunDir", e.sunDir)
    w:send("sunColor", e.sunColor)
    w:send("camPos", e.camPos)
    w:send("flashPos", e.flashPos)
    w:send("flashDir", e.flashDir)
    w:send("flashOn", e.flashOn or 0)
    w:send("flashColor", e.flashColor)
    -- nearest point lights (uniform arrays, fixed length 16)
    local LN = 16
    Gfx._lpos = Gfx._lpos or {}
    Gfx._lcol = Gfx._lcol or {}
    Gfx._lrad = Gfx._lrad or {}
    local lp, lc, lr = Gfx._lpos, Gfx._lcol, Gfx._lrad
    local n = 0
    local lights = Gfx.lights
    if lights and cam then
        local cx, cy, cz = cam.x or 0, cam.y or 0, cam.z or 0
        local best = Gfx._lbest
        if not best then best = {}; Gfx._lbest = best end
        local cnt = 0
        local wt = (Gfx.lightTime or 0)
        local cand = {}
        for i = 1, #lights do
            local l = lights[i]
            if l.x then
                local dx, dy, dz = l.x - cx, l.y - cy, l.z - cz
                local d2 = dx * dx + dy * dy + dz * dz
                local reach = (l.radius or 6) + 10
                if d2 < reach * reach then
                    local f = 1
                    if (l.flicker or 0) > 0 then f = 1 - l.flicker * (0.3 + 0.3 * math.sin(wt * 11 + (l.phase or 0))) end
                    cand[#cand + 1] = { l = l, d2 = d2, f = f }
                end
            end
        end
        table.sort(cand, function(a, b) return a.d2 < b.d2 end)
        n = math.min(#cand, LN)
        for i = 1, n do
            local c = cand[i]
            local l = c.l
            local k = c.f * (l.intensity or 1) * 1.05
            lp[i * 3 - 2], lp[i * 3 - 1], lp[i * 3] = l.x, l.y, l.z
            lc[i * 3 - 2], lc[i * 3 - 1], lc[i * 3] = (l.r or 1) * k, (l.g or 1) * k, (l.b or 1) * k
            lr[i] = l.radius or 6
        end
    end
    for i = 1, LN do
        local j = n + i
        if i > n then
            lp[j * 3 - 2], lp[j * 3 - 1], lp[j * 3] = 0, 0, -999
            lc[j * 3 - 2], lc[j * 3 - 1], lc[j * 3] = 0, 0, 0
            lr[j] = 0.1
        end
    end
    -- arrays must be full length LN; trim tables only if smaller than LN
    local function fit(t, len, def)
        for i = #t + 1, len do t[i] = def or 0 end
        return t
    end
    fit(lp, LN * 3, 0); fit(lc, LN * 3, 0); fit(lr, LN, 0.1)
    local le = Gfx._lextra
    if not le then le = {}; Gfx._lextra = le end
    for i = 1, LN do
        le[i * 3 - 2] = lr[i] or 0.1
        le[i * 3 - 1] = 0
        le[i * 3] = 0
    end
    w:send("lightPos", lp)
    w:send("lightColor", lc)
    w:send("lightExtra", le)
    w:send("lightCount", n)
    local u = Gfx.shaders.unlit
    u:send("fogColor", e.fogColor)
    u:send("fogDensity", e.fogDensity)
    u:send("fogStart", e.fogStart)
    u:send("camPos", e.camPos)
end

function Gfx.drawSky(cam, time)
    local sh = Gfx.shaders.sky
    local e = Gfx.env
    sh:send("camYaw", cam.appliedYaw or 0)
    sh:send("camPitch", cam.appliedPitch or 0)
    sh:send("fovTan", math.tan(math.rad(cam.appliedFov or 72) * 0.5))
    sh:send("aspect", Gfx.SW / Gfx.SH)
    sh:send("time", time or 0)
    sh:send("fogColor", e.fogColor)
    sh:send("exposure", 1.0)
    love.graphics.setShader(sh)
    love.graphics.setColor(1, 1, 1, 1)
    local img = Gfx.sky
    love.graphics.draw(img, 0, 0, 0, Gfx.SW / img:getWidth(), Gfx.SH / img:getHeight())
    love.graphics.setShader()
end

function Gfx.beginScene(time)
    love.graphics.setCanvas({ Gfx.scene, depthstencil = Gfx.depth })
    local e = Gfx.env
    local fc = e.fogColor
    -- clearstencil=false, cleardepth=true: the depth buffer MUST be cleared every frame
    love.graphics.clear(fc[1], fc[2], fc[3], 1, false, true)
    love.graphics.setDepthMode("always", false)
    love.graphics.setBlendMode("alpha")
    love.graphics.setColor(1, 1, 1, 1)
    if Gfx.cam then Gfx.drawSky(Gfx.cam, time or 0) else Gfx.drawSky({ appliedYaw = 0, appliedPitch = 0, appliedFov = 72 }, time or 0) end
    love.graphics.setDepthMode("lequal", true)
    love.graphics.setBlendMode("alpha")
    love.graphics.setColor(1, 1, 1, 1)
end

function Gfx.drawLit(model, opts)
    opts = opts or {}
    local sh = Gfx.shaders.world
    sh:send("tint", opts.tint or WHITE)
    sh:send("emissive", opts.emissive or 0)
    model:draw(sh)
end

function Gfx.drawUnlit(model, opts)
    opts = opts or {}
    local sh = Gfx.shaders.unlit
    sh:send("tint", opts.tint or WHITE)
    sh:send("glow", opts.glow or 0)
    sh:send("useFog", opts.useFog and 1 or 0)
    sh:send("alphaCut", opts.alphaCut and 1 or 0)
    model:draw(sh)
end

-- Draw a batch of g3d models with one uniform state (caller groups by material).
function Gfx.drawLitBatch(models, tint, emissive)
    local sh = Gfx.shaders.world
    sh:send("tint", tint or WHITE)
    sh:send("emissive", emissive or 0)
    for i = 1, #models do models[i]:draw(sh) end
end

function Gfx.presentPost(p)
    p = p or {}
    local lg = love.graphics
    local e = Gfx.env
    -- bright pass
    lg.setDepthMode("always", false)
    lg.setBlendMode("alpha")
    lg.setColor(1, 1, 1, 1)
    lg.setCanvas(Gfx.bloomA)
    lg.clear(0, 0, 0, 1)
    lg.setShader(Gfx.shaders.bright)
    Gfx.shaders.bright:send("threshold", p.bloomThreshold or 0.74)
    lg.draw(Gfx.scene, 0, 0, 0, Gfx.bw / Gfx.SW, Gfx.bh / Gfx.SH)
    lg.setShader()
    -- separable blur, 2 iterations
    local blur = Gfx.shaders.blur
    local passes = p.blurPasses or 2
    for i = 1, passes do
        lg.setCanvas(Gfx.bloomB)
        lg.setShader(blur)
        blur:send("dir", { (1.0 / Gfx.bw) * (1 + (i - 1) * 0.5), 0 })
        lg.draw(Gfx.bloomA)
        lg.setCanvas(Gfx.bloomA)
        blur:send("dir", { 0, (1.0 / Gfx.bh) * (1 + (i - 1) * 0.5) })
        lg.draw(Gfx.bloomB)
    end
    lg.setShader()
    -- composite to window
    lg.setCanvas()
    lg.clear(0, 0, 0, 1)
    local comp = Gfx.shaders.composite
    lg.setShader(comp)
    comp:send("bloomTex", Gfx.bloomA)
    comp:send("bloomStrength", p.bloom or 0.62)
    comp:send("time", p.time or 0)
    comp:send("damage", p.damage or 0)
    comp:send("fade", p.fade or 0)
    comp:send("grain", p.grain or 0.055)
    comp:send("vignette", p.vignette == nil and 0.72 or p.vignette)
    comp:send("scanline", p.scanline or 0.22)
    comp:send("letterbox", p.letterbox or 0)
    comp:send("exposure", p.exposure or 1.0)
    comp:send("saturation", p.saturation == nil and 1.0 or p.saturation)
    comp:send("gradeShadow", p.gradeShadow or { 0.82, 0.98, 1.06 })
    comp:send("gradeHigh", p.gradeHigh or { 1.07, 0.99, 0.90 })
    comp:send("flash", Gfx.flash)
    lg.draw(Gfx.scene, 0, 0, 0, Gfx.WW / Gfx.SW, Gfx.WH / Gfx.SH)
    lg.setShader()
    lg.setColor(1, 1, 1, 1)
end

function Gfx.fadeFlash(dt)
    local f = Gfx.flash
    local m = math.max(f[1], f[2], f[3])
    if m > 0.002 then
        local k = math.max(0, 1 - dt * 4.5)
        f[1], f[2], f[3] = f[1] * k, f[2] * k, f[3] * k
    else
        f[1], f[2], f[3] = 0, 0, 0
    end
end

function Gfx.addFlash(r, g, b)
    local f = Gfx.flash
    f[1] = math.max(f[1], r or 0.3); f[2] = math.max(f[2], g or f[1]); f[3] = math.max(f[3], b or f[1])
end

return Gfx;
