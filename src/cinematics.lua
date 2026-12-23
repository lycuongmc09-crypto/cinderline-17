-- CINDERLINE 17: intro / ending camera sequences.
-- Game copies game.cineCam into the camera and smooths game.letterbox toward
-- game.letterboxTarget. Shots come from world.meta.introCam / endingCam when
-- present, otherwise deterministic fallbacks around the zone spawn / centre.
local U = require("src.util")
local Audio = require("src.audio")

local Cinematics = {}

local function clamp(v, a, b) return U.clamp(v or 0, a, b) end
local function lerp(a, b, t) return (a or 0) + ((b or 0) - (a or 0)) * t end
local function atan2(y, x)
    if math.atan2 then return math.atan2(y, x) end
    return math.atan(y / (x ~= 0 and x or 1e-9))
end
local function easeInOut(t)
    t = clamp(t, 0, 1)
    return t * t * (3 - 2 * t)
end

local function num(v, def)
    local n = tonumber(v)
    if n == nil then return def end
    return n
end

local function storyModule()
    local ok, m = pcall(require, "src.story")
    if ok and type(m) == "table" then return m end
    return nil
end

local function storyRadioLine(game, id)
    if game and type(game.story) == "table" and type(game.story.radio) == "table" then
        local l = game.story.radio[id]
        if l then return l end
    end
    local st = storyModule()
    if st and type(st.radio) == "table" then return st.radio[id] end
    return nil
end

local function callRadio(game, id)
    if not game or not id then return end
    if type(game.radio) == "function" then
        local ok = pcall(game.radio, game, id)
        if not ok then pcall(function() game:radio(id) end) end
    end
end

local function callMethod(game, name)
    if game and type(game[name]) == "function" then
        local ok = pcall(game[name], game)
        return ok
    end
    return false
end

local function isKey(k, key)
    return key == k
end

-- Target of a shot: tx/ty/tz, or target={x,y,z}, or look={x,y,z}.
local function shotTarget(s, fx, fy, fz)
    local t = s.target or s.look or s.at
    if type(t) == "table" then
        return num(t.x, fx + 10), num(t.y, fy), num(t.z, fz)
    end
    return num(s.tx, num(s.lookx, fx + 10)),
        num(s.ty, num(s.looky, fy)),
        num(s.tz, num(s.lookz, fz))
end

local function normalizeShot(s, fx, fy, fz)
    s = type(s) == "table" and s or {}
    local x, y, z = num(s.x, fx), num(s.y, fy), num(s.z, fz + 2)
    local tx, ty, tz = shotTarget(s, x, y, z)
    local dur = clamp(num(s.dur, num(s.duration, 5)), 0.5, 30)
    local fov = clamp(num(s.fov, 60), 30, 100)
    -- Optional explicit end pose (x2/y2/z2, tx2/ty2/tz2). Default: gentle dolly
    -- toward the target over the shot so a static position still feels alive.
    local dx, dy, dz = tx - x, ty - y, tz - z
    local dl = math.sqrt(dx * dx + dy * dy + dz * dz)
    if dl < 1e-4 then dx, dy, dz, dl = 1, 0, 0, 1 end
    local dolly = num(s.dolly, 1.6)
    local ex = num(s.x2, x + dx / dl * dolly)
    local ey = num(s.y2, y + dy / dl * dolly)
    local ez = num(s.z2, z + dz / dl * dolly * 0.3 + num(s.rise, 0.25))
    local etx = num(s.tx2, tx)
    local ety = num(s.ty2, ty)
    local etz = num(s.tz2, tz)
    return {
        x = x, y = y, z = z, tx = tx, ty = ty, tz = tz,
        x2 = ex, y2 = ey, z2 = ez, tx2 = etx, ty2 = ety, tz2 = etz,
        fov = fov, dur = dur,
    }
end

local function spawnOf(game)
    local meta = game and game.world and game.world.meta
    local sp = meta and meta.spawn
    if type(sp) == "table" then
        return num(sp.x, 0), num(sp.y, 0), num(sp.z, 0.2)
    end
    local p = game and game.player
    if p then return num(p.x, 0), num(p.y, 0), num(p.z, 0.2) end
    return 0, 0, 0.2
end

