-- Cinderline 17 visual FX: world-space particles, tracers, shockwaves, light halos, ambient rain/embers.
local U = require("src.util")
local A = require("src.assets")
local Gfx = require("src.gfx")

local FX = {}
FX.particles = {}
FX.tracers = {}
FX.rings = {}
FX.tempLights = {}
FX.ambient = {}
FX.weather = "none"
FX.weatherCount = 0
FX.game = nil
FX.cam = nil
FX._glow = nil
FX._glowSmall = nil
FX._ambientKind = nil

function FX.init(game)
    FX.game = game
    FX.reset()
end

function FX.reset()
    FX.particles = {}
    FX.tracers = {}
    FX.rings = {}
    FX.tempLights = {}
    FX.ambient = {}
    FX.weather = "none"
    FX.weatherCount = 0
    FX._ambientKind = nil
end

local function ensureGlow()
    if FX._glow then return FX._glow end
    local img = A.ui("glow.png") or A.ui("glow")
    if not img then
        local d = love.image.newImageData(64, 64)
        for y = 0, 63 do
            for x = 0, 63 do
                local dx, dy = (x - 31.5) / 31.5, (y - 31.5) / 31.5
                local r = math.sqrt(dx * dx + dy * dy)
                local a = U.clamp(1 - r, 0, 1)
                a = a * a * (3 - 2 * a)
                d:setPixel(x, y, 1, 1, 1, a)
            end
        end
        img = love.graphics.newImage(d)
        img:setFilter("linear", "linear")
    end
    FX._glow = img
    return img
end

function FX.setWeather(kind, count)
    FX.weather = kind or "none"
    FX.weatherCount = count or (kind == "rain" and 150 or (kind == "embers" and 70 or (kind == "dust" and 55 or 0)))
    FX._ambientKind = nil
end

local function ensureAmbient()
    if FX._ambientKind == FX.weather and #FX.ambient == FX.weatherCount then return end
    FX._ambientKind = FX.weather
    FX.ambient = {}
    local sw, sh = Gfx.SW, Gfx.SH
    for i = 1, FX.weatherCount do
        FX.ambient[i] = {
            x = math.random() * sw, y = math.random() * sh, z = math.random(),
            len = 14 + math.random() * 32, speed = 0.7 + math.random() * 0.8,
            size = 2 + math.random() * 4, phase = math.random() * 6.28, alpha = 0.35 + math.random() * 0.55,
        }
    end
end

function FX.tracer(x1, y1, z1, x2, y2, z2, color, width, life)
    if #FX.tracers > 40 then table.remove(FX.tracers, 1) end
    FX.tracers[#FX.tracers + 1] = {
        x1 = x1, y1 = y1, z1 = z1, x2 = x2, y2 = y2, z2 = z2,
        r = (color and color[1]) or 1.0, g = (color and color[2]) or 0.72, b = (color and color[3]) or 0.35,
        width = width or 3, life = life or 0.08, maxLife = life or 0.08,
    }
end

function FX.light(x, y, z, color, radius, intensity, life)
    FX.tempLights[#FX.tempLights + 1] = {
        x = x, y = y, z = z, r = color[1] or 1, g = color[2] or 0.7, b = color[3] or 0.4,
        radius = radius or 6, intensity = intensity or 1.2, life = life or 0.35, maxLife = life or 0.35,
    }
end

function FX.sparks(x, y, z, count, color, speed, opts)
    opts = opts or {}
    count = math.min(count or 8, 40)
    local c = color or { 1.0, 0.72, 0.35 }
    local sp = speed or 3.5
    for i = 1, count do
        local dx, dy, dz = (math.random() - 0.5) * 2, (math.random() - 0.5) * 2, (math.random() - 0.3) * 2
        local l = math.max(0.001, math.sqrt(dx * dx + dy * dy + dz * dz))
        local s = sp * (0.35 + math.random() * 0.9)
        if #FX.particles > 320 then table.remove(FX.particles, 1) end
        FX.particles[#FX.particles + 1] = {
            x = x, y = y, z = z,
            vx = dx / l * s + (opts.vx or 0), vy = dy / l * s + (opts.vy or 0), vz = dz / l * s + (opts.vz or 0.5),
            life = (opts.life or 0.55) * (0.5 + math.random() * 0.8), maxLife = 0.9,
            size = (opts.size or 0.045) * (0.6 + math.random() * 0.8),
            r = c[1], g = c[2], b = c[3], gravity = opts.gravity or -9.0, drag = opts.drag or 1.8,
            kind = opts.kind or "spark", grow = opts.grow or 0, alpha = opts.alpha or 1,
        }
    end
