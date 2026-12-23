-- Cinderline 17 — Zone 4: Relay Spire (rooftop broadcast arena, boss Warden).
-- Spawn on a skybridge west, main arena east with broadcast console, spire tower
-- at the north-east, dense skyline ring outside. Centre kept open for the boss.

local FX = require("src.fx")
local Audio = require("src.audio")
local A = require("src.assets")
local M = require("src.meshgen")

local FLOOR = 0.2

-- Shared state (reset in build so a replayed zone starts clean).
local bossSpawned = false
local wardenHandled = false -- World:event sets flags[id]=true before onEvent runs, so the handler needs its own latch
local broadcastDone = false
local consoleLight = nil
local beaconLights = {}
local sparkTimer = 0

local BARRIER_Z2 = FLOOR + 4.2

local function barrier(world, x1, y1, x2, y2)
    return world:addBox(x1, y1, -0.2, x2, y2, BARRIER_Z2, { visible = false, collide = true, tag = "barrier" })
end

local function glow(world, x1, y1, z1, x2, y2, z2, color, glowAmt)
    return world:glowBox(x1, y1, z1, x2, y2, z2, color, { glow = glowAmt or 1.2 })
end

local function hash(n)
    local v = math.sin(n * 127.1 + 311.7) * 43758.5453
    return math.abs(v - math.floor(v))
end

-- Satellite dish built from a tapered cylinder (no dish pack model exists):
-- shallow reflector + rear hub + feed arm with tip, tilted up toward the sky.
local function makeDish(world, x, y, z, radius, tilt, yaw)
    local depth = radius * 0.34
    local verts = {}
    M.pushCylinder(verts, 0, 0, 0, depth, radius * 0.22, radius, {
        segments = 18, tile = 1.1, color = { 0.70, 0.76, 0.83, 1 },
    })
    M.merge(verts,
        M.box(-radius * 0.18, -radius * 0.18, -radius * 0.22, radius * 0.18, radius * 0.18, depth * 0.4,
            { color = { 0.38, 0.42, 0.48, 1 }, tile = 1 }),
        M.box(-0.05, -0.05, depth * 0.45, 0.05, 0.05, radius * 0.78,
            { color = { 0.45, 0.48, 0.54, 1 }, tile = 1 }),
        M.box(-0.15, -0.15, radius * 0.72, 0.15, 0.15, radius * 0.9,
            { color = { 0.95, 0.62, 0.22, 1 }, tile = 1 }))
    local model = A.modelFromVerts(verts, A.fallbackImage(0.82, 0.87, 0.91))
    if not model then return nil end
    model:setTranslation(x, y, z)
    model:setRotation(0, tilt or 0.85, yaw or 0)
    return world:addModel(model, { tint = { 0.85, 0.9, 0.96, 1 } })
end

