-- Cinderline 17 central game: state machine, zone loading, triggers, pickups, radio queue, saves.
local g3d = require("g3d")
local U = require("src.util")
local A = require("src.assets")
local Audio = require("src.audio")
local Gfx = require("src.gfx")
local FX = require("src.fx")
local Camera = require("src.camera")
local World = require("src.world")

local Game = {}
Game._mods = {}

local function mod(name)
    local m = Game._mods[name]
    if m ~= nil then return m or nil end
    local ok, res = pcall(require, name)
    if ok and type(res) == "table" then
        Game._mods[name] = res
        return res
    end
    if not ok then
        -- keep the error so real load failures are visible once, but allow title to run without optional modules
        Game._modErrors = Game._modErrors or {}
        Game._modErrors[name] = tostring(res)
    end
    Game._mods[name] = false
    return nil
end
Game.mod = mod

local function story() return mod("src.story") or {} end
local function playerModule() return mod("src.player") end
local function enemiesModule() return mod("src.enemies") end
local function propsModule() return mod("src.props") end
local function uiModule() return mod("src.ui") end
local function cineModule() return mod("src.cinematics") end

local function newStats()
    return { kills = 0, shots = 0, hits = 0, deaths = 0, deathsTotal = 0, damageTaken = 0 }
end

local function copyStats(s)
    local t = newStats()
    if type(s) == "table" then
        for k in pairs(t) do if type(s[k]) == "number" then t[k] = s[k] end end
    end
    return t
end

