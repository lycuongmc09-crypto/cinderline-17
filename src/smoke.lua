-- Automated smoke + acceptance driver for CINDERLINE 17.
-- Usage: lovec . --smoke=<title|new|zones|flow|ending|test|campaign|input>
--   title/new/zones/flow/ending : capture screenshots + logs (visual smoke)
--   test                        : scripted acceptance checks, exits 0 on pass / 1 on fail
--   campaign                    : end-to-end run driven only by real in-game triggers, exits 0 on pass
local IS_WIN = package.config:sub(1, 1) == "\\"
local Smoke = { active = false, t = 0, steps = {}, idx = 1, mode = "title", shots = {} }
local SLOG = IS_WIN and "C:/Users/Admin/AppData/Local/Temp/opencode/cl17_smoke.log" or "cl17_smoke.log"
local _rawprint = print
print = function(...)
    local parts = {}
    for i = 1, select("#", ...) do parts[#parts + 1] = tostring(select(i, ...)) end
    local line = table.concat(parts, "\t")
    local f = io.open(SLOG, "a")
    if f then f:write(line .. "\n"); f:close() end
    _rawprint(line)
end
-- fresh log per run
do local f = io.open(SLOG, "w"); if f then f:close() end end

local function hasArg(args, prefix)
    for _, a in ipairs(args or {}) do
        if type(a) == "string" and a:sub(1, #prefix) == prefix then return a:sub(#prefix + 1) end
    end
    return nil
end

-- Test bookkeeping (only used by "test" mode)
local passed, failed = 0, 0
local function check(name, cond, detail)
    if cond then
        passed = passed + 1
        print(string.format("[TEST] PASS %s%s", name, detail and (" (" .. tostring(detail) .. ")") or ""))
    else
        failed = failed + 1
        print(string.format("[TEST] FAIL %s%s", name, detail and (" (" .. tostring(detail) .. ")") or ""))
    end
    return cond
end

function Smoke.init(game, args)
    local mode = hasArg(args, "--smoke=")
    if not mode then mode = (hasArg(args, "--smoke") ~= nil) and "title" or nil end
    if not mode then return end
    Smoke.active = true
    Smoke.mode = mode
    Smoke.t = 0; Smoke.idx = 1; Smoke.steps = {}; Smoke.shots = {}
    local add = function(at, fn) Smoke.steps[#Smoke.steps + 1] = { at = at, fn = fn, done = false } end
    local function shot(name)
        return function(g)
            love.graphics.captureScreenshot(name .. ".png")
            Smoke.shots[#Smoke.shots + 1] = name
            print(string.format("[SMOKE] shot %s state=%s t=%.2f", name, tostring(g.state), Smoke.t))
        end
    end
    local function log(g, label)
        local p = g.player
        print(string.format("[SMOKE] %s state=%s zone=%s models=%d lights=%d enemies=%d props=%d triggers=%d",
            label or "", tostring(g.state), tostring(g.zoneIndex),
            g.world and #g.world.models or 0, g.world and #g.world.lights or 0,
            g.world and #g.world.enemies or 0, g.world and #g.world.props or 0,
            g.world and #g.world.triggers or 0))
        if p then print(string.format("[SMOKE] player x=%.2f y=%.2f z=%.2f hp=%s ammo=%s clamp=%s", p.x or 0, p.y or 0, p.z or 0, tostring(p.health), tostring(p.ammo), tostring(p.clampUnlocked))) end
    end

    if mode == "title" then
        add(0.5, log); add(2.6, shot("smoke_title")); add(3.2, function() print("[SMOKE] DONE title"); love.event.quit() end)
    elseif mode == "new" then
        add(0.5, function(g) print("[SMOKE] calling startNewGame"); g:startNewGame(); log(g, "after startNewGame") end)
        add(2.4, log); add(2.7, shot("smoke_intro"))
        add(5.2, function(g) print("[SMOKE] skip intro"); local C = require("src.cinematics"); C.skip(g); log(g, "after skip") end)
        add(7.6, shot("smoke_zone1_start")); add(8.2, log)
        add(9.0, function() print("[SMOKE] DONE new"); love.event.quit() end)
    elseif mode == "zones" then
        for i = 1, 4 do
            local z = i
            add(0.4 + (z - 1) * 3.2, function(g)
                print("[SMOKE] loading zone " .. z)
                local ok, err = xpcall(function()
                    g:loadZone(z, { noSave = true, playerState = { health = 100, ammo = 100, clampUnlocked = true } })
                    g:setPlaying(); g:beginZone(); log(g, "zone" .. z .. " loaded")
                end, debug.traceback)
                if not ok then print("[SMOKE] ZONE LOAD ERROR " .. tostring(err)) end
            end)
            add(0.4 + (z - 1) * 3.2 + 2.3, shot("smoke_zone" .. z))
        end
        add(0.4 + 4 * 3.2 + 0.4, function() print("[SMOKE] DONE zones"); love.event.quit() end)
    elseif mode == "flow" then
        -- intro -> skip -> collect clamp -> carry canister to barricade -> detonate -> gate opens
        add(0.4, function(g) g:startNewGame(); log(g, "new game") end)
        add(1.6, function(g)
            local C = require("src.cinematics")
            if g.cine then g.cine.t = math.max(g.cine.t or 0, 0.6) end
            local ok = C.skip(g)
            print("[SMOKE] skip result=" .. tostring(ok) .. " state=" .. tostring(g.state)); log(g, "skipped")
        end)
        add(3.0, shot("smoke_flow_start")); add(3.2, log)
        add(3.4, function(g)
            local p = g.player
            if p then p.x, p.y, p.z = 10, 2.3, 0.2; p.vx, p.vy, p.vz = 0, 0, 0 end
        end)
        add(4.0, function(g)
            print("[SMOKE] clamp=" .. tostring(g.player and g.player.clampUnlocked) .. " objective=" .. tostring(g.objectiveKey) .. " flags=" .. tostring(g.world.flags.clamp_picked))
            local target
            for _, pr in ipairs(g.world.props or {}) do if pr.kind == "canister" then target = pr; break end end
            if target then
                print("[SMOKE] canister find at " .. tostring(target.x) .. "," .. tostring(target.y) .. " alive=" .. tostring(target.alive))
                -- simulate the canister having been carried to the barricade before detonating
                target.x, target.y, target.z = 41.5, 0, 1.4
                if target.body then target.body.x, target.body.y, target.body.z = 41.5, 0, 1.4 end
                local PR = require("src.props")
                PR.damage(target, 999, g, { x = 1, y = 0, z = 0 })
            else print("[SMOKE] NO CANISTER PROP FOUND") end
        end)
        add(4.7, function(g)
            print("[SMOKE] after canister explosion objective=" .. tostring(g.objectiveKey) .. " flag_down=" .. tostring(g.world.flags.barricade_down) .. " flag_exp=" .. tostring(g.world.flags.canister_exploded))
        end)
        add(5.2, shot("smoke_flow_after_explosion"))
        add(5.8, function() print("[SMOKE] DONE flow"); love.event.quit() end)
    elseif mode == "ending" then
        add(0.4, function(g)
            g:loadZone(4, { noSave = true, playerState = { health = 100, ammo = 100, clampUnlocked = true } })
            g:setPlaying(); g:beginZone(); log(g, "zone4")
        end)
        add(2.5, shot("smoke_zone4_ending_start"))
        add(3.0, function(g) g.world.flags.warden_dead = true; g:triggerEnding(); log(g, "triggerEnding") end)
        add(6.0, shot("smoke_ending_cine"))
        add(7.0, function(g) g:finishEnding(); log(g, "finishEnding") end)
        add(9.2, shot("smoke_ending_credits"))
        add(9.8, function() print("[SMOKE] DONE ending"); love.event.quit() end)
    elseif mode == "test" then
        local Weapons = require("src.weapons")
        local Props = require("src.props")
        local Enemies = require("src.enemies")
        local Cin = require("src.cinematics")
        local info = {}
        add(0.4, function(g)
            check("title: state is title", g.state == "title")
            check("title: 3D diorama world built", g.world ~= nil and #g.world.models > 20, g.world and #g.world.models)
            g:startNewGame()
            check("newgame: enters intro", g.state == "intro")
            check("newgame: zone 1 loaded", g.zoneIndex == 1 and g.world ~= nil and #g.world.models > 20)
            check("newgame: player spawned without clamp", g.player ~= nil and g.player.clampUnlocked == false and (g.player.health or 0) > 0)
        end)
        add(1.2, function(g)
            if g.cine then g.cine.t = math.max(g.cine.t or 0, 0.6) end
            local ok = Cin.skip(g)
            check("intro: skip accepted", ok == true)
            check("intro: skip enters playing state", g.state == "playing", g.state)
            check("zone1: chapter objective set", g.objectiveKey == "ch1_reach", tostring(g.objectiveKey))
        end)
        add(1.4, function(g)
            local p = g.player
            if p then p.x, p.y, p.z = 10, 2.3, 0.2; p.vx, p.vy, p.vz = 0, 0, 0 end
        end)
        add(1.9, function(g)
            local p = g.player
            check("pickup: vector clamp collected", p and p.clampUnlocked == true and g.world.flags.clamp_picked == true)
            check("pickup: objective advances to barricade", g.objectiveKey == "ch1_clamp", tostring(g.objectiveKey))
        end)
        add(2.0, function(g)
            local p = g.player
            local a0 = p.ammo or 0
            local s0 = (g.stats and g.stats.shots) or 0
            local fired = Weapons.fire(p, g)
            check("weapons: pulse repeater fires", fired == true)
            check("weapons: consumes one cell", (p.ammo or 0) == a0 - 1, tostring(a0) .. "->" .. tostring(p.ammo))
            check("weapons: shot counted in stats", ((g.stats and g.stats.shots) or 0) == s0 + 1)
            local e = nil
            for _, en in ipairs(g.world.enemies or {}) do if en.alive ~= false and (en.hp or 0) > 0 then e = en; break end end
            if e then
                local hp0 = e.hp
                local dealt = Enemies.damage(e, 10, e.x, e.y, (e.z or 0) + 1, { weapon = "pulse" })
                check("enemies: damage reduces hp", (dealt or 0) > 0 and e.hp < hp0, tostring(hp0) .. "->" .. tostring(e.hp))
            else
                check("enemies: zone1 has a live enemy", false)
            end
            info.enemiesBefore = #(g.world.enemies or {})
            local target
            for _, pr in ipairs(g.world.props or {}) do if pr.kind == "canister" then target = pr; break end end
            check("props: fuel canister exists in zone1", target ~= nil)
            if target then
                target.x, target.y, target.z = 41.5, 0, 1.4
                if target.body then target.body.x, target.body.y, target.body.z = 41.5, 0, 1.4 end
                Props.damage(target, 999, g, { x = 1, y = 0, z = 0 })
            end
        end)
        add(2.5, function(g)
            check("gate: canister explosion recorded", g.world.flags.canister_exploded == true)
            check("gate: barricade opens near blast", g.world.flags.barricade_down == true and g.flags.barricade_down == true)
            check("gate: objective advances past barricade", g.objectiveKey == "ch1_gate", tostring(g.objectiveKey))
            check("gate: reinforcement sentinel spawns", #(g.world.enemies or {}) > (info.enemiesBefore or 0), tostring(info.enemiesBefore) .. "->" .. tostring(#g.world.enemies))
        end)
        local function loadZoneCheck(g, z, label, expect)
            local ok, err = xpcall(function()
                g:loadZone(z, { noSave = true, playerState = { health = 100, ammo = 100, clampUnlocked = true } })
                g:setPlaying(); g:beginZone()
            end, debug.traceback)
            check(label .. ": loads without error", ok, not ok and tostring(err) or nil)
            if not ok then return end
            local w = g.world
            check(label .. ": zone index & meta", g.zoneIndex == z and w.meta and w.meta.index == z)
            check(label .. ": geometry batches/models", #(w.models or {}) >= (expect.models or 10), w and #w.models)
            check(label .. ": lights", #(w.lights or {}) >= (expect.lights or 5), w and #w.lights)
            check(label .. ": enemy spawns", #(w.enemies or {}) >= (expect.enemies or 1), w and #w.enemies)
            check(label .. ": props", #(w.props or {}) >= (expect.props or 1), w and #w.props)
            check(label .. ": triggers", #(w.triggers or {}) >= (expect.triggers or 1), w and #w.triggers)
            check(label .. ": clamp carried between chapters", g.player and g.player.clampUnlocked == true)
            check(label .. ": chapter objective active", g.objectiveKey ~= nil, tostring(g.objectiveKey))
        end
        add(2.7, function(g) loadZoneCheck(g, 2, "zone2", { models = 20, enemies = 5, triggers = 4 }) end)
        add(3.2, function(g) loadZoneCheck(g, 3, "zone3", { models = 12, enemies = 5, triggers = 4 }) end)
        add(3.7, function(g) loadZoneCheck(g, 4, "zone4", { models = 20, enemies = 2, triggers = 3 }) end)
        add(4.2, function(g)
            g.world.flags.warden_dead = true
            g:triggerEnding()
            check("ending: triggerEnding enters ending state", g.state == "ending")
            check("ending: cinematic is active", type(g.cine) == "table" and g.cine.active == true)
        end)
        add(4.5, function(g)
            g:finishEnding()
            check("ending: finishEnding stops cinematic", not (type(g.cine) == "table" and g.cine.active == true))
            check("ending: remains in ending state for credits", g.state == "ending")
            check("ending: cinematic marked done", g.cineDone == true)
            g:toTitle()
            check("title: returns to title after ending", g.state == "title")
        end)
        add(4.8, function(g)
            local total = passed + failed
            print(string.format("[TEST] SUMMARY passed=%d failed=%d total=%d", passed, failed, total))
            print(failed == 0 and "[TEST] ALL PASSED" or "[TEST] FAILURES PRESENT")
            os.exit(failed == 0 and 0 or 1)
        end)
    elseif mode == "input" then
        -- Real input path: fake OS-level keys/mouse buttons and let Player/Weapons/Tether poll them.
        -- All assertions poll game state instead of assuming wall-clock == simulation time (CI uses software GL).
        local fake = { keys = {}, buttons = {} }
        local origKD, origMD = love.keyboard.isDown, love.mouse.isDown
        local st = { maxZ = 0, leftGround = false, landed = false }
        local function tp(g, x, y, yaw, pitch)
            local p = g.player
            p.x, p.y, p.z = x, y, 0.2
            p.vx, p.vy, p.vz = 0, 0, 0
            p.yaw, p.pitch = yaw or 0, pitch or 0
            p.health = 100; p.alive = true
        end
        local function sampleJump(g)
            local p = g.player
            if not p then return end
            if (p.z or 0) > st.maxZ then st.maxZ = p.z end
            if p.onGround == false then st.leftGround = true end
        end
        local function pollLand(g)
            local p = g.player
            if p and p.onGround == true and math.abs((p.z or 0) - 0.2) < 0.06 then st.landed = true end
        end
        add(0.4, function(g)
            g:loadZone(1, { noSave = true, playerState = { health = 100, ammo = 100, clampUnlocked = true } })
            g:setPlaying(); g:beginZone()
            g.cardTimer = 0; g.subtitle = nil; g.toasts = {}; g.radioQueue = {}; g.radioActive = false
            local Enemies = require("src.enemies"); Enemies.update = function() end
            love.keyboard.isDown = function(k) return fake.keys[k] == true end
            love.mouse.isDown = function(b) return fake.buttons[b] == true end
            tp(g, 2, 0, 0, 0)
        end)
        add(0.8, function(g)
            st.x0 = g.player.x
            fake.keys.w = true
        end)
        add(1.5, function(g)
            local p = g.player
            check("input: holding W walks forward", p.x > st.x0 + 0.8, string.format("%.2f->%.2f", st.x0, p.x))
            check("input: stays grounded while walking", p.onGround == true and math.abs(p.z - 0.2) < 0.08, string.format("z=%.2f", p.z))
            fake.keys.lshift = true
        end)
        add(2.1, function(g)
            local p = g.player
            check("input: holding Shift + W sprints", p.sprinting == true and (p.speed or 0) > 5.2, string.format("speed=%.2f", p.speed or 0))
            fake.keys.w = false; fake.keys.lshift = false
        end)
        add(2.3, function() fake.keys.space = true end)
        add(2.42, sampleJump)
        add(2.58, sampleJump)
        add(2.74, function(g)
            sampleJump(g)
            check("input: Space jumps off the floor", st.leftGround == true and st.maxZ > 0.35, string.format("peakZ=%.2f", st.maxZ))
            fake.keys.space = false
        end)
        local polls = { 2.9, 3.2, 3.5, 3.8, 4.1, 4.4, 4.7 }
        for i, at in ipairs(polls) do
            if i < #polls then
                add(at, pollLand)
            else
                add(at, function(g)
                    pollLand(g)
                    local p = g.player
                    check("input: lands back on the street", st.landed == true, string.format("z=%.2f onGround=%s", p.z or -1, tostring(p.onGround)))
                end)
            end
        end
        add(4.75, function(g)
            tp(g, 2, 0, math.pi / 2, 0)
            fake.keys.w = true
        end)
        add(6.75, function(g)
            local p = g.player
            check("input: solid building wall blocks the player", (p.y or 0) > 3.0 and (p.y or 0) < 8.0, string.format("y=%.2f", p.y or 0))
            fake.keys.w = false
            -- stand in the open street and fire at the (empty) street ahead
            tp(g, 2, -1.5, 0, -0.47)
        end)
        add(7.0, function(g)
            st.ammo0 = g.player.ammo or 0
            st.shots0 = (g.stats and g.stats.shots) or 0
            fake.buttons[1] = true
        end)
        add(7.4, function(g)
            fake.buttons[1] = false
            local p = g.player
            check("input: holding LMB fires the Pulse Repeater", (p.ammo or 0) < st.ammo0 and ((g.stats and g.stats.shots) or 0) > st.shots0,
                string.format("ammo %d->%d shots %d->%d", st.ammo0, p.ammo or 0, st.shots0, (g.stats and g.stats.shots) or 0))
            -- pick a fresh crate (shots may have destroyed the nearest one) and park it in front of the player
            local crate
            for _, pr in ipairs(g.world.props or {}) do
                if pr.alive and pr.kind == "crate" and pr ~= p.holding then crate = pr; break end
            end
            st.crate = crate
            if crate then
                crate.x, crate.y, crate.z = 4.6, -1.5, 0.2
                crate.vx, crate.vy, crate.vz = 0, 0, 0
                crate.sleeping = false
            end
            p.yaw, p.pitch, p.vx, p.vy, p.vz = 0, -0.47, 0, 0, 0
            fake.buttons[2] = true
        end)
        add(7.95, function(g)
            local p, c = g.player, st.crate
            check("input: holding RMB latches the aimed crate with Vector Clamp", c ~= nil and p.holding == c and c.held == true,
                string.format("crate=%s holding=%s", tostring(c ~= nil), tostring(p.holding and p.holding.kind)))
            st.heldPos = c and { x = c.x, y = c.y, z = c.z } or nil
            fake.buttons[2] = false
        end)
        add(8.18, function(g)
            local p, c = g.player, st.crate
            local dx = c and st.heldPos and (c.x - st.heldPos.x) or 0
            -- a hard downward throw may shatter the crate on the street a moment later; either way it was released flying
            local launched = c ~= nil and p.holding == nil and ((c.thrown == true) or (c.vx or 0) > 4 or (c.vy or 0) > 4) and dx > 0.2
            check("input: releasing RMB launches the held crate", launched == true,
                c and string.format("dx=%.2f vx=%.1f thrown=%s", dx, c.vx or 0, tostring(c.thrown)) or "no crate")
        end)
        add(8.32, function(g)
            -- crouch is polled from Ctrl while Player.update runs
            tp(g, 2, 0, 0, 0)
            fake.keys.lctrl = true
        end)
        add(8.78, function(g)
            local p = g.player
            check("input: holding Ctrl crouches the player", p.crouch == true and (p.h or 1.75) < 1.3,
                string.format("crouch=%s h=%.2f eye=%.2f", tostring(p.crouch), p.h or 0, p.eyeHeightCur or 0))
            fake.keys.lctrl = false
            -- F goes through love.keypressed -> Game:keypressed -> Player.keypressed
            st.flash0 = g.flashlightOn and true or false
            love.keypressed("f")
            st.flashOn = g.flashlightOn and true or false
            love.keypressed("f")
            check("input: F toggles the flashlight on and off", st.flashOn ~= st.flash0 and (g.flashlightOn and true or false) == st.flash0,
                string.format("%s->%s->%s", tostring(st.flash0), tostring(st.flashOn), tostring(g.flashlightOn)))
            -- mouse look: love.mousemoved -> Game:mousemoved -> Player.mousemoved
            st.yaw0, st.pitch0 = g.player.yaw or 0, g.player.pitch or 0
            love.mousemoved(640, 360, 100, -30)
        end)
        add(9.12, function(g)
            local p = g.player
            local dyaw = math.abs((p.yaw or 0) - st.yaw0)
            local dpitch = math.abs((p.pitch or 0) - st.pitch0)
            check("input: moving the mouse turns the camera", dyaw > 0.05 and dpitch > 0.02,
                string.format("dyaw=%.3f dpitch=%.3f", dyaw, dpitch))
            p.yaw, p.pitch = st.yaw0, st.pitch0
            love.keypressed("escape")
        end)
        add(9.42, function(g)
            check("input: Esc pauses the game", g.state == "paused", tostring(g.state))
            love.keypressed("escape")
        end)
        add(9.72, function(g)
            check("input: Esc resumes from the pause menu", g.state == "playing", tostring(g.state))
            love.keyboard.isDown, love.mouse.isDown = origKD, origMD
            -- M -> Game:keypressed -> Audio.toggleMute (global mute toggle), then toggle back
            local Audio = require("src.audio")
            st.muted0 = Audio.muted and true or false
            love.keypressed("m")
            st.muted1 = Audio.muted and true or false
            love.keypressed("m")
            check("input: M toggles mute on and off", st.muted1 ~= st.muted0 and (Audio.muted and true or false) == st.muted0,
                string.format("%s->%s->%s", tostring(st.muted0), tostring(st.muted1), tostring(Audio.muted)))
            -- E -> Game:keypressed -> Player.keypressed (interact pulse on the viewmodel)
            local p = g.player
            p.interactPulse = 0
            love.keypressed("e")
            check("input: E triggers the interact pulse", (p.interactPulse or 0) >= 0.5,
                string.format("interactPulse=%.2f", p.interactPulse or 0))
        end)
        add(10.0, function(g)
            local total = passed + failed
            print(string.format("[TEST] SUMMARY passed=%d failed=%d total=%d", passed, failed, total))
            print(failed == 0 and "[TEST] ALL PASSED" or "[TEST] FAILURES PRESENT")
            os.exit(failed == 0 and 0 or 1)
        end)
    elseif mode == "campaign" then
        -- End-to-end campaign: every chapter is advanced ONLY through real gameplay triggers
        -- (pickups, explosions, zone_complete triggers, boss death, broadcast console).
        local Props = require("src.props")
        local Enemies = require("src.enemies")
        local Cin = require("src.cinematics")
        local st = {}
        local function tp(g, x, y)
            local p = g.player
            if not p then return end
            p.x, p.y, p.z = x, y, 0.2
            p.vx, p.vy, p.vz = 0, 0, 0
            if p.health and p.health < 100 then p.health = 100 end
            p.alive = true
        end
        local function note(k, v) print("[CAMPAIGN] " .. k .. " = " .. tostring(v)) end
        add(0.4, function(g)
            g:startNewGame()
            check("campaign: new game enters intro", g.state == "intro")
            if g.cine then g.cine.t = math.max(g.cine.t or 0, 0.6) end
            local ok = Cin.skip(g)
            check("campaign: intro skipped", ok == true and g.state == "playing")
        end)
        add(0.8, function(g) tp(g, 10, 2.3) end)
        add(1.2, function(g)
            local p = g.player
            check("ch1: clamp picked up", p.clampUnlocked == true and g.world.flags.clamp_picked == true)
            check("ch1: objective ch1_clamp", g.objectiveKey == "ch1_clamp", tostring(g.objectiveKey))
            local target
            for _, pr in ipairs(g.world.props or {}) do if pr.kind == "canister" then target = pr; break end end
            if target then
                target.x, target.y, target.z = 41.5, 0, 1.4
                if target.body then target.body.x, target.body.y, target.body.z = 41.5, 0, 1.4 end
                Props.damage(target, 999, g, { x = 1, y = 0, z = 0 })
            end
        end)
        add(1.6, function(g)
            check("ch1: barricade blown open", g.world.flags.barricade_down == true and g.objectiveKey == "ch1_gate", tostring(g.objectiveKey))
            tp(g, 57, 0)
        end)
        add(2.0, function(g)
            note("after zone1 exit", "zone=" .. tostring(g.zoneIndex) .. " state=" .. tostring(g.state) .. " obj=" .. tostring(g.objectiveKey))
            check("zone2: exit trigger loads Dry Canal", g.zoneIndex == 2 and g.world.meta.id == "zone2", tostring(g.zoneIndex))
            check("zone2: state playing & objective ch2_sluice", g.state == "playing" and g.objectiveKey == "ch2_sluice", tostring(g.state) .. "/" .. tostring(g.objectiveKey))
            tp(g, 0, -6.4)
        end)
        add(2.4, function(g)
            check("zone2: valve A opened by proximity trigger", g.world.flags.valve_a == true and g.world._z2 ~= nil and g.world._z2.a == true, tostring(g.world.flags.valve_a))
            check("zone2: sluice still shut after one valve", g.world.flags.sluice_open ~= true)
            tp(g, 16, 6.4)
        end)
        add(2.8, function(g)
            check("zone2: valve B opened by proximity trigger", g.world.flags.valve_b == true, tostring(g.world.flags.valve_b))
            check("zone2: sluice opens after both valves", g.world.flags.sluice_open == true and g.objectiveKey == "ch2_cross", tostring(g.objectiveKey))
            tp(g, 35, 0)
        end)
        add(3.2, function(g)
            note("after zone2 exit", "zone=" .. tostring(g.zoneIndex) .. " state=" .. tostring(g.state) .. " obj=" .. tostring(g.objectiveKey))
            check("zone3: exit trigger loads Foundry Line", g.zoneIndex == 3 and g.world.meta.id == "zone3", tostring(g.zoneIndex))
            check("zone3: state playing & objective ch3_breakers", g.state == "playing" and g.objectiveKey == "ch3_breakers", tostring(g.state) .. "/" .. tostring(g.objectiveKey))
            tp(g, -10, -8)
        end)
        add(3.6, function(g)
            check("zone3: breaker 1 engaged", g.world.flags.breaker_1 == true, tostring(g.world.flags.breaker_1))
            check("zone3: lift still unpowered after 1 breaker", g.world.flags.power_on ~= true)
            tp(g, 4, 9)
        end)
        add(4.0, function(g)
            check("zone3: breaker 2 engaged", g.world.flags.breaker_2 == true, tostring(g.world.flags.breaker_2))
            check("zone3: lift still unpowered after 2 breakers", g.world.flags.power_on ~= true)
            tp(g, 18, -8.5)
        end)
        add(4.4, function(g)
            check("zone3: breaker 3 engaged", g.world.flags.breaker_3 == true, tostring(g.world.flags.breaker_3))
            check("zone3: power restored & objective ch3_lift", g.world.flags.power_on == true and g.objectiveKey == "ch3_lift", tostring(g.objectiveKey))
            tp(g, 31, 0)
        end)
        add(4.8, function(g)
            note("after zone3 exit", "zone=" .. tostring(g.zoneIndex) .. " state=" .. tostring(g.state) .. " obj=" .. tostring(g.objectiveKey))
            check("zone4: exit trigger loads Relay Spire", g.zoneIndex == 4 and g.world.meta.index == 4 and g.world.meta.id == "relay_spire", tostring(g.zoneIndex))
            check("zone4: state playing & objective ch4_reach", g.state == "playing" and g.objectiveKey == "ch4_reach", tostring(g.state) .. "/" .. tostring(g.objectiveKey))
            -- (-9.4, 0) lies inside both reach_arena (x=-12, r=3.2) and boss_arena (x=-7, r=3.0) triggers
            tp(g, -9.4, 0)
        end)
        add(5.2, function(g)
            local boss = nil
            for _, e in ipairs(g.world.enemies or {}) do if e.kind == "warden" and e.alive ~= false then boss = e; break end end
            st.boss = boss
            check("zone4: boss arena trigger spawns Warden", boss ~= nil and g.world.flags.boss_spawned == true)
            check("zone4: objective ch4_boss", g.objectiveKey == "ch4_boss", tostring(g.objectiveKey))
            if boss and g.player then
                for _ = 1, 12 do
                    if boss.alive == false or boss.hp <= 0 then break end
                    Enemies.damage(boss, 99999, g.player.x, g.player.y, g.player.z + 1, { weapon = "pulse", game = g })
                end
            end
        end)
        -- Warden plays a death sequence: onEnemyKilled (and therefore warden_dead) arrives ~0.6s after hp hits 0
        add(5.95, function(g)
            local boss = st.boss
            check("zone4: Warden defeated via damage pipeline", boss ~= nil and (boss.alive == false or boss.hp <= 0), boss and tostring(boss.hp))
            check("zone4: warden_dead opens broadcast console", g.world.flags.warden_dead == true and g.world.flags.broadcast_open == true, tostring(g.objectiveKey))
            check("zone4: objective advances to broadcast", g.objectiveKey == "ch4_broadcast", tostring(g.objectiveKey))
            tp(g, 22.0, 0)
        end)
        add(6.45, function(g)
            check("ending: broadcast console triggers ending cinematic", g.state == "ending" and type(g.cine) == "table" and g.cine.active == true, tostring(g.state))
        end)
        add(6.75, function(g)
            g:finishEnding()
            check("ending: credits state active", g.state == "ending" and g.cineDone == true and not (type(g.cine) == "table" and g.cine.active == true))
        end)
        add(7.05, function(g)
            g:toTitle()
            check("ending: return to title", g.state == "title")
        end)
        add(7.45, function(g)
            local total = passed + failed
            print(string.format("[TEST] SUMMARY passed=%d failed=%d total=%d", passed, failed, total))
            print(failed == 0 and "[TEST] ALL PASSED" or "[TEST] FAILURES PRESENT")
            os.exit(failed == 0 and 0 or 1)
        end)
    else
        add(2.0, function() print("[SMOKE] unknown mode " .. tostring(mode)); love.event.quit() end)
    end
    table.sort(Smoke.steps, function(a, b) return a.at < b.at end)
    print("[SMOKE] mode=" .. mode)
end

function Smoke.update(game, dt)
    if not Smoke.active then return end
    -- Mirror Game:update's clamped simulation step. Raw LUA dt can jump by most of a
    -- second after a heavy zone load on slow hardware, which used to skip past
    -- scheduled assertions before the simulated player got a single frame.
    Smoke.t = Smoke.t + math.min(dt or 0, 0.05)
    for _, s in ipairs(Smoke.steps) do
        if not s.done and Smoke.t >= s.at then
            s.done = true
            local ok, err = xpcall(function() s.fn(game) end, debug.traceback)
            if not ok then
                print("[SMOKE] STEP ERROR @ " .. tostring(s.at) .. ": " .. tostring(err))
                if Smoke.mode == "test" then
                    failed = failed + 1
                end
            end
        end
    end
end

return Smoke
