-- Cinderline 17 title screen diorama: rain-soaked Ashen Quarter street with skyline and Relay Spire.
local g3d = require("g3d")
local U = require("src.util")
local A = require("src.assets")
local Gfx = require("src.gfx")
local FX = require("src.fx")
local World = require("src.world")
local Audio = require("src.audio")
local Camera = require("src.camera")

local TitleScene = {}

local function signAspect(world, texName, x, y, z, h, yaw, opts)
    local img = A.tex(texName)
    if not img then return nil end
    local w = h * (img:getWidth() / img:getHeight())
    return world:sign(texName, x, y, z, w, h, yaw, opts)
end

local function buildWorld()
    local env = {
        fogColor = { 0.030, 0.048, 0.072 },
        fogDensity = 0.021,
        fogStart = 9.0,
        ambient = { 0.44, 0.52, 0.66 },
        sunDir = { 0.48, 0.28, 0.83 },
        sunColor = { 0.42, 0.50, 0.68 },
        camPos = { 0, 0, 3 },
        flashPos = { 0, 0, 0 },
        flashDir = { 1, 0, 0 },
        flashOn = 0,
        flashColor = { 1, 0.86, 0.66 },
    }
    local world = World.new({ env = env }, nil)
    world.env = env
    local rand = U.rng(1701)

    -- ground: wet asphalt and raised pavements
    world:addBox(-60, -48, -0.5, 86, 48, 0, { tex = "asphalt", tile = 4.2, color = { 0.50, 0.56, 0.66, 1 }, collide = false })
    world:glowBox(-36, -6.45, 0.0, 54, -5.25, 0.13, { 0.22, 0.25, 0.30, 1 }, { glow = 0.9 })
    world:glowBox(-36, 5.25, 0.0, 54, 6.45, 0.13, { 0.22, 0.25, 0.30, 1 }, { glow = 0.9 })
    -- road centre dashes
    for i = 0, 13 do
        local x = -34 + i * 6.4
        world:glowBox(x, -0.07, 0.012, x + 3.0, 0.07, 0.024, { 0.40, 0.29, 0.12, 1 }, { glow = 0.85 })
    end
    -- wet reflections / puddles
    local puddles = {
        { -8, -4.6, 7.5, -2.7, { 0.12, 0.34, 0.42 } },
        { 2, 2.2, 11.5, 3.9, { 0.34, 0.22, 0.10 } },
        { 14, -3.2, 22, -1.9, { 0.10, 0.30, 0.38 } },
        { 24, 1.6, 34, 3.0, { 0.32, 0.12, 0.12 } },
        { 36, -4.4, 48, -2.8, { 0.30, 0.22, 0.12 } },
    }
    for _, p in ipairs(puddles) do
        world:glowBox(p[1], p[2], 0.014, p[3], p[4], 0.026, { p[5][1], p[5][2], p[5][3], 1 }, { glow = 0.85 })
    end

    -- facade colour palette
    local NEON = {
        amber = { 1.00, 0.64, 0.28 },
        teal = { 0.26, 0.86, 0.94 },
        red = { 1.00, 0.28, 0.28 },
        green = { 0.36, 0.95, 0.60 },
        pink = { 0.98, 0.38, 0.62 },
    }
    local neonList = { NEON.amber, NEON.teal, NEON.red, NEON.green, NEON.pink }

    local function windowColor(base, idx)
        local v = 0.78 + rand() * 0.35
        if rand() < 0.22 then return { base[1] * 1.05, base[2] * 1.06, base[3] * 1.10 } end
        return { base[1] * v, base[2] * v, base[3] * v }
    end

    local function facade(side, x0, x1, h, tex, tint, seed, neonIdx, opts)
        opts = opts or {}
        local yIn = side * 6.3
        local yOut = side * 17.0
        local y1, y2 = math.min(yIn, yOut), math.max(yIn, yOut)
        world:addBox(x0, y1, 0, x1, y2, h, { tex = tex, tile = 3.0, color = tint, collide = false })
        -- roof parapet
        world:addBox(x0, y1, h, x1, y2, h + 0.45, { tex = "concrete_dark", tile = 2.2, color = { tint[1] * 0.8, tint[2] * 0.8, tint[3] * 0.85, 1 }, collide = false })
        -- ground floor plinth
        local inner = side * 6.18
        local wy1, wy2 = math.min(side * 6.14, side * 6.30), math.max(side * 6.14, side * 6.30)
        world:addBox(x0, math.min(side * 6.10, side * 6.3), 0, x1, math.max(side * 6.10, side * 6.3), 2.15, {
            tex = "concrete_dark", tile = 2.0, color = { 0.55, 0.60, 0.70, 1 }, collide = false })
        -- storefront glass glow strip
        local ncol = neonList[neonIdx % #neonList + 1]
        local ncol2 = neonList[(neonIdx + 2) % #neonList + 1]
        world:glowBox(x0 + 0.45, side * 6.20, 2.35, x1 - 0.45, side * 6.09, 2.72, { ncol[1], ncol[2], ncol[3], 1 }, { glow = 1.55 })
        world:glowBox(x0 + 0.55, side * 6.22, 2.22, x0 + 2.4, side * 6.13, 2.30, { ncol[1] * 0.9, ncol[2] * 0.9, ncol[3] * 0.9, 1 }, { glow = 1.4 })
        -- door / window bays on ground floor (dim warm)
        local nb = math.max(2, math.floor((x1 - x0) / 2.6))
        for b = 0, nb - 1 do
            local bx = x0 + 0.45 + (b + 0.5) * ((x1 - x0 - 0.9) / nb)
            if (b + seed) % 3 ~= 0 then
                world:glowBox(bx - 0.55, side * 6.21, 0.55, bx + 0.55, side * 6.12, 2.05, { 0.36, 0.25, 0.12, 1 }, { glow = 1.15 })
            end
        end
        -- upper storey windows
        local base = (neonIdx % 2 == 0) and { 1.0, 0.72, 0.40 } or { 0.60, 0.82, 0.95 }
        local floorH = 2.35
        local z = 3.75
        local row = 0
        while z + 1.25 < h - 0.4 do
            local nwin = math.max(2, math.floor((x1 - x0 - 1.2) / 1.85))
            for w = 0, nwin - 1 do
                local wx = x0 + 0.7 + w * ((x1 - x0 - 1.4) / math.max(1, nwin - 1))
                local litChance = 0.46 + 0.12 * math.sin(seed * 3.1 + row * 1.7 + w * 0.6)
                if rand() < litChance then
                    local c = windowColor(base, w)
                    world:glowBox(wx - 0.42, side * 6.24, z, wx + 0.42, side * 6.13, z + 1.05, { c[1], c[2], c[3], 1 }, { glow = 1.2 })
                    -- mullion
                    world:glowBox(wx - 0.035, side * 6.19, z, wx + 0.035, side * 6.10, z + 1.05, { 0.07, 0.09, 0.12, 1 }, { glow = 1.0 })
                else
                    world:glowBox(wx - 0.42, side * 6.22, z, wx + 0.42, side * 6.15, z + 1.05, { 0.07, 0.10, 0.15, 1 }, { glow = 1.0 })
                end
            end
            z = z + floorH
            row = row + 1
        end
        -- vertical neon accent on building edge
        if not opts.noNeon then
            local vx = (opts.flip and (x1 - 0.22) or (x0 + 0.22))
            world:glowBox(vx - 0.07, side * 6.22, 2.9, vx + 0.07, side * 6.12, math.min(h - 0.8, 5.4 + (seed % 3) * 0.9), { ncol[1], ncol[2], ncol[3], 1 }, { glow = 1.45 })
            world:glowBox(x0 + 1.2, side * 6.23, 3.04, x1 - 1.2, side * 6.15, 3.10, { ncol2[1], ncol2[2], ncol2[3], 1 }, { glow = 1.3 })
        end
        -- rooftop clutter
        local rn = 2 + math.floor(rand() * 2)
        for k = 1, rn do
            local rx = x0 + 1.5 + rand() * math.max(1, (x1 - x0 - 3.5))
            local ry = side * (8.5 + rand() * 4.5)
            local bw, bd, bh = 0.7 + rand() * 1.4, 0.7 + rand() * 1.2, 0.6 + rand() * 1.3
            world:addBox(rx, ry - bd * 0.5, h + 0.45, rx + bw, ry + bd * 0.5, h + 0.45 + bh, {
                tex = (k % 2 == 0) and "metal_plate" or "concrete_dark", tile = 1.6, color = { 0.48, 0.53, 0.62, 1 }, collide = false })
        end
        -- antenna
        if seed % 3 == 0 then
            local ax = x0 + (x1 - x0) * 0.68
            world:addBox(ax, side * 10.0, h + 0.45, ax + 0.12, side * 10.12, h + 4.6, { tex = "rust", tile = 1.2, color = { 0.5, 0.54, 0.62, 1 }, collide = false })
            world:glowBox(ax - 0.12, side * 9.88, h + 4.45, ax + 0.24, side * 10.24, h + 4.75, { 1.0, 0.24, 0.2, 1 }, { glow = 1.8 })
            world:addLight(ax, side * 10.0, h + 4.6, { r = 1.0, g = 0.25, b = 0.2, radius = 2.6, intensity = 0.9, flicker = 0.35 })
        end
    end

    local tintA = { 0.62, 0.66, 0.76, 1 }
    local tintB = { 0.54, 0.60, 0.70, 1 }
    local tintC = { 0.58, 0.54, 0.58, 1 }
    -- negative-Y side (left when looking +X)
    local left = {
        { -34, -22, 13.5, "brick", tintA, 3 }, { -22, -11, 9.8, "concrete", tintB, 5 }, { -11, -1, 15.5, "brick", tintC, 2 },
        { -1, 9, 11.2, "concrete_stain", tintA, 4 }, { 9, 20, 16.5, "concrete_dark", tintB, 1 }, { 20, 31, 12.0, "brick", tintC, 3 },
        { 31, 41, 18.5, "concrete", tintA, 0 }, { 41, 52, 13.0, "concrete_dark", tintB, 2 },
    }
    for i, b in ipairs(left) do facade(-1, b[1], b[2], b[3], b[4], b[5], b[6] + i, i, { flip = (i % 2 == 0) }) end
    -- positive-Y side
    local right = {
        { -34, -21, 11.0, "concrete_dark", tintB, 2 }, { -21, -10, 15.0, "brick", tintA, 4 }, { -10, 2, 10.2, "concrete", tintC, 1 },
        { 2, 13, 17.0, "concrete_dark", tintB, 3 }, { 13, 24, 12.6, "brick", tintA, 0 }, { 24, 35, 15.2, "concrete_stain", tintC, 2 },
        { 35, 44, 11.5, "concrete", tintB, 4 }, { 44, 52, 16.0, "brick", tintA, 1 },
    }
    for i, b in ipairs(right) do facade(1, b[1], b[2], b[3], b[4], b[5], b[6] + 20 + i, i + 2, { flip = (i % 2 == 1) }) end

    -- signage and posters
    signAspect(world, "sign_17", -4.2, -6.12, 6.25, 1.15, math.pi / 2, { glow = 1.6 })
    signAspect(world, "sign_q1", 14.5, 6.12, 6.6, 0.95, -math.pi / 2, { glow = 1.5 })
    signAspect(world, "sign_directorate", 6.4, 6.12, 4.15, 0.9, -math.pi / 2, { glow = 1.35 })
    signAspect(world, "sign_danger", 24.5, -6.12, 4.0, 0.95, math.pi / 2, { glow = 1.5 })
    signAspect(world, "sign_q3", 37.0, -6.12, 5.2, 0.85, math.pi / 2, { glow = 1.45 })
    signAspect(world, "sign_q4", 33.0, 6.12, 6.0, 1.0, -math.pi / 2, { glow = 1.5 })
    signAspect(world, "poster_resist_1", 19.2, -6.11, 3.55, 2.2, math.pi / 2, { glow = 0.95 })
    signAspect(world, "poster_silence_1", 1.2, 6.11, 3.6, 2.2, -math.pi / 2, { glow = 0.8 })
    signAspect(world, "poster_silence_2", 27.0, -6.11, 3.4, 2.1, math.pi / 2, { glow = 0.8 })
    signAspect(world, "poster_resist_2", 39.0, 6.11, 3.55, 2.2, -math.pi / 2, { glow = 0.95 })
    signAspect(world, "emblem_directorate", 20.8, 6.12, 4.9, 2.2, -math.pi / 2, { glow = 1.1 })

    -- overhead cables
    local cableColors = { 0.045, 0.055, 0.075 }
    for _, cx in ipairs({ -18, -6, 5, 17, 29, 40 }) do
        local cz = 5.8 + ((cx * 7) % 11) * 0.14
        world:glowBox(cx - 0.035, -6.25, cz, cx + 0.035, 6.25, cz + 0.07, { cableColors[1], cableColors[2], cableColors[3], 1 }, { glow = 1.0 })
        world:glowBox(cx + 0.7 - 0.028, -6.25, cz + 0.35, cx + 0.7 + 0.028, 6.25, cz + 0.41, { cableColors[1], cableColors[2], cableColors[3], 1 }, { glow = 1.0 })
    end

    -- Relay Spire terminating the street
    local sx = 60.0
    local baseL = { 52.8, -9.6, 0 }
    world:addBox(52.8, -9.6, 0, 67.5, -2.9, 10.6, { tex = "concrete_dark", tile = 3.2, color = { 0.52, 0.58, 0.70, 1 }, collide = false })
    world:addBox(52.8, 2.9, 0, 67.5, 9.6, 10.6, { tex = "concrete_dark", tile = 3.2, color = { 0.52, 0.58, 0.70, 1 }, collide = false })
    world:addBox(52.8, -2.9, 6.6, 67.5, 2.9, 10.6, { tex = "concrete_dark", tile = 3.0, color = { 0.48, 0.54, 0.66, 1 }, collide = false })
    -- recessed entrance glow
    world:addBox(54.6, -2.9, 0, 67.5, 2.9, 6.6, { tex = "metal_plate", tile = 2.4, color = { 0.28, 0.32, 0.42, 1 }, collide = false })
    world:glowBox(52.75, -2.5, 0.15, 52.95, -2.25, 6.5, { 0.28, 0.88, 0.96, 1 }, { glow = 1.5 })
    world:glowBox(52.75, 2.25, 0.15, 52.95, 2.5, 6.5, { 0.28, 0.88, 0.96, 1 }, { glow = 1.5 })
    world:glowBox(52.72, -2.4, 6.3, 52.95, 2.4, 6.55, { 1.0, 0.66, 0.3, 1 }, { glow = 1.55 })
    -- vertical ribs on base
    for _, ry in ipairs({ -8.4, -5.6, 5.6, 8.4 }) do
        world:glowBox(52.72, ry - 0.07, 1.0, 52.9, ry + 0.07, 9.8, { 0.24, 0.74, 0.84, 1 }, { glow = 1.25 })
    end
    -- emblem sign facing the street
    signAspect(world, "emblem_relay", 52.70, 0, 8.55, 4.4, math.pi, { glow = 1.5 })
    -- corner beacons on base
    for _, by in ipairs({ -9.0, 9.0 }) do
        world:glowBox(52.7, by - 0.18, 10.2, 52.95, by + 0.18, 10.7, { 1.0, 0.26, 0.22, 1 }, { glow = 1.9 })
    end

    -- spire legs
    local legY = 2.35
    for _, ly in ipairs({ -legY, legY }) do
        for _, lx in ipairs({ -legY, legY }) do
            world:addBox(sx + lx - 0.22, ly - 0.22, 10.6, sx + lx + 0.22, ly + 0.22, 46.0, {
                tex = "metal_plate", tile = 1.8, color = { 0.48, 0.54, 0.68, 1 }, collide = false })
        end
    end
    world:addBox(sx - 0.55, -0.55, 10.6, sx + 0.55, 0.55, 48.4, { tex = "rust", tile = 2.0, color = { 0.46, 0.50, 0.62, 1 }, collide = false })
    for r = 0, 6 do
        local rz = 13.0 + r * 5.4
        local half = legY + 0.18
        world:addBox(sx - half, -half, rz, sx + half, half, rz + 0.28, { tex = "metal_plate", tile = 1.5, color = { 0.42, 0.48, 0.62, 1 }, collide = false })
        -- glowing front edge of each ring
        world:glowBox(sx - half - 0.06, -half, rz + 0.05, sx - half + 0.02, half, rz + 0.19, { 0.28, 0.86, 0.94, 1 }, { glow = 1.45 })
    end
    -- diagonal-ish braces (stepped) on front face
    for i = 0, 5 do
        local z0 = 13.2 + i * 5.4
        world:addBox(sx - legY - 0.12, -legY + i * 0.55, z0, sx - legY + 0.16, -legY + 1.6 + i * 0.55, z0 + 5.0, {
            tex = "metal_plate", tile = 1.6, color = { 0.40, 0.46, 0.60, 1 }, collide = false })
    end
    -- cross arms and dishes near top
    world:addBox(sx - 0.35, -7.4, 38.6, sx + 0.35, 7.4, 39.1, { tex = "metal_plate", tile = 1.6, color = { 0.48, 0.52, 0.64, 1 }, collide = false })
    world:addBox(sx - 0.30, -5.2, 44.2, sx + 0.30, 5.2, 44.65, { tex = "metal_plate", tile = 1.6, color = { 0.48, 0.52, 0.64, 1 }, collide = false })
    for _, ay in ipairs({ -6.9, -4.4, 4.4, 6.9 }) do
        world:glowBox(sx - 0.12, ay - 0.14, 39.15, sx + 0.12, ay + 0.14, 39.5, { 1.0, 0.28, 0.22, 1 }, { glow = 1.85 })
    end
    -- top mast and beacon
    world:addBox(sx - 0.12, -0.12, 48.4, sx + 0.12, 0.12, 53.2, { tex = "rust", tile = 1.2, color = { 0.52, 0.55, 0.68, 1 }, collide = false })
    world:glowBox(sx - 0.34, -0.34, 52.9, sx + 0.34, 0.34, 53.6, { 1.0, 0.24, 0.18, 1 }, { glow = 2.0 })
    -- glowing vertical signal window on mast
    world:glowBox(sx - 0.66, -0.22, 20.5, sx - 0.52, 0.22, 36.5, { 0.34, 0.90, 1.0, 1 }, { glow = 1.55 })
    -- panel arrays on side
    world:addBox(sx + 1.2, -4.6, 28.0, sx + 1.42, -1.2, 33.0, { tex = "corrugated", tile = 1.4, color = { 0.42, 0.48, 0.60, 1 }, collide = false })
    world:addBox(sx + 1.2, 1.2, 28.0, sx + 1.42, 4.6, 33.0, { tex = "corrugated", tile = 1.4, color = { 0.42, 0.48, 0.60, 1 }, collide = false })

    -- skyline pack models (non-colliding, unlit ignored; lit with fog)
    local skyModels = {
        { "city-kit-commercial", "building-skyscraper-a", 74, 24, 0, 62, { 0.30, 0.37, 0.50, 1 }, 0.25 },
        { "city-kit-commercial", "building-skyscraper-b", 82, -24, 0, 70, { 0.28, 0.35, 0.48, 1 }, -0.15 },
        { "city-kit-commercial", "building-skyscraper-c", 62, 38, 0, 56, { 0.30, 0.36, 0.48, 1 }, 0.5 },
        { "city-kit-commercial", "building-skyscraper-d", 58, -40, 0, 58, { 0.27, 0.34, 0.47, 1 }, -0.4 },
        { "city-kit-commercial", "building-skyscraper-e", 96, 2, 0, 78, { 0.26, 0.32, 0.45, 1 }, 0.1 },
        { "city-kit-commercial", "low-detail-building-wide-a", 40, 29, 0, 40, { 0.33, 0.39, 0.51, 1 }, 0.0 },
        { "city-kit-commercial", "low-detail-building-wide-b", 30, -31, 0, 42, { 0.32, 0.38, 0.50, 1 }, 0.0 },
        { "city-kit-commercial", "low-detail-building-c", 14, 33, 0, 34, { 0.34, 0.40, 0.52, 1 }, 0.35 },
        { "city-kit-commercial", "low-detail-building-f", 2, -36, 0, 36, { 0.33, 0.39, 0.51, 1 }, -0.2 },
        { "city-kit-commercial", "low-detail-building-i", -22, 32, 0, 40, { 0.30, 0.36, 0.48, 1 }, 0.2 },
        { "city-kit-commercial", "low-detail-building-j", -24, -35, 0, 42, { 0.30, 0.36, 0.48, 1 }, 0.0 },
        { "city-kit-commercial", "building-skyscraper-c", 92, 40, 0, 80, { 0.25, 0.31, 0.44, 1 }, 0.6 },
        { "city-kit-commercial", "building-skyscraper-a", 88, -44, 0, 74, { 0.25, 0.31, 0.44, 1 }, -0.5 },
        { "city-kit-commercial", "building-skyscraper-b", 70, -62, 0, 66, { 0.26, 0.33, 0.46, 1 }, 0.3 },
        { "city-kit-industrial", "building-r", 48, 26, 0, 26, { 0.38, 0.42, 0.52, 1 }, 0.4 },
        { "city-kit-industrial", "building-n", 46, -27, 0, 24, { 0.38, 0.42, 0.52, 1 }, -0.3 },
        { "city-kit-industrial", "chimney-large", 34, 30, 0, 40, { 0.34, 0.38, 0.46, 1 }, 0.0 },
        { "city-kit-industrial", "chimney-large", 38, -33, 0, 44, { 0.33, 0.37, 0.45, 1 }, 0.0 },
        { "city-kit-industrial", "water-tower", -28, 26, 0, 22, { 0.36, 0.40, 0.50, 1 }, 0.3 },
        { "city-kit-commercial", "building-skyscraper-e", -46, -8, 0, 52, { 0.28, 0.34, 0.46, 1 }, 0.2 },
        { "city-kit-commercial", "building-skyscraper-d", -48, 16, 0, 46, { 0.28, 0.34, 0.46, 1 }, -0.3 },
    }
    for _, sm in ipairs(skyModels) do
        world:model(sm[1], sm[2], sm[3], sm[4], sm[5], { height = sm[6], tint = sm[7], yaw = sm[8] })
    end
    -- glowing window strips on the nearest skyline towers
    local skyWins = {
        { 71.5, 23.0, 16, 22, { 1.0, 0.72, 0.4 } }, { 79.5, -24.5, 20, 26, { 0.55, 0.82, 0.95 } },
        { 59.8, 37.2, 14, 20, { 1.0, 0.72, 0.4 } }, { 55.2, -39.5, 15, 24, { 0.55, 0.82, 0.95 } },
        { 37.5, 28.2, 12, 18, { 1.0, 0.72, 0.4 } }, { 27.6, -30.0, 12, 20, { 0.55, 0.82, 0.95 } },
    }
    for i, sw in ipairs(skyWins) do
        for k = 0, 3 do
            local z = sw[3] + k * 1.6
            local c = sw[5]
            world:glowBox(sw[1] - 0.9, sw[2] - 0.06, z, sw[1] - 0.45 - 0.2 * (k % 2), sw[2] + 0.06, z + 0.55, { c[1] * 0.9, c[2] * 0.9, c[3] * 0.9, 1 }, { glow = 1.25 })
            world:glowBox(sw[1] + 0.25, sw[2] - 0.06, z + 0.4, sw[1] + 0.8, sw[2] + 0.06, z + 0.95, { c[1], c[2], c[3], 1 }, { glow = 1.25 })
        end
    end

    -- street furniture / pack models
    local props = {
        { "city-kit-roads", "dumpster", -2.0, 5.35, 0.05, 1.15, -0.08 },
        { "city-kit-roads", "construction-barrier", 15.0, 4.7, 0.05, 0.95, 0.12 },
        { "city-kit-roads", "construction-barrier", 15.6, 4.1, 0.05, 0.95, -0.18 },
        { "city-kit-roads", "electricity-pole", 8.4, -5.45, 0.05, 5.6, 0.4 },
        { "city-kit-roads", "electricity-pole", 31.0, 5.45, 0.05, 5.8, 1.2 },
        { "city-kit-roads", "construction-light", 25.0, 4.8, 0.05, 2.4, 0.3 },
        { "city-kit-industrial", "shipping-container-b", 39.0, -4.9, 0.05, 2.5, 0.02 },
        { "city-kit-industrial", "shipping-container-a", 46.2, 4.85, 0.05, 2.5, 0.0 },
        { "survival-kit", "barrel", 5.8, 5.25, 0.12, 0.95, 0.0 },
        { "survival-kit", "barrel-open", 4.5, 5.45, 0.12, 0.9, 0.4 },
        { "blaster-kit", "crate-medium", 22.4, -5.0, 0.12, 0.78, 0.35 },
        { "blaster-kit", "crate-small", 21.4, -4.45, 0.12, 0.52, -0.25 },
        { "factory-kit", "box-wide", 27.2, 5.25, 0.12, 0.85, 0.1 },
        { "blaster-kit", "crate-small", 35.0, 4.55, 0.12, 0.56, 0.5 },
        { "mini-characters", "character-soldier", 44.0, 2.4, 0.1, 1.9, -1.6 },
        { "mini-characters", "character-soldier", 43.1, 3.1, 0.1, 1.9, -1.3 },
        { "survival-kit", "barrel", 49.0, -4.9, 0.12, 0.95, 0.0 },
    }
    for i, pr in ipairs(props) do
        local tint = { 0.62, 0.68, 0.80, 1 }
        if i <= 2 then tint = { 0.50, 0.58, 0.70, 1 } end
        world:model(pr[1], pr[2], pr[3], pr[4], pr[5], { height = pr[6], yaw = pr[7], tint = tint })
    end
    -- burning barrel glow
    world:glowBox(4.55, 5.28, 0.95, 5.25, 5.72, 1.28, { 1.0, 0.48, 0.16, 1 }, { glow = 1.8 })

    -- street lamps (manufactured poles + arms + glow heads)
    local lampX = { -12, 0, 12, 24, 36, 46 }
    for i, lx in ipairs(lampX) do
        local side = (i % 2 == 0) and 1 or -1
        local ly = side * 5.62
        local poleCol = { 0.36, 0.42, 0.52, 1 }
        world:addBox(lx - 0.09, ly - 0.09, 0.1, lx + 0.09, ly + 0.09, 5.25, { tex = "metal_plate", tile = 1.2, color = poleCol, collide = false })
        world:addBox(lx - 0.06, ly - side * 0.9, 5.1, lx + 0.06, ly, 5.22, { tex = "metal_plate", tile = 1.2, color = poleCol, collide = false })
        local hy = ly - side * 0.95
        world:glowBox(lx - 0.34, hy - 0.16, 4.98, lx + 0.34, hy + 0.16, 5.10, { 1.0, 0.70, 0.34, 1 }, { glow = 1.85 })
        world:addLight(lx, hy, 4.95, { r = 1.0, g = 0.66, b = 0.34, radius = 5.6, intensity = 1.3, flicker = 0.07 })
    end
    -- neon spill lights
    world:addLight(-4.5, -5.7, 3.2, { r = 0.30, g = 0.84, b = 0.95, radius = 5.2, intensity = 1.1 })
    world:addLight(8.2, 5.7, 3.4, { r = 1.0, g = 0.34, b = 0.42, radius = 5.0, intensity = 1.0 })
    world:addLight(20.0, -5.7, 3.4, { r = 0.30, g = 0.84, b = 0.95, radius = 5.0, intensity = 1.0 })
    world:addLight(33.0, 5.7, 3.6, { r = 1.0, g = 0.56, b = 0.28, radius = 5.2, intensity = 1.0 })
    world:addLight(5.0, 5.5, 1.3, { r = 1.0, g = 0.52, b = 0.20, radius = 3.6, intensity = 1.35, flicker = 0.35 })
    -- spire beacons
    world:addLight(sx, 0, 53.2, { r = 1.0, g = 0.24, b = 0.18, radius = 8.0, intensity = 1.9, flicker = 0.15 })
    world:addLight(sx - 0.6, 0, 28.0, { r = 0.30, g = 0.86, b = 1.0, radius = 7.0, intensity = 1.35 })
    world:addLight(52.4, 0, 8.6, { r = 1.0, g = 0.64, b = 0.30, radius = 6.8, intensity = 1.25 })
    world:addLight(52.3, 0, 3.1, { r = 0.30, g = 0.86, b = 1.0, radius = 5.6, intensity = 1.15 })
    world:addLight(sx, -7.0, 39.3, { r = 1.0, g = 0.28, b = 0.2, radius = 4.0, intensity = 1.2, flicker = 0.2 })
    world:addLight(sx, 7.0, 39.3, { r = 1.0, g = 0.28, b = 0.2, radius = 4.0, intensity = 1.2, flicker = 0.2 })

    return world
end

function TitleScene.enter(game)
    local old = game.world
    if old and old ~= game.titleWorld then pcall(old.destroy, old) end
    local world = buildWorld()
    world:finalize()
    game.world = world
    game.titleWorld = world
    game.player = nil
    game.boss = nil
    Gfx.env = world.env
    FX.reset()
    FX.init(game)
    FX.setWeather("rain", 110)
    Audio.music("title", 0.95)
    Audio.amb("rain", 0.5)
    game.cam = game.cam or Camera.new(-15, 0, 3.25, 0, 0)
    game.state = "title"
    game.cine = nil
    game.cineCam = nil
    game.cardTimer = 0
    game.card = nil
    game.letterbox = 0
    game.letterboxTarget = 0
    game.marker = nil
    game.objectiveKey = nil
    game.prompt = nil
    TitleScene.update(game, 0)
end

function TitleScene.update(game, dt)
    local world = game.world
    local cam = game.cam
    if not world or not cam then return end
    world.time = world.time + dt
    local t = game.time or 0
    local cx = -15.2 + math.sin(t * 0.043) * 2.1
    local cy = math.sin(t * 0.036 + 0.4) * 2.35
    local cz = 3.20 + math.sin(t * 0.057) * 0.32
    local tx = 29.0 + math.sin(t * 0.031) * 2.0
    local ty = 0.4 + math.sin(t * 0.041 + 0.7) * 1.3
    local tz = 7.6 + math.sin(t * 0.047) * 0.7
    cam.x, cam.y, cam.z = cx, cy, cz
    cam.yaw, cam.pitch = cam:dirToAngles(tx - cx, ty - cy, tz - cz)
    cam.fov = 63
    cam.zoom = 1
    cam.shake = 0
    cam.bobAmp = 0
    cam.recoilPitch, cam.recoilYaw = 0, 0
    cam:update(dt)
    cam:apply(dt, g3d)
    Gfx.cam = cam
    Gfx.lights = world.lights
    Gfx.lightTime = t
    local env = world.env
    env.camPos[1], env.camPos[2], env.camPos[3] = cam.x, cam.y, cam.z
    env.flashOn = 0
    Gfx.applyEnv(env, cam)
    -- pulsing spire beacon
    if world.lights and world.lights[#world.lights] then
        local l = world.lights[#world.lights - 2]
        if l then l.intensity = 1.6 + 0.35 * math.sin(t * 2.3) end
    end
end

return TitleScene