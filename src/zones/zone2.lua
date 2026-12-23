-- CINDERLINE 17 — Zone 2: Dry Canal (KÊNH KHÔ)
-- Foggy drained canal. Open both sluice valves to drop the sluice barrier,
-- then reach the foundry lift at the east end.
local Audio = require("src.audio")
local FX = require("src.fx")

local TINT_DARK = { 0.42, 0.5, 0.52, 1 }
local TINT_SKY1 = { 0.30, 0.38, 0.46, 1 }
local TINT_SKY2 = { 0.36, 0.42, 0.48, 1 }
local TINT_SKY3 = { 0.26, 0.34, 0.44, 1 }

local function phase(x, y) return ((x * 0.31 + y * 0.17) % 6.28 + 6.28) % 6.28 end

-- Valve assembly against a canal wall. side=-1 south wall (y<0), +1 north.
local function buildValve(world, x, side)
    local s = side
    world:addBox(x - 0.55, s * 7.35, 0.2, x + 0.55, s * 6.35, 1.15,
        { tex = "metal_plate", tile = 1.4, tag = "valve" })
    world:addBox(x - 0.85, s * 7.5, 1.15, x + 0.85, s * 7.05, 2.55,
        { tex = "rust", tile = 1.8, tag = "valve" })
    world:addBox(x + 0.68, s * 7.35, 0.2, x + 0.88, s * 7.0, 3.4,
        { tex = "rust", tile = 1.5, tag = "pipe" })
    world:addBox(x - 0.09, s * 7.1, 1.36, x + 0.09, s * 6.25, 1.54,
        { tex = "metal_plate", tile = 1.0, tag = "valve" })
    local wy = s * 6.22
    local red = { 0.95, 0.32, 0.12, 1 }
    world:glowBox(x - 0.44, wy - 0.05, 1.8, x + 0.44, wy + 0.05, 1.92, red, { glow = 1.1 })
    world:glowBox(x - 0.44, wy - 0.05, 1.0, x + 0.44, wy + 0.05, 1.12, red, { glow = 1.1 })
    world:glowBox(x - 0.44, wy - 0.05, 1.0, x - 0.32, wy + 0.05, 1.92, red, { glow = 1.1 })
    world:glowBox(x + 0.32, wy - 0.05, 1.0, x + 0.44, wy + 0.05, 1.92, red, { glow = 1.1 })
    world:glowBox(x - 0.38, wy - 0.04, 1.42, x + 0.38, wy + 0.04, 1.5, red, { glow = 1.1 })
    world:glowBox(x - 0.05, wy - 0.04, 1.06, x + 0.05, wy + 0.04, 1.86, red, { glow = 1.1 })
    world:glowBox(x - 0.12, wy - 0.09, 1.34, x + 0.12, wy + 0.09, 1.58, { 1.0, 0.62, 0.2, 1 }, { glow = 1.3 })
    world:model("factory-kit", "lever-single", x - 0.28, s * 6.85, 1.15,
        { height = 0.5, yaw = side < 0 and 0.6 or -0.6, tint = TINT_DARK })
    world:glowBox(x - 1.1, s * 6.3, 0.21, x + 1.1, s * 5.75, 0.25, { 0.75, 0.45, 0.1, 1 }, { glow = 0.8 })
    local light = world:addLight(x, s * 5.9, 1.9,
        { r = 1.0, g = 0.28, b = 0.16, radius = 7.5, intensity = 1.25, flicker = 0.18, phase = phase(x, s) })
    return light
end

