-- Cinderline 17 enemies: sentinel, drone, husk and the Warden boss.
-- Enemy list lives in world.enemies. Spawn z is always the FLOOR z; drones hover above it.
local U = require("src.util")
local Physics = require("src.physics")
local A = require("src.assets")
local Gfx = require("src.gfx")
local FX = require("src.fx")
local Audio = require("src.audio")
local M = require("src.meshgen")

local Enemies = {}
local projectiles = {}
Enemies.projectiles = projectiles

-- Kenney mini-characters face local -Y (their rifles / reaching arms protrude that way),
-- so a game yaw (0 = +X) needs this Z-rotation offset on the g3d model.
local FACE_OFFSET = math.pi * 0.5

local KIND = {
    sentinel = { hp = 58, r = 0.42, h = 1.85, speed = 2.2, pack = "mini-characters", name = "character-soldier",
        height = 1.9, tint = { 0.34, 0.42, 0.52, 1 }, removeDelay = 1.35, deathTilt = 1.15, label = "SENTINEL" },
    drone = { hp = 32, r = 0.40, h = 0.80, speed = 3.4, pack = "mini-characters", name = "character-robot",
        height = 0.9, tint = { 0.34, 0.38, 0.47, 1 }, removeDelay = 0.55, deathTilt = 0, label = "DRONE" },
    husk = { hp = 26, r = 0.36, h = 1.75, speed = 4.2, pack = "mini-characters", name = "character-zombie",
        height = 1.8, tint = { 0.42, 0.50, 0.36, 1 }, removeDelay = 1.8, deathTilt = 1.3, label = "HUSK" },
    warden = { hp = 700, r = 0.78, h = 2.70, speed = 2.0, pack = "mini-characters", name = "character-soldier",
        height = 2.7, tint = { 0.38, 0.23, 0.25, 1 }, removeDelay = 3.0, deathTilt = 0.8, label = "WARDEN" },
}

local SHOT_CFG = {
    sentinel = { range = 30, tele = 0.35, cooldown = 1.7, bursts = 2, gap = 0.15, speed = 24, dmg = 8,
        color = { 1.0, 0.38, 0.16 }, spread = 0.028, size = 0.24 },
    drone = { range = 28, tele = 0.30, cooldown = 1.6, bursts = 1, gap = 0.15, speed = 17, dmg = 9,
        color = { 1.0, 0.35, 0.90 }, spread = 0.032, size = 0.26 },
    warden = { range = 34, tele = 0.45, cooldown = 1.6, bursts = 1, gap = 0.15, speed = 20, dmg = 11,
        color = { 1.0, 0.26, 0.18 }, spread = 0.012, size = 0.30 },
}

local _whiteTex = nil
local _glowImg = nil -- nil = not tried, false = unavailable
local die -- forward
local checkBossPhase -- forward
local dropShield -- forward
local raiseShield -- forward

local function rand(a, b) return a + math.random() * (b - a) end
local function clamp(v, a, b) return U.clamp(v, a, b) end
local function approach(cur, target, rate, dt) return U.lerp(cur, target, 1 - math.exp(-rate * dt)) end

local function radio(game, id)
    if game and game.radio then game:radio(id) end
end

local function sfx(name, vol, pitch)
    if Audio and Audio.sfx then Audio.sfx(name, vol or 0.7, pitch) end
end

local function physOf(world)
    if world and world.physics then return world.physics end
    return world
end

local function hasLOS(world, ax, ay, az, bx, by, bz)
    local pw = physOf(world)
    if pw and pw.hasLOS then return pw:hasLOS(ax, ay, az, bx, by, bz) end
    if pw and pw.raycast then
        local d = U.dist3(ax, ay, az, bx, by, bz)
        return pw:raycast(ax, ay, az, bx - ax, by - ay, bz - az, d) == nil
    end
    return true
end

local function playerOf(game)
    if game and game.player then return game.player end
    return nil
end

local function playerAlive(p)
    if not p then return false end
    if p.alive == false then return false end
    if p.health ~= nil and p.health <= 0 then return false end
    return true
end

local function playerVel(p)
    if not p then return 0, 0, 0 end
    return p.vx or 0, p.vy or 0, p.vz or 0
end

local function centerOf(e)
    return e.x, e.y, e.z + (e.h or 1.8) * 0.55
end

local function muzzleOf(e)
    local fx, fy = math.cos(e.yaw or 0), math.sin(e.yaw or 0)
    if e.kind == "drone" then
        return e.x + fx * 0.35, e.y + fy * 0.35, e.z + 0.45
    elseif e.kind == "warden" then
        return e.x + fx * 1.0, e.y + fy * 1.0, e.z + 1.75
    end
    return e.x + fx * 0.72, e.y + fy * 0.72, e.z + (e.h or 1.85) * 0.68
end

local function coreCenterOf(e)
    local fx, fy = math.cos(e.yaw or 0), math.sin(e.yaw or 0)
    return e.x + fx * 0.82, e.y + fy * 0.82, e.z + 1.62
end

local function damagePlayer(game, amount, sx, sy, sz)
    if game and game.damagePlayer then game:damagePlayer(amount, sx, sy, sz) end
end

-- ---------- models ----------

local function whiteTex()
    if not _whiteTex then
        if A.white then _whiteTex = A.white() end
        if not _whiteTex and A.fallbackImage then _whiteTex = A.fallbackImage(1, 1, 1) end
    end
    return _whiteTex
end

local function fallbackVerts(kind)
    local out = {}
    if kind == "drone" then
        M.pushCylinder(out, 0, 0, 0.30, 0.62, 0.34, 0.28, { segments = 10, color = { 0.30, 0.32, 0.40, 1 } })
        M.pushCylinder(out, 0, 0, 0.62, 0.80, 0.14, 0.20, { segments = 8, color = { 0.20, 0.22, 0.28, 1 } })
        M.pushCylinder(out, 0, 0, 0.05, 0.30, 0.10, 0.22, { segments = 8, color = { 0.16, 0.17, 0.22, 1 } })
        M.pushBox(out, { minx = -0.09, miny = -0.34, minz = 0.40, maxx = 0.09, maxy = -0.20, maxz = 0.56 },
            { color = { 0.10, 0.10, 0.14, 1 } })
        return out, 0.80
    end
    local wide = (kind == "warden") and 1.35 or 1.0
    local main = (kind == "warden") and { 0.22, 0.14, 0.16, 1 } or (kind == "husk" and { 0.30, 0.34, 0.24, 1 } or { 0.30, 0.36, 0.44, 1 })
    local dark = { 0.12, 0.12, 0.15, 1 }
    M.pushBox(out, { minx = -0.26 * wide, miny = -0.13, minz = 0.0, maxx = -0.05 * wide, maxy = 0.13, maxz = 0.82 }, { color = dark })
    M.pushBox(out, { minx = 0.05 * wide, miny = -0.13, minz = 0.0, maxx = 0.26 * wide, maxy = 0.13, maxz = 0.82 }, { color = dark })
    M.pushBox(out, { minx = -0.34 * wide, miny = -0.18, minz = 0.82, maxx = 0.34 * wide, maxy = 0.20, maxz = 1.38 }, { color = main })
    M.pushBox(out, { minx = -0.52 * wide, miny = -0.15, minz = 0.90, maxx = -0.34 * wide, maxy = 0.15, maxz = 1.34 }, { color = main })
    M.pushBox(out, { minx = 0.34 * wide, miny = -0.15, minz = 0.90, maxx = 0.52 * wide, maxy = 0.15, maxz = 1.34 }, { color = main })
    M.pushBox(out, { minx = -0.19, miny = -0.17, minz = 1.42, maxx = 0.19, maxy = 0.17, maxz = 1.85 }, { color = { 0.55, 0.45, 0.36, 1 } })
    if kind ~= "husk" then
        M.pushBox(out, { minx = -0.07, miny = -0.95, minz = 1.18, maxx = 0.07, maxy = 0.05, maxz = 1.32 }, { color = dark })
    end
    return out, 1.85
