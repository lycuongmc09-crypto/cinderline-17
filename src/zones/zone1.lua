-- Cinderline 17 - Zone 1: Ashen Quarter (KHU TRO TÀN)
-- Rainy neon Directorate street, Vector Clamp pickup, fuel-canister barricade gate.
local FX = require("src.fx")
local Audio = require("src.audio")

local M = {}

-- Deterministic RNG (Park-Miller), reset in build() so layouts are identical every load.
local seed = 17
local function rnd()
    seed = (seed * 48271) % 2147483647
    return seed / 2147483647
end

local function getState(world)
    if not world.z1 then
        world.z1 = { opened = false, clampDone = false, stage = 0, barrierBox = nil, gateLight = nil }
    end
    return world.z1
end

local function explosionData(data)
    if type(data) ~= "table" then return nil, nil, nil end
    local prop = data.prop or data.source
    local x = data.x or (prop and prop.x)
    local y = data.y or (prop and prop.y)
    local kind = (prop and prop.kind) or data.kind
    return x, y, kind
end

local function openGate(world, game)
    local S = getState(world)
    if S.opened then return false end
    S.opened = true
    S.stage = 3
    S.openedAt = world.time or 0
    world.flags["barricade_down"] = true
    if game and game.flags then game.flags["barricade_down"] = true end
    if S.barrierBox then
        world:removeBox(S.barrierBox)
        S.barrierBox = nil
    end
    if S.gateLight then
        S.gateLight.r, S.gateLight.g, S.gateLight.b = 0.30, 1.0, 0.60
        S.gateLight.flicker = 0
    end
    FX.explosion(43, 0, 1.6, 3.2)
    FX.ring(43, 0, 0.3, 7, { 1.0, 0.65, 0.30 }, 0.7, 5, "ground")
    FX.sparks(43, 0, 1.2, 24, { 1.0, 0.70, 0.30 }, 5)
    Audio.sfx("explosion_low_0", 0.9)
    Audio.sfx("door_creak_0", 0.7, 0.9)
    if game then
        game:toast("RÀO CHẮN ĐÃ VỠ", "Lối đi phía đông đã mở", 4)
        game:radio("ch1_clear")
        game:setObjective("ch1_gate")
        game:setMarker(58, 0, 1.4, "CỔNG ĐÔNG", { 0.4, 0.9, 1.0 })
        if game.spawnEnemy then game:spawnEnemy("sentinel", 48.5, 2.2, 0.2, {}) end
        S.postSentinel = true
    end
    return true
end

local function nearGateExplosion(id, data)
    local x, y, kind = explosionData(data)
    if kind == "crate" or kind == "bottle" then return false end
    if x == nil then return id == "canister_exploded" end
    local dx, dy = x - 43.5, (y or 0)
    if x >= 39.5 then return true end
    return (dx * dx + dy * dy) <= 56.25
end

-- One street facade segment: solid box, cornice, plinth, shopfronts and lit windows.
local function facade(world, x1, x2, side, tex, color, height)
    local yIn, yOut = side * 7.0, side * 8.2
    world:addBox(x1, yIn, 0.2, x2, yOut, height, { tex = tex, tile = 2.8, color = color, tag = "building" })
    world:addBox(x1, side * 7.0, height - 0.35, x2, side * 6.70, height + 0.15,
        { tex = "concrete_dark", tile = 2.2, color = { 0.52, 0.55, 0.60, 1 }, tag = "building" })
    world:addBox(x1, yIn, 0.2, x2, side * 6.82, 0.62,
        { tex = "concrete_dark", tile = 2.0, color = { 0.40, 0.43, 0.48, 1 }, tag = "building" })
    local wy2 = side * 7.0 - side * 0.09
    local gx = x1 + 1.7
    while gx < x2 - 1.1 do
        if rnd() < 0.55 then
            world:glowBox(gx - 0.95, yIn, 0.75, gx + 0.95, wy2, 2.15, { 1.0, 0.62, 0.30, 1 }, { glow = 0.75 })
        else
            world:addBox(gx - 0.95, yIn, 0.55, gx + 0.95, wy2, 2.25,
                { tex = "corrugated", tile = 1.6, color = { 0.40, 0.43, 0.47, 1 }, collide = false })
        end
        gx = gx + 3.0 + rnd() * 0.9
    end
    local wz = 2.9
    while wz < height - 0.9 do
        local wx = x1 + 1.3 + rnd() * 0.8
        while wx < x2 - 0.8 do
            local r = rnd()
            if r < 0.60 then
                local c
                if r < 0.27 then c = { 1.0, 0.72, 0.35, 1 }
                elseif r < 0.43 then c = { 0.35, 0.85, 0.95, 1 }
                else c = { 0.78, 0.84, 0.92, 1 } end
                world:glowBox(wx - 0.50, yIn, wz, wx + 0.50, wy2, wz + 1.15, c, { glow = 0.85 })
            elseif r < 0.72 then
                world:glowBox(wx - 0.50, yIn, wz, wx + 0.50, wy2, wz + 1.15, { 0.10, 0.14, 0.18, 1 }, { glow = 0.35 })
            end
            wx = wx + 2.1 + rnd() * 0.7
        end
        wz = wz + 1.85
    end
    local cx = (x1 + x2) * 0.5 + (rnd() - 0.5) * 2.0
    world:addBox(cx - 0.9, side * 8.1, height + 0.1, cx + 0.9, side * 9.4, height + 1.5,
        { tex = "metal_plate", tile = 1.8, color = { 0.45, 0.48, 0.52, 1 }, tag = "building" })