local function cleanShots(list, fx, fy, fz)
    local out = {}
    if type(list) == "table" then
        for i = 1, #list do
            out[#out + 1] = normalizeShot(list[i], fx, fy, fz)
        end
    end
    return out
end

local function totalOf(shots)
    local t = 0
    for i = 1, #shots do t = t + shots[i].dur end
    return math.max(t, 0.5)
end

local function introShots(game)
    local meta = game and game.world and game.world.meta
    local sx, sy, sz = spawnOf(game)
    local shots = cleanShots(meta and meta.introCam, sx, sy, sz)
    if #shots == 0 then
        shots = {
            normalizeShot({ x = sx - 16, y = sy + 13, z = sz + 11, tx = sx + 22, ty = sy, tz = sz + 1.6, fov = 52, dur = 5 }, sx, sy, sz),
            normalizeShot({ x = sx + 5, y = sy - 6, z = sz + 4.2, tx = sx + 24, ty = sy + 1, tz = sz + 1.5, fov = 56, dur = 5 }, sx, sy, sz),
            normalizeShot({ x = sx + 20, y = sy + 7, z = sz + 2.6, tx = sx + 34, ty = sy, tz = sz + 1.3, fov = 58, dur = 5.5 }, sx, sy, sz),
            normalizeShot({ x = sx + 30, y = sy - 3, z = sz + 2.1, tx = sx + 4, ty = sy, tz = sz + 1.5, fov = 60, dur = 5 }, sx, sy, sz),
        }
    end
    return shots
end

local function endingCentre(game)
    local meta = game and game.world and game.world.meta
    local c = meta and (meta.endingCentre or meta.endingCenter or meta.endCentre)
    if type(c) == "table" then
        return num(c.x, 8), num(c.y, 0), num(c.z, 2)
    end
    if meta and type(meta.endingTarget) == "table" then
        local t = meta.endingTarget
        return num(t.x, 8), num(t.y, 0), num(t.z, 2)
    end
    local w = game and game.world
    if w and w.boss then
        return num(w.boss.x, 8), num(w.boss.y, 0), num(w.boss.z, 2)
    end
    if w and type(w.enemies) == "table" then
        for i = 1, #w.enemies do
            local e = w.enemies[i]
            if e and (e.boss or e.kind == "warden") then
                return num(e.x, 8), num(e.y, 0), num(e.z, 2)
            end
        end
    end
    return 8, 0, 2
end

local function endingShots(game)
    local meta = game and game.world and game.world.meta
    local cx, cy, cz = endingCentre(game)
    local shots = cleanShots(meta and meta.endingCam, cx, cy, cz)
    if #shots == 0 then
        local function orb(deg, r, h, fov, dur)
            local a = math.rad(deg)
            return normalizeShot({
                x = cx + math.cos(a) * r, y = cy + math.sin(a) * r, z = cz + h,
                tx = cx, ty = cy, tz = cz + 0.6, fov = fov, dur = dur,
            }, cx, cy, cz)
        end
        shots = {
            orb(-35, 15, 5.5, 54, 5),
            orb(45, 17, 2.6, 56, 5),
            orb(130, 13, 7.5, 52, 5),
            orb(215, 18, 3.6, 58, 5.5),
        }
    end
    return shots
end

-- Place game.cineCam for cine time t (also used at start so frame 1 is posed).
local function poseAt(game, cine, t)
    local shots = cine.shots
    if not shots or #shots == 0 then return end
    local acc, idx, localT = 0, #shots, 1
    for i = 1, #shots do
        if t < acc + shots[i].dur then
            idx, localT = i, (t - acc) / shots[i].dur
            break
        end
        acc = acc + shots[i].dur
    end
    local s = shots[idx]
    cine.shot = idx
    local e = easeInOut(clamp(localT, 0, 1))
    local x = lerp(s.x, s.x2 or s.x, e)
    local y = lerp(s.y, s.y2 or s.y, e)
    local z = lerp(s.z, s.z2 or s.z, e)
    local tx = lerp(s.tx, s.tx2 or s.tx, e)
    local ty = lerp(s.ty, s.ty2 or s.ty, e)
    local tz = lerp(s.tz, s.tz2 or s.tz, e)
    -- very subtle handheld sway so cuts do not feel frozen
    local swayT = cine.t or 0
    local yaw = atan2(ty - y, tx - x) + math.sin(swayT * 0.55) * 0.0035
    local pitch = atan2(tz - z, math.sqrt((tx - x) ^ 2 + (ty - y) ^ 2)) + math.sin(swayT * 0.83 + 1.7) * 0.0025
    game.cineCam = {
        x = x, y = y, z = z,
        yaw = yaw, pitch = clamp(pitch, -1.45, 1.45),
        fov = lerp(s.fov, s.fov, e),
    }
    game.letterboxTarget = 1
end

local function fireSchedule(game, cine)
    local sched = cine.schedule
    if type(sched) ~= "table" then return end
    for i = 1, #sched do
        local item = sched[i]
        if item and not item.fired and cine.t >= (item.t or 0) then
            item.fired = true
            callRadio(game, item.id)
            if cine.kind == "ending" and item.id then
                local line = storyRadioLine(game, item.id)
                if line then
                    cine.caption = {
                        speaker = line.speaker or line.who,
                        vi = line.vi or line.text,
                        en = line.en,
                        id = item.id,
                    }
                end
            end
        end
    end
end

function Cinematics.startIntro(game)
    if not game then return end
    game.state = "intro"
    local shots = introShots(game)
    game.cine = {
        kind = "intro", t = 0, shot = 1, active = true,
        shots = shots, total = totalOf(shots),
        fired = {},
        schedule = {
            { t = 1.0, id = "intro_1" },
            { t = 7.0, id = "intro_2" },
            { t = 13.5, id = "intro_3" },
        },
    }
    pcall(function() Audio.music("title", 0.42) end)
    game.letterboxTarget = 1
    poseAt(game, game.cine, 0)
    return game.cine
end

function Cinematics.startEnding(game)
    if not game then return end
    game.state = "ending"
    local shots = endingShots(game)
    local cine = {
        kind = "ending", t = 0, shot = 1, active = true,
        shots = shots, total = totalOf(shots),
        fired = {},
        schedule = {
            { t = 3.5, id = "end" },
        },
    }
    -- Optional static caption from story data; radio firing replaces it with
    -- the matching caption for the "end" line.
    local st = nil
    if type(game.story) == "table" then st = game.story end
    if not st then st = storyModule() end
    local cap = st and (st.endingCaption or (type(st.captions) == "table" and st.captions.ending))
    if type(cap) == "string" then
        cine.caption = { vi = cap, speaker = "nightjar" }
    elseif type(cap) == "table" then
        cine.caption = {
            speaker = cap.speaker or cap.who or "nightjar",
            vi = cap.vi or cap.text or cap.line,
            en = cap.en, id = cap.id,
        }
    end
    game.cine = cine
    pcall(function() Audio.music("ending", 0.55) end)
    game.letterboxTarget = 1
    poseAt(game, cine, 0)
    return cine
end

function Cinematics.isActive(game)
    return game ~= nil and type(game.cine) == "table" and game.cine.active == true
end

function Cinematics.update(game, dt)
    if not game then return false end
    local cine = game.cine
    if type(cine) ~= "table" or not cine.active then return false end
    dt = clamp(tonumber(dt) or 0, 0, 0.25)
    cine.t = (cine.t or 0) + dt
    fireSchedule(game, cine)
    if cine.t >= (cine.total or 20) then
        poseAt(game, cine, cine.total)
        if cine.kind == "ending" then
            Cinematics.finishEnding(game)
        else
            Cinematics.finishIntro(game)
        end
        return false
    end
    poseAt(game, cine, cine.t)
    return true
end

function Cinematics.finishIntro(game)
    if not game then return end
    local cine = game.cine
    if type(cine) == "table" and cine.kind == "ending" then return end
    if type(cine) == "table" then cine.active = false end
    game.cineCam = nil
    game.letterboxTarget = 0
    callMethod(game, "finishIntro")
end

function Cinematics.finishEnding(game)
    if not game then return end
    local cine = game.cine
    if type(cine) == "table" and cine.kind == "intro" then return end
    if type(cine) == "table" then cine.active = false end
    game.cineCam = nil
    game.letterboxTarget = 0
    pcall(function() Audio.music("ending", 0.55) end)
    callMethod(game, "finishEnding")
end

function Cinematics.skip(game)
    if not game then return false end
    local cine = game.cine
    if type(cine) ~= "table" or not cine.active then return false end
    local t = cine.t or 0
    if cine.kind == "intro" and t > 0.4 then
        Cinematics.finishIntro(game)
        return true
    end
    if cine.kind == "ending" and t > 2 then
        Cinematics.finishEnding(game)
        return true
    end
    return false
end

-- Game forwards keys here while intro / ending-active. Signature in the
-- contract is keypressed(game, key); tolerate a scancode third argument.
function Cinematics.keypressed(game, key, scancode)
    local k = key or scancode
    if isKey("space", k) or isKey("return", k) or isKey("kpenter", k) or isKey("escape", k) then
        return Cinematics.skip(game)
    end
    return false
end

return Cinematics;