-- Cinderline 17: dynamic physics props (Vector Clamp targets, explosives).
local U = require("src.util")
local M = require("src.meshgen")
local Physics = require("src.physics")
local A = require("src.assets")
local Gfx = require("src.gfx")
local FX = require("src.fx")
local Audio = require("src.audio")

local Props = {}

local KINDS = {
    canister = { r = 0.28, h = 0.72, mass = 1.0, hp = 30, explosive = true, explosionRadius = 6.5, explosionDamage = 140, marked = true },
    barrel = { r = 0.32, h = 0.90, mass = 1.3, hp = 55, explosive = true, explosionRadius = 5.5, explosionDamage = 115, marked = true },
    crate = { r = 0.34, h = 0.65, mass = 1.2, hp = 45, explosive = false, marked = true },
    bottle = { r = 0.14, h = 0.30, mass = 0.3, hp = 12, explosive = false, marked = true },
}

local vertCache = {}
local function kindVerts(kind)
    local v = vertCache[kind]
    if v then return v end
    v = {}
    if kind == "canister" then
        M.pushCylinder(v, 0, 0, 0, 0.72, 0.28, 0.28, { segments = 14, color = { 0.92, 0.42, 0.10, 1 } })
        M.pushCylinder(v, 0, 0, 0.30, 0.42, 0.295, 0.295, { segments = 14, color = { 0.16, 0.15, 0.14, 1 } })
        M.pushCylinder(v, 0, 0, 0.52, 0.60, 0.295, 0.295, { segments = 14, color = { 1.0, 0.75, 0.20, 1 } })
        M.pushCylinder(v, 0, 0, 0.64, 0.72, 0.12, 0.12, { segments = 10, color = { 0.25, 0.24, 0.23, 1 } })
    elseif kind == "barrel" then
        M.pushCylinder(v, 0, 0, 0, 0.90, 0.32, 0.32, { segments = 14, color = { 0.58, 0.20, 0.15, 1 } })
        M.pushCylinder(v, 0, 0, 0.28, 0.38, 0.335, 0.335, { segments = 14, color = { 0.20, 0.18, 0.17, 1 } })
        M.pushCylinder(v, 0, 0, 0.58, 0.68, 0.335, 0.335, { segments = 14, color = { 0.20, 0.18, 0.17, 1 } })
        M.pushCylinder(v, 0, 0, 0.84, 0.90, 0.20, 0.20, { segments = 12, color = { 1.0, 0.62, 0.18, 1 } })
    elseif kind == "crate" then
        local wood = { 0.55, 0.42, 0.26, 1 }
        local dark = { 0.38, 0.28, 0.17, 1 }
        M.pushBox(v, { minx = -0.34, miny = -0.34, minz = 0, maxx = 0.34, maxy = 0.34, maxz = 0.65 }, { color = wood, tile = 1 })
        for _, sx in ipairs({ -1, 1 }) do
            for _, sy in ipairs({ -1, 1 }) do
                M.pushBox(v, { minx = sx * 0.34 - 0.035, miny = sy * 0.34 - 0.035, minz = 0, maxx = sx * 0.34 + 0.035, maxy = sy * 0.34 + 0.035, maxz = 0.65 }, { color = dark, tile = 1 })
            end
        end
        M.pushBox(v, { minx = -0.34, miny = -0.05, minz = 0.65, maxx = 0.34, maxy = 0.05, maxz = 0.70 }, { color = dark, tile = 1 })
        M.pushBox(v, { minx = -0.05, miny = -0.34, minz = 0.65, maxx = 0.05, maxy = 0.34, maxz = 0.70 }, { color = dark, tile = 1 })
    else
        M.pushCylinder(v, 0, 0, 0, 0.30, 0.14, 0.14, { segments = 12, color = { 0.20, 0.55, 0.55, 1 } })
        M.pushCylinder(v, 0, 0, 0.24, 0.34, 0.07, 0.07, { segments = 10, color = { 0.30, 0.65, 0.65, 1 } })
        M.pushCylinder(v, 0, 0, 0.34, 0.40, 0.075, 0.075, { segments = 10, color = { 0.85, 0.80, 0.55, 1 } })
    end
    vertCache[kind] = v
    return v
end

local function getEnemies()
    local ok, m = pcall(require, "src.enemies")
    if ok and type(m) == "table" then return m end
    return nil
end

local function centerOf(p)
    return p.x, p.y, p.z + (p.h or 0.5) * 0.5
end
Props.centerOf = centerOf

local function updateTransform(p)
    if not p.model then return end
    local m = p.model
    m:setTranslation(p.x, p.y, p.z)
    m:setRotation(p.rx or 0, p.ry or 0, p.yaw or 0)
end
Props.updateTransform = updateTransform