end

function FX.impact(x, y, z, nx, ny, nz, color)
    FX.sparks(x + (nx or 0) * 0.03, y + (ny or 0) * 0.03, z + (nz or 0) * 0.03, 5, color or { 1.0, 0.78, 0.42 }, 2.6, {
        vx = (nx or 0) * 2.0, vy = (ny or 0) * 2.0, vz = (nz or 0) * 2.0, life = 0.35, size = 0.035,
    })
    FX.light(x + (nx or 0) * 0.2, y + (ny or 0) * 0.2, z + (nz or 0) * 0.2, color or { 1.0, 0.7, 0.35 }, 2.4, 0.8, 0.12)
end

function FX.ring(x, y, z, maxRadius, color, life, width, kind)
    FX.rings[#FX.rings + 1] = {
        x = x, y = y, z = z, maxRadius = maxRadius or 4, r = (color and color[1]) or 1, g = (color and color[2]) or 0.7,
        b = (color and color[3]) or 0.4, life = life or 0.45, maxLife = life or 0.45, width = width or 3, kind = kind or "ground",
    }
end

function FX.explosion(x, y, z, radius, opts)
    opts = opts or {}
    radius = radius or 4
    local c = opts.color or { 1.0, 0.62, 0.25 }
    FX.sparks(x, y, z, 26, { 1.0, 0.78, 0.38 }, radius * 2.0, { life = 0.75, size = 0.055, vz = 1.2 })
    FX.sparks(x, y, z, 12, c, radius * 1.1, { life = 0.9, size = 0.09, gravity = -2.5, drag = 2.2 })
    for i = 1, 9 do
        if #FX.particles > 320 then table.remove(FX.particles, 1) end
        FX.particles[#FX.particles + 1] = {
            x = x + (math.random() - 0.5) * radius * 0.5, y = y + (math.random() - 0.5) * radius * 0.5, z = z + math.random() * radius * 0.35,
            vx = (math.random() - 0.5) * 1.8, vy = (math.random() - 0.5) * 1.8, vz = 0.6 + math.random() * 1.5,
            life = 0.9 + math.random() * 1.1, maxLife = 2.0, size = 0.45 + math.random() * 0.5,
            r = 0.16, g = 0.15, b = 0.14, gravity = 0.6, drag = 1.4, kind = "smoke", grow = 1.3, alpha = 0.55,
        }
    end
    FX.ring(x, y, z + 0.05, radius * 2.6, { 1.0, 0.66, 0.30 }, 0.5, 5, "ground")
    FX.ring(x, y, z + radius * 0.25, radius * 1.8, { 1.0, 0.85, 0.55 }, 0.32, 4, "sphere")
    FX.light(x, y, z + 0.5, c, radius * 4.5, 2.4, 0.5)
    Gfx.addFlash(0.30 * (opts.flash or 1), 0.17 * (opts.flash or 1), 0.07 * (opts.flash or 1))
    if FX.game then
        if FX.game.cam then FX.game.cam:addShake(0.55 + radius * 0.08) end
    end
end