local function openSluice(world, game, st)
    if st.sluiceOpen then return end
    st.sluiceOpen = true
    world.flags.sluice_open = true
    if st.sluiceBox then world:removeBox(st.sluiceBox); st.sluiceBox = nil end
    if st.sluiceLight then
        st.sluiceLight.r, st.sluiceLight.g, st.sluiceLight.b = 0.3, 1.0, 0.6
        st.sluiceLight.intensity, st.sluiceLight.flicker = 1.6, 0
    end
    FX.explosion(24, 0, 1.2, 2.2, { flash = 0.3 })
    FX.ring(24, 0, 0.35, 7, { 0.4, 0.95, 1.0 }, 0.9, 5, "ground")
    FX.light(24, 0, 1.8, { 0.4, 0.95, 0.8 }, 14, 2.0, 0.7)
    Audio.sfx("forcefield_1", 0.85)
    Audio.sfx("door_open_0", 0.8)
    if game then
        if game.toast then game:toast("CỐNG ĐÃ MỞ", "Đi tới thang máy phía đông", 3.0) end
        if game.radio then game:radio("ch2_done") end
        if game.setObjective then game:setObjective("ch2_cross") end
        if game.setMarker then game:setMarker(37, 0, 1.6, "THANG MÁY", { 0.4, 0.95, 1 }) end
        if game.spawnEnemy then
            local px, py = 16, 0
            if game.player then px, py = game.player.x or px, game.player.y or py end
            local hx = math.max(-27, math.min(22, px - 5))
            game:spawnEnemy("husk", hx, math.max(-6, math.min(6, py - 3)), 0.2, {})
            game:spawnEnemy("husk", hx, math.max(-6, math.min(6, py + 3)), 0.2, {})
        end
    end
end