end

local function streetlight(world, x, side)
    local y = side * 5.5
    world:model("city-kit-roads", "light-curved", x, y, 0.2,
        { height = 5.4, yaw = (side < 0 and 0 or math.pi), tint = { 0.45, 0.50, 0.55, 1 } })
    local hy = y - side * 1.55
    world:glowBox(x - 0.28, hy - 0.09, 5.05, x + 0.28, hy + 0.09, 5.20, { 1.0, 0.72, 0.38, 1 }, { glow = 1.5 })
    local fl = 0
    if x == 17 or x == 37 then fl = 0.35 end
    world:addLight(x, hy, 4.9, { r = 1.0, g = 0.68, b = 0.36, radius = 9, intensity = 0.9, flicker = fl })
end

local function signS(world, tex, x, z, w, h) -- south facade, faces +Y
    world:sign(tex, x, -6.90, z, w, h, math.pi / 2, {})
end
local function signN(world, tex, x, z, w, h) -- north facade, faces -Y
    world:sign(tex, x, 6.90, z, w, h, -math.pi / 2, {})
end

local function build(world)
    seed = 17
    local S = { opened = false, clampDone = false, stage = 0, barrierBox = nil, gateLight = nil,
                started = false, approached = false, postSentinel = false }
    world.z1 = S
    world:setEnv(M.meta.env)

    -- Safety floor far below (invisible): catches any fall outside the street.
    world:addBox(-30, -45, -0.5, 95, 45, 0.19, { visible = false, tag = "floor" })

    -- Floors: asphalt carriageway + paving sidewalks (all tops ~0.2, steps <=0.02).
    world:floor(-8, -5.2, 64, 5.2, 0.2, { tex = "asphalt", tile = 3.2, color = { 0.50, 0.53, 0.58, 1 } })
    world:floor(-8, -7, 64, -5.2, 0.22, { tex = "paving", tile = 2.5, color = { 0.60, 0.62, 0.64, 1 } })
    world:floor(-8, 5.2, 64, 7, 0.22, { tex = "paving", tile = 2.5, color = { 0.60, 0.62, 0.64, 1 } })

    -- Worn centre dashes, puddles and flat debris (visual only, no trip hazards).
    for x = -6, 40, 4 do
        world:addBox(x, -0.09, 0.20, x + 1.8, 0.09, 0.215,
            { tex = "concrete", tile = 1.5, color = { 0.58, 0.56, 0.48, 1 }, collide = false })
    end
    local puddles = { { 6, -2.5, 3.2, 2.0 }, { 14, 3.0, 3.6, 2.2 }, { 22, -1.8, 2.8, 1.8 }, { 30, 2.6, 3.4, 2.0 },
                      { 44, 3.4, 3.0, 1.8 }, { 54, -2.2, 3.4, 2.0 } }
    for _, p in ipairs(puddles) do
        world:addBox(p[1] - p[3] * 0.5, p[2] - p[4] * 0.5, 0.20, p[1] + p[3] * 0.5, p[2] + p[4] * 0.5, 0.225,
            { tex = "tiles", tile = 1.5, color = { 0.30, 0.45, 0.52, 1 }, collide = false })
    end
    local debris = { { 5, -4.4 }, { 12, 4.5 }, { 19, -3.4 }, { 26, 3.9 }, { 33, -3.0 }, { 45, -4.2 }, { 53, 4.3 } }
    for _, d in ipairs(debris) do
        world:addBox(d[1], d[2], 0.20, d[1] + 0.9, d[2] + 0.7, 0.30,
            { tex = "rust", tile = 1.2, color = { 0.45, 0.38, 0.33, 1 }, collide = false })
    end

    -- End walls (visible) closing the street, plus invisible escape-proof barriers.
    world:wallX(-7.4, -7, 7, 0.2, 5.2, 0.5, { tex = "brick", tile = 2.6, color = { 0.55, 0.48, 0.46, 1 } })
    world:wallX(63.3, -7, 7, 0.2, 5.4, 0.5, { tex = "concrete_dark", tile = 2.6, color = { 0.48, 0.52, 0.58, 1 } })
    world:glowBox(63.0, -2.5, 3.4, 63.08, 2.5, 3.55, { 0.35, 0.85, 0.95, 1 }, { glow = 1.1 })
    world:addBox(-8, 6.92, 0.2, 64, 7.15, 5.4, { visible = false, tag = "barrier" })
    world:addBox(-8, -7.15, 0.2, 64, -6.92, 5.4, { visible = false, tag = "barrier" })
    world:addBox(-7.8, -7, 0.2, -7.55, 7, 5.4, { visible = false, tag = "barrier" })
    world:addBox(63.4, -7, 0.2, 63.65, 7, 5.4, { visible = false, tag = "barrier" })

    -- Facade buildings: continuous street walls both sides (segments joined with overlap).
    local segsS = {
        { -8, 2, 8.0, "brick", { 0.62, 0.52, 0.48, 1 } }, { 2, 12, 9.5, "concrete", { 0.55, 0.58, 0.62, 1 } },
        { 12, 22, 7.8, "brick", { 0.58, 0.50, 0.50, 1 } }, { 22, 32, 10.2, "concrete_dark", { 0.50, 0.54, 0.60, 1 } },
        { 32, 42, 8.4, "brick", { 0.60, 0.50, 0.46, 1 } }, { 42, 52, 9.8, "concrete", { 0.53, 0.56, 0.60, 1 } },
        { 52, 64, 8.0, "concrete_dark", { 0.48, 0.52, 0.58, 1 } },
    }
    local segsN = {
        { -8, 2, 9.2, "concrete", { 0.53, 0.56, 0.60, 1 } }, { 2, 12, 7.6, "brick", { 0.60, 0.50, 0.47, 1 } },
        { 12, 22, 10.4, "concrete_dark", { 0.49, 0.53, 0.59, 1 } }, { 22, 32, 8.2, "brick", { 0.57, 0.49, 0.48, 1 } },
        { 32, 42, 9.6, "concrete", { 0.54, 0.57, 0.61, 1 } }, { 42, 52, 7.8, "brick", { 0.59, 0.50, 0.47, 1 } },
        { 52, 64, 10.0, "concrete_dark", { 0.48, 0.52, 0.58, 1 } },
    }
    for i, s in ipairs(segsS) do facade(world, s[1] - 0.03, s[2] + 0.03, -1, s[4], s[5], s[3]) end
    for i, s in ipairs(segsN) do facade(world, s[1] - 0.03, s[2] + 0.03, 1, s[4], s[5], s[3]) end

    -- Setback upper tiers behind the facades for a layered roofline.
    world:addBox(0, -11.6, 0.2, 14, -8.2, 12.5, { tex = "brick", tile = 3.0, color = { 0.45, 0.42, 0.44, 1 }, tag = "building" })
    world:addBox(26, -11.0, 0.2, 40, -8.2, 11.8, { tex = "concrete_dark", tile = 3.0, color = { 0.44, 0.47, 0.52, 1 }, tag = "building" })
    world:addBox(8, 8.2, 0.2, 22, 11.6, 13.0, { tex = "brick", tile = 3.0, color = { 0.46, 0.42, 0.44, 1 }, tag = "building" })
    world:addBox(44, 8.2, 0.2, 58, 11.0, 12.2, { tex = "concrete", tile = 3.0, color = { 0.45, 0.48, 0.53, 1 }, tag = "building" })

    -- Skyline pack models beyond the facades and past both ends (non-colliding decor).
    local darkA = { 0.42, 0.50, 0.62, 1 }
    local darkB = { 0.52, 0.54, 0.60, 1 }
    local darkC = { 0.38, 0.45, 0.55, 1 }
    local skyN = {
        { "city-kit-commercial", "building-skyscraper-b", -10, 16, 26, darkC },
        { "city-kit-commercial", "building-f", 2, 18, 22, darkA },
        { "city-kit-commercial", "building-skyscraper-d", 14, 16, 25, darkB },
        { "city-kit-commercial", "building-l", 26, 19, 23, darkA },
        { "city-kit-commercial", "building-skyscraper-a", 38, 16, 27, darkC },
        { "city-kit-commercial", "building-m", 50, 18, 24, darkB },
        { "city-kit-commercial", "building-n", 62, 16, 25, darkA },
    }
    local skyS = {
        { "city-kit-commercial", "building-skyscraper-c", -8, -17, 24, darkB },
        { "city-kit-commercial", "building-g", 4, -16, 21, darkA },
        { "city-kit-commercial", "building-skyscraper-e", 16, -19, 27, darkC },
        { "city-kit-commercial", "building-i", 28, -16, 22, darkB },
        { "city-kit-industrial", "building-r", 40, -18, 20, darkA },
        { "city-kit-commercial", "building-skyscraper-b", 52, -16, 26, darkC },
        { "city-kit-commercial", "building-k", 64, -18, 23, darkB },
    }
    for _, b in ipairs(skyN) do world:model(b[1], b[2], b[3], b[4], 0, { height = b[5], tint = b[6], emissive = 0.12 }) end
    for _, b in ipairs(skyS) do world:model(b[1], b[2], b[3], b[4], 0, { height = b[5], tint = b[6], emissive = 0.12 }) end
    world:model("city-kit-commercial", "building-skyscraper-d", 76, -10, 0, { height = 30, tint = darkA, emissive = 0.10 })
    world:model("city-kit-commercial", "building-skyscraper-b", 76, 9, 0, { height = 28, tint = darkC, emissive = 0.10 })
    world:model("city-kit-commercial", "building-skyscraper-c", 78, 0, 0, { height = 31, tint = darkB, emissive = 0.10 })
    world:model("city-kit-commercial", "building-l", -24, -10, 0, { height = 22, tint = darkA, emissive = 0.10 })
    world:model("city-kit-commercial", "building-m", -24, 11, 0, { height = 24, tint = darkC, emissive = 0.10 })
    world:model("city-kit-industrial", "chimney-large", 20, -13, 0, { height = 17, tint = darkB })
    world:model("city-kit-industrial", "chimney-large", 46, 13, 0, { height = 19, tint = darkA })
    world:model("city-kit-industrial", "water-tower", 58, -14, 0, { height = 18, tint = darkB })
    world:model("factory-kit", "crane", -22, -15, 0, { height = 14, tint = darkC })
    for _, px in ipairs({ -4, 12, 30, 48 }) do
        world:model("city-kit-roads", "electricity-pole", px, 12.5, 0, { height = 8, tint = darkA })
        world:model("city-kit-roads", "electricity-pole", px + 8, -12.5, 0, { height = 8, tint = darkA })
    end

    -- Overhead cables across the street and along both facades.
    for _, cx in ipairs({ 8, 18, 32, 44, 54 }) do
        world:addBox(cx - 0.05, -7, 6.05, cx + 0.05, 7, 6.16,
            { tex = "concrete_dark", color = { 0.16, 0.17, 0.19, 1 }, collide = false })
    end
    world:addBox(-7, -6.62, 5.60, 63, -6.56, 5.66, { tex = "concrete_dark", color = { 0.16, 0.17, 0.19, 1 }, collide = false })
    world:addBox(-7, 6.56, 5.60, 63, 6.62, 5.66, { tex = "concrete_dark", color = { 0.16, 0.17, 0.19, 1 }, collide = false })
    world:addBox(-7, -6.80, 5.86, 63, -6.74, 5.92, { tex = "concrete_dark", color = { 0.14, 0.15, 0.17, 1 }, collide = false })
    world:addBox(-7, 6.74, 5.86, 63, 6.80, 5.92, { tex = "concrete_dark", color = { 0.14, 0.15, 0.17, 1 }, collide = false })

    -- Streetlights alternating sides, plus neon/wall lights.
    streetlight(world, -3, -1)
    streetlight(world, 7, 1)
    streetlight(world, 17, -1)
    streetlight(world, 27, 1)
    streetlight(world, 37, -1)
    streetlight(world, 47, 1)
    streetlight(world, 57, -1)
    world:addLight(2, -6.2, 3.4, { r = 0.55, g = 0.25, b = 0.85, radius = 7, intensity = 0.8, flicker = 0.30 })
    world:addLight(18, 6.2, 3.4, { r = 0.30, b = 0.95, g = 0.85, radius = 7, intensity = 0.8 })
    world:addLight(30, -6.2, 3.4, { r = 0.30, g = 0.85, b = 0.95, radius = 7, intensity = 0.75, flicker = 0.20 })
    world:addLight(0, 0, 3.2, { r = 0.65, g = 0.75, b = 0.85, radius = 8, intensity = 0.65 })

    -- Authored signs and posters (south face y=-6.90 yaw +pi/2, north y=+6.90 yaw -pi/2).
    signS(world, "sign_17", -2, 4.2, 3.2, 0.8)
    signS(world, "sign_q1", 4, 3.1, 3.2, 0.8)
    signS(world, "poster_silence_1", 8, 1.75, 1.2, 1.8)
    signS(world, "poster_resist_1", 16, 1.75, 1.2, 1.8)
    signS(world, "sign_q3", 24, 3.4, 3.2, 0.8)
    signS(world, "poster_silence_2", 32, 1.75, 1.2, 1.8)
    signS(world, "poster_resist_2", 38, 1.75, 1.2, 1.8)
    signS(world, "sign_directorate", 50, 3.2, 3.2, 0.8)
    signS(world, "poster_silence_1", 56, 1.75, 1.2, 1.8)
    signN(world, "poster_resist_2", 6, 1.75, 1.2, 1.8)
    signN(world, "sign_q3", 10, 3.2, 3.2, 0.8)
    signN(world, "sign_q2", 12, 3.3, 3.2, 0.8)
    signN(world, "emblem_relay", 18, 2.4, 1.5, 1.5)
    signN(world, "poster_silence_2", 22, 1.75, 1.2, 1.8)
    signN(world, "sign_q4", 30, 3.1, 3.2, 0.8)
    signN(world, "poster_resist_1", 36, 1.75, 1.2, 1.8)
    signN(world, "sign_directorate", 47, 3.2, 3.2, 0.8)
    signN(world, "emblem_directorate", 52, 2.4, 1.5, 1.5)
    signN(world, "sign_q1", 58, 3.0, 3.2, 0.8)

    -- Vector Clamp pickup setpiece at (10, 2.5, 0.2): low pedestal, cyan pad, posts, light.
    world:addBox(9.45, 1.95, 0.2, 10.55, 3.05, 0.55, { tex = "metal_plate", tile = 1.5, color = { 0.50, 0.55, 0.60, 1 }, tag = "cover" })
    world:glowBox(9.2, 1.7, 0.21, 10.8, 3.3, 0.25, { 0.15, 0.55, 0.65, 1 }, { glow = 0.9 })
    world:addBox(9.35, 1.85, 0.2, 9.5, 2.0, 1.5, { tex = "metal_plate", tile = 1.2, color = { 0.45, 0.48, 0.52, 1 }, tag = "cover" })
    world:addBox(10.5, 3.0, 0.2, 10.65, 3.15, 1.5, { tex = "metal_plate", tile = 1.2, color = { 0.45, 0.48, 0.52, 1 }, tag = "cover" })
    world:glowBox(9.35, 1.95, 1.35, 9.52, 2.10, 1.52, { 0.35, 0.95, 1.0, 1 }, { glow = 1.4 })
    world:glowBox(10.48, 2.90, 1.35, 10.65, 3.05, 1.52, { 0.35, 0.95, 1.0, 1 }, { glow = 1.4 })
    world:addLight(10, 2.5, 1.6, { r = 0.35, g = 0.90, b = 1.0, radius = 6, intensity = 1.1, flicker = 0.25 })
    world:addPickup("clamp", 10, 2.5, 0.2, { amount = 1 })

    -- Static cover and containers hard against the facades (centre corridor stays >=4m wide).
    world:addBox(12, -7.0, 0.2, 15, -5.3, 2.7, { tex = "corrugated", tile = 2.2, color = { 0.55, 0.42, 0.36, 1 }, tag = "cover" })
    world:addBox(38, 5.3, 0.2, 41, 7.0, 2.7, { tex = "corrugated", tile = 2.2, color = { 0.42, 0.50, 0.52, 1 }, tag = "cover" })
    world:addBox(22.5, -6.3, 0.2, 24.3, -5.1, 1.25, { tex = "rust", tile = 1.8, color = { 0.52, 0.44, 0.38, 1 }, tag = "cover" })
    world:addBox(29.5, 5.1, 0.2, 31.3, 6.3, 1.25, { tex = "metal_plate", tile = 1.8, color = { 0.48, 0.52, 0.56, 1 }, tag = "cover" })
    world:addBox(34.8, -6.3, 0.2, 36.6, -5.1, 1.1, { tex = "rust", tile = 1.8, color = { 0.50, 0.42, 0.36, 1 }, tag = "cover" })
    world:addBox(49.5, 5.1, 0.2, 51.3, 6.3, 1.25, { tex = "metal_plate", tile = 1.8, color = { 0.48, 0.52, 0.56, 1 }, tag = "cover" })
    world:addBox(-5.4, -6.9, 0.2, -3.6, -5.2, 1.35, { tex = "metal_plate", tile = 1.6, color = { 0.38, 0.44, 0.46, 1 }, tag = "cover" })
    world:model("city-kit-roads", "dumpster", -4.5, -6.05, 0.2, { height = 1.25, tint = { 0.55, 0.62, 0.66, 1 } })
    world:model("city-kit-roads", "dumpster", 28, 6.15, 0.2, { height = 1.25, yaw = math.pi, tint = { 0.55, 0.62, 0.66, 1 } })
    world:addBox(27.2, 5.3, 0.2, 28.8, 6.9, 1.35, { tex = "metal_plate", tile = 1.6, color = { 0.38, 0.44, 0.46, 1 }, tag = "cover" })

    -- Burning barrels (static decor + flickering warm light).
    local burns = { { 6, -6.1 }, { 52, 6.1 } }
    for _, b in ipairs(burns) do
        world:model("survival-kit", "barrel", b[1], b[2], 0.2, { height = 0.95, tint = { 0.62, 0.48, 0.40, 1 } })
        world:glowBox(b[1] - 0.18, b[2] - 0.18, 1.10, b[1] + 0.18, b[2] + 0.18, 1.42, { 1.0, 0.55, 0.20, 1 }, { glow = 1.6 })
        world:addLight(b[1], b[2], 1.5, { r = 1.0, g = 0.55, b = 0.22, radius = 5, intensity = 0.9, flicker = 0.7 })
    end

    -- Dynamic props: cover clusters at the sides, hero canister at (36,-4), spare canister insurance.
    world:addProp("crate", 19, -4.8, 0.2, {})
    world:addProp("crate", 20.1, -4.5, 0.2, {})
    world:addProp("barrel", 25, -5.4, 0.2, {})
    world:addProp("bottle", 15, -5.6, 0.2, {})
    world:addProp("bottle", 38, -5.4, 0.2, {})
    world:addProp("crate", 27, 4.9, 0.2, {})
    world:addProp("crate", 28.2, 4.6, 0.2, {})
    world:addProp("barrel", 32, 5.5, 0.2, {})
    world:addProp("bottle", 16, 5.6, 0.2, {})
    world:addProp("crate", 39, 4.6, 0.2, {})
    world:addProp("crate", -2.5, -5.2, 0.2, {})
    world:addProp("bottle", 3, 5.7, 0.2, {})
    world:addProp("canister", 36, -4, 0.2, {})
    world:addProp("canister", 33.5, -5.6, 0.2, {})
    world:addProp("crate", 51, 4.8, 0.2, {})
    world:addProp("barrel", 54, -5.3, 0.2, {})
    world:addProp("bottle", 55, 5.4, 0.2, {})
    world:addLight(36, -4, 1.4, { r = 1.0, g = 0.62, b = 0.25, radius = 5, intensity = 1.15, flicker = 0.15 })

    -- Pickups named in the contract, plus one health past the checkpoint.
    world:addPickup("health", 20, 5, 0.2, { amount = 25 })
    world:addPickup("ammo", 30, -5, 0.2, { amount = 24 })
    world:addPickup("ammo", 50, -3, 0.2, { amount = 24 })
    world:addPickup("health", 52, 4.5, 0.2, { amount = 25 })

    -- Enemy spawns the Game instantiates at load (post-barricade sentinel spawns later).
    world:addSpawn("sentinel", 24, -3, 0.2, {})
    world:addSpawn("sentinel", 31, 3.5, 0.2, {})

    -- Barricade at x~43: invisible collision wall, gate frame, dense fused-sheet visuals.
    S.barrierBox = world:addBox(42.9, -6.8, 0.2, 43.8, 6.8, 3.8, { visible = false, tag = "barricade" })
    world:addBox(42.7, -6.8, 0.2, 43.1, -2.2, 2.9, { tex = "metal_plate", tile = 2.0, color = { 0.50, 0.50, 0.54, 1 }, collide = false })
    world:addBox(42.7, 1.8, 0.2, 43.1, 6.8, 3.2, { tex = "rust", tile = 2.0, color = { 0.55, 0.44, 0.36, 1 }, collide = false })
    world:addBox(42.8, -2.4, 0.4, 43.2, 2.0, 2.6, { tex = "corrugated", tile = 1.8, color = { 0.44, 0.42, 0.40, 1 }, collide = false })
    world:addBox(42.6, -7, 3.0, 43.3, 7, 3.5, { tex = "metal_plate", tile = 2.2, color = { 0.46, 0.48, 0.52, 1 }, collide = false })
    world:addBox(42.4, -6.9, 0.2, 42.9, -6.3, 4.7, { tex = "metal_plate", tile = 2.0, color = { 0.48, 0.50, 0.54, 1 }, tag = "barricade" })
    world:addBox(42.4, 6.3, 0.2, 42.9, 6.9, 4.7, { tex = "metal_plate", tile = 2.0, color = { 0.48, 0.50, 0.54, 1 }, tag = "barricade" })
    world:addBox(42.4, -7, 3.9, 42.9, 7, 4.7, { tex = "metal_plate", tile = 2.2, color = { 0.46, 0.48, 0.52, 1 }, tag = "barricade" })
    world:glowBox(42.55, -2.6, 1.05, 42.68, 2.2, 1.28, { 1.0, 0.65, 0.25, 1 }, { glow = 1.3 })
    world:glowBox(42.55, -2.6, 2.05, 42.68, 2.2, 2.28, { 1.0, 0.65, 0.25, 1 }, { glow = 1.3 })
    world:glowBox(42.55, -6.5, 2.55, 42.70, -5.9, 2.85, { 1.0, 0.25, 0.15, 1 }, { glow = 1.5 })
    world:glowBox(42.55, 5.9, 2.55, 42.70, 6.5, 2.85, { 1.0, 0.25, 0.15, 1 }, { glow = 1.5 })
    world:sign("sign_danger", 42.52, 0, 2.35, 3.4, 0.85, math.pi, {})
    world:sign("sign_directorate", 42.32, 0, 4.3, 3.2, 0.8, math.pi, {})
    world:model("city-kit-roads", "construction-barrier", 41.8, -4, 0.2, { height = 1.3, yaw = math.pi / 2, tint = { 0.62, 0.58, 0.52, 1 } })
    world:model("city-kit-roads", "construction-barrier", 41.8, 4, 0.2, { height = 1.3, yaw = math.pi / 2, tint = { 0.62, 0.58, 0.52, 1 } })
    world:model("city-kit-roads", "construction-cone", 41.5, -1.8, 0.2, { height = 0.9, tint = { 0.70, 0.55, 0.42, 1 } })
    world:model("city-kit-roads", "construction-cone", 41.5, 1.8, 0.2, { height = 0.9, tint = { 0.70, 0.55, 0.42, 1 } })
    world:model("city-kit-roads", "construction-light", 42.0, -6.0, 0.2, { height = 1.6, tint = { 0.62, 0.60, 0.55, 1 }, flicker = 0.5 })
    world:model("city-kit-roads", "traffic-light", 41.2, -6.3, 0.2, { height = 4.2, yaw = math.pi / 2, tint = { 0.45, 0.48, 0.52, 1 } })
    world:model("factory-kit", "box-large", 42.2, -3.4, 0.2, { height = 1.1, tint = { 0.55, 0.50, 0.44, 1 } })
    world:model("factory-kit", "box-large", 42.2, 3.4, 0.2, { height = 1.1, tint = { 0.55, 0.50, 0.44, 1 } })
    S.gateLight = world:addLight(42, 0, 3.2, { r = 1.0, g = 0.30, b = 0.20, radius = 8, intensity = 1.1, flicker = 0.6 })
    world:addLight(41, -4, 2.0, { r = 1.0, g = 0.65, b = 0.30, radius = 6, intensity = 0.8 })

    -- Checkpoint dressing and trigger at (47,0,0.2).
    world:glowBox(45.8, -1.2, 0.21, 48.2, 1.2, 0.25, { 0.20, 0.65, 0.70, 1 }, { glow = 0.9 })
    world:addLight(47, 0, 3.2, { r = 0.35, g = 0.90, b = 0.95, radius = 7, intensity = 0.9 })
    world:addTrigger(47, 0, 0.2, 3.5, { kind = "checkpoint", id = "z1_checkpoint", yaw = 0, radio = "checkpoint" })

    -- Exit gate frame, glow pad and zone_complete trigger at (58,0,0.2).
    world:addBox(57.4, -6.9, 0.2, 57.9, -6.3, 4.7, { tex = "metal_plate", tile = 2.0, color = { 0.48, 0.50, 0.54, 1 }, tag = "cover" })
    world:addBox(57.4, 6.3, 0.2, 57.9, 6.9, 4.7, { tex = "metal_plate", tile = 2.0, color = { 0.48, 0.50, 0.54, 1 }, tag = "cover" })
    world:addBox(57.4, -7, 3.9, 57.9, 7, 4.7, { tex = "metal_plate", tile = 2.2, color = { 0.46, 0.48, 0.52, 1 }, tag = "cover" })
    world:sign("sign_directorate", 57.32, 0, 4.3, 3.2, 0.8, math.pi, {})
    world:glowBox(56.5, -1.5, 0.21, 59.5, 1.5, 0.25, { 0.25, 0.75, 0.85, 1 }, { glow = 1.0 })
    world:glowBox(57.35, -6.6, 3.55, 57.45, -6.3, 3.75, { 0.35, 0.95, 1.0, 1 }, { glow = 1.4 })
    world:glowBox(57.35, 6.3, 3.55, 57.45, 6.6, 3.75, { 0.35, 0.95, 1.0, 1 }, { glow = 1.4 })
    world:addLight(58, 0, 3.4, { r = 0.40, g = 0.90, b = 1.0, radius = 8, intensity = 1.0 })
    world:addTrigger(58, 0, 0.2, 3.2, {
        kind = "zone_complete", id = "z1_exit",
        condition = function(g)
            return g ~= nil and g.world ~= nil and (g.world.flags["barricade_down"] == true
                or (g.world.z1 ~= nil and g.world.z1.opened == true))
        end,
    })

    -- One-shot approach hint in front of the barricade.
    world:addTrigger(40, 0, 0.2, 3.5, { kind = "event", id = "approach_gate", once = true })