end

local function boxModel(sx, sy, sz, color)
    if not (A.modelFromVerts and M.box) then return nil end
    local verts = M.box(-sx * 0.5, -sy * 0.5, -sz * 0.5, sx * 0.5, sy * 0.5, sz * 0.5, { color = color, tile = 1 })
    local ok, m = pcall(A.modelFromVerts, verts, whiteTex())
    if ok then return m end
    return nil
end

local function shieldModel()
    if not (A.modelFromVerts and M.cylinder) then return nil end
    local verts = M.cylinder(0, 0, 0, 2.95, 1.5, 1.5,
        { color = { 0.40, 0.88, 1.0, 0.35 }, segments = 18, caps = false })
    local ok, m = pcall(A.modelFromVerts, verts, whiteTex())
    if ok then return m end
    return nil
end

local function makeBodyModel(e, cfg)
    local model, s = nil, 1
    if A.spawn then
        local ok, m, sc = pcall(A.spawn, cfg.pack, cfg.name, e.x, e.y, e.z,
            { height = cfg.height, yaw = (e.yaw or 0) + FACE_OFFSET })
        if ok then model, s = m, sc end
    end
    e.anchorX, e.anchorY, e.anchorZ = 0, 0, 0
    if model then
        local b = nil
        if A.bounds then
            local okb, bounds = pcall(A.bounds)
            if okb and bounds then b = bounds[cfg.pack .. "/" .. cfg.name] end
        end
        if b then
            e.anchorX = (b.minx + b.maxx) * 0.5
            e.anchorY = (b.miny + b.maxy) * 0.5
            e.anchorZ = b.minz or 0
        end
        e.modelScale = s or (cfg.height / math.max(0.001, (A.heightOf and A.heightOf(cfg.pack, cfg.name)) or cfg.height))
        return model
    end
    local verts, builtH = fallbackVerts(e.kind)
    if A.modelFromVerts then
        local ok, m = pcall(A.modelFromVerts, verts, whiteTex())
        if ok and m then
            e.modelScale = cfg.height / (builtH or 1.85)
            return m
        end
    end
    e.modelScale = 1
    return nil
end

local function makeParts(e)
    if e.kind == "sentinel" then
        e.glowModel = boxModel(0.18, 0.18, 0.18, { 1.0, 0.45, 0.15, 1 })
    elseif e.kind == "drone" then
        e.glowModel = boxModel(0.24, 0.12, 0.15, { 1.0, 0.35, 0.90, 1 })
    elseif e.kind == "husk" then
        e.glowModel = boxModel(0.36, 0.09, 0.09, { 1.0, 0.55, 0.15, 1 })
    elseif e.kind == "warden" then
        e.coreModel = boxModel(0.52, 0.30, 0.52, { 0.55, 0.95, 1.0, 1 })
        e.armorL = boxModel(0.70, 0.55, 0.60, { 0.20, 0.16, 0.20, 1 })
        e.armorR = boxModel(0.70, 0.55, 0.60, { 0.20, 0.16, 0.20, 1 })
        e.armorC = boxModel(0.95, 0.34, 0.72, { 0.26, 0.18, 0.20, 1 })
        e.shieldVisual = shieldModel()
    end
end

local function syncModel(e)
    local m = e.model
    if not m or not m.setTranslation then return end
    local rz = (e.yaw or 0) + FACE_OFFSET
    local rx = e.tilt or 0
    local ry = e.roll or 0
    if not e.alive and e.kind == "drone" then
        rx = (e.deadT or 0) * 9.0
        ry = (e.deadT or 0) * 6.0
    end
    local s = e.modelScale or 1
    local ax, ay, az = (e.anchorX or 0) * s, (e.anchorY or 0) * s, (e.anchorZ or 0) * s
    local c, sn = math.cos(rz), math.sin(rz)
    local wx, wy = ax * c - ay * sn, ax * sn + ay * c
    local bob = 0
    if e.alive and (e.speedNow or 0) > 0.3 then bob = math.abs(math.sin(e.animPhase or 0)) * 0.055 end
    local lift = math.abs(math.sin(rx)) * 0.09 * (e.h or 1.8)
    local sink = 0
    if not e.alive and e.kind == "warden" then sink = clamp((e.deadT or 0) / 3.0, 0, 1) * 0.30 end
    m:setTranslation(e.x - wx, e.y - wy, e.z - az + bob + lift - sink)
    if m.setRotation then m:setRotation(rx, ry, rz) end
end

local function setPart(model, x, y, z, rx, ry, rz, sx, sy, sz)
    if not model or not model.setTranslation then return end
    model:setTranslation(x, y, z)
    if model.setRotation then model:setRotation(rx or 0, ry or 0, rz or 0) end
    if model.setScale then model:setScale(sx or 1, sy or sx or 1, sz or sy or sx or 1) end
end

-- ---------- projectiles ----------

local function fireBolt(e, game, cfg, yawOff)
    local mx, my, mz = muzzleOf(e)
    local p = playerOf(game)
    local ax, ay, az = mx + math.cos(e.yaw or 0) * 10, my + math.sin(e.yaw or 0) * 10, mz
    if p then
        local dist = U.dist3(mx, my, mz, p.x, p.y, (p.z or 0) + 1.0)
        local tof = dist / math.max(1, cfg.speed)
        local pvx, pvy, pvz = playerVel(p)
        ax = p.x + pvx * tof * 0.55
        ay = p.y + pvy * tof * 0.55
        az = (p.z or 0) + 1.0 + pvz * tof * 0.55
    end
    local dx, dy, dz = ax - mx, ay - my, az - mz
    local distH = math.sqrt(dx * dx + dy * dy)
    local yaw = math.atan2(dy, dx) + (yawOff or 0)
    local pitch = math.atan2(dz, math.max(0.001, distH))
    yaw = yaw + rand(-1, 1) * cfg.spread
    pitch = pitch + rand(-1, 1) * cfg.spread * 0.6
    local vx, vy, vz = U.forwardFromAngles(yaw, pitch)
    local spd = cfg.speed
    if #projectiles > 90 then table.remove(projectiles, 1) end
    projectiles[#projectiles + 1] = {
        x = mx + vx * 0.35, y = my + vy * 0.35, z = mz + vz * 0.35,
        px = mx + vx * 0.35, py = my + vy * 0.35, pz = mz + vz * 0.35,
        vx = vx * spd, vy = vy * spd, vz = vz * spd, speed = spd,
        dmg = cfg.dmg, color = cfg.color, size = cfg.size, life = 4, age = 0,
        sx = mx, sy = my, sz = mz, owner = e.kind,
    }
    e.flashT = 0.09
    if FX.light then FX.light(mx, my, mz, cfg.color, 4.5, 1.3, 0.12) end
    local pd = p and U.dist3(mx, my, mz, p.x, p.y, (p.z or 0) + 1.0) or 10
    local vol = clamp(1.05 - pd * 0.022, 0.12, 0.65)
    if e.kind == "warden" then
        sfx("laser_big_" .. math.random(0, 2), clamp(vol + 0.15, 0, 0.8), rand(0.72, 0.85))
    elseif e.kind == "drone" then
        sfx("dig_zap_" .. math.random(1, 2), vol, rand(1.15, 1.3))
    else
        sfx("dig_laser_" .. math.random(1, 6), vol, rand(0.95, 1.1))
    end
end

