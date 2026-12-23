-- CINDERLINE 17 — Zone 3: Foundry Line (DÂY CHUYỀN LÒ)
-- Interior foundry hall. Route power through three breakers to raise the
-- lift barrier, then take the gantry lift at the east end.
local Audio = require("src.audio")
local FX = require("src.fx")

local TINT_DARK = { 0.4, 0.38, 0.36, 1 }
local TINT_MODEL = { 0.5, 0.44, 0.38, 1 }

local BREAKERS = {
    { id = "breaker_1", x = -10, y = -8, label = "CẦU DAO 1" },
    { id = "breaker_2", x = 4, y = 9, label = "CẦU DAO 2" },
    { id = "breaker_3", x = 18, y = -8.5, label = "CẦU DAO 3" },
}

local function phase(x, y) return ((x * 0.29 + y * 0.19) % 6.28 + 6.28) % 6.28 end

-- Breaker cabinet against a side wall. side=-1 south, +1 north.
local function buildBreaker(world, x, side)
    local s = side
    world:addBox(x - 1.0, s * 10.7, 0.2, x + 1.0, s * 9.5, 2.3,
        { tex = "metal_plate", tile = 1.4, tag = "breaker" })
    world:addBox(x - 1.15, s * 10.85, 2.3, x + 1.15, s * 10.4, 2.62,
        { tex = "rust", tile = 1.4, tag = "breaker" })
    -- glowing front plate + indicator row (faces the hall centre)
    world:glowBox(x - 0.7, s * 9.5, 1.25, x + 0.7, s * 9.36, 2.0, { 0.9, 0.25, 0.12, 1 }, { glow = 1.15 })
    for _, dx in ipairs({ -0.48, -0.06, 0.36 }) do
        world:glowBox(x + dx, s * 9.44, 2.04, x + dx + 0.18, s * 9.3, 2.22, { 1.0, 0.55, 0.15, 1 }, { glow = 1.0 })
    end
    -- lever handle + knob
    world:addBox(x + 0.3, s * 9.48, 0.72, x + 0.44, s * 9.18, 1.28,
        { tex = "metal_plate", tile = 1.0, tag = "breaker_lever" })
    world:glowBox(x + 0.23, s * 9.42, 1.28, x + 0.51, s * 9.12, 1.5, { 1.0, 0.5, 0.12, 1 }, { glow = 1.2 })
    -- conduit up the wall + teal screen plate above the cabinet
    world:addBox(x + 0.72, s * 10.6, 2.3, x + 0.92, s * 10.3, 5.4, { tex = "rust", tile = 1.5, tag = "conduit" })
    world:glowBox(x - 0.85, s * 11.18, 2.95, x + 0.85, s * 11.0, 3.55, { 0.2, 0.6, 0.62, 1 }, { glow = 0.8 })
    local light = world:addLight(x, s * 8.55, 1.9,
        { r = 1.0, g = 0.22, b = 0.12, radius = 7.5, intensity = 1.2, flicker = 0.2, phase = phase(x, s * 9) })
    return light
end

-- Furnace block along a side wall, with molten window, channel and stack.
local function buildFurnace(world, x1, x2, side, idx)
    local s = side
    local tex = (idx % 2 == 0) and "brick" or "rust"
    world:addBox(x1, s * 11.2, 0.2, x2, s * 9.2, 4.2, { tex = tex, tile = 2.4, tag = "furnace" })
    world:addBox(x1 + 0.3, s * 11.0, 4.2, x2 - 0.3, s * 9.4, 4.55, { tex = "metal_plate", tile = 1.8, tag = "furnace_cap" })
    local cx = (x1 + x2) / 2
    world:addBox(cx - 0.75, s * 10.9, 4.55, cx + 0.75, s * 9.7, 7.6, { tex = "concrete_dark", tile = 2.2, tag = "stack" })
    world:glowBox(cx - 0.85, s * 9.68, 7.45, cx + 0.85, s * 9.58, 7.62, { 1.0, 0.45, 0.1, 1 }, { glow = 1.1 })
    -- molten viewing window + mouth on the front face
    world:glowBox(x1 + 0.9, s * 9.22, 1.05, x2 - 0.9, s * 9.03, 1.72, { 1.0, 0.44, 0.08, 1 }, { glow = 1.55 })
    world:glowBox(x1 + 1.4, s * 9.22, 0.38, x2 - 1.4, s * 9.06, 0.82, { 1.0, 0.3, 0.05, 1 }, { glow = 1.4 })
    -- molten channel in the floor in front of the furnace
    world:glowBox(x1 + 0.5, s * 8.78, 0.21, x2 - 0.5, s * 8.28, 0.28, { 1.0, 0.42, 0.07, 1 }, { glow = 1.1 })
    -- front service pipe
    world:addBox(x1 + 0.4, s * 9.08, 3.0, x2 - 0.4, s * 8.82, 3.26, { tex = "rust", tile = 1.8, tag = "pipe" })
    world:addLight(cx, s * 8.0, 2.4,
        { r = 1.0, g = 0.52, b = 0.18, radius = 11, intensity = 1.3, flicker = 0.14, phase = phase(cx, s * 8) })
    return cx