return {
    meta = {
        index = 4,
        id = "relay_spire",
        vi_title = "THÁP TRUYỀN PHÁT",
        en_title = "RELAY SPIRE",
        subtitle = "Đỉnh tháp của Đài phát — Warden đang chặn đường sóng",
        spawn = { x = -24, y = 0, z = 0.2, yaw = 0, pitch = 0 },
        music = "zone4",
        amb = "wind",
        weather = "embers",
        weatherCount = 36,
        objective = "ch4_reach",
        radioStart = { "ch4_start" },
        env = {
            fogColor = { 0.050, 0.080, 0.115 },
            fogDensity = 0.014,
            fogStart = 14,
            ambient = { 0.40, 0.47, 0.58 },
            sunDir = { 0.85, 0.35, 0.25 },
            sunColor = { 0.72, 0.50, 0.36 },
        },
        endingCam = {
            { x = -9, y = -8, z = 6.5, tx = 20, ty = 0, tz = 3.5, fov = 54, dur = 6 },
            { x = 19, y = 11, z = 4.2, tx = 23, ty = 0, tz = 1.8, fov = 56, dur = 6 },
            { x = 2, y = -14, z = 9.5, tx = 22, ty = 0, tz = 4.0, fov = 58, dur = 6 },
            { x = -18, y = 0, z = 8.0, tx = 23, ty = 0, tz = 2.5, fov = 48, dur = 6 },
        },
    },

    build = function(world)
        bossSpawned = false
        wardenHandled = false
        broadcastDone = false
        consoleLight = nil
        beaconLights = {}
        sparkTimer = 0
        world.flags.boss_spawned = false
        world.flags.warden_dead = false
        world.flags.broadcast_open = false
        world.flags.broadcast_done = false

        local darkTint = { 0.42, 0.50, 0.62, 1 }

        ---------------------------------------------------------------- floors
        -- Skybridge (spawn terrace) x -27..-13.8, y -4.3..4.3.
        world:floor(-27, -4.3, -13.8, 4.3, FLOOR, { tex = "metal_plate", tile = 3.0, color = darkTint })
        -- Main arena floor x -14..27, y -19..19.
        world:floor(-14, -19, 27, 19, FLOOR, { tex = "concrete_dark", tile = 3.5, color = { 0.55, 0.60, 0.68, 1 } })
        -- Metal deck panel inset in the centre (flush, same top height).
        world:addBox(-9, -8.5, FLOOR - 0.02, 17, 8.5, FLOOR + 0.015,
            { tex = "metal_plate", tile = 3.0, collide = false, color = { 0.62, 0.66, 0.72, 1 } })
        -- Building mass under the rooftop + bridge support tower (seen over the parapet).
        world:addBox(-14, -19, -37.6, 27, 19, -0.21, { tex = "brick", tile = 4, collide = false, color = { 0.40, 0.44, 0.52, 1 } })
        world:addBox(-26.5, -3.6, -37.6, -15, 3.6, -0.21, { tex = "concrete_dark", tile = 4, collide = false, color = darkTint })
        -- Bridge under-fin ribs.
        for _, fx in ipairs({ -24, -20.5, -17 }) do
            for _, fy in ipairs({ -4.45, 4.45 }) do
                world:addBox(fx - 0.2, fy - 0.15, -3.2, fx + 0.2, fy + 0.15, -0.2,
                    { tex = "corrugated", tile = 2, collide = false, color = darkTint })
            end
        end
        -- Far-below city ground plane the skyline sits on.
        world:floor(-140, -120, 160, 120, -37.6, { tex = "asphalt", tile = 9, collide = false, color = { 0.34, 0.39, 0.48, 1 } })

        ------------------------------------------------------- parapets + barriers
        local parTex = { tex = "concrete", tile = 2.5, color = { 0.52, 0.57, 0.66, 1 } }
        local capTex = { tex = "metal_plate", tile = 2.5, color = { 0.60, 0.64, 0.70, 1 } }
        -- Visible low parapets (1.1 m above floor), metal caps, teal inner glow strips.
        world:addBox(-14, 18.6, FLOOR, 27, 19.0, FLOOR + 1.1, parTex)          -- north
        world:addBox(-14, -19.0, FLOOR, 27, -18.6, FLOOR + 1.1, parTex)        -- south
        world:addBox(26.6, -19, FLOOR, 27.0, 19, FLOOR + 1.1, parTex)          -- east
        world:addBox(-14, -19, FLOOR, -13.6, -4.0, FLOOR + 1.1, parTex)        -- west (bridge gap)
        world:addBox(-14, 4.0, FLOOR, -13.6, 19, FLOOR + 1.1, parTex)
        world:addBox(-14, 18.5, FLOOR + 1.1, 27, 19.1, FLOOR + 1.22, capTex)
        world:addBox(-14, -19.1, FLOOR + 1.1, 27, -18.5, FLOOR + 1.22, capTex)
        world:addBox(26.5, -19.1, FLOOR + 1.1, 27.1, 19.1, FLOOR + 1.22, capTex)
        glow(world, -13.8, 18.52, FLOOR + 0.82, 26.8, 18.60, FLOOR + 0.96, { 0.16, 0.52, 0.56 }, 1.0)
        glow(world, -13.8, -18.60, FLOOR + 0.82, 26.8, -18.52, FLOOR + 0.96, { 0.16, 0.52, 0.56 }, 1.0)
        glow(world, 26.52, -18.8, FLOOR + 0.82, 26.60, 18.8, FLOOR + 0.96, { 0.16, 0.52, 0.56 }, 1.0)
        -- Corner posts with amber caps.
        for _, c in ipairs({ { -13.8, 18.8 }, { -13.8, -18.8 }, { 26.8, 18.8 }, { 26.8, -18.8 } }) do
            world:addBox(c[1] - 0.28, c[2] - 0.28, FLOOR, c[1] + 0.28, c[2] + 0.28, FLOOR + 1.7,
                { tex = "metal_plate", tile = 1.5, color = { 0.55, 0.58, 0.64, 1 } })
            glow(world, c[1] - 0.2, c[2] - 0.2, FLOOR + 1.7, c[1] + 0.2, c[2] + 0.2, FLOOR + 1.92, { 1.0, 0.62, 0.22 }, 1.5)
        end
        world:addLight(-13.8, 18.8, FLOOR + 2.1, { r = 1.0, g = 0.62, b = 0.26, radius = 9, intensity = 0.85 })
        world:addLight(26.8, -18.8, FLOOR + 2.1, { r = 1.0, g = 0.62, b = 0.26, radius = 9, intensity = 0.85 })

        -- Invisible tall barriers on every outer edge (west leaves the bridge opening).
        barrier(world, -14, 18.9, 27.4, 19.4)
        barrier(world, -14, -19.4, 27.4, -18.9)
        barrier(world, 26.9, -19.4, 27.4, 19.4)
        barrier(world, -14.4, -19, -13.9, -4.0)
        barrier(world, -14.4, 4.0, -13.9, 19)
        barrier(world, -27.4, -4.5, -27.0, 4.5)       -- behind spawn
        barrier(world, -27, 4.0, -13.9, 4.5)          -- bridge north
        barrier(world, -27, -4.5, -13.9, -4.0)        -- bridge south

        ------------------------------------------------------- skybridge dressing
        -- Visible railings: top + mid rails on posts along both bridge sides.
        for _, side in ipairs({ -1, 1 }) do
            local ry = side * 4.15
            world:addBox(-27, ry - 0.09, FLOOR + 0.95, -13.8, ry + 0.09, FLOOR + 1.12,
                { tex = "metal_plate", tile = 2, color = { 0.62, 0.66, 0.72, 1 } })
            world:addBox(-27, ry - 0.06, FLOOR + 0.5, -13.8, ry + 0.06, FLOOR + 0.62,
                { tex = "metal_plate", tile = 2, color = { 0.48, 0.52, 0.58, 1 } })
            glow(world, -26.8, ry - side * 0.22, FLOOR + 1.12, -14, ry - side * 0.14, FLOOR + 1.19, { 0.14, 0.45, 0.5 }, 0.9)
            for i = 0, 6 do
                local px = -26.5 + i * 2.1
                world:addBox(px - 0.07, ry - 0.07, FLOOR, px + 0.07, ry + 0.07, FLOOR + 1.0,
                    { tex = "metal_plate", tile = 1, collide = false, color = { 0.5, 0.54, 0.6, 1 } })
            end
        end
        -- Overhead conduit runs above the bridge.
        for _, side in ipairs({ -1, 1 }) do
            world:addBox(-26.8, side * 3.6 - 0.08, FLOOR + 3.5, -14, side * 3.6 + 0.08, FLOOR + 3.62,
                { tex = "rust", tile = 2, collide = false, color = { 0.45, 0.46, 0.5, 1 } })
        end
        -- Spawn pad outline + chevron strips guiding the player east.
        glow(world, -25.2, -1.6, FLOOR + 0.01, -22.8, -1.35, FLOOR + 0.045, { 0.9, 0.58, 0.2 }, 1.0)
        glow(world, -25.2, 1.35, FLOOR + 0.01, -22.8, 1.6, FLOOR + 0.045, { 0.9, 0.58, 0.2 }, 1.0)
        glow(world, -25.2, -1.6, FLOOR + 0.01, -24.95, 1.6, FLOOR + 0.045, { 0.9, 0.58, 0.2 }, 1.0)
        for _, cx in ipairs({ -19.5, -16.5 }) do
            glow(world, cx, -1.7, FLOOR + 0.01, cx + 0.35, 0, FLOOR + 0.045, { 0.18, 0.6, 0.62 }, 0.9)
            glow(world, cx, 0, FLOOR + 0.01, cx + 0.35, 1.7, FLOOR + 0.045, { 0.18, 0.6, 0.62 }, 0.9)
        end
        -- Bridge work lights.
        world:addLight(-22, 0, FLOOR + 3.1, { r = 0.72, g = 0.84, b = 1.0, radius = 8, intensity = 0.9 })
        world:addLight(-15.5, 0, FLOOR + 3.1, { r = 0.72, g = 0.84, b = 1.0, radius = 8, intensity = 0.9 })
        glow(world, -22.3, -0.3, FLOOR + 3.35, -21.7, 0.3, FLOOR + 3.48, { 0.75, 0.88, 1.0 }, 1.3)
        glow(world, -15.8, -0.3, FLOOR + 3.35, -15.2, 0.3, FLOOR + 3.48, { 0.75, 0.88, 1.0 }, 1.3)

        ------------------------------------------------------- entrance arch (x ~ -14)
        for _, py in ipairs({ -4.35, 4.35 }) do
            world:addBox(-14.25, py - 0.32, FLOOR, -13.65, py + 0.32, FLOOR + 4.6,
                { tex = "metal_plate", tile = 2, color = { 0.55, 0.59, 0.66, 1 } })
            glow(world, -14.3, py - 0.34, FLOOR + 4.6, -13.6, py + 0.34, FLOOR + 4.78, { 1.0, 0.6, 0.22 }, 1.4)
        end
        world:addBox(-14.25, -4.7, FLOOR + 3.85, -13.65, 4.7, FLOOR + 4.95,
            { tex = "corrugated", tile = 2.5, color = { 0.48, 0.52, 0.58, 1 } })
        world:sign("sign_q4", -14.32, 0, FLOOR + 4.4, 4.2, 1.05, math.pi)   -- faces arriving player (-X)
        world:sign("sign_q4", -13.58, 0, FLOOR + 4.4, 4.2, 1.05, 0)          -- faces arena (+X)
        world:sign("emblem_directorate", -14.32, 0, FLOOR + 2.6, 1.6, 1.6, math.pi)
        world:addLight(-13.9, 0, FLOOR + 3.6, { r = 1.0, g = 0.66, b = 0.3, radius = 9, intensity = 0.95, flicker = 0.12 })

        ------------------------------------------------------- floor markings (arena)
        glow(world, -10, 13.8, FLOOR + 0.01, 20, 14.05, FLOOR + 0.04, { 0.14, 0.42, 0.46 }, 0.85)
        glow(world, -10, -14.05, FLOOR + 0.01, 20, -13.8, FLOOR + 0.04, { 0.14, 0.42, 0.46 }, 0.85)
        glow(world, -10, -14.05, FLOOR + 0.01, -9.75, 14.05, FLOOR + 0.04, { 0.14, 0.42, 0.46 }, 0.85)
        glow(world, 19.75, -14.05, FLOOR + 0.01, 20, 14.05, FLOOR + 0.04, { 0.14, 0.42, 0.46 }, 0.85)
        for i = 1, 5 do -- hazard dashes on the console approach
            local hx = 14.5 + i * 1.4
            glow(world, hx, -1.9, FLOOR + 0.01, hx + 0.55, -1.55, FLOOR + 0.04, { 0.85, 0.55, 0.16 }, 0.9)
            glow(world, hx, 1.55, FLOOR + 0.01, hx + 0.55, 1.9, FLOOR + 0.04, { 0.85, 0.55, 0.16 }, 0.9)
        end

        ------------------------------------------------------- cover (perimeter, centre open)
        local function makeCover(cx, cy, w, d, h, tex)
            world:addBox(cx - w * 0.5, cy - d * 0.5, FLOOR, cx + w * 0.5, cy + d * 0.5, FLOOR + h,
                { tex = tex or "metal_plate", tile = 2, color = { 0.56, 0.60, 0.66, 1 } })
            world:addBox(cx - w * 0.5 - 0.06, cy - d * 0.5 - 0.06, FLOOR + h, cx + w * 0.5 + 0.06, cy + d * 0.5 + 0.06, FLOOR + h + 0.1,
                { tex = "rust", tile = 1.5, color = { 0.52, 0.5, 0.48, 1 } })
            local faceY = cy > 0 and (cy - d * 0.5 - 0.09) or (cy + d * 0.5 + 0.02)
            glow(world, cx - w * 0.42, faceY, FLOOR + h - 0.22, cx + w * 0.42, faceY + 0.07, FLOOR + h - 0.06, { 0.9, 0.58, 0.2 }, 1.0)
        end
        makeCover(0, -10, 3.2, 1.4, 1.15, "metal_plate")
        makeCover(0, 10, 3.2, 1.4, 1.15, "metal_plate")
        makeCover(8, -12.5, 2.6, 1.6, 1.3, "rust")
        makeCover(8, 12.5, 2.6, 1.6, 1.3, "rust")
        makeCover(-6, -6.5, 2.4, 1.3, 1.1, "corrugated")
        makeCover(-6, 6.5, 2.4, 1.3, 1.1, "corrugated")
        makeCover(19, -9.5, 3.0, 1.4, 1.2, "metal_plate")
        makeCover(-10.5, 12, 2.2, 1.4, 1.15, "concrete_dark")
        makeCover(-10.5, -12, 2.2, 1.4, 1.15, "concrete_dark")
        world:model("blaster-kit", "crate-wide", 0, -10, FLOOR + 1.25, { height = 0.7, yaw = 0.3, tint = { 0.6, 0.62, 0.66, 1 } })
        world:model("blaster-kit", "crate-wide", 0, 10, FLOOR + 1.25, { height = 0.7, yaw = -0.2, tint = { 0.6, 0.62, 0.66, 1 } })
        world:addLight(0, -10, FLOOR + 2.1, { r = 1.0, g = 0.68, b = 0.34, radius = 7.5, intensity = 0.65 })
        world:addLight(0, 10, FLOOR + 2.1, { r = 1.0, g = 0.68, b = 0.34, radius = 7.5, intensity = 0.65 })

        -- Low vent stacks at the west corners.
        for _, vy in ipairs({ -15.5, 15.5 }) do
            world:addBox(-11.4, vy - 0.55, FLOOR, -10.3, vy + 0.55, FLOOR + 2.3,
                { tex = "corrugated", tile = 1.5, color = { 0.5, 0.54, 0.6, 1 } })
            world:addBox(-11.65, vy - 0.7, FLOOR + 2.3, -10.05, vy + 0.7, FLOOR + 2.5,
                { tex = "rust", tile = 1.5, color = { 0.52, 0.5, 0.48, 1 } })
            glow(world, -10.95, vy - 0.18, FLOOR + 2.5, -10.75, vy + 0.18, FLOOR + 2.66, { 1.0, 0.3, 0.16 }, 1.3)
        end

        ------------------------------------------------------- lamp poles (north/south runs)
        local function makeLamp(x, y, armDir)
            world:addBox(x - 0.09, y - 0.09, FLOOR, x + 0.09, y + 0.09, FLOOR + 3.1,
                { tex = "metal_plate", tile = 1, color = { 0.5, 0.54, 0.6, 1 } })
            world:addBox(x - 0.07, math.min(y, y + armDir * 1.1), FLOOR + 3.0, x + 0.07, math.max(y, y + armDir * 1.1), FLOOR + 3.14,
                { tex = "metal_plate", tile = 1, collide = false, color = { 0.5, 0.54, 0.6, 1 } })
            local hy = y + armDir * 1.05
            glow(world, x - 0.3, hy - 0.16, FLOOR + 2.92, x + 0.3, hy + 0.16, FLOOR + 3.06, { 0.78, 0.9, 1.0 }, 1.35)
            world:addLight(x, hy, FLOOR + 2.9, { r = 0.74, g = 0.86, b = 1.0, radius = 10, intensity = 0.95 })
        end
        makeLamp(-8, 18.1, -1)
        makeLamp(-8, -18.1, 1)
        makeLamp(10, 18.1, -1)
        makeLamp(10, -18.1, 1)

        ------------------------------------------------------- equipment cabinets + posters
        world:addBox(-4.5, 17.0, FLOOR, -1.3, 18.5, FLOOR + 2.3, { tex = "corrugated", tile = 2, color = { 0.5, 0.54, 0.6, 1 } })
        world:sign("poster_resist_1", -2.9, 16.93, FLOOR + 1.25, 1.2, 1.8, -math.pi / 2)
        world:addBox(2.5, -18.5, FLOOR, 5.7, -17.0, FLOOR + 2.3, { tex = "corrugated", tile = 2, color = { 0.5, 0.54, 0.6, 1 } })
        world:sign("poster_silence_1", 4.1, -16.93, FLOOR + 1.25, 1.2, 1.8, math.pi / 2)
        world:addBox(-12.5, 5.6, FLOOR, -11.3, 6.8, FLOOR + 2.0, { tex = "metal_plate", tile = 2, color = { 0.52, 0.56, 0.62, 1 } })
        world:sign("poster_resist_2", -11.23, 6.2, FLOOR + 1.15, 1.2, 1.8, 0)
        world:addBox(-12.5, -6.8, FLOOR, -11.3, -5.6, FLOOR + 2.0, { tex = "metal_plate", tile = 2, color = { 0.52, 0.56, 0.62, 1 } })
        world:sign("poster_silence_2", -11.23, -6.2, FLOOR + 1.15, 1.2, 1.8, 0)
        -- Small amber cabinet lights.
        world:addLight(-2.9, 16.4, FLOOR + 2.0, { r = 1.0, g = 0.66, b = 0.3, radius = 6, intensity = 0.55, flicker = 0.25 })

        ------------------------------------------------------- spire tower (14, 12)
        local sx, sy = 14, 12
        local beamXs, beamYs = { sx - 1.15, sx + 1.15 }, { sy - 1.15, sy + 1.15 }
        for _, bx in ipairs(beamXs) do
            for _, by in ipairs(beamYs) do
                world:addBox(bx - 0.19, by - 0.19, FLOOR, bx + 0.19, by + 0.19, FLOOR + 15.2,
                    { tex = "metal_plate", tile = 2.5, color = { 0.52, 0.56, 0.63, 1 } })
            end
        end
        -- Horizontal rings every 3 m + stepped diagonal braces on west/south faces.
        for lvl = 1, 5 do
            local lz = FLOOR + lvl * 3.0
            world:addBox(sx - 1.3, sy - 1.32, lz - 0.09, sx + 1.3, sy - 1.06, lz + 0.09, { tex = "rust", tile = 1.5, collide = false, color = { 0.5, 0.5, 0.52, 1 } })
            world:addBox(sx - 1.3, sy + 1.06, lz - 0.09, sx + 1.3, sy + 1.32, lz + 0.09, { tex = "rust", tile = 1.5, collide = false, color = { 0.5, 0.5, 0.52, 1 } })
            world:addBox(sx - 1.32, sy - 1.3, lz - 0.09, sx - 1.06, sy + 1.3, lz + 0.09, { tex = "rust", tile = 1.5, collide = false, color = { 0.5, 0.5, 0.52, 1 } })
            world:addBox(sx + 1.06, sy - 1.3, lz - 0.09, sx + 1.32, sy + 1.3, lz + 0.09, { tex = "rust", tile = 1.5, collide = false, color = { 0.5, 0.5, 0.52, 1 } })
            local z0 = FLOOR + (lvl - 1) * 3.0
            for s = 0, 8 do
                local t = s / 8
                local dy = (sy - 1.15) + t * 2.3
                world:addBox(sx - 1.24, dy - 0.2, z0 + t * 3.0, sx - 1.06, dy + 0.2, z0 + t * 3.0 + 0.42,
                    { tex = "metal_plate", tile = 1, collide = false, color = { 0.58, 0.6, 0.64, 1 } })
                local dx = (sx - 1.15) + t * 2.3
                world:addBox(dx - 0.2, sy - 1.24, z0 + (1 - t) * 3.0, dx + 0.2, sy - 1.06, z0 + (1 - t) * 3.0 + 0.42,
                    { tex = "metal_plate", tile = 1, collide = false, color = { 0.58, 0.6, 0.64, 1 } })
            end
        end
        -- Base equipment box + Directorate sign facing the arena (-X).
        world:addBox(sx - 1.3, sy - 1.3, FLOOR, sx + 1.3, sy + 1.3, FLOOR + 0.7,
            { tex = "concrete_dark", tile = 2, color = { 0.48, 0.52, 0.58, 1 } })
        world:addBox(sx - 1.45, sy - 1.2, FLOOR + 1.6, sx - 1.32, sy + 1.2, FLOOR + 3.3,
            { tex = "metal_plate", tile = 2, collide = false, color = { 0.54, 0.58, 0.64, 1 } })
        world:sign("sign_directorate", sx - 1.5, sy, FLOOR + 2.45, 3.2, 0.8, math.pi)
        -- Top platform, mast, cross-arms, beacons.
        world:addBox(sx - 2.0, sy - 2.0, FLOOR + 15.0, sx + 2.0, sy + 2.0, FLOOR + 15.35,
            { tex = "metal_plate", tile = 2.5, color = { 0.56, 0.6, 0.66, 1 } })
        glow(world, sx - 2.0, sy - 2.06, FLOOR + 15.1, sx + 2.0, sy - 1.94, FLOOR + 15.28, { 1.0, 0.62, 0.22 }, 1.1)
        glow(world, sx - 2.0, sy + 1.94, FLOOR + 15.1, sx + 2.0, sy + 2.06, FLOOR + 15.28, { 1.0, 0.62, 0.22 }, 1.1)
        world:addBox(sx - 0.14, sy - 0.14, FLOOR + 15.3, sx + 0.14, sy + 0.14, FLOOR + 21.6,
            { tex = "metal_plate", tile = 2, collide = false, color = { 0.6, 0.64, 0.7, 1 } })
        world:addBox(sx - 0.09, sy - 2.3, FLOOR + 19.6, sx + 0.09, sy + 2.3, FLOOR + 19.78,
            { tex = "metal_plate", tile = 1.5, collide = false, color = { 0.6, 0.64, 0.7, 1 } })
        world:addBox(sx - 2.3, sy - 0.09, FLOOR + 18.4, sx + 2.3, sy + 0.09, FLOOR + 18.58,
            { tex = "metal_plate", tile = 1.5, collide = false, color = { 0.6, 0.64, 0.7, 1 } })
        world:addBox(sx - 0.09, sy - 1.5, FLOOR + 20.8, sx + 0.09, sy + 1.5, FLOOR + 20.94,
            { tex = "metal_plate", tile = 1.5, collide = false, color = { 0.6, 0.64, 0.7, 1 } })
        glow(world, sx - 0.22, sy - 0.22, FLOOR + 21.6, sx + 0.22, sy + 0.22, FLOOR + 22.0, { 1.0, 0.16, 0.1 }, 1.8)
        glow(world, sx - 0.18, sy - 0.18, FLOOR + 17.6, sx + 0.18, sy + 0.18, FLOOR + 17.85, { 1.0, 0.3, 0.14 }, 1.5)
        beaconLights[#beaconLights + 1] = world:addLight(sx, sy, FLOOR + 21.8,
            { r = 1.0, g = 0.22, b = 0.12, radius = 13, intensity = 1.15, flicker = 0.3 })
        beaconLights[#beaconLights + 1] = world:addLight(sx, sy, FLOOR + 10,
            { r = 1.0, g = 0.4, b = 0.2, radius = 9, intensity = 0.8, flicker = 0.2 })
        -- Cable tray from spire base toward the east parapet.
        world:addBox(sx + 1.3, sy - 0.3, FLOOR + 0.05, 26.4, sy - 0.05, FLOOR + 0.2,
            { tex = "rust", tile = 2, collide = false, color = { 0.48, 0.48, 0.5, 1 } })

        ------------------------------------------------------- antenna masts
        local function makeMast(mx, my, h)
            world:addBox(mx - 0.65, my - 0.65, FLOOR, mx + 0.65, my + 0.65, FLOOR + 0.8,
                { tex = "concrete_dark", tile = 1.5, color = { 0.5, 0.54, 0.6, 1 } })
            world:addBox(mx - 0.12, my - 0.12, FLOOR + 0.8, mx + 0.12, my + 0.12, FLOOR + h,
                { tex = "metal_plate", tile = 2, color = { 0.58, 0.62, 0.68, 1 } })
            for i, az in ipairs({ 0.62, 0.8, 0.95 }) do
                local len = 2.6 - (i - 1) * 0.6
                world:addBox(mx - 0.07, my - len * 0.5, FLOOR + h * az, mx + 0.07, my + len * 0.5, FLOOR + h * az + 0.14,
                    { tex = "metal_plate", tile = 1.5, collide = false, color = { 0.58, 0.62, 0.68, 1 } })
            end
            glow(world, mx - 0.16, my - 0.16, FLOOR + h, mx + 0.16, my + 0.16, FLOOR + h + 0.3, { 1.0, 0.2, 0.12 }, 1.6)
            beaconLights[#beaconLights + 1] = world:addLight(mx, my, FLOOR + h + 0.3,
                { r = 1.0, g = 0.26, b = 0.14, radius = 8, intensity = 0.75, flicker = 0.35 })
        end
        makeMast(-10, -16, 6.8)
        makeMast(6, 17, 7.6)
        makeMast(24.8, 16.0, 6.8)

        ------------------------------------------------------- dishes
        -- Freestanding dish pedestal south-east of the spire.
        world:addBox(16.8, 9.8, FLOOR, 18.2, 11.2, FLOOR + 4.0,
            { tex = "concrete_dark", tile = 2, color = { 0.5, 0.54, 0.6, 1 } })
        world:addBox(17.15, 10.15, FLOOR + 4.0, 17.85, 10.85, FLOOR + 4.55,
            { tex = "metal_plate", tile = 1.5, color = { 0.58, 0.62, 0.68, 1 } })
        makeDish(world, 17.5, 10.5, FLOOR + 4.55, 1.7, 0.9, 0.4)
        -- Small dish on the north mast arm.
        world:addBox(5.3, 16.55, FLOOR + 4.9, 6.0, 17.0, FLOOR + 5.05,
            { tex = "metal_plate", tile = 1.5, collide = false, color = { 0.58, 0.62, 0.68, 1 } })
        makeDish(world, 5.65, 16.8, FLOOR + 5.05, 1.0, 1.0, -0.5)
        -- Dish on top of the console backing frame (added below, coords known).

        ------------------------------------------------------- broadcast console (23, 0)
        world:addBox(22.2, -1.2, FLOOR, 23.4, 1.2, FLOOR + 1.1,
            { tex = "metal_plate", tile = 2, color = { 0.58, 0.62, 0.68, 1 } })
        world:addBox(22.05, -1.35, FLOOR + 1.1, 23.55, 1.35, FLOOR + 1.22,
            { tex = "rust", tile = 1.5, color = { 0.52, 0.5, 0.48, 1 } })
        world:model("space-station-kit", "computer-system", 22.95, 0, FLOOR + 1.22, { height = 0.95, yaw = math.pi, tint = { 0.62, 0.68, 0.76, 1 } })
        world:model("space-station-kit", "computer-wide", 22.9, -0.85, FLOOR + 1.22, { height = 0.62, yaw = math.pi, tint = { 0.58, 0.64, 0.72, 1 } })
        -- Cyan screen panel on the west face of the desk + button glow strips on top.
        glow(world, 22.12, -0.95, FLOOR + 0.55, 22.2, 0.95, FLOOR + 1.3, { 0.3, 0.9, 1.0 }, 1.5)
        glow(world, 22.3, -0.9, FLOOR + 1.23, 23.1, -0.55, FLOOR + 1.27, { 0.35, 0.85, 0.95 }, 1.2)
        glow(world, 22.3, 0.45, FLOOR + 1.23, 22.62, 0.78, FLOOR + 1.27, { 1.0, 0.62, 0.2 }, 1.3)
        glow(world, 22.75, 0.5, FLOOR + 1.23, 23.05, 0.72, FLOOR + 1.27, { 1.0, 0.25, 0.15 }, 1.3)
        glow(world, 22.3, 0.05, FLOOR + 1.23, 22.55, 0.28, FLOOR + 1.27, { 0.3, 1.0, 0.45 }, 1.3)
        consoleLight = world:addLight(21.9, 0, FLOOR + 1.5,
            { r = 0.35, g = 0.85, b = 1.0, radius = 8, intensity = 1.05 })
        -- Backing frame + emblem (faces -X toward the arena).
        world:addBox(24.35, -2.4, FLOOR, 24.55, 2.4, FLOOR + 7.3,
            { tex = "metal_plate", tile = 2.5, color = { 0.52, 0.56, 0.62, 1 } })
        world:addBox(24.15, -2.7, FLOOR + 7.3, 24.75, 2.7, FLOOR + 7.85,
            { tex = "rust", tile = 2, color = { 0.52, 0.5, 0.48, 1 } })
        world:addBox(24.1, -2.7, FLOOR, 24.8, 2.7, FLOOR + 0.35,
            { tex = "concrete_dark", tile = 2, color = { 0.48, 0.52, 0.58, 1 } })
        glow(world, 24.28, -2.35, FLOOR + 0.5, 24.34, -2.12, FLOOR + 7.1, { 0.3, 0.9, 1.0 }, 1.3)
        glow(world, 24.28, 2.12, FLOOR + 0.5, 24.34, 2.35, FLOOR + 7.1, { 0.3, 0.9, 1.0 }, 1.3)
        glow(world, 24.28, -2.35, FLOOR + 7.55, 24.34, 2.35, FLOOR + 7.72, { 1.0, 0.65, 0.25 }, 1.2)
        world:sign("emblem_relay", 24.28, 0, FLOOR + 4.9, 5.0, 5.0, math.pi)
        -- Dish on the backing frame top, east side.
        world:addBox(24.2, 1.55, FLOOR + 7.85, 24.85, 2.2, FLOOR + 8.35,
            { tex = "metal_plate", tile = 1.5, collide = false, color = { 0.58, 0.62, 0.68, 1 } })
        makeDish(world, 24.5, 1.88, FLOOR + 8.35, 1.25, 0.75, 0.9)
        -- sign_17 board on the east parapet, facing the arena.
        world:addBox(26.35, -1.9, FLOOR + 1.3, 26.6, 1.9, FLOOR + 3.1,
            { tex = "metal_plate", tile = 2, color = { 0.52, 0.56, 0.62, 1 } })
        world:sign("sign_17", 26.28, 0, FLOOR + 2.2, 3.2, 0.8, math.pi)
        glow(world, 26.3, -1.9, FLOOR + 3.1, 26.6, 1.9, FLOOR + 3.22, { 0.3, 0.9, 1.0 }, 1.1)

        ------------------------------------------------------- props along the edges
        world:addProp("canister", 8, -14.2, FLOOR, {})
        world:addProp("canister", -9.5, 14.5, FLOOR, {})
        world:addProp("barrel", 20, 13.5, FLOOR, {})
        world:addProp("barrel", -12.5, -14.5, FLOOR, {})
        world:addProp("crate", -12.5, 14.5, FLOOR, {})
        world:addProp("crate", 20, -13.8, FLOOR, {})
        world:addProp("bottle", 12, -15.5, FLOOR, {})
        world:addProp("bottle", -9, -3.2, FLOOR, {})
        -- Shipping containers as edge scenery (visual models, no collision needed at edges).
        world:model("city-kit-industrial", "shipping-container-a", -11, -17.4, FLOOR, { height = 2.6, yaw = math.pi / 2, tint = { 0.45, 0.52, 0.6, 1 } })
        world:model("city-kit-industrial", "shipping-container-b", 13, 17.4, FLOOR, { height = 2.6, yaw = math.pi / 2, tint = { 0.48, 0.5, 0.58, 1 } })

        ------------------------------------------------------- pickups / spawns / triggers
        world:addPickup("health", 24, -14, FLOOR, { amount = 35 })
        world:addPickup("health", 24, 14, FLOOR, { amount = 35 })
        world:addPickup("ammo", -4, -16, FLOOR, { amount = 24 })
        world:addPickup("ammo", -4, 16, FLOOR, { amount = 24 })
        world:addPickup("ammo", 20, 4, FLOOR, { amount = 24 })
        world:addPickup("ammo", 18, -4, FLOOR, { amount = 24 })
        world:addPickup("ammo", -21, -2.4, FLOOR, { amount = 18 })

        world:addSpawn("sentinel", 2, -6, FLOOR, {})
        world:addSpawn("sentinel", 12, 6, FLOOR, {})
        world:addSpawn("drone", 4, 8, FLOOR, {})

        world:addTrigger(-16, 0, FLOOR, 3.0, {
            kind = "checkpoint", id = "spire_checkpoint",
            x = -16, y = 0, z = FLOOR, yaw = 0, radio = "checkpoint",
        })
        world:addTrigger(-12, 0, FLOOR, 3.2, { kind = "event", id = "reach_arena", once = false })
        world:addTrigger(-7, 0, FLOOR, 3.0, { kind = "event", id = "boss_arena", once = true })
        world:addTrigger(22.4, 0, FLOOR, 2.6, {
            kind = "event", id = "broadcast", once = true,
            condition = function(game) return game.world.flags["warden_dead"] == true end,
        })

        ------------------------------------------------------- skyline ring (dense, outside arena)
        local towerModels = {
            { "city-kit-commercial", "building-skyscraper-a" },
            { "city-kit-commercial", "building-skyscraper-b" },
            { "city-kit-commercial", "building-skyscraper-c" },
            { "city-kit-commercial", "building-skyscraper-d" },
            { "city-kit-commercial", "building-skyscraper-e" },
            { "city-kit-commercial", "low-detail-building-a" },
            { "city-kit-commercial", "low-detail-building-f" },
            { "city-kit-commercial", "low-detail-building-k" },
        }
        local skyTintA = { 0.30, 0.38, 0.50, 1 }
        local skyTintB = { 0.26, 0.34, 0.46, 1 }
        local skyTintC = { 0.34, 0.40, 0.48, 1 }
        local skyTintD = { 0.28, 0.36, 0.52, 1 }
        local bounds = nil
        pcall(function() bounds = A.bounds() end)
        local skyBeaconLights = 0

        local function addTower(idx, pack, name, x, y, height, yawSteps, windows)
            local yaw = yawSteps * (math.pi / 2)
            local tint = (idx % 4 == 0) and skyTintD or ((idx % 3 == 0) and skyTintC or ((idx % 2 == 0) and skyTintB or skyTintA))
            world:model(pack, name, x, y, -37.6, { height = height, yaw = yaw, tint = tint })
            local b = bounds and bounds[pack .. "/" .. name]
            local nativeH = b and math.max(0.01, b.maxz - b.minz) or 3
            local s = height / nativeH
            local hx = (b and (b.maxx - b.minx) * 0.5 or 0.65) * s
            local hy = (b and (b.maxy - b.miny) * 0.5 or 0.65) * s
            if yawSteps % 2 == 1 then hx, hy = hy, hx end
            local top = -37.6 + height
            -- Lit window bands on the face toward the arena (only near towers).
            local dx, dy = 6 - x, 0 - y
            if windows and math.sqrt(dx * dx + dy * dy) < 82 then
                local warm = (idx % 4 ~= 0)
                local col = warm and { 1.0, 0.66, 0.30 } or { 0.32, 0.82, 0.88 }
                for k = 1, 4 do
                    local bz = -37.6 + height * (0.30 + 0.15 * k)
                    if bz < top - 3 then
                        if math.abs(dy) >= math.abs(dx) then
                            local fy = y + (dy > 0 and (hy + 0.12) or -(hy + 0.12))
                            glow(world, x - hx * 0.62, math.min(fy, fy + (dy > 0 and 0.3 or -0.3)),
                                bz, x + hx * 0.62, math.max(fy, fy + (dy > 0 and 0.3 or -0.3)), bz + 0.55, col, 0.85)
                        else
                            local fx = x + (dx > 0 and (hx + 0.12) or -(hx + 0.12))
                            glow(world, math.min(fx, fx + (dx > 0 and 0.3 or -0.3)), y - hy * 0.62,
                                bz, math.max(fx, fx + (dx > 0 and 0.3 or -0.3)), y + hy * 0.62, bz + 0.55, col, 0.85)
                        end
                    end
                end
            end
            -- Rooftop beacon + antenna on tall towers; real light only on the tallest few.
            if height >= 52 or idx % 3 == 0 then
                glow(world, x - 0.45, y - 0.45, top, x + 0.45, y + 0.45, top + 0.8, { 1.0, 0.16, 0.1 }, 1.5)
            end
            if idx % 4 == 1 then
                world:addBox(x - 0.18, y - 0.18, top, x + 0.18, y + 0.18, top + 6.5,
                    { tex = "metal_plate", tile = 2, collide = false, color = { 0.32, 0.38, 0.48, 1 } })
                glow(world, x - 0.3, y - 0.3, top + 6.5, x + 0.3, y + 0.3, top + 7.1, { 1.0, 0.2, 0.12 }, 1.6)
            end
            if height >= 56 and skyBeaconLights < 4 then
                skyBeaconLights = skyBeaconLights + 1
                world:addLight(x, y, top + 2, { r = 1.0, g = 0.25, b = 0.14, radius = 20, intensity = 0.85, flicker = 0.3 })
            end
        end

        local idx = 0
        -- North + south deep rows.
        for i = 0, 9 do
            idx = idx + 1
            local m = towerModels[(idx - 1) % #towerModels + 1]
            addTower(idx, m[1], m[2], -72 + i * 17 + hash(idx) * 6, 47 + (i % 3) * 11,
                46 + hash(idx + 40) * 30, idx % 4, i % 2 == 0)
            idx = idx + 1
            local m2 = towerModels[(idx - 1) % #towerModels + 1]
            addTower(idx, m2[1], m2[2], -66 + i * 17 + hash(idx) * 6, -47 - (i % 3) * 11,
                46 + hash(idx + 40) * 30, (idx + 1) % 4, i % 2 == 1)
        end
        -- East wall of towers (kept >45 m from arena centre so ending cams stay clear).
        for i = 0, 8 do
            idx = idx + 1
            local m = towerModels[(idx - 1) % #towerModels + 1]
            addTower(idx, m[1], m[2], 64 + (i % 3) * 13, -68 + i * 16 + hash(idx) * 5,
                48 + hash(idx + 80) * 32, (idx + 2) % 4, i % 2 == 0)
        end
        -- West towers behind the skybridge.
        for i = 0, 7 do
            idx = idx + 1
            local m = towerModels[(idx - 1) % #towerModels + 1]
            addTower(idx, m[1], m[2], -62 - (i % 2) * 15, -54 + i * 15 + hash(idx) * 5,
                44 + hash(idx + 120) * 28, idx % 4, i % 2 == 1)
        end
        -- Nearer low rooftops just outside the parapets (tops below/near arena level).
        addTower(101, "city-kit-commercial", "building-skyscraper-c", -22, 36, 41, 0, true)
        addTower(102, "city-kit-commercial", "building-skyscraper-e", 34, 35, 43, 1, true)
        addTower(103, "city-kit-commercial", "building-skyscraper-a", -18, -36, 40, 2, true)
        addTower(104, "city-kit-commercial", "building-skyscraper-b", 36, -35, 44, 3, true)
        addTower(105, "city-kit-industrial", "chimney-large", -38, 30, 30, 0, false)
        addTower(106, "city-kit-industrial", "water-tower", 40, -28, 26, 0, false)

        -- Distant street-glow strips far below (city lights under the rooftop).
        for i = 1, 6 do
            local gx = -60 + i * 22
            glow(world, gx, 30.5, -37.55, gx + 14, 31.1, -37.3, { 0.85, 0.55, 0.2 }, 0.8)
            glow(world, gx - 8, -31.1, -37.55, gx + 6, -30.5, -37.3, { 0.3, 0.7, 0.75 }, 0.8)
        end
    end,

    update = function(world, game, dt)
        local t = (game and game.time) or world.time or 0
        -- Slow beacon breathing across spire/mast lights.
        for i, l in ipairs(beaconLights) do
            local ph = math.sin(t * 1.7 + i * 1.9)
            l.intensity = 0.85 + 0.45 * ph
        end
        if consoleLight then
            if broadcastDone then
                consoleLight.intensity = 2.4 + 0.5 * math.sin(t * 5.0)
                consoleLight.r, consoleLight.g, consoleLight.b = 0.55, 0.95, 1.0
            elseif world.flags.warden_dead then
                consoleLight.intensity = 1.7 + 0.35 * math.sin(t * 3.2)
            else
                consoleLight.intensity = 1.05 + 0.25 * math.sin(t * 2.2)
            end
        end
        -- Post-broadcast sparkle at the console screen.
        if broadcastDone and game then
            sparkTimer = sparkTimer - dt
            if sparkTimer <= 0 then
                sparkTimer = 0.45
                FX.sparks(22.2, 0, FLOOR + 1.2, 6, { 0.4, 0.9, 1.0 }, 1.6, { life = 0.5, size = 0.04, gravity = 1.5 })
            end
        end
    end,

    onEvent = function(world, game, id, data)
        if id == "reach_arena" then
            if not bossSpawned and not world.flags.warden_dead then
                game:setMarker(-7, 0, 1.4, "ĐÀI PHÁT", { 1.0, 0.7, 0.3 })
            end
        elseif id == "boss_arena" then
            if bossSpawned then return end
            bossSpawned = true
            world.flags.boss_spawned = true
            game:spawnEnemy("warden", 8, 0, FLOOR, {
                arena = { minx = -12.5, miny = -17.5, maxx = 25.5, maxy = 17.5 },
            })
            if game.world and game.world.boss == nil then
                -- (Enemies.getBoss scans world.enemies; nothing else needed here.)
            end
            Audio.music("boss", 0.62)
            Audio.sfx("explosion_low_0", 0.7)
            FX.ring(8, 0, FLOOR + 1.0, 7, { 1.0, 0.35, 0.2 }, 0.8, 5, "sphere")
            FX.sparks(8, 0, FLOOR + 1.4, 18, { 1.0, 0.55, 0.25 }, 4.5, { life = 0.7 })
            game:setObjective("ch4_boss")
            game:setMarker(8, 0, 2.2, "WARDEN", { 1.0, 0.35, 0.25 })
            game:radio("ch4_warden")
        elseif id == "warden_dead" then
            if wardenHandled then return end
            wardenHandled = true
            world.flags.warden_dead = true
            world.flags.broadcast_open = true
            local ex, ey, ez = 8, 0, FLOOR + 1.2
            if data and data.enemy then
                ex = data.enemy.x or ex
                ey = data.enemy.y or ey
                ez = (data.enemy.z or FLOOR) + 1.2
            elseif data then
                ex = data.x or ex
                ey = data.y or ey
                ez = (data.z or FLOOR) + 1.2
            end
            FX.explosion(ex, ey, ez, 3.2, { flash = 0.7 })
            FX.ring(ex, ey, ez, 10, { 0.4, 0.95, 1.0 }, 1.0, 5, "ground")
            FX.ring(ex, ey, ez, 8, { 1.0, 0.65, 0.3 }, 1.2, 4, "sphere")
            Audio.sfx("explosion_low_0", 0.9)
            Audio.sfx("forcefield_1", 0.8)
            Audio.music("zone4", 0.5)
            world:addPickup("health", 12, 0, FLOOR, { amount = 40 })
            if consoleLight then
                consoleLight.r, consoleLight.g, consoleLight.b = 0.45, 0.95, 1.0
                consoleLight.intensity = 1.9
                consoleLight.radius = 11
            end
            game:clearMarker()
            game:setObjective("ch4_broadcast")
            game:setMarker(22.6, 0, 1.2, "BẢNG PHÁT SÓNG", { 1.0, 0.7, 0.3 })
            game:toast("WARDEN ĐÃ SẬP", "Bảng phát sóng đã mở khóa", 3.5)
            game:radio("ch4_win")
        elseif id == "broadcast" then
            if broadcastDone then return end
            broadcastDone = true
            world.flags.broadcast_done = true
            FX.ring(22.4, 0, FLOOR + 1.2, 12, { 0.4, 0.95, 1.0 }, 1.2, 6, "sphere")
            FX.ring(22.4, 0, FLOOR + 1.2, 18, { 1.0, 0.72, 0.32 }, 1.5, 4, "sphere")
            FX.light(22.4, 0, FLOOR + 1.5, { 0.5, 0.9, 1.0 }, 16, 3, 1.2)
            FX.sparks(22.4, 0, FLOOR + 1.4, 22, { 0.45, 0.92, 1.0 }, 3.5, { life = 0.8, gravity = 1.0 })
            Audio.sfx("forcefield_1", 0.9)
            Audio.sfx("dig_power_1", 0.9)
            Audio.sfx("ui_confirm_0", 0.8)
            game:toast("ĐANG TRUYỀN TÍN HIỆU", "TẦN SỐ 17 // TRỰC TIẾP", 3)
            game:clearMarker()
            if game.triggerEnding then game:triggerEnding() end
        end
    end,
}