local function updateProjectiles(world, game, dt)
    local p = playerOf(game)
    local pAlive = playerAlive(p)
    local pw = physOf(world)
    for i = #projectiles, 1, -1 do
        local pr = projectiles[i]
        pr.age = pr.age + dt
        local remove = pr.age > pr.life
        local px, py, pz = pr.x, pr.y, pr.z
        pr.px, pr.py, pr.pz = px, py, pz
        local segLen = pr.speed * dt
        local dx, dy, dz = pr.vx / pr.speed, pr.vy / pr.speed, pr.vz / pr.speed
        local nx, ny, nz = px + pr.vx * dt, py + pr.vy * dt, pz + pr.vz * dt
        local wallHit = nil
        if pw and pw.raycast and segLen > 1e-6 then
            wallHit = pw:raycast(px, py, pz, dx, dy, dz, segLen + 0.03)
        end
        local hitPlayer, tPlayer, cpx, cpy, cpz = false, math.huge, 0, 0, 0
        if pAlive then
            local cx, cy, cz = p.x, p.y, (p.z or 0) + 0.9
            local rx, ry, rz = cx - px, cy - py, cz - pz
            local t = clamp(rx * dx + ry * dy + rz * dz, 0, segLen)
            cpx, cpy, cpz = px + dx * t, py + dy * t, pz + dz * t
            local dd = U.dist3(cpx, cpy, cpz, cx, cy, cz)
            if dd < 0.62 then hitPlayer, tPlayer = true, t end
        end
        if hitPlayer and (not wallHit or tPlayer <= (wallHit.dist or math.huge)) then
            damagePlayer(game, pr.dmg, pr.sx, pr.sy, pr.sz)
            if FX.sparks then FX.sparks(cpx, cpy, cpz, 8, pr.color, 3.0) end
            remove = true
        elseif wallHit then
            if FX.impact then FX.impact(wallHit.x, wallHit.y, wallHit.z, wallHit.nx, wallHit.ny, wallHit.nz, pr.color) end
            remove = true
        else
            pr.x, pr.y, pr.z = nx, ny, nz
        end
        if remove then table.remove(projectiles, i) end
    end
end

-- ---------- movement helpers ----------

local function separation(e, world)
    local sx, sy = 0, 0
    if not (world and world.enemies) then return sx, sy end
    for _, o in ipairs(world.enemies) do
        if o ~= e and o.alive then
            local dx, dy = e.x - o.x, e.y - o.y
            local d = math.sqrt(dx * dx + dy * dy)
            local minD = (e.r or 0.4) + (o.r or 0.4) + 0.15
            if d > 1e-4 and d < minD then
                local f = (minD - d) / minD
                sx = sx + dx / d * f
                sy = sy + dy / d * f
            end
        end
    end
    return sx, sy
end

local function moveGround(e, world, dt, desVx, desVy, accel)
    local k = 1 - math.exp(-(accel or 7) * dt)
    e.vx = U.lerp(e.vx or 0, desVx or 0, k)
    e.vy = U.lerp(e.vy or 0, desVy or 0, k)
    e.vz = (e.vz or 0) - 20 * dt
    if e.vz < -28 then e.vz = -28 end
    local dx = (e.vx + (e.kx or 0)) * dt
    local dy = (e.vy + (e.ky or 0)) * dt
    local dz = (e.vz + (e.kz or 0)) * dt
    local pw = physOf(world)
    if pw and Physics.moveBody then
        Physics.moveBody(pw, e, dx, dy, dz)
    else
        e.x = e.x + dx; e.y = e.y + dy; e.z = e.z + dz
    end
    if e.onGround or e.hitZ then
        if e.vz < 0 then e.vz = 0 end
        if (e.kz or 0) < 0 then e.kz = 0 end
    end
    local decay = math.exp(-((e.onGround and 7.0) or 1.6) * dt)
    e.kx = (e.kx or 0) * decay
    e.ky = (e.ky or 0) * decay
    e.kz = (e.kz or 0) * math.exp(-1.2 * dt)
    e.speedNow = math.sqrt(e.vx * e.vx + e.vy * e.vy)
    e.animPhase = (e.animPhase or 0) + e.speedNow * dt * 2.6
    if e.z < (e.floorZ or 0) - 14 then
        e.z = e.floorZ or 0; e.vz = 0; e.kz = 0
    end
end

local function droneSolidAt(world, x, y, z, r, h)
    local pw = physOf(world)
    if pw and Physics.canStand then
        local ok, res = pcall(Physics.canStand, pw, x, y, z, r, h)
        if ok then return not res end
    end
    return false
end

local function moveDrone(e, world, dt, desVx, desVy, targetZ)
    local k = 1 - math.exp(-5 * dt)
    e.vx = U.lerp(e.vx or 0, desVx or 0, k)
    e.vy = U.lerp(e.vy or 0, desVy or 0, k)
    local dx = (e.vx + (e.kx or 0)) * dt
    local dy = (e.vy + (e.ky or 0)) * dt
    if dx ~= 0 and not droneSolidAt(world, e.x + dx, e.y, e.z, e.r, e.h) then e.x = e.x + dx end
    if dy ~= 0 and not droneSolidAt(world, e.x, e.y + dy, e.z, e.r, e.h) then e.y = e.y + dy end
    local nz = U.lerp(e.z, targetZ or e.z, 1 - math.exp(-4 * dt)) + (e.kz or 0) * dt
    if not droneSolidAt(world, e.x, e.y, nz, e.r, e.h) then e.z = nz end
    local decay = math.exp(-2.2 * dt)
    e.kx = (e.kx or 0) * decay; e.ky = (e.ky or 0) * decay; e.kz = (e.kz or 0) * decay
    e.speedNow = math.sqrt(e.vx * e.vx + e.vy * e.vy)
    e.animPhase = (e.animPhase or 0) + dt * 3.0
end

local function faceTarget(e, tx, ty, rate, dt)
    local tyaw = math.atan2(ty - e.y, tx - e.x)
    e.yaw = U.angleLerp(e.yaw or 0, tyaw, 1 - math.exp(-rate * dt))
end

-- ---------- generic shooter (sentinel / drone / warden volley) ----------

local function updateShooter(e, world, game, dt, cfg, canSee, dist)
    if e.flashT > 0 then e.flashT = math.max(0, e.flashT - dt) end
    local phase = e.firePhase or "idle"
    if phase == "idle" then
        e.coolT = (e.coolT or 1) - dt
        if e.coolT <= 0 and canSee and dist < cfg.range then
            e.firePhase = "tele"
            e.fireT = cfg.tele
            e.teleDur = cfg.tele
            local mx, my, mz = muzzleOf(e)
            if FX.light then FX.light(mx, my, mz, cfg.color, 3.5, 0.9, 0.15) end
            if e.kind == "sentinel" then sfx("dig_phase_3", clamp(1.0 - dist * 0.02, 0.1, 0.4), 1.3) end
        end
    elseif phase == "tele" then
        e.fireT = e.fireT - dt
        if e.fireT <= 0 then
            e.firePhase = "burst"
            e.burstLeft = cfg.bursts
            e.burstT = 0
        end
    elseif phase == "burst" then
        e.burstT = (e.burstT or 0) - dt
        if e.burstT <= 0 then
            if e.kind == "warden" then
                local n = (e.phase == 2) and 5 or 3
                for i = 1, n do
                    local off = (i - (n + 1) * 0.5) * 0.09
                    fireBolt(e, game, cfg, off)
                end
            else
                fireBolt(e, game, cfg, 0)
            end
            e.burstLeft = (e.burstLeft or 1) - 1
            if e.burstLeft <= 0 then
                e.firePhase = "idle"
                e.coolT = cfg.cooldown * rand(0.9, 1.1)
            else
                e.burstT = cfg.gap
            end
        end
    end
end

-- ---------- per-kind updates ----------