-- Serialization for saves/settings ------------------------------------------------
local function serialize(v)
    local tv = type(v)
    if tv == "number" then
        if v ~= v or v == math.huge or v == -math.huge then return "0" end
        return string.format("%.14g", v)
    elseif tv == "boolean" then return v and "true" or "false"
    elseif tv == "string" then return string.format("%q", v)
    elseif tv == "table" then
        local parts, n = {}, #v
        for i = 1, n do parts[#parts + 1] = serialize(v[i]) end
        local keys = {}
        for k in pairs(v) do
            if not (type(k) == "number" and k >= 1 and k <= n and k == math.floor(k)) then keys[#keys + 1] = k end
        end
        table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
        for _, k in ipairs(keys) do
            local key
            if type(k) == "string" and k:match("^[%a_][%w_]*$") then key = k
            else key = "[" .. serialize(k) .. "]" end
            parts[#parts + 1] = key .. "=" .. serialize(v[k])
        end
        return "{" .. table.concat(parts, ",") .. "}"
    end
    return "nil"
end

local function writeTableFile(name, tbl)
    local ok, err = pcall(love.filesystem.write, name, "return " .. serialize(tbl) .. "\n")
    return ok, err
end

local function readTableFile(name)
    if not love.filesystem.getInfo(name) then return nil end
    local chunk = love.filesystem.load(name)
    if not chunk then return nil end
    local ok, res = pcall(chunk)
    if ok and type(res) == "table" then return res end
    return nil
end

local function setMouseRelative(on)
    pcall(love.mouse.setRelativeMode, on and true or false)
    pcall(love.mouse.setVisible, not on)
end
Game._setMouse = setMouseRelative

function Game:setMouse(on)
    self.mouseRelative = on and true or false
    setMouseRelative(on)
end

-- Settings ------------------------------------------------------------------------
function Game:applyAudio()
    local s = self.settings or {}
    Audio.master = U.clamp(s.master or 1.0, 0, 1.5)
    Audio.musicVolume = U.clamp(s.music or 0.55, 0, 1)
    Audio.sfxVolume = U.clamp(s.sfx or 0.85, 0, 1)
end

function Game:saveSettings()
    writeTableFile("settings.lua", self.settings)
end

-- Lifecycle -----------------------------------------------------------------------
function Game:load(args)
    math.randomseed(os.time())
    self.args = args or {}
    self._mods = {}
    self.time = 0
    self.playTime = 0
    self.lastDt = 0
    self.frame = 0
    self.settings = { sensitivity = 1.0, master = 1.0, music = 0.55, sfx = 0.85 }
    local s = readTableFile("settings.lua")
    if s then
        for k, v in pairs(s) do
            if type(self.settings[k]) == "number" and type(v) == "number" then self.settings[k] = v end
        end
    end
    self.stats = newStats()
    self.flags = {}
    self.toasts = {}
    self.radioQueue = {}
    self.radioActive = false
    self.subtitle = nil
    self.card = nil
    self.cardTimer = 0
    self.objectiveKey = nil
    self.prompt = nil
    self.hitMarker = 0
    self.damageFlash = 0
    self.healFlash = 0
    self.letterbox = 0
    self.letterboxTarget = 0
    self.endingT = 0
    self.marker = nil
    self.cine = nil
    self.cineCam = nil
    self.boss = nil
    self.flashlightOn = false
    self.checkpoint = nil
    self.player = nil
    self.world = nil
    self.cam = Camera.new(0, 0, 3, 0, 0)
    self._save = readTableFile("save.lua")
    self._saveChecked = true
    if not Gfx.scene then Gfx.init() end
    pcall(A.init)
    self:applyAudio()
    FX.init(self)
    self.state = "title"
    self:setMouse(false)
    local UI = uiModule()
    if UI and UI.init then pcall(UI.init, self) end
    local TS = mod("src.title_scene")
    if TS then TS.enter(self) end
    self.loaded = true
    return self
end

function Game:clearRadio()
    self.radioQueue = {}
    self.radioActive = false
    self.subtitle = nil
    self.radioT = 0
    self.radioId = nil
    pcall(Audio.stopVoice)
end

function Game:purgeRadio(prefix)
    local q = {}
    for _, id in ipairs(self.radioQueue or {}) do
        if tostring(id):sub(1, #prefix) ~= prefix then q[#q + 1] = id end
    end
    self.radioQueue = q
    if self.radioActive and self.radioId and tostring(self.radioId):sub(1, #prefix) == prefix then
        pcall(Audio.stopVoice)
        self.radioActive = false
        self.subtitle = nil
        self.radioT = 0
        self.radioId = nil
        if #q > 0 then
            local id = table.remove(q, 1)
            self:_startRadio(id)
        end
    end
end

-- Radio / subtitles ---------------------------------------------------------------
function Game:_startRadio(id)
    local line = (story().radio or {})[id] or { speaker = "nightjar", en = tostring(id), vi = "", dur = 3.0 }
    local dur = Audio.voice(id)
    local est = line.dur or math.max(2.2, math.min(14, #(line.en or "") * 0.062 + 0.9))
    if type(dur) ~= "number" or dur < 0.8 then dur = est end
    dur = math.max(1.2, math.min(dur + 0.35, 40))
    self.radioActive = true
    self.radioT = dur
    self.radioId = id
    self.subtitle = {
        id = id, speaker = line.speaker or "nightjar",
        vi = line.vi or line.en or "", en = line.en or "",
        t = 0, dur = dur,
    }
end

function Game:radio(id)
    if not id or id == "" then return end
    if self.radioActive then
        if self.radioId == id and self.subtitle and (self.subtitle.t or 0) < 1.5 then return end
        local q = self.radioQueue
        if q[#q] == id then return end
        q[#q + 1] = id
    else
        self:_startRadio(id)
    end
end

function Game:updateRadio(dt)
    if self.subtitle then self.subtitle.t = (self.subtitle.t or 0) + dt end
    if not self.radioActive then return end
    self.radioT = (self.radioT or 0) - dt
    if self.radioT <= 0 then
        self.radioActive = false
        self.subtitle = nil
        self.radioId = nil
        local q = self.radioQueue
        if #q > 0 then
            local id = table.remove(q, 1)
            self:_startRadio(id)
        end
    end
end

-- Toast / objective / marker ------------------------------------------------------
function Game:toast(title, sub, duration)
    self.toasts = self.toasts or {}
    self.toasts[#self.toasts + 1] = { title = title or "", sub = sub or "", t = 0, dur = duration or 3.5 }
    while #self.toasts > 5 do table.remove(self.toasts, 1) end
end

function Game:setObjective(key)
    if not key then return end
    local changed = self.objectiveKey ~= key
    self.objectiveKey = key
    if changed then
        local obj = (story().objectives or {})[key]
        if obj then self:toast("MỤC TIÊU CẬP NHẬT", obj.vi or key, 3.4) end
    end
end

function Game:setMarker(x, y, z, label, color)
    self.marker = { x = x, y = y, z = z, label = label, color = color or { 1, 0.72, 0.32 } }
end

function Game:clearMarker() self.marker = nil end

function Game:zoneEvent(id, data)
    if self.world then self.world:event(id, data) end
end

-- Player / combat callbacks -------------------------------------------------------
function Game:addShake(amount)
    if self.cam and amount then self.cam:addShake(amount) end
end

function Game:addDamageFlash(amount)
    self.damageFlash = U.clamp((self.damageFlash or 0) + (amount or 0.3), 0, 1)
end

function Game:damagePlayer(amount, sx, sy, sz)
    if self.state ~= "playing" or not self.player or not self.player.alive then return end
    amount = amount or 0
    if amount <= 0 then return end
    self.stats.damageTaken = (self.stats.damageTaken or 0) + amount
    local P = playerModule()
    if P and P.takeDamage then
        P.takeDamage(self.player, self, amount, sx, sy, sz)
    else
        self.player.health = math.max(0, (self.player.health or 0) - amount)
        if self.player.health <= 0 then self.player.alive = false end
    end
    if self.player and not self.player.alive and self.state == "playing" then
        self:onPlayerDeath()
    end
end

function Game:healPlayer(amount)
    local P = playerModule()
    if not self.player or not P or not P.heal then return 0 end
    local healed = P.heal(self.player, amount or 25) or 0
    if healed > 0 then self.healFlash = 1 end
    return healed
end

function Game:addAmmo(amount)
    local P = playerModule()
    if not self.player or not P or not P.addAmmo then return 0 end
    return P.addAmmo(self.player, amount or 24) or 0
end

function Game:spawnEnemy(kind, x, y, z, opts)
    local E = enemiesModule()
    if not E or not self.world then return nil end
    local e = E.spawn(self.world, self, kind, x, y, z, opts)
    if kind == "warden" then self.boss = e end
    return e
end

function Game:onEnemyKilled(enemy)
    self.stats.kills = (self.stats.kills or 0) + 1
    if enemy and (enemy.boss or enemy.kind == "warden") then
        self.boss = nil
        self:zoneEvent("warden_dead", { enemy = enemy })
    end
end

function Game:onPropExploded(prop, info)
    if not prop then return end
    local data = {
        kind = prop.kind, x = prop.x, y = prop.y, z = prop.z,
        radius = (info and info.radius) or prop.explosionRadius or 4, prop = prop,
    }
    self:zoneEvent("canister_exploded", data)
    if prop.kind ~= "canister" then self:zoneEvent("prop_exploded", data) end
end

function Game:onPlayerDeath()
    if self.state ~= "playing" then return end
    self.state = "dead"
    self.stats.deaths = (self.stats.deaths or 0) + 1
    self.stats.deathsTotal = (self.stats.deathsTotal or 0) + 1
    self.flashlightOn = false
    self.letterboxTarget = 0
    self:setMouse(false)
    self:clearRadio()
    Audio.music("death", 1.0)
    self:radio("death_1")
    self.deathT = 0
end

-- Trigger / pickup processing -----------------------------------------------------
function Game:fireTrigger(t)
    local kind = t.kind or "event"
    if kind == "radio" then
        self:radio(t.id or t.radio)
    elseif kind == "objective" then
        self:setObjective(t.id or t.objective)
    elseif kind == "checkpoint" then
        self:doCheckpoint(t)
    elseif kind == "zone_complete" then
        self:zoneEvent("zone_complete", t)
        self:nextZone()
        return true
    else
        self:zoneEvent(t.id or kind, t)
    end
    return false
end

function Game:updateTriggers()
    local w = self.world
    local p = self.player
    if not w or not p then return end
    local triggers = w.triggers or {}
    for i = 1, #triggers do
        local t = triggers[i]
        local allowed = true
        if t.once and t.fired then allowed = false end
        if allowed then
            local dx, dy = p.x - t.x, p.y - t.y
            local dz = math.abs((p.z or 0) - (t.z or p.z or 0))
            local rad = t.radius or 2
            if dx * dx + dy * dy <= rad * rad and dz < 3.5 then
                if t.condition then
                    local ok, res = pcall(t.condition, self)
                    if not ok or not res then allowed = false end
                end
                if allowed then
                    if t.once then t.fired = true end
                    local changed = self:fireTrigger(t)
                    if changed or self.world ~= w or self.state ~= "playing" then return end
                end
            end
        end
    end
end

function Game:updatePickups()
    local w = self.world
    local p = self.player
    if not w or not p or not p.alive then return end
    local ps = w.pickups or {}
    for i = 1, #ps do
        local pk = ps[i]
        if not pk.taken then
            local dx, dy = p.x - pk.x, p.y - pk.y
            local dz = (p.z + 0.9) - (pk.z + 0.75)
            if dx * dx + dy * dy < 1.55 * 1.55 and math.abs(dz) < 1.7 then
                if pk.kind == "health" then
                    local amount = pk.amount or 25
                    if (p.health or 0) < (p.maxHealth or 100) - 0.5 then
                        local healed = self:healPlayer(amount)
                        pk.taken = true
                        pcall(Audio.sfx, "ui_confirm_0", 0.55, 1.25)
                        self:toast("+" .. tostring(healed) .. " MÁU", "Stim đã sử dụng", 1.8)
                    end
                elseif pk.kind == "ammo" then
                    local amount = pk.amount or 24
                    if (p.ammo or 0) < (p.maxAmmo or 120) then
                        local added = self:addAmmo(amount)
                        pk.taken = true
                        pcall(Audio.sfx, "ui_confirm_0", 0.5, 1.05)
                        self:toast("+" .. tostring(added) .. " ĐẠN", "Pulse Repeater", 1.8)
                    end
                elseif pk.kind == "clamp" then
                    pk.taken = true
                    p.clampUnlocked = true
                    self:toast("VECTOR CLAMP TRỰC TUYẾN", "Giữ chuột phải để kéo vật — thả để phóng", 4.5)
                    pcall(Audio.sfx, "dig_power_1", 0.75)
                    pcall(Audio.sfx, "ui_confirm_0", 0.6)
                    self:zoneEvent("clamp_picked", { pickup = pk })
                    self:radio("pickup_clamp")
                end
            end
        end
    end
end

-- Checkpoints & saves ------------------------------------------------------------
function Game:writeSave(silent)
    if not self.player or not self.world then return end
    local zone = self.zoneIndex or 1
    local p = self.player
    local cp = {
        zone = zone,
        health = math.max(math.floor(math.max(p.health or 100, 70) + 0.5), 1),
        ammo = math.max(math.floor(p.ammo or 72), 48),
        clampUnlocked = (p.clampUnlocked == true) or zone > 1,
        playTime = self.playTime or 0,
        stats = copyStats(self.stats),
        savedAt = os.time(),
    }
    self._save = cp
    self._saveChecked = true
    self.checkpoint = { zone = zone, x = self.world.meta.spawn and self.world.meta.spawn.x or 0,
        y = self.world.meta.spawn and self.world.meta.spawn.y or 0,
        z = self.world.meta.spawn and self.world.meta.spawn.z or 0.2,
        yaw = self.world.meta.spawn and self.world.meta.spawn.yaw or 0,
        health = cp.health, ammo = cp.ammo, clampUnlocked = cp.clampUnlocked }
    writeTableFile("save.lua", cp)
    if not silent then
        self:toast("CHECKPOINT ĐÃ LƯU", "Tiến trình đã được đồng bộ", 2.4)
    end
end

function Game:saveCheckpoint() self:writeSave(false) end

function Game:hasSave()
    self._save = readTableFile("save.lua")
    return self._save ~= nil and type(self._save.zone) == "number"
end

function Game:doCheckpoint(t)
    self:writeSave(false)
    if t and t.radio then self:radio(t.radio) end
end

-- Zone loading --------------------------------------------------------------------
function Game:loadZone(index, opts)
    opts = opts or {}
    local prev = self.world
    if prev then pcall(prev.destroy, prev) end
    local ok, zoneMod = pcall(require, "src.zones.zone" .. tostring(index))
    if not ok then
        error("Cinderline 17: cannot load zone " .. tostring(index) .. ": " .. tostring(zoneMod))
    end
    Game._mods["src.zones.zone" .. tostring(index)] = zoneMod
    local meta = zoneMod.meta or {}
    local world = World.new(meta, zoneMod)
    zoneMod.build(world)
    world:finalize()
    self.world = world
    self.zoneIndex = index
    self.zone = meta
    self.module = zoneMod
    self.boss = nil
    self.flashlightOn = false
    self.marker = nil
    self.prompt = nil
    self.hitMarker = 0
    self.damageFlash = 0
    self.healFlash = 0
    self.card = nil
    self.cardTimer = 0
    self.endingT = 0
    self.cineDone = false
    self.flags = {}
    self:clearRadio()

    -- environment and audio
    local env = world.env or {}
    world.env = env
    env.fogColor = env.fogColor or { 0.055, 0.085, 0.105 }
    env.fogDensity = env.fogDensity or 0.03
    env.fogStart = env.fogStart or 3.0
    env.ambient = env.ambient or { 0.36, 0.42, 0.48 }
    env.sunDir = env.sunDir or { 0.45, 0.25, 0.85 }
    env.sunColor = env.sunColor or { 0.55, 0.46, 0.36 }
    env.camPos = env.camPos or { 0, 0, 1.7 }
    env.flashPos = env.flashPos or { 0, 0, 2 }
    env.flashDir = env.flashDir or { 1, 0, 0 }
    env.flashOn = env.flashOn or 0
    env.flashColor = env.flashColor or { 1.0, 0.87, 0.68 }
    local function v3(v, a, b, c)
        if type(v) ~= "table" or type(v[1]) ~= "number" or type(v[2]) ~= "number" or type(v[3]) ~= "number" then return { a, b, c } end
        return v
    end
    env.fogColor = v3(env.fogColor, 0.055, 0.085, 0.105)
    env.ambient = v3(env.ambient, 0.36, 0.42, 0.48)
    env.sunDir = v3(env.sunDir, 0.45, 0.25, 0.85)
    env.sunColor = v3(env.sunColor, 0.55, 0.46, 0.36)
    env.camPos = v3(env.camPos, 0, 0, 1.7)
    env.flashPos = v3(env.flashPos, 0, 0, 2)
    env.flashDir = v3(env.flashDir, 1, 0, 0)
    env.flashColor = v3(env.flashColor, 1.0, 0.87, 0.68)
    env.fogDensity = tonumber(env.fogDensity) or 0.03
    env.fogStart = tonumber(env.fogStart) or 3.0
    env.flashOn = tonumber(env.flashOn) or 0
    Gfx.env = env
    FX.reset()
    FX.init(self)
    FX.setWeather(meta.weather or "none", meta.weatherCount)
    Audio.music(meta.music or ("zone" .. tostring(index)), 1.0)
    Audio.amb(meta.amb or "wind", 0.5)

    -- camera
    local spawn = opts.spawn or meta.spawn or { x = 0, y = 0, z = 0.2, yaw = 0, pitch = 0 }
    local cam = self.cam or Camera.new(spawn.x, spawn.y, (spawn.z or 0.2) + 1.62, spawn.yaw or 0, 0)
    cam.x, cam.y, cam.z = spawn.x, spawn.y, (spawn.z or 0.2) + 1.62
    cam.yaw, cam.pitch = spawn.yaw or 0, 0
    cam.fov = 72; cam.zoom = 1; cam.shake = 0; cam.recoilPitch = 0; cam.recoilYaw = 0; cam.bobAmp = 0
    cam.shakeTime = 0
    cam:apply(0, g3d)
    self.cam = cam
    Gfx.cam = cam

    -- player
    local P = playerModule()
    if not P then
        error("Cinderline 17: src/player.lua missing: " .. tostring((self._modErrors or {})["src.player"]))
    end
    local ps = {
        x = spawn.x, y = spawn.y, z = spawn.z or 0.2,
        yaw = spawn.yaw or 0, pitch = spawn.pitch or 0,
    }
    local player = P.new(self, ps)
    player.x, player.y, player.z = spawn.x, spawn.y, spawn.z or 0.2
    player.yaw = spawn.yaw or 0
    player.pitch = spawn.pitch or 0
    if opts.playerState then
        local st = opts.playerState
        if st.health then player.health = math.min(st.health, player.maxHealth or 100) end
        if st.ammo then player.ammo = math.min(st.ammo, player.maxAmmo or 120) end
        if st.clampUnlocked ~= nil then player.clampUnlocked = st.clampUnlocked end
    end
    if index > 1 and opts.playerState == nil then player.clampUnlocked = true end
    player.alive = true
    self.player = player

    if opts.playTime then self.playTime = opts.playTime end
    if opts.stats then self.stats = copyStats(opts.stats) end
    self.objectiveKey = meta.objective or opts.objectiveKey
    self.leavingZone = false
    self.zoneComplete = false

    -- spawn enemies
    local E = enemiesModule()
    if E and world.spawns then
        for _, s in ipairs(world.spawns) do
            local e = E.spawn(world, self, s.kind, s.x, s.y, s.z, s)
            if s.kind == "warden" then self.boss = e end
        end
    end

    if not opts.noSave then self:writeSave(true) end
    return world
end

function Game:beginZone()
    local index = self.zoneIndex or 1
    local meta = self.world and self.world.meta or {}
    local ch = (story().chapters or {})[index] or {}
    self.card = {
        index = index,
        zone = string.format("%02d", index),
        vi_title = ch.vi_title or meta.vi_title or ("KHU VỰC " .. tostring(index)),
        en_title = ch.en_title or meta.en_title or ("ZONE " .. tostring(index)),
        vi_subtitle = ch.vi_subtitle or meta.subtitle or "",
        tagline = ch.tagline or "",
    }
    self.cardTimer = 5.2
    if self.world and self.world.meta and self.world.meta.radioStart then
        for _, id in ipairs(self.world.meta.radioStart) do self:radio(id) end
    end
end

function Game:startNewGame()
    if self.state == "title" and self._leaving then return end
    self._leaving = true
    pcall(Audio.sfx, "ui_confirm_0", 0.6)
    self.stats = newStats()
    self.playTime = 0
    self.flags = {}
    self.toasts = {}
    self.checkpoint = nil
    self.objectiveKey = nil
    self:clearRadio()
    local ok, err = xpcall(function()
        self:loadZone(1, { noSave = true })
        local C = cineModule()
        if C and C.startIntro then
            C.startIntro(self)
            self:setMouse(false)
        else
            self:setPlaying()
            self:beginZone()
            self:writeSave(true)
        end
    end, debug.traceback)
    if not ok then
        print("[Game] startNewGame failed: " .. tostring(err))
        self._leaving = false
        self:toTitle()
        return
    end
    self._leaving = false
end

function Game:continueGame()
    if not self:hasSave() then return end
    local sv = self._save
    if not sv or type(sv.zone) ~= "number" then return end
    if self.state ~= "title" then return end
    pcall(Audio.sfx, "ui_confirm_0", 0.6)
    local ok, err = xpcall(function()
        self.stats = copyStats(sv.stats)
        self.playTime = sv.playTime or 0
        local zone = U.clamp(math.floor(sv.zone), 1, 4)
        self:loadZone(zone, {
            playTime = sv.playTime or 0, stats = self.stats,
            playerState = { health = sv.health or 100, ammo = sv.ammo or 72, clampUnlocked = sv.clampUnlocked or zone > 1 },
            noSave = true,
        })
        self:setPlaying()
        self:beginZone()
    end, debug.traceback)
    if not ok then
        print("[Game] continueGame failed: " .. tostring(err))
        self:toTitle()
    end
end

function Game:loadTitle()
    local TS = mod("src.title_scene")
    if TS then TS.enter(self) end
    self.state = "title"
    self.player = nil
    self.boss = nil
    self.cine = nil
    self.cineCam = nil
    self.prompt = nil
    self.marker = nil
    self.objectiveKey = nil
    self.cardTimer = 0
    self.card = nil
    self.damageFlash = 0
    self.healFlash = 0
    self.hitMarker = 0
    self.letterbox = 0
    self.letterboxTarget = 0
    self.toasts = {}
    self:clearRadio()
end

function Game:toTitle()
    pcall(Audio.sfx, "ui_back_0", 0.5)
    local ok, err = xpcall(function() self:loadTitle() end, debug.traceback)
    if not ok then print("[Game] toTitle failed: " .. tostring(err)) end
    self:setMouse(false)
end

function Game:quit()
    love.event.quit()
end

-- State transitions ---------------------------------------------------------------
function Game:setPlaying()
    self.state = "playing"
    self.letterboxTarget = 0
    self:setMouse(true)
end

function Game:pause()
    if self.state ~= "playing" then return end
    self.state = "paused"
    self:setMouse(false)
    pcall(Audio.sfx, "ui_click_0", 0.5)
    local UI = uiModule()
    if UI and UI.onPause then pcall(UI.onPause, self) end
end

function Game:resume()
    if self.state ~= "paused" then return end
    pcall(Audio.sfx, "ui_back_0", 0.5)
    self.state = "playing"
    self:setMouse(true)
    local UI = uiModule()
    if UI and UI.onResume then pcall(UI.onResume, self) end
end

function Game:finishIntro()
    if self.state ~= "intro" then return end
    self.cine = nil
    self.cineCam = nil
    self:purgeRadio("intro_")
    self:setPlaying()
    self:beginZone()
    self:writeSave(true)
end

function Game:refreshZone(row)
    local zone = row.zone or self.zoneIndex or 1
    local ok, err = xpcall(function()
        self:loadZone(zone, {
            playTime = row.playTime or self.playTime or 0,
            stats = row.stats or self.stats,
            playerState = {
                health = row.health or 100, ammo = row.ammo or 72,
                clampUnlocked = (row.clampUnlocked == true) or zone > 1,
            },
            noSave = true,
        })
        self:setPlaying()
        self:beginZone()
        self:writeSave(true)
    end, debug.traceback)
    if not ok then print("[Game] refreshZone failed: " .. tostring(err)) end
end

function Game:retryCheckpoint()
    pcall(Audio.sfx, "ui_confirm_0", 0.55)
    local sv = readTableFile("save.lua")
    if not sv or type(sv.zone) ~= "number" then
        sv = { zone = self.zoneIndex or 1, health = 100, ammo = 72, clampUnlocked = (self.zoneIndex or 1) > 1, playTime = 0 }
    end
    if sv.zone ~= self.zoneIndex and self.zoneIndex and not love.filesystem.getInfo("save.lua") then sv.zone = self.zoneIndex end
    -- If the last save belongs to another zone (should not happen normally), restart current zone instead.
    if self.zoneIndex and sv.zone ~= self.zoneIndex then
        sv.zone = self.zoneIndex
        sv.health = math.max(sv.health or 100, 75)
        sv.ammo = math.max(sv.ammo or 72, 60)
        sv.clampUnlocked = true
    end
    self.stats.deaths = 0
    self:refreshZone({ zone = sv.zone, health = sv.health or 100, ammo = sv.ammo or 72,
        clampUnlocked = sv.clampUnlocked, playTime = sv.playTime or self.playTime, stats = self.stats })
end

function Game:restartZone()
    pcall(Audio.sfx, "ui_confirm_0", 0.55)
    local zone = self.zoneIndex or 1
    self.stats.deaths = 0
    self:refreshZone({ zone = zone, health = 100, ammo = 72, clampUnlocked = (zone > 1) or (self.player and self.player.clampUnlocked == true),
        playTime = self.playTime or 0, stats = self.stats })
end

function Game:nextZone()
    if self.leavingZone or self.zoneComplete then return end
    self.zoneComplete = true
    self.leavingZone = true
    local nz = (self.zoneIndex or 1) + 1
    pcall(Audio.sfx, "door_open_0", 0.7)
    if nz > 4 then
        self.leavingZone = false
        self:triggerEnding()
        return
    end
    local p = self.player
    local pstate = {
        health = p and math.max(math.min(p.health or 100, 100), 45) or 100,
        ammo = p and math.max(p.ammo or 72, 36) or 72,
        clampUnlocked = true,
    }
    local ok, err = xpcall(function()
        self:loadZone(nz, { playerState = pstate, playTime = self.playTime, stats = self.stats, noSave = true })
        self:setPlaying()
        self:beginZone()
        self:writeSave(true)
    end, debug.traceback)
    self.leavingZone = false
    if not ok then
        print("[Game] nextZone failed: " .. tostring(err))
        self:triggerEnding()
    end
end

function Game:triggerEnding()
    if self.state == "ending" then return end
    self.state = "ending"
    self.endingT = 0
    self.cineDone = false
    self.flashlightOn = false
    self.marker = nil
    self.prompt = nil
    self.cardTimer = 0
    self.hitMarker = 0
    self.letterboxTarget = 1
    self:setMouse(false)
    pcall(Audio.stopAmb)
    local C = cineModule()
    if C and C.startEnding then
        local ok, err = xpcall(function() C.startEnding(self) end, debug.traceback)
        if not ok then
            print("[Game] startEnding failed: " .. tostring(err))
            self.cine = nil
            self:finishEnding()
        end
    else
        self:finishEnding()
    end
end

function Game:finishEnding()
    if self.state ~= "ending" then return end
    self.cine = nil
    self.cineCam = nil
    self.cineDone = true
    self.letterboxTarget = 0
    Audio.stopMusic()
    Audio.music("ending", 1.0)
    Audio.amb("wind", 0.25)
end

-- Input ---------------------------------------------------------------------------
function Game:keypressed(key, scancode, isrepeat)
    if key == "m" and not isrepeat and (self.state == "playing" or self.state == "title") then
        local muted = Audio.toggleMute()
        if self.state == "playing" then self:toast(muted and "ÂM THANH: TẮT" or "ÂM THANH: BẬT", "Nhấn M để chuyển", 1.5) end
        return
    end
    local state = self.state
    if state == "playing" then
        if key == "escape" and not isrepeat then self:pause(); return end
        local P = playerModule()
        if P and P.keypressed then P.keypressed(self.player, self, key, scancode, isrepeat) end
        local UI = uiModule()
        if UI and UI.keypressed then UI.keypressed(self, key, scancode, isrepeat) end
    elseif state == "intro" then
        if key == "space" or key == "return" or key == "kpenter" or key == "escape" then
            local C = cineModule()
            if C and C.skip then C.skip(self) end
        end
    elseif state == "ending" then
        if self.cine and self.cine.active then
            if key == "space" or key == "return" or key == "kpenter" or key == "escape" then
                local C = cineModule()
                if C and C.skip then C.skip(self) end
            end
        else
            local UI = uiModule()
            if UI and UI.keypressed then UI.keypressed(self, key, scancode, isrepeat) end
        end
    else
        local UI = uiModule()
        if UI and UI.keypressed then UI.keypressed(self, key, scancode, isrepeat) end
    end
end

function Game:mousepressed(x, y, button, istouch)
    if self.state == "playing" then
        local UI = uiModule()
        if UI and UI.mousepressed then UI.mousepressed(self, x, y, button) end
    else
        local UI = uiModule()
        if UI and UI.mousepressed then UI.mousepressed(self, x, y, button) end
    end
end

function Game:mousereleased(x, y, button, istouch)
    local UI = uiModule()
    if UI and UI.mousereleased then UI.mousereleased(self, x, y, button) end
end

function Game:mousemoved(x, y, dx, dy, istouch)
    if self.state == "playing" then
        if math.abs(dx) > 500 or math.abs(dy) > 500 then return end
        local P = playerModule()
        if P and P.mousemoved and self.player and self.player.alive then
            P.mousemoved(self.player, self, dx, dy)
        end
    else
        local UI = uiModule()
        if UI and UI.mousemoved then UI.mousemoved(self, x, y, dx, dy) end
    end
end

function Game:wheelmoved(x, y)
    local UI = uiModule()
    if UI and UI.wheelmoved then UI.wheelmoved(self, x, y) end
end

-- Update helpers ------------------------------------------------------------------
function Game:updateEffects(dt)
    self.hitMarker = math.max(0, (self.hitMarker or 0) - dt)
    self.damageFlash = U.approach(self.damageFlash or 0, 0, dt * 1.9)
    self.healFlash = U.approach(self.healFlash or 0, 0, dt * 1.7)
    local lt = self.letterboxTarget or 0
    self.letterbox = U.approach(self.letterbox or 0, lt, dt * 2.6)
    local ts = self.toasts or {}
    local n = 0
    for i = 1, #ts do
        local t = ts[i]
        t.t = t.t + dt
        if t.t < t.dur then n = n + 1; ts[n] = t end
    end
    for i = #ts, n + 1, -1 do ts[i] = nil end
    if self.cardTimer and self.cardTimer > 0 then self.cardTimer = math.max(0, self.cardTimer - dt) end
end

function Game:applyCamera(dt)
    local cam = self.cam
    if not cam then return end
    cam:update(dt)
    if g3d then cam:apply(dt, g3d) end
    Gfx.cam = cam
    local w = self.world
    if w then
        Gfx.lights = w.lights
        Gfx.lightTime = self.time or 0
        local env = w.env
        if env then
            env.camPos = env.camPos or {}
            env.camPos[1], env.camPos[2], env.camPos[3] = cam.x, cam.y, cam.z
            local fwd = { cam:appliedForward() }
            local fx, fy, fz = fwd[1], fwd[2], fwd[3]
            env.flashDir = env.flashDir or {}
            env.flashDir[1], env.flashDir[2], env.flashDir[3] = fx, fy, fz
            env.flashPos = env.flashPos or {}
            env.flashPos[1] = cam.x + fx * 0.25
            env.flashPos[2] = cam.y + fy * 0.25
            env.flashPos[3] = cam.z + fz * 0.25
            env.flashOn = (self.flashlightOn and (self.state == "playing" or self.state == "paused")) and 1 or 0
            env.flashColor = env.flashColor or { 1.0, 0.86, 0.66 }
            Gfx.applyEnv(env, cam)
        end
    end
end

function Game:updateCameraFromCine(dt)
    local cam = self.cam
    local cc = self.cineCam
    if cam and cc then
        cam.x, cam.y, cam.z = cc.x or cam.x, cc.y or cam.y, cc.z or cam.z
        cam.yaw, cam.pitch = cc.yaw or cam.yaw, cc.pitch or cam.pitch
        if cc.fov then cam.fov = cc.fov end
    end
    if cam then
        cam.bobAmp = 0
        cam.recoilPitch = 0
        cam.recoilYaw = 0
        if cc and cc.shake then cam:addShake(cc.shake) end
    end
    self:applyCamera(dt)
end

function Game:creditsOrbit(dt)
    local cam = self.cam
    if not cam then return end
    local t = self.endingT or 0
    local cx, cy = 2 + math.cos(t * 0.09) * 12.5, math.sin(t * 0.09) * 12.5
    local cz = 7.4 + math.sin(t * 0.13) * 0.7
    local tx, ty, tz = 13 + math.sin(t * 0.05) * 2, math.cos(t * 0.06) * 2, 3.4
    cam.x, cam.y, cam.z = cx, cy, cz
    cam.yaw, cam.pitch = cam:dirToAngles(tx - cx, ty - cy, tz - cz)
    cam.fov = 58
    cam.bobAmp = 0
    self:applyCamera(dt)
end

function Game:update(dt)
    if not self.loaded then return end
    dt = math.min(dt or 0.016, 0.05)
    if dt < 0 then dt = 0 end
    self.lastDt = dt
    self.frame = (self.frame or 0) + 1
    self.time = (self.time or 0) + dt
    self:applyAudio()
    Audio.update(dt)
    local state = self.state

    if state ~= "paused" and state ~= "title" then
        self:updateRadio(dt)
    end
    if state ~= "paused" then
        self:updateEffects(dt)
    end

    if state == "title" then
        local TS = mod("src.title_scene")
        if TS and self.world then
            TS.update(self, dt)
        end
    elseif state == "intro" then
        local C = cineModule()
        if C and C.update then
            C.update(self, dt)
        else
            self:finishIntro()
        end
        if self.world then self.world:update(dt, self) end
        if self.state == "intro" then
            self:updateCameraFromCine(dt)
            FX.update(dt)
        end
    elseif state == "playing" then
        local p = self.player
        if p then
            local P = playerModule()
            if P and P.update then P.update(p, self, dt) end
            -- low health warning fallback
            if p.alive and (p.health or 0) > 0 and (p.health or 0) <= 30 and not p.lowHealthWarned and not p._lowWarned then
                p.lowHealthWarned = true; p._lowWarned = true
                self:radio("low_health")
            end
            if p.health and p.health > 50 then p._lowWarned = false end
            if (p.z or 0) < -30 then
                p.health = 0; p.alive = false
                self:onPlayerDeath()
            end
        end
        if self.state == "playing" and self.world then
            local E = enemiesModule()
            if E and E.update then E.update(self.world, self, dt) end
            local PR = propsModule()
            if PR and PR.update then PR.update(self.world, self, dt) end
            self.world:update(dt, self)
            if self.state == "playing" then
                self:updatePickups()
                self:updateTriggers()
            end
        end
        if self.state == "playing" or self.state == "dead" then
            self:applyCamera(dt)
            FX.update(dt)
        end
    elseif state == "paused" then
        -- frozen world; camera keeps last applied transform
    elseif state == "dead" then
        self.deathT = (self.deathT or 0) + dt
        if self.world then
            local E = enemiesModule()
            if E and E.update then E.update(self.world, self, dt) end
            local PR = propsModule()
            if PR and PR.update then PR.update(self.world, self, dt) end
            self.world:update(dt, self)
        end
        local cam = self.cam
        if cam then
            cam.pitch = U.lerp(cam.pitch, -0.35, math.min(1, dt * 1.6))
            if self.player then
                cam.x, cam.y = self.player.x, self.player.y
                cam.z = U.lerp(cam.z, (self.player.z or 0.2) + 0.85, math.min(1, dt * 1.4))
            end
        end
        self:applyCamera(dt)
        FX.update(dt)
    elseif state == "ending" then
        self.endingT = (self.endingT or 0) + dt
        local C = cineModule()
        local cineActive = self.cine and self.cine.active
        if cineActive then
            if C and C.update then C.update(self, dt) end
            if self.world then self.world:update(dt, self) end
            if self.cine and self.cine.active then self:updateCameraFromCine(dt) end
        else
            if self.world then self.world:update(dt, self) end
            self:creditsOrbit(dt)
        end
        local E = enemiesModule()
        if self.world and E and E.update then E.update(self.world, self, dt) end
        local PR = propsModule()
        if self.world and PR and PR.update then PR.update(self.world, self, dt) end
        FX.update(dt)
    end

    local UI = uiModule()
    if UI and UI.update then
        local ok, err = xpcall(function() UI.update(self, dt) end, debug.traceback)
        if not ok and not self._uiWarned then self._uiWarned = true; print("[UI update error] " .. tostring(err)) end
    end
end

function Game:draw()
    local w = self.world
    local cam = self.cam
    if w and cam then
        Gfx.cam = cam
        Gfx.beginScene(self.time)
        w:drawStatic()
        local PR = propsModule()
        if PR and PR.draw then PR.draw(w, self, cam) end
        local E = enemiesModule()
        if E and E.draw then E.draw(w, self, cam) end
        local P = playerModule()
        if P and P.draw and self.player and (self.state == "playing" or self.state == "paused" or self.state == "dead") then
            if self.player.visible ~= false then P.draw(self.player, self, cam) end
        end
        FX.drawWorld(cam, w, self.lastDt or 0.016)
        local lb = self.letterbox or 0
        local fade = 0
        if self.state == "intro" and self.cine then
            local t = self.cine.t or 0
            fade = math.max(0, 1 - t / 0.8)
        elseif self.state == "ending" then
            local t = self.endingT or 0
            fade = math.max(0, 0.6 - t / 1.5)
        end
        Gfx.presentPost({
            bloom = 0.62,
            bloomThreshold = 0.74,
            time = self.time,
            damage = (self.damageFlash or 0) * 0.6 + (self.healFlash or 0) * -0.1,
            fade = fade,
            letterbox = lb,
            grain = 0.055,
            vignette = 0.72,
            scanline = 0.2,
            gradeShadow = { 0.82, 0.98, 1.06 },
            gradeHigh = { 1.07, 0.99, 0.90 },
            exposure = 1.0,
            saturation = 1.0,
        })
    else
        love.graphics.setCanvas()
        love.graphics.clear(0.01, 0.015, 0.022, 1)
    end
    local UI = uiModule()
    if UI and UI.draw then
        local ok, err = xpcall(function() UI.draw(self) end, debug.traceback)
        if not ok and not self._uiDrawWarned then self._uiDrawWarned = true; print("[UI draw error] " .. tostring(err)) end
    end
end

return Game