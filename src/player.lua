-- Cinderline 17: FPS player controller, health/ammo, viewmodel + clamp beam.
local U = require("src.util")
local Physics = require("src.physics")
local Audio = require("src.audio")
local Gfx = require("src.gfx")
local A = require("src.assets")
local M = require("src.meshgen")
local Weapons = require("src.weapons")
local Tether = require("src.tether")

local Player = {}

local function proceduralGun()
    local v = {}
    local steel = { 0.42, 0.47, 0.53, 1 }
    local dark = { 0.20, 0.22, 0.25, 1 }
    local amber = { 1.0, 0.62, 0.18, 1 }
    -- local +Y is muzzle direction (matches pack blasters), +Z up
    M.pushBox(v, { minx = -0.045, miny = -0.28, minz = -0.05, maxx = 0.045, maxy = 0.30, maxz = 0.09 }, { color = steel, tile = 1 })
    M.pushBox(v, { minx = -0.025, miny = 0.30, minz = 0.0, maxx = 0.025, maxy = 0.52, maxz = 0.05 }, { color = dark, tile = 1 })
    M.pushBox(v, { minx = -0.035, miny = -0.26, minz = -0.20, maxx = 0.035, maxy = -0.08, maxz = -0.03 }, { color = dark, tile = 1 })
    M.pushBox(v, { minx = -0.055, miny = -0.05, minz = 0.09, maxx = 0.055, maxy = 0.16, maxz = 0.135 }, { color = amber, tile = 1 })
    M.pushBox(v, { minx = -0.032, miny = 0.16, minz = 0.09, maxx = 0.032, maxy = 0.24, maxz = 0.14 }, { color = steel, tile = 1 })
    local ok, model = pcall(function() return A.modelFromVerts(v, A.white()) end)
    if ok then return model, 1.0, false end
    return nil, 1.0, false
end

local function glowCellModel()
    local v = {}
    M.pushBox(v, { minx = -0.028, miny = -0.07, minz = -0.02, maxx = 0.028, maxy = 0.07, maxz = 0.02 }, { color = { 1.0, 0.62, 0.18, 1 }, tile = 1 })
    local ok, model = pcall(function() return A.modelFromVerts(v, A.white()) end)
    if ok then return model end
    return nil
end

function Player.new(game, spawn)
    spawn = spawn or {}
    local p = {
        x = spawn.x or 0, y = spawn.y or 0, z = spawn.z or 0.2,
        vx = 0, vy = 0, vz = 0,
        yaw = spawn.yaw or 0, pitch = spawn.pitch or 0,
        r = 0.34, h = 1.75, stepHeight = 0.42,
        eyeHeight = 1.62, eyeHeightCur = 1.62,
        health = 100, maxHealth = 100,
        ammo = 72, maxAmmo = 120,
        clampUnlocked = false,
        holding = nil, alive = true,
        onGround = false, crouch = false, sprinting = false,
        lastDamageTime = -10, lowHealthWarned = false,
        speed = 0, _t = 0,
        fireCd = 0, dryCd = 0, toastCd = 0,
        bobPhase = 0, bobAmp = 0, stepAcc = 0, stepFlip = false,
        vmRecoil = 0, swayX = 0, swayY = 0, interactPulse = 0,
        _rmb = false, latchCd = 0, _heldT = 0, _sparkT = 0,
        vmModel = nil, vmGlow = nil, vmScale = 1.0, vmIsPack = false,
    }
    local ok, model = pcall(function() return A.model("blaster-kit", "blaster-g") end)
    if ok and model then
        p.vmModel = model
        p.vmScale = 0.62
        p.vmIsPack = true
        p.vmGlow = glowCellModel()
    else
        local pm, sc, pk = proceduralGun()
        p.vmModel, p.vmScale, p.vmIsPack = pm, sc, pk
    end
    return p
end

