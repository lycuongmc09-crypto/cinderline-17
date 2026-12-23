-- Cinderline 17 audio manager: pooled SFX, fading music/ambience, one-shot radio voice.
local A = require("src.assets")
local Audio = {}

Audio.master = 1.0
Audio.musicVolume = 0.55
Audio.sfxVolume = 0.85
Audio.voiceVolume = 1.0
Audio.ambVolume = 0.55
Audio.muted = false

local proto = {}
local missing = {}
local musicCurrent, musicTarget, musicVol = nil, 0.6, 0
local ambCurrent, ambTarget, ambVol = nil, 0.5, 0
local voiceSource = nil
Audio.musicName = nil
Audio.ambName = nil

local function getSource(kind, name)
    local path = "assets/audio/" .. kind .. "/" .. name .. ".ogg"
    if not love.filesystem.getInfo(path) then
        if not missing[path] then missing[path] = true; print("[Audio] missing " .. path) end
        return nil
    end
    local ok, src = pcall(love.audio.newSource, path, "static")
    if not ok then return nil end
    return src
end

function Audio.init()
    -- nothing heavy; sources load lazily
end

function Audio.sfx(name, volume, pitch)
    if Audio.muted then return end
    local p = proto[name]
    if p == nil then
        p = getSource("sfx", name) or false
        proto[name] = p
    end
    if not p then return end
    local ok, src = pcall(p.clone, p)
    if not ok then return end
    src:setVolume((volume or 0.8) * Audio.sfxVolume * Audio.master)
    if pitch then src:setPitch(pitch) elseif math.random() < 0.5 then src:setPitch(0.95 + math.random() * 0.10) end
    src:play()
    return src
end

-- opts: volume, pitch, loop
function Audio.play(name, opts)
    opts = opts or {}
    return Audio.sfx(name, opts.volume or 0.8, opts.pitch)
end

function Audio.music(name, volume)
    if Audio.musicName == name and musicCurrent then
        musicTarget = volume or Audio.musicVolume
        return
    end
    if musicCurrent then
        musicCurrent:stop()
        musicCurrent = nil
    end
    Audio.musicName = name
    musicTarget = volume or Audio.musicVolume
    musicCurrent = nil
    if not name then musicVol = 0; return end
    local path = "assets/audio/music/" .. name .. ".ogg"
    if not love.filesystem.getInfo(path) then
        if not missing[path] then missing[path] = true; print("[Audio] missing music " .. path) end
        return
    end
    local ok, src = pcall(love.audio.newSource, path, "stream")
    if not ok then return end
    src:setLooping(true)
    src:setVolume(0)
    src:play()
    musicCurrent = src
    musicVol = 0
end

function Audio.stopMusic()
    musicTarget = 0
end

function Audio.amb(name, volume)
    if Audio.ambName == name and ambCurrent then
        ambTarget = volume or Audio.ambVolume
        return
    end
    if ambCurrent then ambCurrent:stop(); ambCurrent = nil end
    Audio.ambName = name
    ambTarget = volume or Audio.ambVolume
    ambCurrent = nil
    if not name then ambVol = 0; return end
    local path = "assets/audio/amb/" .. name .. ".ogg"
    if not love.filesystem.getInfo(path) then
        if not missing[path] then missing[path] = true; print("[Audio] missing amb " .. path) end
        return
    end
    local ok, src = pcall(love.audio.newSource, path, "stream")
    if not ok then return end
    src:setLooping(true)
    src:setVolume(0)
    src:play()
    ambCurrent = src
    ambVol = 0
end

function Audio.stopAmb()
    ambTarget = 0
end

-- Play a one-shot radio voice line. Returns duration (seconds) if known.
function Audio.voice(id, volume)
    if Audio.muted then return nil end
    Audio.stopVoice()
    local src = getSource("voice", id)
    if not src then return nil end
    src:setVolume((volume or 1.0) * Audio.voiceVolume * Audio.master)
    local ok, dur = pcall(src.getDuration, src)
    src:play()
    voiceSource = src
    return (ok and dur and dur > 0.1) and dur or nil
end

function Audio.stopVoice()
    if voiceSource then pcall(voiceSource.stop, voiceSource); voiceSource = nil end
end

function Audio.voicePlaying()
    return voiceSource ~= nil and voiceSource:isPlaying()
end

function Audio.update(dt)
    dt = math.min(dt or 0.016, 0.1)
    if musicCurrent then
        musicVol = musicVol + (musicTarget - musicVol) * math.min(1, dt * 2.5)
        local v = (Audio.muted and 0) or musicVol * Audio.master * (Audio.musicVolume or 1)
        musicCurrent:setVolume(v)
        if musicVol < 0.01 and musicTarget <= 0.001 then
            musicCurrent:stop(); musicCurrent = nil; musicVol = 0
        end
    end
    if ambCurrent then
        ambVol = ambVol + (ambTarget - ambVol) * math.min(1, dt * 2.0)
        local v = (Audio.muted and 0) or ambVol * Audio.master
        ambCurrent:setVolume(v)
        if ambVol < 0.01 and ambTarget <= 0.001 then
            ambCurrent:stop(); ambCurrent = nil; ambVol = 0
        end
    end
    if voiceSource and not voiceSource:isPlaying() then voiceSource = nil end
end

function Audio.toggleMute()
    Audio.muted = not Audio.muted
    if musicCurrent then musicCurrent:setVolume(Audio.muted and 0 or musicVol * Audio.master) end
    return Audio.muted
end

function Audio.stopAll()
    if musicCurrent then musicCurrent:stop() end
    if ambCurrent then ambCurrent:stop() end
    Audio.stopVoice()
    musicCurrent, ambCurrent, voiceSource = nil, nil, nil
    Audio.musicName, Audio.ambName = nil, nil
    musicVol, ambVol = 0, 0
end

return Audio;