local zone = {
    meta = {
        index = 2,
        id = "zone2",
        vi_title = "KÊNH KHÔ",
        en_title = "DRY CANAL",
        subtitle = "Kênh đã cạn — cống đang chờ áp suất.",
        spawn = { x = -26, y = 0, z = 0.2, yaw = 0, pitch = 0 },
        music = "zone2",
        amb = "canal",
        weather = "rain",
        weatherCount = 80,
        objective = "ch2_sluice",
        radioStart = { "ch2_start" },
        env = {
            fogColor = { 0.045, 0.085, 0.08 },
            fogDensity = 0.040,
            fogStart = 3,
            ambient = { 0.30, 0.42, 0.38 },
            sunDir = { -0.4, 0.25, 0.55 },
            sunColor = { 0.28, 0.38, 0.36 },
        },
    },

    build = function(world)
        local st = {
            a = false, b = false, count = 0, sluiceOpen = false,
            sluiceBox = nil, valveLightA = nil, valveLightB = nil, sluiceLight = nil,
            markerInit = false,
        }
        world._z2 = st
        world.flags.sluice_open = false
        world.flags.valve_a = false
        world.flags.valve_b = false

        world:floor(-30, -7.5, 40, 7.5, 0.2, { tex = "concrete_stain", tile = 3.5 })
        world:floor(-30, -7.5, -18, 7.5, 0.24, { tex = "asphalt", tile = 3.0, color = { 0.55, 0.62, 0.6, 1 }, collide = false })
        world:wallY(-8, -30, 40, 0.2, 7.0, 0.6, { tex = "concrete_dark", tile = 3.0 })
        world:wallY(8, -30, 40, 0.2, 7.0, 0.6, { tex = "concrete_dark", tile = 3.0 })
        world:addBox(-30, -7.72, 0.2, 40, -7.55, 1.6, { tex = "brick", tile = 2.2, tag = "wall" })
        world:addBox(-30, 7.55, 0.2, 40, 7.72, 1.6, { tex = "brick", tile = 2.2, tag = "wall" })
        world:addBox(-34, -23, 6.2, 46, -8.3, 7.0, { tex = "concrete_dark", tile = 3.5, tag = "bank" })
        world:addBox(-34, 8.3, 6.2, 46, 23, 7.0, { tex = "concrete_dark", tile = 3.5, tag = "bank" })
        world:wallX(-30, -8, 8, 0.2, 7.0, 0.6, { tex = "concrete_dark", tile = 3.0 })
        world:wallX(40, -8, 8, 0.2, 7.0, 0.6, { tex = "concrete_dark", tile = 3.0 })

        world:addBox(-29.6, -7.7, 0.2, -29.2, 7.7, 5.0, { visible = false, tag = "barrier" })
        world:addBox(39.3, -7.7, 0.2, 39.7, 7.7, 5.0, { visible = false, tag = "barrier" })
        world:addBox(-30, 7.5, 0.2, 40, 7.78, 5.0, { visible = false, tag = "barrier" })
        world:addBox(-30, -7.78, 0.2, 40, -7.5, 5.0, { visible = false, tag = "barrier" })

        st.sluiceBox = world:addBox(23.7, -7.5, 0.2, 24.3, 7.5, 4.0, { visible = false, tag = "sluice" })
        world:addBox(23.55, -7.6, 0.2, 24.45, -6.7, 4.2, { tex = "metal_plate", tile = 1.8, tag = "sluice_post" })
        world:addBox(23.55, 6.7, 0.2, 24.45, 7.6, 4.2, { tex = "metal_plate", tile = 1.8, tag = "sluice_post" })
        world:addBox(23.6, -7.6, 3.9, 24.4, 7.6, 4.4, { tex = "corrugated", tile = 2.0, tag = "sluice_beam" })
        for _, y in ipairs({ -5, -3, -1, 1, 3, 5 }) do
            world:addBox(23.88, y - 0.14, 2.5, 24.12, y + 0.14, 3.9, { tex = "rust", tile = 1.2, tag = "sluice_slat" })
        end
        world:glowBox(23.8, -6.7, 0.21, 24.2, 6.7, 0.3, { 0.9, 0.3, 0.1, 1 }, { glow = 0.9 })
        world:glowBox(23.5, -7.62, 3.3, 24.5, -6.68, 3.45, { 0.9, 0.32, 0.1, 1 }, { glow = 1.0 })
        world:glowBox(23.5, 6.68, 3.3, 24.5, 7.62, 3.45, { 0.9, 0.32, 0.1, 1 }, { glow = 1.0 })
        st.sluiceLight = world:addLight(24, 0, 3.4,
            { r = 1.0, g = 0.3, b = 0.15, radius = 10, intensity = 1.3, flicker = 0.25, phase = phase(24, 0) })

        st.valveLightA = buildValve(world, 0, -1)
        st.valveLightB = buildValve(world, 16, 1)

        for _, bx in ipairs({ -18, 12 }) do
            world:addBox(bx - 1.0, -8.2, 5.5, bx + 1.0, 8.2, 6.0, { tex = "metal_plate", tile = 2.2, tag = "bridge" })
            world:addBox(bx - 0.8, -7.9, 0.2, bx + 0.8, -7.2, 5.5, { tex = "concrete_dark", tile = 2.5, tag = "bridge_pier" })
            world:addBox(bx - 0.8, 7.2, 0.2, bx + 0.8, 7.9, 5.5, { tex = "concrete_dark", tile = 2.5, tag = "bridge_pier" })
            world:glowBox(bx - 1.02, -1.2, 5.5, bx + 1.02, 1.2, 5.58, { 0.3, 0.8, 0.72, 1 }, { glow = 0.7 })
        end

        world:addBox(-30, -4.62, 5.0, 40, -4.48, 5.12, { tex = "metal_plate", tile = 2.0, tag = "cable" })
        world:addBox(-30, 4.48, 5.0, 40, 4.62, 5.12, { tex = "metal_plate", tile = 2.0, tag = "cable" })
        local lampXs = { -26, -16, -6, 4, 14, 22, 32 }
        for i, lx in ipairs(lampXs) do
            local side = (i % 2 == 0) and 1 or -1
            local ly = side * 4.55
            world:glowBox(lx - 0.38, ly - 0.38, 4.55, lx + 0.38, ly + 0.38, 4.82, { 0.55, 0.95, 0.85, 1 }, { glow = 1.3 })
            world:addBox(lx - 0.06, ly - 0.06, 4.82, lx + 0.06, ly + 0.06, 5.02, { tex = "metal_plate", tag = "lamp_stem" })
            world:addLight(lx, side * 4.2, 4.3,
                { r = 0.45, g = 0.9, b = 0.75, radius = 9, intensity = 0.95, flicker = 0.12, phase = phase(lx, ly) })
        end

        world:addBox(-29, -7.6, 1.25, 39, -7.32, 1.52, { tex = "rust", tile = 2.0, tag = "pipe" })
        world:addBox(-29, 7.32, 1.25, 39, 7.6, 1.52, { tex = "rust", tile = 2.0, tag = "pipe" })
        world:addBox(-29, -7.6, 2.5, 39, -7.38, 2.72, { tex = "metal_plate", tile = 2.0, tag = "pipe" })
        world:addBox(-29, 7.38, 2.5, 39, 7.6, 2.72, { tex = "metal_plate", tile = 2.0, tag = "pipe" })

        world:addBox(5.6, -7.5, 0.2, 6.4, -2.0, 1.35, { tex = "concrete_dark", tile = 2.0, tag = "cover" })
        world:addBox(17.6, 2.0, 0.2, 18.4, 7.5, 1.35, { tex = "concrete_dark", tile = 2.0, tag = "cover" })
        world:addBox(-13.4, -7.5, 0.2, -12.6, -3.4, 1.2, { tex = "rust", tile = 1.8, tag = "cover" })
        world:glowBox(5.58, -7.5, 1.35, 6.42, -2.0, 1.43, { 0.75, 0.45, 0.1, 1 }, { glow = 0.6 })
        world:glowBox(17.58, 2.0, 1.35, 18.42, 7.5, 1.43, { 0.75, 0.45, 0.1, 1 }, { glow = 0.6 })

        local rubble = {
            { -22, -6.2, 2.6, 1.4 }, { -19, 6.3, 2.2, 1.3 }, { -7, -6.4, 3.0, 1.3 },
            { 3, 6.5, 2.4, 1.2 }, { 10, -6.3, 2.8, 1.4 }, { 21, 6.4, 2.6, 1.3 },
            { 28, -6.2, 2.4, 1.4 }, { 33, 6.3, 2.6, 1.2 },
        }
        for i, r in ipairs(rubble) do
            local tex = (i % 2 == 0) and "concrete_dark" or "rust"
            world:addBox(r[1] - r[3] / 2, r[2] - r[4] / 2, 0.2, r[1] + r[3] / 2, r[2] + r[4] / 2, 0.52,
                { tex = tex, tile = 1.6, tag = "rubble", color = { 0.6, 0.66, 0.62, 1 } })
        end

        local puddles = {
            { -24, -2, -20, 1 }, { -12, 2.5, -8, 5 }, { -2, -4, 3, -1.5 },
            { 8, 1, 13, 4 }, { 19, -3, 23, -0.5 }, { 27, 2, 31, 4.5 }, { 33, -3.5, 36, -1 },
        }
        for _, p in ipairs(puddles) do
            world:glowBox(p[1], p[2], 0.205, p[3], p[4], 0.23, { 0.07, 0.2, 0.18, 1 }, { glow = 0.5 })
        end

        world:addBox(-21.5, -7.4, 0.2, -15.5, -5.2, 2.7, { tex = "corrugated", tile = 2.4, tag = "container", color = { 0.45, 0.55, 0.52, 1 } })
        world:addBox(28.5, 5.2, 0.2, 34.5, 7.4, 2.7, { tex = "corrugated", tile = 2.4, tag = "container", color = { 0.6, 0.5, 0.4, 1 } })
        world:glowBox(-21.5, -5.2, 2.55, -15.5, -5.05, 2.72, { 0.85, 0.55, 0.15, 1 }, { glow = 0.7 })
        world:model("city-kit-industrial", "shipping-container-a", 31.5, 6.3, 2.7,
            { height = 2.4, yaw = math.pi / 2, tint = TINT_DARK })

        world:glowBox(36.6, -1.9, 0.21, 38.8, 1.9, 0.27, { 0.25, 0.75, 0.8, 1 }, { glow = 0.9 })
        world:addBox(38.6, -2.4, 0.2, 39.1, -1.85, 4.3, { tex = "metal_plate", tile = 1.8, tag = "lift_post" })
        world:addBox(38.6, 1.85, 0.2, 39.1, 2.4, 4.3, { tex = "metal_plate", tile = 1.8, tag = "lift_post" })
        world:addBox(38.6, -2.4, 4.1, 39.1, 2.4, 4.55, { tex = "rust", tile = 1.8, tag = "lift_beam" })
        world:glowBox(39.62, -1.6, 1.0, 39.74, 1.6, 3.8, { 0.3, 0.85, 0.9, 1 }, { glow = 1.0 })
        world:addLight(37.2, 0, 2.6, { r = 0.35, g = 0.9, b = 0.95, radius = 9, intensity = 1.2, flicker = 0.1, phase = phase(37, 0) })
        world:addLight(-27, 0, 3.2, { r = 0.8, g = 0.7, b = 0.45, radius = 8, intensity = 0.9, flicker = 0.15, phase = phase(-27, 0) })

        local skyline = {
            { "city-kit-industrial", "building-a", -26, -15, 11, TINT_SKY1 },
            { "city-kit-industrial", "building-f", -12, -16, 13, TINT_SKY2 },
            { "city-kit-industrial", "building-l", 2, -15, 10, TINT_SKY3 },
            { "city-kit-commercial", "building-skyscraper-a", 16, -17, 16, TINT_SKY1 },
            { "city-kit-industrial", "chimney-large", 30, -14, 13, TINT_SKY2 },
            { "city-kit-industrial", "building-b", 40, -16, 11, TINT_SKY3 },
            { "city-kit-industrial", "water-tower", -24, 14, 10, TINT_SKY2 },
            { "city-kit-commercial", "building-skyscraper-b", -8, 16, 17, TINT_SKY1 },
            { "city-kit-industrial", "building-a", 6, 15, 11, TINT_SKY3 },
            { "city-kit-industrial", "building-m", 20, 16, 12, TINT_SKY2 },
            { "city-kit-industrial", "chimney-medium", 32, 14, 12, TINT_SKY1 },
            { "city-kit-commercial", "building-a", 42, 16, 13, TINT_SKY3 },
            { "city-kit-industrial", "building-f", 46, 0, 12, TINT_SKY2 },
            { "city-kit-industrial", "building-l", -36, 0, 12, TINT_SKY1 },
        }
        for _, b in ipairs(skyline) do
            world:model(b[1], b[2], b[3], b[4], 7.0, { height = b[5], tint = b[6] })
        end
        world:addLight(30, -14, 20.2, { r = 1, g = 0.25, b = 0.15, radius = 6, intensity = 0.9, flicker = 0.4, phase = 1.7 })
        world:addLight(32, 14, 19.2, { r = 1, g = 0.25, b = 0.15, radius = 6, intensity = 0.9, flicker = 0.4, phase = 3.9 })

        world:sign("sign_q2", -20, -7.62, 3.4, 3.2, 0.8, math.pi / 2, {})
        world:sign("poster_resist_1", -13, -7.62, 3.9, 1.2, 1.8, math.pi / 2, {})
        world:sign("poster_silence_2", 8, -7.62, 3.9, 1.2, 1.8, math.pi / 2, {})
        world:sign("poster_silence_1", 20, 7.62, 3.9, 1.2, 1.8, -math.pi / 2, {})
        world:sign("poster_resist_2", -4, 7.62, 3.9, 1.2, 1.8, -math.pi / 2, {})
        world:sign("sign_danger", 21.6, -7.62, 3.55, 3.2, 0.8, math.pi / 2, {})
        world:sign("sign_danger", 26.4, 7.62, 3.55, 3.2, 0.8, -math.pi / 2, {})
        world:sign("sign_17", -19.05, 0, 5.75, 3.2, 0.8, math.pi, {})
        world:sign("emblem_directorate", 23.5, 7.12, 3.9, 1.1, 1.1, math.pi, {})
        world:sign("sign_directorate", 39.62, -5.5, 3.2, 3.2, 0.8, math.pi, {})

        world:addPickup("ammo", -14, -5, 0.2, { amount = 24 })
        world:addPickup("health", 8, 5, 0.2, { amount = 35 })
        world:addPickup("ammo", 28, 0, 0.2, { amount = 24 })
        world:addPickup("health", -20, 5, 0.2, { amount = 35 })
        world:addPickup("ammo", -2, 5, 0.2, { amount = 24 })
        world:addPickup("health", 32, 4.5, 0.2, { amount = 35 })

        world:addProp("canister", 12, 4.5, 0.2, {})
        world:addProp("crate", -16, -4, 0.2, {})
        world:addProp("crate", 6, 5, 0.2, {})
        world:addProp("barrel", -6, 5, 0.2, {})
        world:addProp("barrel", 22, -5, 0.2, {})
        world:addProp("bottle", -18, 2, 0.2, {})
        world:addProp("canister", 30, 4.6, 0.2, {})
        world:addProp("crate", 34, -4.5, 0.2, {})

        world:addSpawn("husk", -10, 3, 0.2, {})
        world:addSpawn("husk", -4, -3, 0.2, {})
        world:addSpawn("husk", 8, 2.5, 0.2, {})
        world:addSpawn("husk", 14, -2, 0.2, {})
        world:addSpawn("sentinel", 26, 3.5, 0.2, {})
        world:addSpawn("husk", 30, -3, 0.2, {})
        world:addSpawn("drone", 20, 0, 0.2, {})
        world:addSpawn("sentinel", 34, -4, 0.2, {})

        world:addTrigger(-12, 0, 0.2, 3.5, { kind = "radio", id = "ch2_valve" })
        world:addTrigger(0, -6.4, 0.2, 2.3, { kind = "event", id = "valve_a", once = true })
        world:addTrigger(16, 6.4, 0.2, 2.3, { kind = "event", id = "valve_b", once = true })
        world:addTrigger(-8, 0, 0.2, 3.0, { kind = "checkpoint", x = -8, y = 0, z = 0.2, yaw = 0, radio = "checkpoint" })
        world:addTrigger(26, 0, 0.2, 3.0, { kind = "checkpoint", x = 26, y = 0, z = 0.2, yaw = 0, radio = "checkpoint" })
        world:addTrigger(36, 0, 0.2, 3.2, {
            kind = "zone_complete",
            condition = function(g)
                local w = (g and g.world) or world
                return w.flags["sluice_open"] == true
            end,
        })
    end,

    update = function(world, game, dt)
        local st = world._z2
        if not st then return end
        if not st.sluiceOpen and st.sluiceLight then
            st.sluiceLight.intensity = 1.25 + 0.35 * math.sin(world.time * 4.0)
        end
        if not st.markerInit and game and game.setMarker then
            st.markerInit = true
            if st.a and not st.b then
                game:setMarker(16, 6.4, 1.6, "VAN B", { 0.4, 0.95, 1 })
            elseif st.b and not st.a then
                game:setMarker(0, -6.4, 1.6, "VAN A", { 0.4, 0.95, 1 })
            elseif not st.a and not st.b then
                game:setMarker(0, -6.4, 1.6, "VAN A", { 0.4, 0.95, 1 })
            end
        end
    end,

    onEvent = function(world, game, id, data)
        local st = world._z2
        if not st then return end
        if id ~= "valve_a" and id ~= "valve_b" then return end
        local key = (id == "valve_a") and "a" or "b"
        if st[key] then return end
        st[key] = true
        st.count = st.count + 1
        local vx, vy = (key == "a") and 0 or 16, (key == "a") and -6.4 or 6.4
        local light = (key == "a") and st.valveLightA or st.valveLightB
        if light then
            light.r, light.g, light.b = 0.3, 1.0, 0.6
            light.intensity, light.flicker = 1.6, 0
        end
        Audio.sfx("ui_switch_0", 0.8)
        Audio.sfx("door_creak_0", 0.6, 0.9)
        FX.sparks(vx, vy, 1.45, 24, { 0.4, 0.95, 1.0 }, 3.2)
        FX.light(vx, vy, 1.6, { 0.4, 0.95, 0.85 }, 8, 1.6, 0.45)
        world.flags["valve_" .. key] = true
        if game and game.toast then
            game:toast("VAN ĐÃ MỞ", "Áp suất hệ thống: " .. st.count .. "/2", 2.5)
        end
        if st.count >= 2 then
            openSluice(world, game, st)
        elseif game and game.setMarker then
            if key == "a" then
                game:setMarker(16, 6.4, 1.6, "VAN B", { 0.4, 0.95, 1 })
            else
                game:setMarker(0, -6.4, 1.6, "VAN A", { 0.4, 0.95, 1 })
            end
        end
    end,
}

return zone