function Player.mousemoved(player, game, dx, dy)
    if not player or player.alive == false then return end
    local sens = 0.0022 * ((game and game.settings and game.settings.sensitivity) or 1)
    player.yaw = U.wrapAngle((player.yaw or 0) - dx * sens)
    player.pitch = U.clamp((player.pitch or 0) - dy * sens, -1.45, 1.45)
    player.swayX = U.clamp((player.swayX or 0) - dx * 0.00045, -0.05, 0.05)
    player.swayY = U.clamp((player.swayY or 0) + dy * 0.00035, -0.04, 0.04)
end

function Player.keypressed(player, game, key, scancode)
    if key == "f" then
        if game then
            game.flashlightOn = not game.flashlightOn
            if Gfx.env then Gfx.env.flashOn = game.flashlightOn and 1 or 0 end
        end
        Audio.sfx("ui_toggle_0", 0.5, 1.0)
        return true
    elseif key == "m" then
        if Audio.toggleMute then Audio.toggleMute() end
        return true
    elseif key == "e" then
        player.interactPulse = 1
        return true
    elseif key == "r" then
        if (player.ammo or 0) <= 0 and game and game.toast then
            game:toast("HẾT ĐẠN", "Tìm hộp đạn để nạp Pulse Repeater", 2.0)
        end
        return false
    end
    return false
end

function Player.takeDamage(player, game, amount, sx, sy, sz)
    if not player or player.alive == false or not amount or amount <= 0 then return 0 end
    local now = player._t or 0
    if now - (player.lastDamageTime or -10) < 0.25 then return 0 end
    local prev = player.health or 0
    local dealt = math.min(amount, prev)
    player.health = prev - amount
    player.lastDamageTime = now
    if game and game.stats then game.stats.damageTaken = (game.stats.damageTaken or 0) + amount end
    Audio.sfx("impact_punch_" .. math.random(0, 2), 0.65, 0.9)
    if sx ~= nil and sy ~= nil then
        local dxn, dyn = (player.x or 0) - sx, (player.y or 0) - sy
        local l = math.sqrt(dxn * dxn + dyn * dyn)
        if l > 0.01 then
            local push = math.min(3.2, amount * 0.10)
            player.vx = (player.vx or 0) + dxn / l * push
            player.vy = (player.vy or 0) + dyn / l * push
        end
        if sz ~= nil and sz < (player.z or 0) then
            player.vz = (player.vz or 0) + math.min(2.0, amount * 0.05)
        end
    end
    if game then
        if game.cam and game.cam.addShake then game.cam:addShake(math.min(0.55, amount * 0.02)) end
        if game.addDamageFlash then
            game:addDamageFlash(U.clamp(amount / 35, 0, 1))
        elseif game.damageFlash ~= nil then
            game.damageFlash = math.min(1, (game.damageFlash or 0) + amount / 35)
        end
    end
    Gfx.addFlash(0.10, 0.025, 0.015)
    if player.health > 35 then
        player.lowHealthWarned = false
    elseif player.health > 0 and not player.lowHealthWarned then
        player.lowHealthWarned = true
        if game and game.radio then game:radio("low_health") end
    end
    if player.health <= 0 then
        player.health = 0
        player.alive = false
        if player.holding then
            local okT, T = pcall(require, "src.tether")
            if okT and T.drop then T.drop(player) else player.holding = nil end
        end
        if game and game.onPlayerDeath then game:onPlayerDeath() end
    end
    return dealt
end

function Player.heal(player, amount)
    if not player or player.alive == false or not amount or amount <= 0 then return 0 end
    local healed = math.min(amount, (player.maxHealth or 100) - (player.health or 0))
    if healed <= 0 then return 0 end
    player.health = (player.health or 0) + healed
    if player.health > 35 then player.lowHealthWarned = false end
    return healed
end

function Player.addAmmo(player, amount)
    if not player or not amount or amount <= 0 then return 0 end
    local added = math.min(amount, (player.maxAmmo or 120) - (player.ammo or 0))
    if added <= 0 then return 0 end
    player.ammo = (player.ammo or 0) + added
    return added
end

local function keyDown(...)
    for i = 1, select("#", ...) do
        local k = select(i, ...)
        if love.keyboard.isDown(k) then return true end
    end
    return false
end