local function updateSentinel(e, world, game, dt, p, canAct)
    local px, py = p and p.x or e.x, p and p.y or e.y
    local dx, dy = px - e.x, py - e.y
    local distH = math.sqrt(dx * dx + dy * dy)
    local ux, uy = 0, 1
    if distH > 1e-4 then ux, uy = dx / distH, dy / distH end
    e.strafeT = (e.strafeT or 2) - dt
    if e.strafeT <= 0 then e.strafeT = rand(2, 4); e.strafeDir = -(e.strafeDir or 1) end
    local desVx, desVy = 0, 0
    if canAct then
        local sp = e.speed * (e.speedMul or 1)
        if distH > 16 then
            desVx, desVy = ux * sp, uy * sp
        elseif distH < 7 then
            desVx, desVy = -ux * sp * 0.75, -uy * sp * 0.75
        else
            local tx, ty = -uy * (e.strafeDir or 1), ux * (e.strafeDir or 1)
            local inward = clamp((distH - 11.5) * 0.10, -0.5, 0.8)
            desVx = tx * 1.15 + ux * inward
            desVy = ty * 1.15 + uy * inward
        end
    end
    local sx, sy = separation(e, world)
    desVx = desVx + sx * 2.4; desVy = desVy + sy * 2.4
    moveGround(e, world, dt, desVx, desVy, 6)
    local mx, my, mz = muzzleOf(e)
    local canSee = canAct and hasLOS(world, mx, my, mz, px, py, (p.z or 0) + 1.0)
    local dist = p and U.dist3(e.x, e.y, e.z + 1, px, py, (p.z or 0) + 1.0) or 999
    if not canAct then e.firePhase = "idle"; e.coolT = math.max(e.coolT or 0, 0.4) end
    updateShooter(e, world, game, dt, SHOT_CFG.sentinel, canSee, dist)
    e.tiltTarget = (e.firePhase == "tele") and 0.12 or 0
    e.rollTarget = math.sin(e.animPhase or 0) * 0.05 * clamp(e.speedNow or 0, 0, 1)
end

local function updateDrone(e, world, game, dt, p, canAct)
    local px, py = p and p.x or e.x, p and p.y or e.y
    e.strafeT = (e.strafeT or 5) - dt
    if e.strafeT <= 0 then e.strafeT = rand(5, 9); e.strafeDir = -(e.strafeDir or 1) end
    local hover = (e.floorZ or 0) + (e.hoverHeight or 2.6) + math.sin(e.age * 2.1 + (e.seedPhase or 0)) * 0.18
    e.hoverTarget = hover
    if canAct then
        e.orbitA = (e.orbitA or 0) + (e.strafeDir or 1) * dt * 0.30
        local tx, ty = px + math.cos(e.orbitA) * 11, py + math.sin(e.orbitA) * 11
        local dx, dy = tx - e.x, ty - e.y
        local d = math.sqrt(dx * dx + dy * dy)
        local sp = e.speed * (e.speedMul or 1)
        local desVx, desVy = 0, 0
        if d > 1e-4 then
            local m = math.min(sp, sp * d / 3 + 0.4)
            desVx, desVy = dx / d * m, dy / d * m
        end
        moveDrone(e, world, dt, desVx, desVy, hover)
    else
        moveDrone(e, world, dt, 0, 0, hover)
    end
    local mx, my, mz = muzzleOf(e)
    local canSee = canAct and hasLOS(world, mx, my, mz, px, py, (p.z or 0) + 1.0)
    local dist = p and U.dist3(e.x, e.y, e.z, px, py, (p.z or 0) + 1.0) or 999
    if not canAct then e.firePhase = "idle"; e.coolT = math.max(e.coolT or 0, 0.4) end
    updateShooter(e, world, game, dt, SHOT_CFG.drone, canSee, dist)
    e.tiltTarget = math.sin(e.age * 1.7 + (e.seedPhase or 0)) * 0.07
    local rx, ry = U.rightFromYaw(e.yaw or 0)
    local latVel = (e.vx or 0) * rx + (e.vy or 0) * ry
    e.rollTarget = clamp(latVel * 0.10, -0.40, 0.40)
end

local function updateHusk(e, world, game, dt, p, canAct)
    local px, py = p and p.x or e.x, p and p.y or e.y
    local dx, dy = px - e.x, py - e.y
    local distH = math.sqrt(dx * dx + dy * dy)
    e.attackT = math.max(0, (e.attackT or 0) - dt)
    e.groanT = (e.groanT or rand(2.5, 5)) - dt
    if e.groanT <= 0 then
        e.groanT = rand(2.5, 5)
        if canAct and distH < 18 then sfx("slime_" .. math.random(0, 1), 0.28, rand(0.6, 0.75)) end
    end
    local state = e.state or "chase"
    local desVx, desVy = 0, 0
    local tiltT = 0
    if not canAct then
        state = "chase"
    elseif state == "windup" then
        tiltT = 0.45
        e.stateT = (e.stateT or 0) - dt
        desVx, desVy = (e.vx or 0) * 0.25, (e.vy or 0) * 0.25
        if distH > 3.4 then
            state = "chase"; e.attackT = math.max(e.attackT, 0.25)
        elseif e.stateT <= 0 then
            state = "lunge"; e.stateT = 0.32; e.lungeHit = false
            e.lungeDx, e.lungeDy = 0, 1
            if distH > 1e-4 then e.lungeDx, e.lungeDy = dx / distH, dy / distH end
            sfx("slime_" .. math.random(0, 1), 0.4, 0.9)
        end
    elseif state == "lunge" then
        tiltT = 0.65
        desVx = (e.lungeDx or 0) * 8.0
        desVy = (e.lungeDy or 0) * 8.0
        if not e.lungeHit and distH < 1.45 and math.abs((p.z or 0) - e.z) < 1.7 then
            e.lungeHit = true
            damagePlayer(game, 9, e.x, e.y, e.z + 1.0)
            sfx("impact_punch_" .. math.random(0, 2), 0.55, 0.8)
        end
        e.stateT = (e.stateT or 0) - dt
        if e.stateT <= 0 then state = "recover"; e.stateT = 0.30; e.attackT = 0.65 end
    elseif state == "recover" then
        tiltT = 0.15
        e.stateT = (e.stateT or 0) - dt
        if e.stateT <= 0 then state = "chase" end
    else
        local sp = e.speed * (e.speedMul or 1)
        if distH > 7 then sp = sp * 1.15 elseif distH < 2.2 then sp = sp * 0.55 end
        if distH > 1e-4 then desVx, desVy = dx / distH * sp, dy / distH * sp end
        tiltT = 0.18
        if distH < 2.4 and e.attackT <= 0 and math.abs((p.z or 0) - e.z) < 1.8 then
            state = "windup"; e.stateT = 0.28
            sfx("slime_" .. math.random(0, 1), 0.35, 0.7)
        end
    end
    e.state = state
    if canAct and state == "chase" and distH < 1.05 and e.attackT <= 0 and not e.lungeHit then
        damagePlayer(game, 9, e.x, e.y, e.z + 1.0)
        e.attackT = 0.65
    end
    local sx, sy = separation(e, world)
    if state == "chase" then desVx = desVx + sx * 2.6; desVy = desVy + sy * 2.6 end
    local accel = (state == "lunge") and 14 or 7
    moveGround(e, world, dt, desVx, desVy, accel)
    e.tiltTarget = tiltT + math.sin(e.animPhase or 0) * 0.05 * clamp(e.speedNow or 0, 0, 1)
    e.rollTarget = math.sin((e.animPhase or 0) * 0.7) * 0.08 * clamp(e.speedNow or 0, 0, 1)
end

dropShield = function(e, game)
    if not e.shieldUp then return end
    e.shieldUp = false
    e.coreOpen = true
    e.shieldTimer = 0
    if not e.coreRadioCalled then
        e.coreRadioCalled = true
        radio(game or e.gameRef, "ch4_core")
    end
    if FX.ring then FX.ring(e.x, e.y, e.z + 1.4, 3.4, { 0.45, 0.95, 1.0 }, 0.5, 5, "sphere") end
    if FX.light then FX.light(e.x, e.y, e.z + 1.5, { 0.45, 0.95, 1.0 }, 8, 1.6, 0.35) end
    sfx("forcefield_2", 0.7, 1.1)
end

raiseShield = function(e, game)
    if e.shieldUp then return end
    e.shieldUp = true
    e.coreOpen = false
    e.shieldTimer = 0
    e.shieldAbsorb = 0
    if FX.ring then FX.ring(e.x, e.y, e.z + 1.4, 3.0, { 0.45, 0.85, 1.0 }, 0.45, 5, "sphere") end
    sfx("forcefield_0", 0.6, 0.85)