end

local function nearestBreaker(world, game, st)
    local px, py = -24, 0
    if game and game.player then px, py = game.player.x or px, game.player.y or py end
    local best, bestD = nil, 1e9
    for i, b in ipairs(BREAKERS) do
        if not st.on[i] then
            local dx, dy = b.x - px, b.y - py
            local d = dx * dx + dy * dy
            if d < bestD then bestD, best = d, b end
        end
    end
    return best
end

local function powerOn(world, game, st)
    if st.power then return end
    st.power = true
    world.flags.power_on = true
    if st.liftBox then world:removeBox(st.liftBox); st.liftBox = nil end
    if st.liftLight then
        st.liftLight.r, st.liftLight.g, st.liftLight.b = 0.3, 1.0, 0.55
        st.liftLight.intensity, st.liftLight.flicker = 1.7, 0
    end
    FX.ring(31.8, 0, 0.55, 7, { 0.4, 0.95, 1.0 }, 0.9, 5, "ground")
    FX.explosion(31.5, 0, 1.1, 1.6, { flash = 0.25 })
    FX.light(31.8, 0, 2.0, { 1.0, 0.7, 0.35 }, 16, 2.2, 0.8)
    Audio.sfx("dig_power_1", 0.9)
    Audio.sfx("door_open_0", 0.8)
    if game then
        if game.toast then game:toast("THANG MÁY ĐÃ CÓ ĐIỆN", "Lên tháp truyền phát — đi lối đông", 3.0) end
        if game.radio then game:radio("ch3_lift") end
        if game.setObjective then game:setObjective("ch3_lift") end
        if game.setMarker then game:setMarker(32, 0, 1.6, "THANG MÁY", { 0.4, 0.95, 1 }) end
        if game.spawnEnemy then
            game:spawnEnemy("sentinel", 27, 4.5, 0.2, {})
        end
    end
end

