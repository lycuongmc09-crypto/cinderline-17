-- Cinderline 17: Vector Clamp tether (hold RMB to latch/pull, release to launch).
local U = require("src.util")
local Physics = require("src.physics")
local FX = require("src.fx")
local Audio = require("src.audio")

local Tether = {}

local function eyePos(player, game)
    local cam = game and game.cam
    if cam and cam.x and cam.y and cam.z then return cam.x, cam.y, cam.z end
    return player.x or 0, player.y or 0, (player.z or 0) + (player.eyeHeightCur or player.eyeHeight or 1.62)
end

local function aimDirs(player, game)
    local cam = game and game.cam
    if cam and cam.forward then
        local fx, fy, fz = cam:forward()
        local rx, ry = cam:right()
        local ux, uy, uz = cam:up()
        return fx, fy, fz, rx, ry, 0, ux, uy, uz
    end
    local yaw, pitch = player.yaw or 0, player.pitch or 0
    local fx, fy, fz = U.forwardFromAngles(yaw, pitch)
    local rx, ry = U.rightFromYaw(yaw)
    local ux, uy, uz = U.upFromAngles(yaw, pitch)
    return fx, fy, fz, rx, ry, 0, ux, uy, uz
end

local function propCenter(p)
    return p.x or 0, p.y or 0, (p.z or 0) + (p.h or 0.5) * 0.5
end

function Tether.raycastProps(world, ox, oy, oz, dx, dy, dz, maxDist, opts)
    if not world or not world.props then return nil end
    opts = opts or {}
    maxDist = maxDist or 80
    local l = math.sqrt(dx * dx + dy * dy + dz * dz)
    if l < 1e-9 then return nil end
    dx, dy, dz = dx / l, dy / l, dz / l
    local best, bestT = nil, maxDist
    local seen = {}
    for i = 1, #world.props do
        local p = world.props[i]
        if p and p.alive and p ~= opts.exclude and not seen[p] then
            seen[p] = true
            local cx, cy, cz = propCenter(p)
            local R = math.max((p.r or 0.3) * 1.18, (p.h or 0.6) * 0.44)
            local ocx, ocy, ocz = cx - ox, cy - oy, cz - oz
            local tca = ocx * dx + ocy * dy + ocz * dz
            if tca > -R then
                local d2 = ocx * ocx + ocy * ocy + ocz * ocz - tca * tca
                if d2 < R * R then
                    local thc = math.sqrt(R * R - d2)
                    local t = tca - thc
                    if t < 0 then t = tca + thc end
                    if t >= 0 and t < bestT then
                        best, bestT = p, t
                    end
                end
            end
        end
    end
    if not best then return nil end
    return best, bestT, ox + dx * bestT, oy + dy * bestT, oz + dz * bestT
end

function Tether.drop(player)
    if not player then return end
    local p = player.holding
    if p then
        p.held = false
        p.fuse = nil
    end
    player.holding = nil
    player._heldT = 0
end

local function coneFallback(world, ex, ey, ez, fx, fy, fz)
    local best, bestD = nil, 16
    local seen = {}
    for i = 1, #world.props do
        local p = world.props[i]
        if p and p.alive and not seen[p] then
            seen[p] = true
            local cx, cy, cz = propCenter(p)
            local dx, dy, dz = cx - ex, cy - ey, cz - ez
            local d = math.sqrt(dx * dx + dy * dy + dz * dz)
            if d > 0.4 and d < bestD then
                local dot = (dx * fx + dy * fy + dz * fz) / d
                if dot > 0.995 then
                    best, bestD = p, d
                end
            end
        end
    end
    if best and world.physics then
        local cx, cy, cz = propCenter(best)
        local hit = world.physics:raycast(ex, ey, ez, cx - ex, cy - ey, cz - ez, bestD - 0.45)
        if hit then return nil end
    end
    return best
end

local function latch(player, game)
    local world = game and game.world
    if not world then return false end
    local ex, ey, ez = eyePos(player, game)
    local fx, fy, fz = aimDirs(player, game)
    local prop, dist = Tether.raycastProps(world, ex, ey, ez, fx, fy, fz, 18, nil)
    if prop and world.physics then
        local hit = world.physics:raycast(ex, ey, ez, fx, fy, fz, dist)
        if hit and hit.dist < dist - 0.30 then prop = nil end
    end
    if not prop then
        prop = coneFallback(world, ex, ey, ez, fx, fy, fz)
    end
    if not prop then return false end
    prop.held = true
    prop.thrown = false
    prop.sleeping = false
    prop.fuse = nil
    prop.stuckT = 0
    player.holding = prop
    player._heldT = 0
    player._sparkT = 0
    local cx, cy, cz = propCenter(prop)
    FX.sparks(cx, cy, cz, 8, { 0.35, 0.95, 1.0 }, 2.0, { life = 0.35, size = 0.04 })
    Audio.sfx("dig_phase_" .. math.random(1, 3), 0.55, 1.0)
    Audio.sfx("dig_zap_" .. math.random(1, 2), 0.4, 1.05)
    return true