end

local function updateWarden(e, world, game, dt, p, canAct)
    e.shieldTimer = (e.shieldTimer or 0) + dt
    if e.shieldUp and e.shieldTimer >= 6 then
        dropShield(e, game)
    elseif (not e.shieldUp) and e.shieldTimer >= 4.5 then
        raiseShield(e, game)
    end
    e.coreOpen = not e.shieldUp

    local px, py = p and p.x or e.x, p and p.y or e.y
    local dx, dy = px - e.x, py - e.y
    local distH = math.sqrt(dx * dx + dy * dy)
    local ux, uy = 0, 1
    if distH > 1e-4 then ux, uy = dx / distH, dy / distH end

    e.slamCD = math.max(0, (e.slamCD or 0) - dt)
    local slam = e.slamPhase or "idle"
    local slamBusy = false
    if slam == "windup" then
        slamBusy = true
        e.tiltTarget = -0.38
        e.slamT = (e.slamT or 0) - dt
        if e.slamT <= 0 then
            if FX.explosion then FX.explosion(e.x, e.y, (e.floorZ or e.z) + 0.4, 2.4, { flash = 0.45 }) end
            if FX.ring then FX.ring(e.x, e.y, (e.floorZ or e.z) + 0.12, 5.5, { 1.0, 0.55, 0.22 }, 0.5, 5, "ground") end
            sfx("explosion_low_1", 0.8, 0.7)
            if canAct and distH <= 5.5 and math.abs((p.z or 0) - e.z) < 2.5 then
                damagePlayer(game, 18, e.x, e.y, e.z + 1.2)
            end
            if game and game.addShake then game:addShake(0.45)
            elseif game and game.cam and game.cam.addShake then game.cam:addShake(0.45) end
            e.slamPhase = "recover"; e.slamT = 0.5; e.slamCD = 3.4
        end
    elseif slam == "recover" then
        slamBusy = true
        e.tiltTarget = 0.5
        e.slamT = (e.slamT or 0) - dt
        if e.slamT <= 0 then e.slamPhase = "idle" end
    else
        if canAct and distH < 5.5 and e.slamCD <= 0 and math.abs((p.z or 0) - e.z) < 2.5 then
            e.slamPhase = "windup"; e.slamT = 0.55; slamBusy = true
            e.tiltTarget = -0.38
            if FX.ring then FX.ring(e.x, e.y, (e.floorZ or e.z) + 0.12, 5.5, { 1.0, 0.32, 0.18 }, 0.55, 4, "ground") end
            sfx("creak_" .. math.random(0, 2), 0.55, 0.65)
        end
    end

    e.strafeT = (e.strafeT or 4) - dt
    if e.strafeT <= 0 then e.strafeT = rand(4, 6); e.strafeDir = -(e.strafeDir or 1) end
    local desVx, desVy = 0, 0
    if canAct and not slamBusy then
        local sp = e.speed * (e.speedMul or 1) * (e.phase == 2 and 1.15 or 1.0)
        if distH > 11 then
            desVx, desVy = ux * sp, uy * sp
        elseif distH < 6 then
            desVx, desVy = -ux * sp * 0.65, -uy * sp * 0.65
        else
            local tx, ty = -uy * (e.strafeDir or 1), ux * (e.strafeDir or 1)
            local inward = clamp((distH - 8.5) * 0.12, -0.5, 0.9)
            desVx = tx * 1.5 + ux * inward
            desVy = ty * 1.5 + uy * inward
        end
        local sx, sy = separation(e, world)
        desVx = desVx + sx * 0.8; desVy = desVy + sy * 0.8
    end
    moveGround(e, world, dt, desVx, desVy, 4)
    if e.arena then
        local a = e.arena
        if a.minx then e.x = clamp(e.x, a.minx, a.maxx) end
        if a.miny then e.y = clamp(e.y, a.miny, a.maxy) end
    end
    if not slamBusy then e.tiltTarget = 0.06 * math.sin(e.animPhase or 0) end
    e.rollTarget = math.sin(e.animPhase or 0) * 0.03 * clamp(e.speedNow or 0, 0, 1)

    local mx, my, mz = muzzleOf(e)
    local canSee = canAct and hasLOS(world, mx, my, mz, px, py, (p.z or 0) + 1.0)
    local dist = p and U.dist3(e.x, e.y, e.z + 1.4, px, py, (p.z or 0) + 1.0) or 999
    if not canAct or slamBusy then
        e.firePhase = "idle"
        if not canAct then e.coolT = math.max(e.coolT or 0, 0.4) end
    end
    if not slamBusy then
        updateShooter(e, world, game, dt, SHOT_CFG.warden, canSee, dist)
    end
end

-- ---------- death / boss phase ----------

local function summonSentinels(e)
    local g = e.gameRef
    local w = e.worldRef
    if not w then return end
    local fx, fy = math.cos(e.yaw or 0), math.sin(e.yaw or 0)
    local rx, ry = U.rightFromYaw(e.yaw or 0)
    for _, side in ipairs({ -1, 1 }) do
        local sx = e.x + rx * 3.0 * side - fx * 1.5
        local sy = e.y + ry * 3.0 * side - fy * 1.5
        if e.arena then
            if e.arena.minx then sx = clamp(sx, e.arena.minx + 0.5, e.arena.maxx - 0.5) end
            if e.arena.miny then sy = clamp(sy, e.arena.miny + 0.5, e.arena.maxy - 0.5) end
        end
        local sz = e.floorZ or e.z
        if g and g.spawnEnemy then
            g:spawnEnemy("sentinel", sx, sy, sz, {})
        else
            Enemies.spawn(w, g, "sentinel", sx, sy, sz, {})
        end
    end
end

checkBossPhase = function(e)
    if e.kind ~= "warden" or e.phase >= 2 or not e.alive then return end
    if e.hp > 0 and e.hp <= (e.maxHp or 700) * 0.5 then
        e.phase = 2
        if not e.summoned then
            e.summoned = true
            summonSentinels(e)
        end
        radio(e.gameRef, "warden_phase")
        local cx, cy, cz = coreCenterOf(e)
        if FX.explosion then FX.explosion(cx, cy, cz, 1.8, { flash = 0.4 }) end
        sfx("laser_big_1", 0.7, 0.8)
    end
end

die = function(e, hx, hy, hz)
    if e.deadHandled then return end
    e.deadHandled = true
    e.alive = false
    e.hp = 0
    e.deadT = 0
    e.vx, e.vy, e.vz = 0, 0, 0
    e.firePhase = "idle"
    local cx, cy, cz = centerOf(e)
    local ex, ey, ez = hx or cx, hy or cy, hz or cz
    local g = e.gameRef
    local w = e.worldRef
    if e.kind == "sentinel" then
        if FX.sparks then FX.sparks(ex, ey, ez, 18, { 1.0, 0.62, 0.25 }, 4.0) end
        if FX.light then FX.light(ex, ey, ez, { 1.0, 0.6, 0.25 }, 5, 1.4, 0.25) end
        sfx("impact_plate_" .. math.random(0, 2), 0.6, 0.8)
        sfx("explosion_4", 0.35, 1.1)
        if w and w.addPickup then
            local roll = math.random()
            local fz = e.floorZ or e.z
            if roll < 0.35 then
                w:addPickup("ammo", e.x, e.y, fz, { amount = 12 })
            elseif roll < 0.50 then
                w:addPickup("health", e.x, e.y, fz, { amount = 25 })
            end
        end
    elseif e.kind == "drone" then
        if FX.explosion then FX.explosion(ex, ey, ez, 1.2, { flash = 0.35 }) end
        sfx("explosion_" .. math.random(0, 2), 0.5, 1.2)
    elseif e.kind == "husk" then
        if FX.sparks then FX.sparks(ex, ey, ez, 12, { 1.0, 0.55, 0.18 }, 3.2) end
        sfx("slime_" .. math.random(0, 1), 0.45, 0.55)
    elseif e.kind == "warden" then
        e.shieldUp = false
        e.coreOpen = false
        if FX.explosion then FX.explosion(ex, ey, ez, 3.2, { flash = 0.8 }) end
        if FX.ring then FX.ring(e.x, e.y, (e.floorZ or e.z) + 0.15, 6.0, { 1.0, 0.5, 0.2 }, 0.7, 5, "ground") end
        sfx("explosion_low_0", 0.9, 0.8)
        sfx("explosion_1", 0.6, 0.9)
        if w and w.boss == e then w.boss = nil end
        radio(g, "warden_death")
    end
    if g and g.onEnemyKilled then g:onEnemyKilled(e) end