function FX.update(dt)
    local ps = FX.particles
    local n = 0
    for i = 1, #ps do
        local p = ps[i]
        p.life = p.life - dt
        if p.life > 0 then
            local drag = math.max(0, 1 - p.drag * dt)
            p.vx, p.vy, p.vz = p.vx * drag, p.vy * drag, p.vz * drag + p.gravity * dt
            p.x, p.y, p.z = p.x + p.vx * dt, p.y + p.vy * dt, p.z + p.vz * dt
            p.size = p.size + p.grow * dt
            -- bounce on floor z=0 roughly
            if p.z < 0.04 and p.vz < 0 then p.z = 0.04; p.vz = -p.vz * 0.35; p.vx = p.vx * 0.6; p.vy = p.vy * 0.6 end
            n = n + 1
            ps[n] = p
        end
    end
    for i = #ps, n + 1, -1 do ps[i] = nil end
    local ts = FX.tracers
    n = 0
    for i = 1, #ts do
        local t = ts[i]
        t.life = t.life - dt
        if t.life > 0 then n = n + 1; ts[n] = t end
    end
    for i = #ts, n + 1, -1 do ts[i] = nil end
    local rs = FX.rings
    n = 0
    for i = 1, #rs do
        local r = rs[i]
        r.life = r.life - dt
        if r.life > 0 then n = n + 1; rs[n] = r end
    end
    for i = #rs, n + 1, -1 do rs[i] = nil end
    local ls = FX.tempLights
    n = 0
    for i = 1, #ls do
        local l = ls[i]
        l.life = l.life - dt
        if l.life > 0 then n = n + 1; ls[n] = l end
    end
    for i = #ls, n + 1, -1 do ls[i] = nil end
    Gfx.fadeFlash(dt)
end

local function drawGlow(sx, sy, size, r, g, b, a)
    if a <= 0.003 or size < 1 then return end
    love.graphics.setColor(r, g, b, math.min(a, 1))
    local img = ensureGlow()
    love.graphics.draw(img, sx - size, sy - size, 0, (size * 2) / img:getWidth(), (size * 2) / img:getHeight())
end

