-- Cinderline 17: Pulse Repeater hitscan rifle.
local U = require("src.util")
local FX = require("src.fx")
local Audio = require("src.audio")
local Gfx = require("src.gfx")
local Props = require("src.props")
local Tether = require("src.tether")

local Weapons = {}

local function getEnemies()
    local ok, m = pcall(require, "src.enemies")
    if ok and type(m) == "table" then return m end
    return nil
end

local function eyeAndDirs(player, game)
    local cam = game and game.cam
    local ex, ey, ez
    local fx, fy, fz, rx, ry, rz, ux, uy, uz
    if cam and cam.x and cam.forward then
        ex, ey, ez = cam.x, cam.y, cam.z
        fx, fy, fz = cam:forward()
        rx, ry = cam:right()
        rz = 0
        ux, uy, uz = cam:up()
    else
        ex, ey, ez = player.x or 0, player.y or 0, (player.z or 0) + (player.eyeHeightCur or player.eyeHeight or 1.62)
        local yaw, pitch = player.yaw or 0, player.pitch or 0
        fx, fy, fz = U.forwardFromAngles(yaw, pitch)
        rx, ry = U.rightFromYaw(yaw)
        rz = 0
        ux, uy, uz = U.upFromAngles(yaw, pitch)
    end
    return ex, ey, ez, fx, fy, fz, rx, ry, rz, ux, uy, uz
end