function Player.update(player, game, dt)
    if not player or not game then return end
    dt = math.min(dt or 0, 0.05)
    player._t = (player._t or 0) + dt
    player.vmRecoil = math.max(0, (player.vmRecoil or 0) - dt * 5.5)
    player.swayX = (player.swayX or 0) * math.max(0, 1 - dt * 7)
    player.swayY = (player.swayY or 0) * math.max(0, 1 - dt * 7)
    player.interactPulse = math.max(0, (player.interactPulse or 0) - dt * 3)
    if player.alive == false then
        player.vx, player.vy, player.vz = 0, 0, 0
        return
    end
    local world = game.world
    local yaw = player.yaw or 0
    local fwdI = 0
    local rightI = 0
    if keyDown("w", "up") then fwdI = fwdI + 1 end
    if keyDown("s", "down") then fwdI = fwdI - 1 end
    if keyDown("d", "right") then rightI = rightI + 1 end
    if keyDown("a", "left") then rightI = rightI - 1 end
    local crouchHeld = keyDown("lctrl", "c")
    local sprintHeld = keyDown("lshift", "rshift")
    player.crouch = crouchHeld
    player.sprinting = sprintHeld and fwdI > 0 and not crouchHeld
    local maxSpeed = 5.0
    if player.crouch then maxSpeed = 2.4
    elseif player.sprinting then maxSpeed = 7.4 end
    player.h = player.crouch and 1.15 or 1.75
    local targetEye = player.eyeHeight - (player.crouch and 0.38 or 0)
    player.eyeHeightCur = U.approach(player.eyeHeightCur or player.eyeHeight, targetEye, dt * 6)
    -- wish direction in yaw space
    local fxh, fyh = math.cos(yaw), math.sin(yaw)
    local rxh, ryh = math.sin(yaw), -math.cos(yaw)
    local wx = fxh * fwdI + rxh * rightI
    local wy = fyh * fwdI + ryh * rightI
    local wl = math.sqrt(wx * wx + wy * wy)
    if wl > 0.001 then wx, wy = wx / wl, wy / wl else wx, wy = 0, 0 end
    local accel = player.onGround and 34 or 7
    player.vx = U.approach(player.vx or 0, wx * maxSpeed, accel * dt)
    player.vy = U.approach(player.vy or 0, wy * maxSpeed, accel * dt)
    local prevVz = player.vz or 0
    local wasGround = player.onGround
    if keyDown("space") and player.onGround then
        player.vz = 7.6
        player.onGround = false
    end
    player.vz = (player.vz or 0) - 20 * dt
    if player.vz < -38 then player.vz = -38 end
    local dxm, dym, dzm = (player.vx or 0) * dt, (player.vy or 0) * dt, (player.vz or 0) * dt
    if world and world.physics then
        Physics.moveBody(world.physics, player, dxm, dym, dzm, dt)
    else
        player.x = (player.x or 0) + dxm
        player.y = (player.y or 0) + dym
        player.z = (player.z or 0) + dzm
        player.onGround = player.z <= 0.2
        if player.onGround then player.z = math.max(player.z, 0.2) end
    end
    if player.hitX then player.vx = 0 end
    if player.hitY then player.vy = 0 end
    if player.onGround and (player.vz or 0) < 0 then player.vz = 0 end
    -- hard landing feedback
    if player.onGround and not wasGround and prevVz < -11 then
        if game.cam and game.cam.addShake then game.cam:addShake(0.22) end
        Audio.sfx("impact_light_" .. math.random(0, 2), 0.4, 0.8)
        player.bobPhase = (player.bobPhase or 0) + 1.2
    end
    local hs = math.sqrt((player.vx or 0) ^ 2 + (player.vy or 0) ^ 2)
    player.speed = hs
    -- head bob + footsteps
    if player.onGround and hs > 0.6 then
        player.bobPhase = (player.bobPhase or 0) + dt * hs * 1.55
        local target = math.min(1.1, hs / 6.5)
        player.bobAmp = U.approach(player.bobAmp or 0, target, dt * 6)
        player.stepAcc = (player.stepAcc or 0) + hs * dt
        local stride = player.sprinting and 2.7 or 2.1
        if player.stepAcc >= stride then
            player.stepAcc = 0
            player.stepFlip = not player.stepFlip
            local tag = player.hitZ and player.hitZ.tag
            if tag == "metal" or tag == "door" then
                Audio.sfx("footstep_metal_" .. math.random(0, 1), 0.42, 0.92 + math.random() * 0.12)
            else
                Audio.sfx("step_" .. math.random(0, 4), 0.48, 0.90 + math.random() * 0.15)
            end
        end
    else
        player.bobAmp = U.approach(player.bobAmp or 0, 0, dt * 5)
    end
    -- copy pose to camera
    local cam = game.cam
    if cam then
        cam.x, cam.y = player.x, player.y
        cam.z = (player.z or 0) + (player.eyeHeightCur or player.eyeHeight)
        cam.yaw, cam.pitch = player.yaw, player.pitch
        cam.bobPhase = player.bobPhase or 0
        cam.bobAmp = player.bobAmp or 0
        local targetFov = player.sprinting and hs > 3 and 79 or 72
        cam.fov = U.approach(cam.fov or 72, targetFov, dt * 28)
    end
    -- flashlight env sync (Game may also sync from game.flashlightOn)
    if Gfx.env then
        local on = game.flashlightOn and 1 or 0
        Gfx.env.flashOn = on
        if on == 1 then
            local ffx, ffy, ffz = U.forwardFromAngles(player.yaw or 0, player.pitch or 0)
            Gfx.env.flashPos = { player.x or 0, player.y or 0, (player.z or 0) + (player.eyeHeightCur or player.eyeHeight) }
            Gfx.env.flashDir = { ffx, ffy, ffz }
        end
    end
    if not player.clampUnlocked then
        local okM, rmbDown = pcall(love.mouse.isDown, 2)
        if okM and rmbDown then game.prompt = "VECTOR CLAMP OFFLINE" end
    end
    Weapons.update(player, game, dt)
    Tether.update(player, game, dt)