function Props.spawn(world, kind, x, y, z, opts)
    opts = opts or {}
    local def = KINDS[kind] or KINDS.crate
    local prop = {
        kind = kind, x = x or 0, y = y or 0, z = z or 0,
        vx = opts.vx or 0, vy = opts.vy or 0, vz = opts.vz or 0,
        r = opts.r or def.r, h = opts.h or def.h, mass = opts.mass or def.mass,
        hp = opts.hp or def.hp, maxHp = def.hp,
        alive = true, held = false, thrown = false, sleeping = false,
        explosive = def.explosive, explosionRadius = def.explosionRadius or 0,
        explosionDamage = def.explosionDamage or 0, marked = def.marked,
        yaw = opts.yaw or math.random() * 6.283, rx = 0, ry = 0,
        spin = 0, wobble = 0, animT = math.random() * 10,
        fuse = nil, exploded = false, broken = false, impactCd = 0, sfxCd = 0,
        tint = opts.tint or { 1, 1, 1, 1 }, model = nil, stuckT = 0, stepHeight = 0.30,
    }
    local ok, model = pcall(function()
        return A.modelFromVerts(kindVerts(prop.kind), A.white())
    end)
    if ok then prop.model = model end
    updateTransform(prop)
    if world then
        if not world.props then world.props = {} end
        local seen = false
        for i = 1, #world.props do if world.props[i] == prop then seen = true break end end
        if not seen then world.props[#world.props + 1] = prop end
    end
    return prop
end

function Props.explode(prop, game)
    if not prop or not prop.alive or prop.exploded then return end
    prop.exploded = true
    prop.alive = false
    prop.held = false
    local cx, cy, cz = centerOf(prop)
    local radius = prop.explosionRadius or 5.5
    local dmgMax = prop.explosionDamage or 120
    FX.explosion(cx, cy, cz, math.max(1.6, radius * 0.42), { flash = 1 })
    Audio.sfx("explosion_" .. math.random(0, 4), 0.9, 0.9 + math.random() * 0.1)
    if radius >= 6 then Audio.sfx("explosion_low_" .. math.random(0, 1), 0.7, 0.9) end
    local world = game and game.world
    local Enemies = getEnemies()
    if Enemies and Enemies.damage and world and world.enemies then
        local list = {}
        for i = 1, #world.enemies do list[i] = world.enemies[i] end
        for i = 1, #list do
            local e = list[i]
            if e and e.alive ~= false then
                local ex, ey, ez = e.x or 0, e.y or 0, (e.z or 0) + (e.h or 1.8) * 0.5
                local d = U.dist3(cx, cy, cz, ex, ey, ez)
                if d < radius then
                    local f = math.max(0.15, 1 - d / radius)
                    if world.physics and not world.physics:hasLOS(cx, cy, cz, ex, ey, ez) then f = f * 0.35 end
                    local nx, ny, nz = U.norm(ex - cx, ey - cy, ez - cz)
                    local dealt = Enemies.damage(e, dmgMax * f, ex, ey, ez, { weapon = "explosion", crit = false, nx = nx, ny = ny, nz = nz })
                    if Enemies.applyImpulse and dealt then
                        local imp = 20 * f
                        pcall(Enemies.applyImpulse, e, nx * imp, ny * imp, nz * imp + 4 * f)
                    end
                end
            end
        end
    end
    if game and game.player and game.player.alive ~= false then
        local pl = game.player
        local px, py, pz = pl.x or 0, pl.y or 0, (pl.z or 0) + 0.9
        local d = U.dist3(cx, cy, cz, px, py, pz)
        if d < radius then
            local f = math.max(0, 1 - d / radius)
            local losF = 1
            if world and world.physics and not world.physics:hasLOS(cx, cy, cz, px, py, pz) then losF = 0.35 end
            local dmg = (8 + 42 * f) * losF
            if dmg >= 3 then
                if game.damagePlayer then game:damagePlayer(dmg, cx, cy, cz) end
            end
        end
    end
    if game and game.player and game.player.holding == prop then game.player.holding = nil end
    if world and world.props then
        local snapshot = {}
        for i = 1, #world.props do snapshot[i] = world.props[i] end
        for i = 1, #snapshot do
            local o = snapshot[i]
            if o and o ~= prop and o.alive then
                local ox, oy, oz = centerOf(o)
                local d = U.dist3(cx, cy, cz, ox, oy, oz)
                if o.explosive and d < radius * 1.05 then
                    local nf = 0.12 + math.random() * 0.13
                    if not o.fuse or o.fuse > nf then o.fuse = nf end
                    o.held = false
                    if game and game.player and game.player.holding == o then game.player.holding = nil end
                elseif (not o.explosive) and d < radius * 0.7 then
                    Props.damage(o, 90 * math.max(0.2, 1 - d / radius), game, nil)
                end
            end
        end
    end
    if game and game.onPropExploded then
        game:onPropExploded(prop, { x = cx, y = cy, z = cz, px = prop.x, py = prop.y, pz = prop.z, radius = radius, kind = prop.kind })
    end
end

function Props.damage(prop, amount, game, dir)
    if not prop or not prop.alive or not amount or amount <= 0 then return 0 end
    prop.hp = prop.hp - amount
    prop.sleeping = false
    if dir then
        local dx, dy, dz
        if type(dir) == "table" then
            dx = dir.x or dir[1] or 0; dy = dir.y or dir[2] or 0; dz = dir.z or dir[3] or 0
        end
        if dx or dy or dz then
            local s = amount * 0.05 / math.max(0.2, prop.mass or 1)
            prop.vx = (prop.vx or 0) + dx * s
            prop.vy = (prop.vy or 0) + dy * s
            prop.vz = (prop.vz or 0) + dz * s * 0.6
        end
    end
    if prop.hp <= 0 then
        if prop.explosive then
            Props.explode(prop, game)
        else
            prop.alive = false
            prop.broken = true
            prop.held = false
            local cx, cy, cz = centerOf(prop)
            FX.sparks(cx, cy, cz, 10, { 0.65, 0.5, 0.32 }, 2.2, { life = 0.5 })
            Audio.sfx("impact_plank_" .. math.random(0, 2), 0.55, 0.85)
            if game and game.player and game.player.holding == prop then game.player.holding = nil end
        end
    end
    return amount
end

local function physicsStep(world, game, prop, dt)
    local phys = world and world.physics
    if not phys then return end
    local pvx, pvy, pvz = prop.vx or 0, prop.vy or 0, prop.vz or 0
    local speed = math.sqrt(pvx * pvx + pvy * pvy + pvz * pvz)
    Physics.moveBody(phys, prop, pvx * dt, pvy * dt, pvz * dt, dt)
    local hitX, hitY, hitZ = prop.hitX, prop.hitY, prop.hitZ
    local collided = hitX or hitY or hitZ
    if hitZ and pvz < 0 then
        if pvz < -2.0 then
            prop.vz = -pvz * 0.25
            prop.vx = (prop.vx or 0) * 0.72
            prop.vy = (prop.vy or 0) * 0.72
            prop.wobble = math.min(1, math.abs(pvz) * 0.09)
            prop.thrown = false
            if math.abs(pvz) > 3.2 and prop.sfxCd <= 0 then
                prop.sfxCd = 0.18
                local n = prop.kind == "bottle" and "impact_glass_" or (prop.kind == "crate" and "impact_plank_" or "impact_plate_")
                local mx = prop.kind == "bottle" and 1 or 2
                Audio.sfx(n .. math.random(0, mx), 0.35, 0.9)
            end
        else
            prop.vz = 0
        end
    elseif hitZ and pvz > 0 then
        prop.vz = 0
    end
    if hitX then
        if math.abs(pvx) > 2.5 then prop.vx = -pvx * 0.30; prop.wobble = math.min(1, math.abs(pvx) * 0.05)
        else prop.vx = 0 end
    end
    if hitY then
        if math.abs(pvy) > 2.5 then prop.vy = -pvy * 0.30; prop.wobble = math.min(1, math.abs(pvy) * 0.05)
        else prop.vy = 0 end
    end
    if collided and speed > 9 and prop.impactCd <= 0 then
        prop.impactCd = 0.30
        local dmg = math.min(260, (speed - 8) * 12)
        Props.damage(prop, dmg, game, nil)
        if not prop.alive then return end
    end
    if prop.onGround then
        local fr = math.max(0, 1 - 7 * dt)
        if not hitZ or (prop.vz or 0) <= 0 then
            prop.vx = (prop.vx or 0) * fr
            prop.vy = (prop.vy or 0) * fr
        end
        local hs = math.sqrt((prop.vx or 0) ^ 2 + (prop.vy or 0) ^ 2)
        if hs < 0.18 and math.abs(prop.vz or 0) < 0.6 then
            prop.vx, prop.vy, prop.vz = 0, 0, 0
            prop.sleeping = true
            prop.thrown = false
        end
    end
end

function Props.update(world, game, dt)
    if not world or not world.props then return end
    local list = world.props
    local seen = {}
    for i = 1, #list do
        local prop = list[i]
        if prop and not seen[prop] then
            seen[prop] = true
            if prop.alive then
                prop.animT = (prop.animT or 0) + dt
                prop.impactCd = math.max(0, (prop.impactCd or 0) - dt)
                prop.sfxCd = math.max(0, (prop.sfxCd or 0) - dt)
                if prop.fuse then
                    prop.fuse = prop.fuse - dt
                    if prop.fuse <= 0 then
                        Props.explode(prop, game)
                    end
                end
                if prop.alive then
                    local sp2 = (prop.vx or 0) ^ 2 + (prop.vy or 0) ^ 2 + (prop.vz or 0) ^ 2
                    if not prop.onGround and sp2 > 4 and not prop.held then
                        prop.rx = (prop.rx or 0) + dt * 3.2
                        prop.yaw = (prop.yaw or 0) + dt * 1.7
                    elseif prop.onGround and sp2 < 1 then
                        local k = math.min(1, dt * 5)
                        prop.rx = U.angleLerp(prop.rx or 0, math.floor((prop.rx or 0) / 6.283 + 0.5) * 6.283, k)
                        prop.ry = U.angleLerp(prop.ry or 0, 0, k)
                    end
                    if prop.held then
                        prop.yaw = (prop.yaw or 0) + dt * 1.1
                        prop.rx = (prop.rx or 0) * math.max(0, 1 - dt * 6)
                        prop.ry = (prop.ry or 0) * math.max(0, 1 - dt * 6)
                    elseif not prop.sleeping then
                        prop.vz = (prop.vz or 0) - 20 * dt
                        if prop.vz < -38 then prop.vz = -38 end
                        local drag = math.max(0, 1 - 0.10 * dt)
                        prop.vx = (prop.vx or 0) * drag
                        prop.vy = (prop.vy or 0) * drag
                        physicsStep(world, game, prop, dt)
                    end
                    if prop.alive and prop.z < -25 then
                        prop.alive = false
                    end
                    prop.wobble = math.max(0, (prop.wobble or 0) - dt * 2.2)
                    updateTransform(prop)
                end
            end
        end
    end
end

function Props.draw(world, game, cam)
    if not world or not world.props or not cam then return end
    local player = game and game.player
    local aimed = nil
    if player and player.alive ~= false then
        local fx, fy, fz = U.forwardFromAngles(player.yaw or 0, player.pitch or 0)
        local ex, ey, ez = player.x or 0, player.y or 0, (player.z or 0) + (player.eyeHeightCur or player.eyeHeight or 1.62)
        local bestDot = 0.996
        for i = 1, #world.props do
            local p = world.props[i]
            if p and p.alive and p.marked then
                local cx, cy, cz = centerOf(p)
                local dx, dy, dz = cx - ex, cy - ey, cz - ez
                local d = math.sqrt(dx * dx + dy * dy + dz * dz)
                if d > 0.5 and d < 18 then
                    local dot = (dx * fx + dy * fy + dz * fz) / d
                    if dot > bestDot then
                        local blocked = false
                        if world.physics then
                            local hit = world.physics:raycast(ex, ey, ez, dx, dy, dz, d - 0.35)
                            if hit then blocked = true end
                        end
                        if not blocked then aimed = p; bestDot = dot end
                    end
                end
            end
        end
    end
    local seen = {}
    for i = 1, #world.props do
        local p = world.props[i]
        if p and p.alive and p.model and not seen[p] then
            seen[p] = true
            updateTransform(p)
            Gfx.drawLit(p.model, { tint = p.tint or { 1, 1, 1, 1 }, emissive = p.explosive and 0.03 or 0 })
        end
    end
    local target = (player and player.holding and player.holding.alive) and player.holding or aimed
    if target and cam.project then
        local cx, cy, cz = centerOf(target)
        local sx, sy, depth = cam:project(cx, cy, cz, Gfx.SW, Gfx.SH)
        if sx and depth and depth > 0.2 then
            local tanHalf = math.tan(math.rad(cam.appliedFov or 72) * 0.5)
            local ppm = (Gfx.SH * 0.5) / math.max(0.05, tanHalf)
            local rad = U.clamp((target.r or 0.3) * 1.55 * ppm / depth, 7, 130)
            local t = world.time or 0
            local pulse = 0.75 + 0.25 * math.sin(t * 9)
            local held = player and player.holding == target
            love.graphics.setDepthMode("always", false)
            love.graphics.setBlendMode("add")
            love.graphics.setColor(0.35, 0.95, 1.0, (held and 0.95 or 0.65) * pulse)
            love.graphics.setLineWidth(held and 3 or 2)
            love.graphics.circle("line", sx, sy, rad, 28)
            love.graphics.setColor(0.9, 1.0, 1.0, 0.8 * pulse)
            love.graphics.setLineWidth(1.4)
            love.graphics.circle("line", sx, sy, rad * 0.72, 24)
            love.graphics.setLineWidth(1)
            love.graphics.setBlendMode("alpha")
            love.graphics.setColor(1, 1, 1, 1)
            love.graphics.setDepthMode("lequal", true)
        end
    end
end

return Props;