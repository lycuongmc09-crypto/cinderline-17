-- Automated smoke + acceptance driver for CINDERLINE 17.
-- Usage: lovec . --smoke=<title|new|zones|flow|ending|test>
--   title/new/zones/flow/ending : capture screenshots + logs (visual smoke)
--   test                        : scripted acceptance checks, exits 0 on pass / 1 on fail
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
    else
        add(2.0, function() print("[SMOKE] unknown mode " .. tostring(mode)); love.event.quit() end)
    end
    table.sort(Smoke.steps, function(a, b) return a.at < b.at end)
    print("[SMOKE] mode=" .. mode)
end

function Smoke.update(game, dt)
    if not Smoke.active then return end
    Smoke.t = Smoke.t + dt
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