function Weapons.fire(player, game)
    if not player or not game or not game.world then return false end
    if player.alive == false then return false end
    local world = game.world
    if (player.ammo or 0) <= 0 then
        player.dryCd = player.dryCd or 0
        if player.dryCd <= 0 then
            player.dryCd = 0.28
            Audio.sfx("ui_error_0", 0.5, 0.8)
            if game.toast and (not player.toastCd or player.toastCd <= 0) then
                player.toastCd = 1.6
                game:toast("HẾT ĐẠN", "Pulse Repeater cần nạp thêm năng lượng", 2.0)
            end
        end
        return false
    end
    player.ammo = player.ammo - 1
    if game.stats then game.stats.shots = (game.stats.shots or 0) + 1 end
    local ex, ey, ez, fx, fy, fz, rx, ry, rz, ux, uy, uz = eyeAndDirs(player, game)
    -- tiny spread
    local spread = 0.003
    local dx = fx + (math.random() - 0.5) * 2 * spread * rx + (math.random() - 0.5) * 2 * spread * ux
    local dy = fy + (math.random() - 0.5) * 2 * spread * ry + (math.random() - 0.5) * 2 * spread * uy
    local dz = fz + (math.random() - 0.5) * 2 * spread * rz + (math.random() - 0.5) * 2 * spread * uz
    dx, dy, dz = U.norm(dx, dy, dz)
    if dx == 0 and dy == 0 and dz == 0 then dx, dy, dz = fx, fy, fz end
    local mx = ex + fx * 0.35 + rx * 0.18 - ux * 0.12
    local my = ey + fy * 0.35 + ry * 0.18 - uy * 0.12
    local mz = ez + fz * 0.35 + rz * 0.18 - uz * 0.12
    -- candidates
    local worldHit = nil
    if world.raycast then
        worldHit = world:raycast(ex, ey, ez, dx, dy, dz, 80)
    elseif world.physics then
        worldHit = world.physics:raycast(ex, ey, ez, dx, dy, dz, 80)
    end
    local Enemies = getEnemies()
    local enemy, eDist, ehx, ehy, ehz, isCore = nil, nil, nil, nil, nil, false
    if Enemies and Enemies.raycastHit then
        local okR, r1, r2, r3, r4, r5, r6 = pcall(Enemies.raycastHit, world, ex, ey, ez, dx, dy, dz, 80)
        if okR then enemy, eDist, ehx, ehy, ehz, isCore = r1, r2, r3, r4, r5, r6 end
    end
    local prop, pDist, phx, phy, phz = Tether.raycastProps(world, ex, ey, ez, dx, dy, dz, 80, nil)
    local wDist = worldHit and worldHit.dist or math.huge
    local eD = (enemy and eDist) or math.huge
    local pD = (prop and pDist) or math.huge
    local hx, hy, hz = ex + dx * 80, ey + dy * 80, ez + dz * 80
    local kind = "none"
    if eD <= wDist and eD <= pD then
        kind = "enemy"; hx, hy, hz = ehx or hx, ehy or hy, ehz or hz
    elseif pD <= wDist then
        kind = "prop"; hx, hy, hz = phx or hx, phy or hy, phz or hz
    elseif worldHit then
        kind = "world"; hx, hy, hz = worldHit.x, worldHit.y, worldHit.z
    end
    FX.tracer(mx, my, mz, hx, hy, hz, { 1.0, 0.72, 0.32 }, 2.5, 0.07)
    FX.light(mx, my, mz, { 1.0, 0.7, 0.35 }, 3.5, 1.3, 0.06)
    Audio.sfx("pulse_fire_" .. math.random(0, 4), 0.55, 0.95 + math.random() * 0.1)
    Gfx.addFlash(0.05, 0.04, 0.015)
    local cam = game.cam
    if cam and cam.kick then cam:kick(0.018, (math.random() - 0.5) * 0.002) end
    player.vmRecoil = 1
    player.lastShotT = player._t or 0
    if kind == "enemy" and enemy then
        local dmg = 14 * (isCore and 1.6 or 1)
        local dealt, killed = 0, false
        if Enemies and Enemies.damage then
            local okD, d1, d2 = pcall(Enemies.damage, enemy, dmg, hx, hy, hz, { weapon = "pulse", crit = isCore and true or false, core = isCore and true or false, dirx = dx, diry = dy, dirz = dz })
            if okD then dealt, killed = d1 or 0, d2 end
        end
        if game.stats and dealt and dealt > 0 then game.stats.hits = (game.stats.hits or 0) + 1 end
        if dealt and dealt > 0 then game.hitMarker = 0.16 end
        FX.sparks(hx, hy, hz, 7, { 1.0, 0.75, 0.35 }, 3.0, { vx = dx * 1.5, vy = dy * 1.5, vz = dz * 1.5, life = 0.4 })
        Audio.sfx("impact_plate_" .. math.random(0, 4), 0.45, 0.95)
        Audio.sfx("impact_punch_" .. math.random(0, 2), 0.30, 1.0)
    elseif kind == "prop" and prop then
        FX.sparks(hx, hy, hz, 6, { 1.0, 0.72, 0.32 }, 2.6, { vx = dx, vy = dy, vz = dz, life = 0.35 })
        Props.damage(prop, 14, game, { x = dx, y = dy, z = dz })
        if game.stats then game.stats.hits = (game.stats.hits or 0) + 1 end
    elseif kind == "world" and worldHit then
        local nx, ny, nz = worldHit.nx or 0, worldHit.ny or 0, worldHit.nz or 0
        FX.impact(hx, hy, hz, nx, ny, nz, { 1.0, 0.78, 0.42 })
        if worldHit.tag == "metal" or worldHit.tag == "wall" then
            Audio.sfx("impact_plate_" .. math.random(0, 4), 0.4, 1.0)
        else
            Audio.sfx("impact_light_" .. math.random(0, 2), 0.4, 1.0)
        end
    end
    return true
end

function Weapons.update(player, game, dt)
    if not player or not game then return end
    player.fireCd = math.max(0, (player.fireCd or 0) - dt)
    player.dryCd = math.max(0, (player.dryCd or 0) - dt)
    player.toastCd = math.max(0, (player.toastCd or 0) - dt)
    if player.alive == false then return end
    if game.state and game.state ~= "playing" then return end
    local ok, down = pcall(love.mouse.isDown, 1)
    if ok and down and player.fireCd <= 0 then
        if Weapons.fire(player, game) then
            player.fireCd = 0.118
        else
            player.fireCd = 0.12
        end
    end
end

return Weapons;