end

local function update(world, game, dt)
    local S = getState(world)
    if not S.started then
        S.started = true
        if game and game.setMarker and not S.opened then
            if world.flags["barricade_down"] then
                game:setMarker(58, 0, 1.4, "CỔNG ĐÔNG", { 0.4, 0.9, 1.0 })
            elseif world.flags["clamp_picked"] or (game.player and game.player.clampUnlocked) then
                S.clampDone = true
                S.stage = 1
                game:setMarker(36, -4, 1.0, "CANISTER", { 1.0, 0.65, 0.25 })
            else
                game:setMarker(10, 2.5, 1.1, "VECTOR CLAMP", { 0.35, 0.9, 1.0 })
            end
        end
    end
    -- Silent stage sync if Game delivered the pickup without the zone event.
    if game and not S.opened and not S.clampDone then
        if world.flags["clamp_picked"] or (game.player and game.player.clampUnlocked) then
            S.clampDone = true
            S.stage = 1
            if game.setMarker then game:setMarker(36, -4, 1.0, "CANISTER", { 1.0, 0.65, 0.25 }) end
        end
    end
    -- Checkpoint-respawn safety: a player already past the gate must not face a rebuilt wall/flag.
    if game and game.player and game.player.x and game.player.x > 44.5 and not S.opened then
        openGate(world, game)
    end
    -- Dying embers/smoke at the wrecked barricade for a few seconds after opening.
    if S.opened and S.openedAt ~= nil then
        local elapsed = (world.time or 0) - S.openedAt
        if elapsed < 5 and (S.nextSpark == nil or (world.time or 0) >= S.nextSpark) then
            FX.sparks(43, 0, 1.0, 2, { 0.45, 0.42, 0.38 }, 0.6,
                { kind = "smoke", life = 1.2, gravity = 0.5, size = 0.12, grow = 1.2, alpha = 0.5 })
            S.nextSpark = (world.time or 0) + 0.35
        end
    end