-- Called while the scene canvas is active, after all 3D geometry has been drawn.
function FX.drawWorld(cam, world, dt)
    if not cam then return end
    local lg = love.graphics
    local sw, sh = Gfx.SW, Gfx.SH
    local tanHalf = math.tan(math.rad(cam.appliedFov or 72) * 0.5)
    local ppm = (sh * 0.5) / tanHalf
    local time = world and world.time or 0

    -- ambient weather particle positions (screen-space, deterministic from yaw)
    local yaw = cam.appliedYaw or 0
    local k_rain = 0.28
    local function drawAmbient()
        local kind = FX.weather
        if kind == "none" or FX.weatherCount <= 0 then return end
        ensureAmbient()
        local yawPx = (yaw / (2 * math.pi)) * sw
        for i = 1, #FX.ambient do
            local d = FX.ambient[i]
            if kind == "rain" then
                local speed = 1050 * d.speed
                local x = (d.x + yawPx * (0.4 + d.z * 0.8) + time * 120) % (sw + 80) - 40
                local y = (d.y + time * speed) % (sh + 80) - 60
                local len = d.len * (0.7 + d.speed * 0.4)
                lg.setColor(0.62, 0.76, 0.86, 0.16 + d.alpha * 0.22)
                lg.setLineWidth(1.2 + d.z)
                lg.line(x, y, x - len * k_rain, y + len)
            elseif kind == "embers" then
                local speed = 38 * d.speed
                local x = (d.x + math.sin(time * 1.4 + d.phase) * 38 + yawPx * 0.5) % sw
                local y = (d.y - time * speed) % sh
                if y < 0 then y = y + sh end
                local fl = 0.45 + 0.55 * math.sin(time * 7 * d.speed + d.phase)^2
                drawGlow(x, y, d.size * (0.7 + 0.5 * fl), 1.0, 0.48 + 0.22 * fl, 0.14, 0.55 * fl * d.alpha)
            elseif kind == "dust" then
                local x = (d.x + math.sin(time * 0.3 * d.speed + d.phase) * 42 + yawPx * 1.2) % sw
                local y = (d.y + math.cos(time * 0.24 * d.speed + d.phase * 1.7) * 26 + time * 5) % sh
                drawGlow(x, y, d.size * 0.9, 0.62, 0.74, 0.8, 0.16 * d.alpha)
            end
        end
        lg.setLineWidth(1)
    end

    -- 1. additive light halos
    lg.setDepthMode("always", false)
    lg.setBlendMode("add")
    local function halo(x, y, z, r, g, b, radius, intensity)
        local sx, sy, depth = cam:project(x, y, z, sw, sh)
        if not sx then return end
        if sx < -300 or sx > sw + 300 or sy < -300 or sy > sh + 300 then return end
        local distFade = U.clamp(1.5 - depth / 80, 0.18, 1)
        local size = radius * ppm / depth * 0.26
        size = U.clamp(size, 4, 110)
        drawGlow(sx, sy, size, r, g, b, intensity * distFade * 0.42)
        drawGlow(sx, sy, math.max(4, math.min(size * 0.26, 26)), r * 1.15, g * 1.15, b * 1.15, intensity * distFade * 0.62)
    end
    if world and world.lights then
        for _, l in ipairs(world.lights) do
            local f = 1
            if (l.flicker or 0) > 0 then
                f = 1 - l.flicker * (0.28 + 0.28 * math.sin(time * 11 + (l.phase or 0)) + 0.18 * math.sin(time * 23 + (l.phase or 0) * 2.1))
            end
            halo(l.x, l.y, l.z, l.r, l.g, l.b, l.radius or 5, (l.intensity or 1) * f)
        end
    end
    for _, l in ipairs(FX.tempLights) do
        local f = l.life / l.maxLife
        halo(l.x, l.y, l.z, l.r, l.g, l.b, l.radius, l.intensity * f)
    end

    -- 2. rings
    for _, r in ipairs(FX.rings) do
        local f = r.life / r.maxLife
        local rad = r.maxRadius * (1 - f * f)
        if r.kind == "sphere" then
            local sx, sy, depth = cam:project(r.x, r.y, r.z, sw, sh)
            if sx then
                local pr = rad * ppm / depth
                lg.setColor(r.r, r.g, r.b, f * 0.9)
                lg.setLineWidth(math.max(1, r.width * f))
                lg.circle("line", sx, sy, pr, math.max(16, math.min(48, math.floor(pr * 0.6))))
                lg.circle("line", sx, sy, pr * 0.78, math.max(16, 36))
            end
        else
            lg.setLineWidth(math.max(1, r.width * f))
            lg.setColor(r.r, r.g, r.b, f * 0.8)
            local px, py
            for i = 0, 24 do
                local a = i / 24 * math.pi * 2
                local wx, wy = r.x + math.cos(a) * rad, r.y + math.sin(a) * rad
                local sx, sy = cam:project(wx, wy, r.z, sw, sh)
                if px and sx then lg.line(px, py, sx, sy) end
                px, py = sx, sy
            end
        end
    end
    lg.setLineWidth(1)

    -- 3. particles (sparks additive; smoke normal)
    local smokeList = nil
    for _, p in ipairs(FX.particles) do
        if p.kind == "smoke" then
            smokeList = smokeList or {}
            smokeList[#smokeList + 1] = p
        else
            local sx, sy, depth = cam:project(p.x, p.y, p.z, sw, sh)
            if sx then
                local f = U.clamp(p.life / p.maxLife, 0, 1)
                local size = U.clamp(p.size * ppm / depth, 1.5, 70)
                drawGlow(sx, sy, size, p.r, p.g, p.b, f * (p.alpha or 1) * 1.4)
            end
        end
    end
    if smokeList then
        lg.setBlendMode("alpha")
        for _, p in ipairs(smokeList) do
            local sx, sy, depth = cam:project(p.x, p.y, p.z, sw, sh)
            if sx then
                local f = U.clamp(p.life / p.maxLife, 0, 1)
                local size = U.clamp(p.size * ppm / depth, 6, 180)
                drawGlow(sx, sy, size, p.r, p.g, p.b, p.alpha * f * 0.65)
            end
        end
        lg.setBlendMode("add")
    end

    -- 4. tracers
    for _, t in ipairs(FX.tracers) do
        local f = t.life / t.maxLife
        local ax, ay = cam:project(t.x1, t.y1, t.z1, sw, sh)
        local bx, by = cam:project(t.x2, t.y2, t.z2, sw, sh)
        if ax and bx then
            lg.setColor(t.r, t.g, t.b, f * 0.85)
            lg.setLineWidth(t.width * (0.6 + f * 0.6))
            lg.line(ax, ay, bx, by)
            lg.setColor(1, 0.95, 0.85, f)
            lg.setLineWidth(math.max(1, t.width * 0.35))
            lg.line(ax, ay, bx, by)
        end
    end
    lg.setLineWidth(1)

    -- 5. ambient weather
    drawAmbient()
    lg.setBlendMode("alpha")
    lg.setColor(1, 1, 1, 1)
    lg.setDepthMode("lequal", true)
end

return FX;