end

local function launch(player, game, prop)
    local fx, fy, fz, rx, ry, rz, ux, uy, uz = aimDirs(player, game)
    prop.held = false
    prop.thrown = true
    prop.sleeping = false
    prop.fuse = nil
    prop.impactCd = 0
    prop.stuckT = 0
    prop.vx = fx * 27 + (player.vx or 0) * 0.5
    prop.vy = fy * 27 + (player.vy or 0) * 0.5
    prop.vz = fz * 27 + (player.vz or 0) * 0.5 + 1.2
    player.holding = nil
    player._heldT = 0
    local cam = game and game.cam
    if cam and cam.kick then cam:kick(-0.02, 0) end
    local cx, cy, cz = propCenter(prop)
    FX.sparks(cx, cy, cz, 10, { 0.4, 0.95, 1.0 }, 3.0, { life = 0.4, size = 0.045 })
    Audio.sfx("thruster_" .. math.random(0, 2), 0.6, 1.05)
    Audio.sfx("dig_high_1", 0.45, 1.1)
end

function Tether.update(player, game, dt)
    if not player or not game then return end
    local rmb = false
    local ok, down = pcall(love.mouse.isDown, 2)
    if ok then rmb = down and true or false end
    local prev = player._rmb or false
    if not player.alive then
        if player.holding then Tether.drop(player) end
        player._rmb = rmb
        return
    end
    if not player.clampUnlocked then
        if player.holding then Tether.drop(player) end
        if rmb and game then
            game.prompt = "VECTOR CLAMP OFFLINE"
        end
        player._rmb = rmb
        return
    end
    local world = game.world
    if not world then
        player._rmb = rmb
        return
    end
    if player.holding and not rmb and prev then
        local prop = player.holding
        if prop.alive then launch(player, game, prop) else player.holding = nil end
    end
    player.latchCd = math.max(0, (player.latchCd or 0) - dt)
    if rmb and not player.holding and player.latchCd <= 0 then
        if latch(player, game) then
            player.latchCd = 0.10
        else
            player.latchCd = 0.08
        end
    end
    if player.holding then
        local prop = player.holding
        if not prop.alive then
            player.holding = nil
        elseif rmb then
            local ex, ey, ez = eyePos(player, game)
            local fx, fy, fz, rx, ry, rz, ux, uy, uz = aimDirs(player, game)
            local tx = ex + fx * 2.1 - ux * 0.25 + rx * 0.15
            local ty = ey + fy * 2.1 - uy * 0.25 + ry * 0.15
            local tz = ez + fz * 2.1 - uz * 0.25 + rz * 0.15
            local cx, cy, cz = propCenter(prop)
            local dvx = (tx - cx) * 14
            local dvy = (ty - cy) * 14
            local dvz = (tz - cz) * 14
            local sp = math.sqrt(dvx * dvx + dvy * dvy + dvz * dvz)
            if sp > 18 then
                local s = 18 / sp
                dvx, dvy, dvz = dvx * s, dvy * s, dvz * s
            end
            prop.vx, prop.vy, prop.vz = dvx, dvy, dvz
            prop.sleeping = false
            local ox, oy, oz = prop.x, prop.y, prop.z
            if world.physics then
                Physics.moveBody(world.physics, prop, dvx * dt, dvy * dt, dvz * dt, dt)
            else
                prop.x = cx + dvx * dt
                prop.y = cy + dvy * dt
                prop.z = cz - (prop.h or 0.6) * 0.5 + dvz * dt
            end
            local moved = U.dist3(ox, oy, oz, prop.x, prop.y, prop.z)
            if moved < 0.45 * dt and sp > 4 then
                prop.stuckT = (prop.stuckT or 0) + dt
            else
                prop.stuckT = 0
            end
            player._heldT = (player._heldT or 0) + dt
            player._sparkT = math.max(0, (player._sparkT or 0) - dt)
            if player._sparkT <= 0 then
                player._sparkT = 0.09
                local sx2, sy2, sz2 = propCenter(prop)
                FX.sparks(sx2, sy2, sz2, 2, { 0.4, 0.95, 1.0 }, 1.1, { life = 0.25, size = 0.032, gravity = 0 })
            end
            game.prompt = "THẢ CHUỘT PHẢI ĐỂ PHÓNG"
            local pcx, pcy, pcz = propCenter(prop)
            local dp = U.dist3(player.x or 0, player.y or 0, (player.z or 0) + 0.9, pcx, pcy, pcz)
            local dropIt = false
            if dp > 7.5 then dropIt = true end
            if prop.z < (player.z or 0) - 4 then dropIt = true end
            if (prop.stuckT or 0) > 0.7 then dropIt = true end
            if dropIt then
                Tether.drop(player)
                Audio.sfx("dig_low_1", 0.4, 0.9)
            end
        end
    end
    player._rmb = rmb
end

return Tether;