end

local function onEvent(world, game, id, data)
    local S = getState(world)
    if id == "clamp_picked" or id == "pickup_clamp" then
        if not S.clampDone then
            S.clampDone = true
            S.stage = 1
            if game then
                game:setObjective("ch1_clamp")
                game:setMarker(36, -4, 1.0, "CANISTER", { 1.0, 0.65, 0.25 })
                game:radio("ch1_barricade")
            end
        end
    elseif id == "canister_exploded" or id == "barrel_exploded" or id == "prop_exploded" or id == "explosion" then
        if not S.opened and nearGateExplosion(id, data) then openGate(world, game) end
    elseif id == "barricade_down" then
        openGate(world, game)
    elseif id == "approach_gate" then
        if not S.opened and not S.approached then
            S.approached = true
            if game then
                game:toast("RÀO CHẮN DIRECTORATE", "Cổng phía đông đã bị khóa cứng", 3.5)
                if S.clampDone or world.flags["clamp_picked"] then
                    game:setMarker(36, -4, 1.0, "CANISTER", { 1.0, 0.65, 0.25 })
                else
                    game:setMarker(10, 2.5, 1.1, "VECTOR CLAMP", { 0.35, 0.9, 1.0 })
                end
            end
        end
    end
end

M.meta = {
    index = 1,
    id = "zone1",
    vi_title = "KHU TRO TÀN",
    en_title = "ASHEN QUARTER",
    subtitle = "Phố mưa neon - vượt cổng kiểm soát phía đông",
    spawn = { x = 0, y = 0, z = 0.2, yaw = 0, pitch = 0 },
    music = "zone1",
    amb = "rain",
    weather = "rain",
    weatherCount = 150,
    objective = "ch1_reach",
    radioStart = { "ch1_start" },
    env = {
        fogColor = { 0.055, 0.085, 0.105 },
        fogDensity = 0.028,
        fogStart = 4,
        ambient = { 0.36, 0.42, 0.48 },
        sunDir = { x = 0.45, y = 0.25, z = 0.85 },
        sunColor = { 0.55, 0.46, 0.36 },
    },
    introCam = {
        { x = -14, y = 0, z = 13, tx = 26, ty = 0, tz = 2, fov = 52, dur = 4.5 },
        { x = 2, y = -4.5, z = 3.0, tx = 28, ty = 2, tz = 1.8, fov = 58, dur = 4 },
        { x = 22, y = 4.4, z = 4.4, tx = 43, ty = 0, tz = 1.7, fov = 58, dur = 4.5 },
        { x = 36, y = -3.2, z = 2.7, tx = 43.5, ty = 0, tz = 1.9, fov = 56, dur = 3.5 },
        { x = 40, y = 2.6, z = 3.2, tx = 6, ty = 0, tz = 1.7, fov = 60, dur = 4 },
    },
}
M.build = build
M.update = update
M.onEvent = onEvent

return M