end

-- ---------- public API ----------

function Enemies.spawn(world, game, kind, x, y, z, opts)
    if not world then return nil end
    opts = opts or {}
    kind = string.lower(tostring(kind or "sentinel"))
    local cfg = KIND[kind] or KIND.sentinel
    kind = KIND[kind] and kind or "sentinel"
    world.enemies = world.enemies or {}
    local p = playerOf(game)
    local e = {
        kind = kind,
        x = x or 0, y = y or 0, z = z or 0,
        floorZ = z or 0,
        vx = 0, vy = 0, vz = 0, kx = 0, ky = 0, kz = 0,
        r = cfg.r, h = cfg.h, stepHeight = 0.4,
        hp = opts.hp or cfg.hp, maxHp = opts.hp or cfg.hp,
        speed = cfg.speed, speedMul = opts.speedMul or opts.speedMult or 1,
        alive = true, deadHandled = false, deadT = 0,
        yaw = 0, tilt = 0, roll = 0, tiltTarget = 0, rollTarget = 0,
        hitFlash = 0, flashT = 0, age = 0, animPhase = rand(0, 6),
        seedPhase = rand(0, 6.28),
        strafeDir = (math.random() < 0.5) and -1 or 1, strafeT = rand(2, 4),
        firePhase = "idle", coolT = rand(0.9, 1.8), fireT = 0, burstT = 0, burstLeft = 0, teleDur = 0.3,
        attackT = 0, state = "chase", stateT = 0, groanT = rand(2.5, 5),
        tint = opts.tint or cfg.tint,
        name = cfg.label, boss = (kind == "warden"),
        removeDelay = cfg.removeDelay, deathTilt = cfg.deathTilt,
        worldRef = world, gameRef = game,
        arena = opts.arena,
        shieldUp = (kind == "warden"), coreOpen = false,
        phase = 1, shieldTimer = 0, shieldAbsorb = 0,
        slamCD = 2.0, slamPhase = "idle", slamT = 0,
        hoverHeight = rand(2.45, 2.75),
    }
    if kind == "drone" then
        e.z = (z or 0) + e.hoverHeight
    end
    if p then
        e.yaw = math.atan2(p.y - e.y, p.x - e.x)
        e.orbitA = math.atan2(e.y - p.y, e.x - p.x)
    else
        e.orbitA = rand(0, 6.28)
    end
    e.model = makeBodyModel(e, cfg)
    makeParts(e)
    syncModel(e)
    world.enemies[#world.enemies + 1] = e
    if kind == "warden" then
        world.boss = e
        radio(game, "warden_taunt")
    end
    return e
end

function Enemies.update(world, game, dt)
    if not world or not world.enemies then return end
    dt = dt or 0
    if dt <= 0 then return end
    local p = playerOf(game)
    local canAct = playerAlive(p)
    for i = #world.enemies, 1, -1 do
        local e = world.enemies[i]
        e.worldRef = world
        if game then e.gameRef = game end
        e.age = (e.age or 0) + dt
        e.hitFlash = math.max(0, (e.hitFlash or 0) - dt * 5)
        if not e.alive then
            e.deadT = (e.deadT or 0) + dt
            local prog = clamp(e.deadT / 0.55, 0, 1)
            if e.kind == "drone" then
                e.vz = (e.vz or 0) - 20 * dt
                e.z = e.z + e.vz * dt
                if e.z < (e.floorZ or 0) + 0.05 then e.z = (e.floorZ or 0) + 0.05; e.vz = 0 end
            else
                moveGround(e, world, dt, 0, 0, 8)
                e.tilt = prog * (e.deathTilt or 0)
                if e.kind == "warden" then
                    e.deathBoomT = (e.deathBoomT or 0.2) - dt
                    if e.deathBoomT <= 0 then
                        e.deathBoomT = rand(0.25, 0.45)
                        local bx = e.x + rand(-0.8, 0.8)
                        local by = e.y + rand(-0.8, 0.8)
                        local bz = e.z + rand(0.4, 2.2)
                        if FX.explosion then FX.explosion(bx, by, bz, 1.1, { flash = 0.25 }) end
                        sfx("explosion_" .. math.random(2, 4), 0.35, rand(0.9, 1.2))
                    end
                end
            end
            if e.deadT >= (e.removeDelay or 1.5) then
                if world.boss == e then world.boss = nil end
                table.remove(world.enemies, i)
            end
        else
            if p then faceTarget(e, p.x, p.y, (e.kind == "husk") and 8 or 5, dt) end
            if e.kind == "sentinel" then
                updateSentinel(e, world, game, dt, p, canAct)
            elseif e.kind == "drone" then
                updateDrone(e, world, game, dt, p, canAct)
            elseif e.kind == "husk" then
                updateHusk(e, world, game, dt, p, canAct)
            elseif e.kind == "warden" then
                updateWarden(e, world, game, dt, p, canAct)
                checkBossPhase(e)
            end
            local tt = e.tiltTarget or 0
            local rt = e.rollTarget or 0
            e.tilt = approach(e.tilt or 0, tt, 10, dt)
            e.roll = approach(e.roll or 0, rt, 10, dt)
        end
    end
    updateProjectiles(world, game, dt)
end

function Enemies.damage(e, amount, hx, hy, hz, opts)
    if not e or not e.alive then return 0, false end
    if amount == nil or amount ~= amount or amount <= 0 then return 0, false end
    opts = opts or {}
    if opts.game and not e.gameRef then e.gameRef = opts.game end
    local isCoreHit = (opts.isCore == true) or (opts.core == true)
    local dmg = amount
    if e.kind == "warden" then
        e.coreOpen = not e.shieldUp
        if isCoreHit and not e.shieldUp and opts.crit ~= true then
            dmg = dmg * 1.35
        end
        if e.shieldUp then
            dmg = dmg * 0.10
        end
    end
    local hpBefore = e.hp
    e.hp = math.max(0, e.hp - dmg)
    local dealt = hpBefore - e.hp
    e.hitFlash = math.min(1, (e.hitFlash or 0) + 0.55)
    if e.kind == "warden" and e.alive and e.shieldUp then
        e.shieldAbsorb = (e.shieldAbsorb or 0) + amount
        if e.shieldAbsorb >= 120 then dropShield(e, e.gameRef) end
    end
    if e.kind == "warden" and e.alive then checkBossPhase(e) end
    if e.hp <= 0 and e.alive then
        die(e, hx, hy, hz)
        return dealt, true
    end
    if e.kind == "husk" and hx ~= nil then
        if FX.sparks then FX.sparks(hx, hy or e.y, hz or (e.z + 1.0), 4, { 1.0, 0.55, 0.18 }, 2.4) end
    end
    return dealt, false
end

local function raySphereT(ox, oy, oz, dx, dy, dz, cx, cy, cz, r, maxDist)
    local lx, ly, lz = cx - ox, cy - oy, cz - oz
    local tc = lx * dx + ly * dy + lz * dz
    local d2 = lx * lx + ly * ly + lz * lz - tc * tc
    if d2 > r * r then return nil end
    local th = math.sqrt(math.max(0, r * r - d2))
    local t = tc - th
    if t < 0 then t = tc + th end
    if t < 0 or t > maxDist then return nil end
    return t
end

local function rayCylinderT(ox, oy, oz, dx, dy, dz, ex, ey, ez, r, h, maxDist)
    local best = nil
    local function consider(t)
        if t == nil or t < 0 or t > maxDist then return end
        local px, py, pz = ox + dx * t, oy + dy * t, oz + dz * t
        if pz < ez - 1e-4 or pz > ez + h + 1e-4 then return end
        local rr = (px - ex) * (px - ex) + (py - ey) * (py - ey)
        if rr > (r + 1e-3) * (r + 1e-3) then return end
        if not best or t < best then best = t end
    end
    local oxr, oyr = ox - ex, oy - ey
    local a = dx * dx + dy * dy
    if a > 1e-10 then
        local b = 2 * (oxr * dx + oyr * dy)
        local c = oxr * oxr + oyr * oyr - r * r
        local disc = b * b - 4 * a * c
        if disc >= 0 then
            local sq = math.sqrt(disc)
            consider((-b - sq) / (2 * a))
            consider((-b + sq) / (2 * a))
        end
    end
    if math.abs(dz) > 1e-9 then
        consider((ez - oz) / dz)
        consider((ez + h - oz) / dz)
    end
    if best == nil and oxr * oxr + oyr * oyr <= r * r and oz >= ez and oz <= ez + h then
        best = 0
    end
    return best
end

function Enemies.raycastHit(world, ox, oy, oz, dx, dy, dz, maxDist, opts)
    if not world or not world.enemies then return nil end
    opts = opts or {}
    maxDist = maxDist or 80
    local len = math.sqrt(dx * dx + dy * dy + dz * dz)
    if len < 1e-9 then return nil end
    dx, dy, dz = dx / len, dy / len, dz / len
    local inflate = opts.inflate or 0.04
    local bestE, bestT, bestCore = nil, nil, false
    for _, e in ipairs(world.enemies) do
        if e.alive and e ~= opts.exclude and not (type(opts.excludeList) == "table" and opts.excludeList[e]) then
            local r = (e.r or 0.4) + inflate
            if e.kind == "drone" then r = math.max(r, 0.48) end
            local t = rayCylinderT(ox, oy, oz, dx, dy, dz, e.x, e.y, e.z, r, e.h or 1.8, maxDist)
            local isCore = false
            if e.kind == "warden" then
                local ccx, ccy, ccz = coreCenterOf(e)
                local ct = raySphereT(ox, oy, oz, dx, dy, dz, ccx, ccy, ccz, 0.45, maxDist)
                if ct then
                    local hx2, hy2 = ox + dx * ct, oy + dy * ct
                    local fx, fy = math.cos(e.yaw or 0), math.sin(e.yaw or 0)
                    local frontProj = (hx2 - e.x) * fx + (hy2 - e.y) * fy
                    if frontProj > 0.10 and (not t or ct < t + 0.5) then
                        t = ct
                        isCore = true
                    end
                end
            end
            if t and (not bestT or t < bestT) then
                bestE, bestT, bestCore = e, t, isCore
            end
        end
    end
    if not bestE then return nil end
    return bestE, bestT, ox + dx * bestT, oy + dy * bestT, oz + dz * bestT, bestCore
end

function Enemies.countAlive(world)
    if not world or not world.enemies then return 0 end
    local n = 0
    for _, e in ipairs(world.enemies) do if e.alive then n = n + 1 end end
    return n
end

function Enemies.getBoss(world)
    if not world or not world.enemies then return nil end
    for _, e in ipairs(world.enemies) do
        if e.kind == "warden" and e.alive then return e end
    end
    return nil
end

function Enemies.reset(world)
    if world then
        if world.enemies then
            for i = #world.enemies, 1, -1 do world.enemies[i] = nil end
        else
            world.enemies = {}
        end
        world.boss = nil
    end
    for i = #projectiles, 1, -1 do projectiles[i] = nil end
end

function Enemies.applyImpulse(e, ix, iy, iz)
    if not e or not e.alive then return e end
    local mult = 1.0
    if e.kind == "warden" then mult = 0.22
    elseif e.kind == "sentinel" then mult = 0.7 end
    e.kx = (e.kx or 0) + (ix or 0) * mult
    e.ky = (e.ky or 0) + (iy or 0) * mult
    e.kz = (e.kz or 0) + (iz or 0) * mult
    if e.kind == "drone" then
        e.vx = (e.vx or 0) + (ix or 0) * mult * 0.4
        e.vy = (e.vy or 0) + (iy or 0) * mult * 0.4
    end
    return e
end

-- ---------- drawing ----------

local function drawGlowImgAt(sx, sy, size, r, g, b, a)
    local lg = love.graphics
    if _glowImg == nil then
        _glowImg = false
        if A.ui then
            local ok, img = pcall(A.ui, "glow.png")
            if ok and img then _glowImg = img end
        end
    end
    lg.setColor(r, g, b, math.min(1, a or 1))
    if _glowImg then
        local w = _glowImg:getWidth()
        local h = _glowImg:getHeight()
        lg.draw(_glowImg, sx - size, sy - size, 0, (size * 2) / w, (size * 2) / h)
    else
        lg.circle("fill", sx, sy, math.max(1, size * 0.55))
    end
end

function Enemies.draw(world, game, cam)
    if not world or not world.enemies then return end
    local lg = love.graphics
    local time = (world.time or 0)
    for _, e in ipairs(world.enemies) do
        syncModel(e)
        e.coreOpen = (e.kind == "warden") and (not e.shieldUp and e.alive) or e.coreOpen
        if e.model then
            local tint = { e.tint[1], e.tint[2], e.tint[3], e.tint[4] or 1 }
            local fl = clamp(e.hitFlash or 0, 0, (e.alive and 1 or 0.4))
            if e.kind == "warden" and e.alive then e.coreOpen = not e.shieldUp end
            if fl > 0 then
                tint[1] = tint[1] + (1.4 - tint[1]) * fl
                tint[2] = tint[2] + (0.9 - tint[2]) * fl
                tint[3] = tint[3] + (0.7 - tint[3]) * fl
            end
            if not e.alive and e.kind == "husk" then
                local f = clamp(1 - (e.deadT or 0) / (e.removeDelay or 1.8), 0.15, 1)
                tint[1] = tint[1] * f; tint[2] = tint[2] * f; tint[3] = tint[3] * f
            end
            if Gfx.drawLit then
                Gfx.drawLit(e.model, { tint = tint, emissive = fl * 0.55 })
            end
        end
        if e.kind == "warden" and e.alive then
            local fx, fy = math.cos(e.yaw or 0), math.sin(e.yaw or 0)
            local rx, ry = U.rightFromYaw(e.yaw or 0)
            local rz = (e.yaw or 0) + FACE_OFFSET
            local plateTint = { 0.55, 0.5, 0.6, 1 }
            if e.armorL then setPart(e.armorL, e.x + rx * 0.95, e.y + ry * 0.95, e.z + 2.18, 0, 0, rz, 1, 1, 1); if Gfx.drawLit then Gfx.drawLit(e.armorL, { tint = plateTint, emissive = 0.03 }) end end
            if e.armorR then setPart(e.armorR, e.x - rx * 0.95, e.y - ry * 0.95, e.z + 2.18, 0, 0, rz, 1, 1, 1); if Gfx.drawLit then Gfx.drawLit(e.armorR, { tint = plateTint, emissive = 0.03 }) end end
            if e.armorC then setPart(e.armorC, e.x + fx * 0.58, e.y + fy * 0.58, e.z + 1.98, 0, 0, rz, 1, 1, 1); if Gfx.drawLit then Gfx.drawLit(e.armorC, { tint = { 0.5, 0.38, 0.42, 1 }, emissive = 0.04 }) end end
        end
    end

    if not cam or not cam.project then return end
    local sw, sh = Gfx.SW or 960, Gfx.SH or 540
    local fov = cam.appliedFov or cam.fov or 72
    local ppm = (sh * 0.5) / math.tan(math.rad(fov) * 0.5)

    lg.push()
    lg.setDepthMode("always", false)
    lg.setBlendMode("add")
    for _, e in ipairs(world.enemies) do
        if e.alive then
            local fx, fy = math.cos(e.yaw or 0), math.sin(e.yaw or 0)
            local rz = (e.yaw or 0) + FACE_OFFSET
            local tele = (e.firePhase == "tele")
            local pulse = tele and (1.7 + math.sin(time * 34 + (e.seedPhase or 0)) * 0.35) or 1.0
            if (e.flashT or 0) > 0 then pulse = pulse + 1.1 end
            if e.kind == "sentinel" and e.glowModel then
                setPart(e.glowModel, e.x + fx * 0.74, e.y + fy * 0.74, e.z + (e.h or 1.85) * 0.68, 0, 0, rz, pulse, pulse, pulse)
                if Gfx.drawUnlit then Gfx.drawUnlit(e.glowModel, { tint = { 1, 0.5, 0.18, 1 }, glow = tele and 2.0 or 0.9, useFog = false }) end
            elseif e.kind == "drone" and e.glowModel then
                setPart(e.glowModel, e.x + fx * 0.26, e.y + fy * 0.26, e.z + 0.48, e.tilt or 0, e.roll or 0, rz, pulse, pulse, pulse)
                if Gfx.drawUnlit then Gfx.drawUnlit(e.glowModel, { tint = { 1, 0.4, 0.95, 1 }, glow = tele and 2.0 or 1.0, useFog = false }) end
            elseif e.kind == "husk" and e.glowModel then
                setPart(e.glowModel, e.x + fx * 0.44, e.y + fy * 0.44, e.z + (e.h or 1.75) * 0.88, e.tilt or 0, 0, rz, 1, 1, 1)
                if Gfx.drawUnlit then Gfx.drawUnlit(e.glowModel, { tint = { 1, 0.55, 0.15, 1 }, glow = 0.8, useFog = false }) end
            elseif e.kind == "warden" then
                if e.shieldVisual and e.shieldUp then
                    setPart(e.shieldVisual, e.x, e.y, e.z, 0, 0, (e.age or 0) * 0.4, 1, 1, 1)
                    if Gfx.drawUnlit then Gfx.drawUnlit(e.shieldVisual, { tint = { 0.35, 0.85, 1.0, 0.35 }, glow = 0.7, useFog = false }) end
                end
                if e.coreModel then
                    local ccx, ccy, ccz = coreCenterOf(e)
                    local open = not e.shieldUp
                    local cs = open and (1.25 + math.sin((e.age or 0) * 7) * 0.22) or 0.55
                    setPart(e.coreModel, ccx, ccy, ccz, 0, 0, rz + (open and (e.age or 0) * 1.5 or 0), cs, cs, cs)
                    if Gfx.drawUnlit then
                        if open then
                            Gfx.drawUnlit(e.coreModel, { tint = { 0.5, 1.0, 1.0, 1 }, glow = 2.2, useFog = false })
                        else
                            Gfx.drawUnlit(e.coreModel, { tint = { 1.0, 0.28, 0.2, 1 }, glow = 0.7, useFog = false })
                        end
                    end
                end
            end
        end
    end
    for _, pr in ipairs(projectiles) do
        local sx, sy, depth = cam:project(pr.x, pr.y, pr.z, sw, sh)
        if sx and depth and depth > 0.1 then
            local psx, psy = cam:project(pr.px or pr.x, pr.py or pr.y, pr.pz or pr.z, sw, sh)
            if psx and psy then
                lg.setColor(pr.color[1], pr.color[2], pr.color[3], 0.55)
                lg.setLineWidth(2)
                lg.line(psx, psy, sx, sy)
                lg.setLineWidth(1)
            end
            local size = clamp((pr.size or 0.25) * ppm / depth, 3, 44)
            drawGlowImgAt(sx, sy, size, pr.color[1], pr.color[2], pr.color[3], 0.95)
            drawGlowImgAt(sx, sy, size * 0.38, 1, 1, 1, 0.9)
        end
    end
    for _, e in ipairs(world.enemies) do
        if e.alive then
            if e.firePhase == "tele" and (e.kind == "sentinel" or e.kind == "drone" or e.kind == "warden") then
                local mx, my, mz = muzzleOf(e)
                local sx, sy, depth = cam:project(mx, my, mz, sw, sh)
                if sx and depth and depth > 0.1 then
                    local prog = 1 - clamp((e.fireT or 0) / math.max(0.01, e.teleDur or 0.3), 0, 1)
                    local cfg = SHOT_CFG[e.kind]
                    local col = cfg and cfg.color or { 1, 0.5, 0.2 }
                    local size = clamp((0.22 + prog * 0.4) * ppm / depth, 3, 40)
                    drawGlowImgAt(sx, sy, size, col[1], col[2], col[3], 0.5 + prog * 0.5)
                end
            end
            if e.kind == "warden" and not e.shieldUp then
                local ccx, ccy, ccz = coreCenterOf(e)
                local sx, sy, depth = cam:project(ccx, ccy, ccz, sw, sh)
                if sx and depth and depth > 0.1 then
                    local size = clamp(0.55 * ppm / depth, 4, 60)
                    local a = 0.45 + 0.25 * math.sin(time * 8)
                    drawGlowImgAt(sx, sy, size, 0.5, 1.0, 1.0, a)
                end
            end
        end
    end
    lg.setBlendMode("alpha")

    for _, e in ipairs(world.enemies) do
        if e.alive and e.hp ~= nil and e.maxHp ~= nil and e.hp < e.maxHp then
            if e.kind == "warden" then
                local sx, sy, depth = cam:project(e.x, e.y, e.z + (e.h or 2.7) + 0.45, sw, sh)
                if sx and depth and depth < 70 then
                    local w = clamp(2.3 * ppm / depth, 60, 190)
                    local hgt = 7
                    local x0, y0 = sx - w * 0.5, sy - hgt * 0.5
                    local frac = clamp(e.hp / math.max(1, e.maxHp), 0, 1)
                    if not e.shieldUp then
                        lg.setColor(0.5, 1.0, 1.0, 0.55 + 0.35 * math.sin(time * 8))
                        lg.rectangle("line", x0 - 2, y0 - 2, w + 4, hgt + 4)
                    end
                    if e.shieldUp then
                        local sf = clamp(1 - (e.shieldAbsorb or 0) / 120, 0, 1)
                        lg.setColor(0.35, 0.85, 1.0, 0.85)
                        lg.rectangle("fill", x0, y0 - 6, w * sf, 3)
                    end
                    lg.setColor(0, 0, 0, 0.6)
                    lg.rectangle("fill", x0, y0, w, hgt)
                    lg.setColor(1.0 - frac * 0.55, 0.18, 0.14, 0.95)
                    lg.rectangle("fill", x0, y0, w * frac, hgt)
                    lg.setColor(1, 1, 1, 0.35)
                    lg.rectangle("line", x0, y0, w, hgt)
                end
            else
                local sx, sy, depth = cam:project(e.x, e.y, e.z + (e.h or 1.8) + 0.35, sw, sh)
                if sx and depth and depth < 45 then
                    local w = clamp((e.kind == "drone" and 0.75 or 0.95) * ppm / depth, 16, 110)
                    local hgt = clamp(w * 0.09, 3, 7)
                    local x0, y0 = sx - w * 0.5, sy - hgt * 0.5
                    local frac = clamp(e.hp / math.max(1, e.maxHp), 0, 1)
                    lg.setColor(0, 0, 0, 0.55)
                    lg.rectangle("fill", x0, y0, w, hgt)
                    lg.setColor(1.0 - frac * 0.65, 0.22 + frac * 0.5, 0.18, 0.95)
                    lg.rectangle("fill", x0, y0, w * frac, hgt)
                end
            end
        end
    end
    lg.setColor(1, 1, 1, 1)
    lg.setLineWidth(1)
    lg.pop()
    lg.setBlendMode("alpha")
    lg.setDepthMode("lequal", true)
    lg.setColor(1, 1, 1, 1)
end

return Enemies