end

function Player.draw(player, game, cam)
    if not player or player.alive == false then return end
    cam = cam or (game and game.cam)
    if not cam or not player.vmModel then
        if player and player.holding then
            -- still draw beam below even without a gun model
            if not cam then return end
        else
            return
        end
    end
    local world = game and game.world
    local yawA = cam.appliedYaw or player.yaw or 0
    local pitchA = cam.appliedPitch or player.pitch or 0
    local ex, ey, ez = player.x or 0, player.y or 0, (player.z or 0) + (player.eyeHeightCur or player.eyeHeight or 1.62)
    local fx, fy, fz = U.forwardFromAngles(yawA, pitchA)
    local rx, ry = U.rightFromYaw(yawA)
    local ux, uy, uz = U.upFromAngles(yawA, pitchA)
    -- pull viewmodel in when a wall is very close
    local fwdDist = 0.55
    if world and world.physics then
        local hit = world.physics:raycast(ex, ey, ez, fx, fy, fz, 1.1)
        if hit and hit.dist < 0.62 then fwdDist = math.max(0.30, hit.dist - 0.18) end
    end
    local recoil = player.vmRecoil or 0
    local bobP = player.bobPhase or 0
    local bobA = player.bobAmp or 0
    local offR = 0.24 + (player.swayX or 0) + math.cos(bobP * 0.5) * 0.010 * bobA
    local offU = -0.22 + (player.swayY or 0) + math.sin(bobP) * 0.014 * bobA - recoil * 0.015
    local offF = fwdDist - recoil * 0.055
    local gx = ex + fx * offF + rx * offR + ux * offU
    local gy = ey + fy * offF + ry * offR + uy * offU
    local gz = ez + fz * offF + 0 * offR + uz * offU
    -- note: right vector has z=0 in this convention
    local model = player.vmModel
    if model then
        model:setTranslation(gx, gy, gz)
        model:setRotation(pitchA + recoil * 0.055, (player.swayX or 0) * 1.4, yawA - math.pi * 0.5)
        local sc = player.vmScale or 1
        model:setScale(sc, sc, sc)
        love.graphics.setDepthMode("lequal", true)
        Gfx.drawLit(model, { tint = { 0.62, 0.67, 0.74, 1 }, emissive = recoil * 0.12 })
        if player.vmGlow then
            local gl = player.vmGlow
            gl:setTranslation(gx + ux * 0.085 * sc + fx * 0.03, gy + uy * 0.085 * sc + fy * 0.03, gz + uz * 0.085 * sc + fz * 0.03)
            gl:setRotation(pitchA + recoil * 0.055, (player.swayX or 0) * 1.4, yawA - math.pi * 0.5)
            gl:setScale(sc, sc, sc)
            Gfx.drawUnlit(gl, { tint = { 1.0, 0.66, 0.22, 1 }, glow = 1.7, useFog = false })
        end
        -- muzzle flash sprite right after a shot
        if recoil > 0.55 and cam.project then
            local muzzleLen = (player.vmIsPack and 0.42 or 0.52) * sc
            local mwx = gx + fx * muzzleLen + ux * 0.03
            local mwy = gy + fy * muzzleLen + uy * 0.03
            local mwz = gz + fz * muzzleLen + uz * 0.03
            local sx, sy = cam:project(mwx, mwy, mwz, Gfx.SW, Gfx.SH)
            if sx then
                love.graphics.setDepthMode("always", false)
                love.graphics.setBlendMode("add")
                love.graphics.setColor(1.0, 0.72, 0.30, (recoil - 0.5) * 1.6)
                love.graphics.circle("fill", sx, sy, 10 * recoil + 3, 16)
                love.graphics.setColor(1.0, 0.95, 0.80, (recoil - 0.5) * 1.4)
                love.graphics.circle("fill", sx, sy, 4.5 * recoil + 1.5, 12)
                love.graphics.setBlendMode("alpha")
                love.graphics.setColor(1, 1, 1, 1)
                love.graphics.setDepthMode("lequal", true)
            end
        end
    end
    -- Vector Clamp beam while holding
    local prop = player.holding
    if prop and prop.alive and cam.project then
        local mx = ex + fx * 0.45 + rx * 0.24 - ux * 0.18
        local my = ey + fy * 0.45 + ry * 0.24 - uy * 0.18
        local mz = ez + fz * 0.45 - uz * 0.18
        local tx2 = prop.x or 0
        local ty2 = prop.y or 0
        local tz2 = (prop.z or 0) + (prop.h or 0.6) * 0.5
        local jx1, jy1 = cam:project(mx, my, mz, Gfx.SW, Gfx.SH)
        local jx2, jy2 = cam:project(tx2, ty2, tz2, Gfx.SW, Gfx.SH)
        if jx1 and jx2 then
            local t = player._t or 0
            local midx = (jx1 + jx2) * 0.5 + math.sin(t * 47) * 3
            local midy = (jy1 + jy2) * 0.5 + math.cos(t * 53) * 3
            love.graphics.setDepthMode("always", false)
            love.graphics.setBlendMode("add")
            love.graphics.setColor(0.30, 0.90, 1.0, 0.38)
            love.graphics.setLineWidth(5)
            love.graphics.line(jx1, jy1, midx, midy, jx2, jy2)
            love.graphics.setColor(0.85, 1.0, 1.0, 0.90)
            love.graphics.setLineWidth(1.8)
            love.graphics.line(jx1, jy1, midx, midy, jx2, jy2)
            love.graphics.setColor(0.4, 0.95, 1.0, 0.55)
            love.graphics.setLineWidth(1.2)
            love.graphics.line(midx, midy, jx1 + math.sin(t * 61) * 4, jy1 + math.cos(t * 67) * 4)
            love.graphics.line(midx, midy, jx2 + math.sin(t * 59 + 2) * 4, jy2 + math.cos(t * 71) * 4)
            love.graphics.setLineWidth(1)
            love.graphics.setBlendMode("alpha")
            love.graphics.setColor(1, 1, 1, 1)
            love.graphics.setDepthMode("lequal", true)
        end
    end
end

return Player;