local zone = {
    meta = {
        index = 3,
        id = "zone3",
        vi_title = "DÂY CHUYỀN LÒ",
        en_title = "FOUNDRY LINE",
        subtitle = "Ba cầu dao. Một thang máy.",
        spawn = { x = -24, y = 0, z = 0.2, yaw = 0, pitch = 0 },
        music = "zone3",
        amb = "foundry",
        weather = "embers",
        weatherCount = 40,
        objective = "ch3_breakers",
        radioStart = { "ch3_start" },
        env = {
            fogColor = { 0.07, 0.045, 0.03 },
            fogDensity = 0.018,
            fogStart = 8,
            ambient = { 0.42, 0.32, 0.24 },
            sunDir = { 0.5, 0.2, 0.6 },
            sunColor = { 0.85, 0.5, 0.28 },
        },
    },

    build = function(world)
        local st = {
            on = { false, false, false }, count = 0, power = false,
            liftBox = nil, liftLight = nil, breakerLights = {}, markerInit = false,
        }
        world._z3 = st
        world.flags.power_on = false
        world.flags.breaker_1 = false
        world.flags.breaker_2 = false
        world.flags.breaker_3 = false

        -- Hall shell: floor, walls, ceiling
        world:floor(-28, -11, 36, 11, 0.2, { tex = "metal_plate", tile = 3.0 })
        world:wallY(-11.5, -28, 36, 0.2, 9.0, 0.6, { tex = "concrete_dark", tile = 3.0 })
        world:wallY(11.5, -28, 36, 0.2, 9.0, 0.6, { tex = "concrete_dark", tile = 3.0 })
        world:wallX(-28, -11, 11, 0.2, 9.0, 0.6, { tex = "corrugated", tile = 3.0 })
        world:wallX(36, -11, 11, 0.2, 9.0, 0.6, { tex = "corrugated", tile = 3.0 })
        world:ceiling(-28, -11, 36, 11, 9.0, { tex = "corrugated", tile = 3.0, color = { 0.45, 0.42, 0.4, 1 }, thick = 0.5 })
        -- brick wainscot low on the walls where furnaces do not cover them
        world:addBox(-28, -11.2, 0.2, 36, -11.02, 2.6, { tex = "brick", tile = 2.4, tag = "wall" })
        world:addBox(-28, 11.02, 0.2, 36, 11.2, 2.6, { tex = "brick", tile = 2.4, tag = "wall" })
        -- invisible barrier behind spawn
        world:addBox(-27.5, -11, 0.2, -27.1, 11, 4.5, { visible = false, tag = "barrier" })

        -- Ceiling beams + dim teal skylight strips between them
        for _, bx in ipairs({ -24, -16, -8, 0, 8, 16, 24, 31 }) do
            world:addBox(bx - 0.35, -11, 8.25, bx + 0.35, 11, 8.7,
                { tex = "metal_plate", tile = 2.0, tag = "beam", color = { 0.5, 0.5, 0.52, 1 } })
        end
        for _, sx in ipairs({ -24, -16, -8, 0, 8, 16, 24 }) do
            world:glowBox(sx + 0.6, -1.6, 8.92, sx + 6.9, 1.6, 9.0, { 0.2, 0.45, 0.48, 1 }, { glow = 0.7 })
        end

        -- Hanging work lamps down the centre line
        for _, lx in ipairs({ -20, -8, 4, 16, 28 }) do
            world:addBox(lx - 0.05, -0.05, 6.6, lx + 0.05, 0.05, 9.0, { tex = "metal_plate", tag = "lamp_cable" })
            world:addBox(lx - 0.62, -0.62, 6.6, lx + 0.62, 0.62, 6.82, { tex = "rust", tile = 1.2, tag = "lamp_shade" })
            world:glowBox(lx - 0.46, -0.46, 6.24, lx + 0.46, 0.46, 6.6, { 1.0, 0.8, 0.5, 1 }, { glow = 1.3 })
            world:addLight(lx, 0, 5.9,
                { r = 1.0, g = 0.82, b = 0.55, radius = 12, intensity = 1.15, flicker = 0.16, phase = phase(lx, 0) })
        end

        -- Overhead crane spanning the hall at x=6
        world:addBox(5.6, -11, 7.3, 6.4, 11, 7.85, { tex = "rust", tile = 2.2, tag = "crane_beam", color = { 0.7, 0.55, 0.3, 1 } })
        world:addBox(5.55, -2.5, 6.85, 6.45, -1.5, 7.3, { tex = "metal_plate", tile = 1.4, tag = "crane_trolley" })
        world:addBox(5.95, -2.06, 4.6, 6.05, -1.94, 6.85, { tex = "metal_plate", tag = "crane_cable" })
        world:glowBox(5.78, -2.22, 4.32, 6.22, -1.78, 4.6, { 1.0, 0.6, 0.15, 1 }, { glow = 1.0 })

        -- Catwalks along both walls (platforms at z=5.4, supports inside furnace depth)
        world:addBox(-24, 8.2, 5.4, 20, 10.6, 5.65, { tex = "metal_plate", tile = 2.2, tag = "catwalk" })
        world:addBox(-26, -10.6, 5.4, -2, -8.2, 5.65, { tex = "metal_plate", tile = 2.2, tag = "catwalk" })
        world:addBox(-24, 8.2, 6.25, 20, 8.34, 6.38, { tex = "rust", tile = 1.8, tag = "catwalk_rail" })
        world:addBox(-26, -8.34, 6.25, -2, -8.2, 6.38, { tex = "rust", tile = 1.8, tag = "catwalk_rail" })
        for _, cx in ipairs({ -20, -8, 12, 20 }) do
            world:addBox(cx - 0.22, 10.1, 0.2, cx + 0.22, 10.54, 5.4, { tex = "metal_plate", tile = 1.6, tag = "catwalk_post" })
        end
        for _, cx in ipairs({ -24, -18, -4 }) do
            world:addBox(cx - 0.22, -10.54, 0.2, cx + 0.22, -10.1, 5.4, { tex = "metal_plate", tile = 1.6, tag = "catwalk_post" })
        end

        -- Furnaces: south segments leave alcoves at breaker 1 (x=-10) and 3 (x=18);
        -- north segments leave an alcove at breaker 2 (x=4)
        local furnaces = {
            { -27, -13, -1 }, { -6, 15, -1 }, { 21, 30, -1 },
            { -27, 0.5, 1 }, { 7.5, 30, 1 },
        }
        for i, f in ipairs(furnaces) do buildFurnace(world, f[1], f[2], f[3], i) end
        -- machinery silhouettes on the furnace caps
        world:model("factory-kit", "machine", -20, -10.2, 4.55, { height = 1.9, yaw = 0.3, tint = TINT_MODEL })
        world:model("factory-kit", "hopper-high-square", 4.5, -10.2, 4.55, { height = 2.2, yaw = -0.2, tint = TINT_MODEL })
        world:model("factory-kit", "robot-arm-a", 25.5, -10.2, 4.55, { height = 2.0, yaw = 0.5, tint = TINT_DARK })
        world:model("factory-kit", "machine", -13, 10.2, 4.55, { height = 1.9, yaw = -0.4, tint = TINT_MODEL })
        world:model("factory-kit", "conveyor-long", 19, 10.2, 4.55, { height = 1.3, yaw = 0, tint = TINT_DARK })
        world:model("factory-kit", "hopper-round", -20, 10.2, 4.55, { height = 2.0, yaw = 0.2, tint = TINT_MODEL })

        -- Alcove machinery beside each breaker (collision boxes in the wall shadow)
        local alcoves = {
            { -12.3, -10.3, 1.4, 1.6, 2.8 }, { -7.7, -10.4, 1.2, 1.4, 2.2 },
            { 1.6, 10.3, 1.2, 1.5, 2.3 }, { 6.4, 10.2, 1.4, 1.6, 2.8 },
            { 16.0, -10.3, 1.4, 1.6, 2.8 }, { 20.2, -10.4, 1.2, 1.4, 2.2 },
        }
        for i, a in ipairs(alcoves) do
            local tex = (i % 2 == 0) and "metal_plate" or "rust"
            world:addBox(a[1] - a[3] / 2, a[2] - a[4] / 2, 0.2, a[1] + a[3] / 2, a[2] + a[4] / 2, 0.2 + a[5],
                { tex = tex, tile = 1.6, tag = "machine" })
            world:glowBox(a[1] - 0.3, a[2] + (a[2] < 0 and a[4] / 2 or -a[4] / 2 - 0.14), 1.4,
                a[1] + 0.3, a[2] + (a[2] < 0 and a[4] / 2 + 0.14 or -a[4] / 2), 1.75,
                { 0.3, 0.85, 0.8, 1 }, { glow = 0.9 })
        end

        -- Three breakers
        st.breakerLights[1] = buildBreaker(world, -10, -1)
        st.breakerLights[2] = buildBreaker(world, 4, 1)
        st.breakerLights[3] = buildBreaker(world, 18, -1)

        -- Floor hazard strips marking the central lane edges
        local laneSegs = { -26, -18, -12, -2, 6, 14, 22 }
        for _, hx in ipairs(laneSegs) do
            world:glowBox(hx, -2.35, 0.205, hx + 5, -2.15, 0.23, { 0.55, 0.36, 0.08, 1 }, { glow = 0.65 })
            world:glowBox(hx, 2.15, 0.205, hx + 5, 2.35, 0.23, { 0.55, 0.36, 0.08, 1 }, { glow = 0.65 })
        end

        -- Lift lobby: fences seal the east strip except the gated gap (y -3..3)
        world:addBox(31.35, -11.2, 0.2, 31.75, -3.2, 2.8, { tex = "corrugated", tile = 2.2, tag = "lift_fence" })
        world:addBox(31.35, 3.2, 0.2, 31.75, 11.2, 2.8, { tex = "corrugated", tile = 2.2, tag = "lift_fence" })
        world:glowBox(31.3, -11.2, 2.8, 31.8, -3.2, 2.9, { 1.0, 0.55, 0.15, 1 }, { glow = 0.7 })
        world:glowBox(31.3, 3.2, 2.8, 31.8, 11.2, 2.9, { 1.0, 0.55, 0.15, 1 }, { glow = 0.7 })
        world:addBox(31.35, -3.2, 0.2, 31.75, -2.7, 3.4, { tex = "metal_plate", tile = 1.6, tag = "lift_post" })
        world:addBox(31.35, 2.7, 0.2, 31.75, 3.2, 3.4, { tex = "metal_plate", tile = 1.6, tag = "lift_post" })
        world:addBox(31.35, -3.2, 3.2, 31.75, 3.2, 3.7, { tex = "rust", tile = 1.8, tag = "lift_beam" })
        st.liftBox = world:addBox(31.0, -3.0, 0.2, 31.6, 3.0, 3.2, { visible = false, tag = "lift_barrier" })
        -- lift pad + frame in the lobby
        world:glowBox(32.2, -2.4, 0.21, 35.4, 2.4, 0.28, { 0.95, 0.5, 0.15, 1 }, { glow = 0.9 })
        world:addBox(35.2, -2.6, 0.2, 35.7, -2.0, 4.6, { tex = "metal_plate", tile = 1.8, tag = "lift_post" })
        world:addBox(35.2, 2.0, 0.2, 35.7, 2.6, 4.6, { tex = "metal_plate", tile = 1.8, tag = "lift_post" })
        world:addBox(35.2, -2.6, 4.3, 35.7, 2.6, 4.9, { tex = "rust", tile = 1.8, tag = "lift_beam" })
        world:glowBox(35.55, -1.8, 1.2, 35.7, 1.8, 3.6, { 1.0, 0.5, 0.15, 1 }, { glow = 1.0 })
        world:glowBox(35.1, -2.6, 4.0, 35.75, -2.0, 4.3, { 1.0, 0.55, 0.15, 1 }, { glow = 0.9 })
        world:glowBox(35.1, 2.0, 4.0, 35.75, 2.6, 4.3, { 1.0, 0.55, 0.15, 1 }, { glow = 0.9 })
        st.liftLight = world:addLight(34.2, 0, 2.4,
            { r = 1.0, g = 0.3, b = 0.15, radius = 10, intensity = 1.3, flicker = 0.22, phase = phase(34, 0) })
        world:addLight(30.5, 0, 3.0,
            { r = 1.0, g = 0.65, b = 0.3, radius = 9, intensity = 1.0, flicker = 0.12, phase = phase(30, 0) })

        -- Mid-hall cover blocks (centre lane and breaker approaches stay clear)
        local cover = {
            { -17, -3.5, 3.4, 1.1, 1.15 }, { -3, 4.5, 3.0, 1.1, 1.15 },
            { 9, -5, 3.4, 1.1, 1.2 }, { 15, 5.5, 3.0, 1.1, 1.15 },
            { 24, -4, 3.4, 1.1, 1.2 }, { -21, 5, 2.2, 1.1, 1.05 },
            { 8, 6.5, 2.4, 1.0, 1.1 }, { 27, 6, 2.6, 1.1, 1.15 },
        }
        for i, c in ipairs(cover) do
            local tex = (i % 2 == 0) and "rust" or "concrete_dark"
            world:addBox(c[1] - c[3] / 2, c[2] - c[4] / 2, 0.2, c[1] + c[3] / 2, c[2] + c[4] / 2, 0.2 + c[5],
                { tex = tex, tile = 1.8, tag = "cover" })
            world:glowBox(c[1] - c[3] / 2, c[2] - c[4] / 2, 0.2 + c[5], c[1] + c[3] / 2, c[2] + c[4] / 2, 0.28 + c[5],
                { 0.8, 0.5, 0.12, 1 }, { glow = 0.55 })
        end

        -- Signs / posters
        world:sign("sign_q3", -21, -9.05, 3.75, 3.2, 0.8, math.pi / 2, {})
        world:sign("sign_q3", -16, 9.05, 3.75, 3.2, 0.8, -math.pi / 2, {})
        world:sign("sign_danger", 0, -9.05, 3.75, 3.2, 0.8, math.pi / 2, {})
        world:sign("sign_danger", 16, 9.05, 3.75, 3.2, 0.8, -math.pi / 2, {})
        world:sign("sign_directorate", 35.55, 0, 5.4, 3.2, 0.8, math.pi, {})
        world:sign("sign_17", 31.3, 0, 3.45, 3.2, 0.8, math.pi, {})
        world:sign("emblem_directorate", -27.65, -5, 3.2, 1.6, 1.6, 0, {})
        world:sign("poster_resist_2", -27.62, 6, 2.2, 1.2, 1.8, 0, {})
        world:sign("poster_silence_2", -27.62, -6, 2.2, 1.2, 1.8, 0, {})
        world:sign("poster_resist_1", 35.62, -6, 2.2, 1.2, 1.8, math.pi, {})
        world:sign("poster_silence_1", 35.62, 6, 2.2, 1.2, 1.8, math.pi, {})

        -- Pickups
        world:addPickup("ammo", 0, -7, 0.2, { amount = 24 })
        world:addPickup("health", 12, 7, 0.2, { amount = 35 })
        world:addPickup("ammo", 22, 4, 0.2, { amount = 24 })
        world:addPickup("health", -14, 6, 0.2, { amount = 35 })
        world:addPickup("ammo", -22, -5, 0.2, { amount = 24 })
        world:addPickup("health", 26, -6, 0.2, { amount = 35 })

        -- Props
        world:addProp("barrel", -18, 6, 0.2, {})
        world:addProp("canister", 8, -6, 0.2, {})
        world:addProp("crate", 16, 6, 0.2, {})
        world:addProp("barrel", 26, -5, 0.2, {})
        world:addProp("bottle", -4, 3, 0.2, {})
        world:addProp("canister", 24, 7, 0.2, {})
        world:addProp("crate", -20, -6, 0.2, {})

        -- Enemy spawns (floor z for all kinds, drones included)
        world:addSpawn("sentinel", -6, -4, 0.2, {})
        world:addSpawn("sentinel", 10, 5, 0.2, {})
        world:addSpawn("drone", 2, 0, 0.2, {})
        world:addSpawn("drone", 20, 0, 0.2, {})
        world:addSpawn("husk", 14, -3, 0.2, {})
        world:addSpawn("husk", -16, 3, 0.2, {})
        world:addSpawn("sentinel", 26, 5, 0.2, {})

        -- Triggers
        world:addTrigger(-14, 0, 0.2, 3.0, { kind = "radio", id = "ch3_power" })
        for _, b in ipairs(BREAKERS) do
            world:addTrigger(b.x, b.y, 0.2, 2.4, { kind = "event", id = b.id, once = true })
        end
        world:addTrigger(-10, 0, 0.2, 3.0, { kind = "checkpoint", x = -10, y = 0, z = 0.2, yaw = 0, radio = "checkpoint" })
        world:addTrigger(18, 0, 0.2, 3.0, { kind = "checkpoint", x = 18, y = 0, z = 0.2, yaw = 0, radio = "checkpoint" })
        world:addTrigger(32, 0, 0.2, 3.4, {
            kind = "zone_complete",
            condition = function(g)
                local w = (g and g.world) or world
                return w.flags["power_on"] == true
            end,
        })
    end,

    update = function(world, game, dt)
        local st = world._z3
        if not st then return end
        if st.power and st.liftLight then
            st.liftLight.intensity = 1.55 + 0.35 * math.sin(world.time * 3.2)
        end
        if not st.markerInit and game and game.setMarker then
            st.markerInit = true
            local b = nearestBreaker(world, game, st)
            if b then game:setMarker(b.x, b.y, 1.6, b.label, { 1.0, 0.65, 0.3 }) end
        end
    end,

    onEvent = function(world, game, id, data)
        local st = world._z3
        if not st then return end
        local idx = nil
        for i, b in ipairs(BREAKERS) do if b.id == id then idx = i break end end
        if not idx or st.on[idx] then return end
        st.on[idx] = true
        st.count = st.count + 1
        local b = BREAKERS[idx]
        local light = st.breakerLights[idx]
        if light then
            light.r, light.g, light.b = 0.3, 1.0, 0.5
            light.intensity, light.flicker = 1.5, 0
        end
        Audio.sfx("dig_power_" .. st.count, 0.85)
        Audio.sfx("ui_switch_0", 0.75)
        FX.sparks(b.x, b.y, 1.6, 26, { 1.0, 0.75, 0.35 }, 3.4)
        FX.light(b.x, b.y, 1.8, { 0.6, 0.95, 0.7 }, 9, 1.7, 0.5)
        world.flags[id] = true
        if game and game.toast then
            game:toast("CẦU DAO " .. st.count .. "/3", "Đã cấp điện cho hệ thống", 2.2)
        end
        if st.count >= 3 then
            powerOn(world, game, st)
        elseif game and game.setMarker then
            local nb = nearestBreaker(world, game, st)
            if nb then game:setMarker(nb.x, nb.y, 1.6, nb.label, { 1.0, 0.65, 0.3 }) end
        end
    end,
}

return zone
