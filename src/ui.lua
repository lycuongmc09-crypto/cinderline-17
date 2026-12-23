-- CINDERLINE 17: Vietnamese HUD, menus, pause/settings/help, dead & victory screens.
-- Drawn on a virtual 1920x1080 grid scaled to the 1280x720 window (scale 2/3).
-- Mouse coordinates are converted back with the inverse scale recorded in draw().
-- Reads game/story data defensively: every field access is nil-safe and story
-- tables are optional (hard-coded Vietnamese fallbacks cover missing data).
local U = require("src.util")
local A = require("src.assets")
local Audio = require("src.audio")
local Cinematics = require("src.cinematics")

local UI = {}

local VW, VH = 1920, 1080

local S = {
    page = nil,            -- nil | "settings" | "help"
    sel = 1,               -- selected index in current menu item list
    sliderSel = 1,
    dragSlider = nil,
    time = 0,
    subKey = nil, subT = 0,
    cardKey = nil, cardT = 0,
    creditsScroll = 0, creditsWait = 0,
    endingMusic = false,
    showControls = false,
    buttons = {},          -- rebuilt every draw; used by mouse handlers
    sliders = {},          -- rebuilt every draw (settings page)
    hoverId = nil,
    sx = 2 / 3, sy = 2 / 3,
    story = nil,
}
UI._state = S
UI._menuRects = S.buttons
UI._buttons = S.buttons

--------------------------------------------------------------------------
-- small helpers
--------------------------------------------------------------------------
local function clamp(v, a, b) return U.clamp(tonumber(v) or 0, a, b) end
local function lerp(a, b, t) return (a or 0) + ((b or 0) - (a or 0)) * t end
local function smooth(a, b, x) return U.smoothstep(a, b, x) end

local function setCol(c, alphaMul)
    if type(c) == "table" then
        love.graphics.setColor(c[1] or 1, c[2] or 1, c[3] or 1, (c[4] or 1) * (alphaMul or 1))
    elseif c then
        love.graphics.setColor(c)
    end
end

local function colA(c, a)
    return { c[1], c[2], c[3], (c[4] or 1) * (a or 1) }
end

local TEAL = { 0.373, 0.89, 0.878, 1 }      -- #5fe3e0
local AMBER = { 1.0, 0.702, 0.278, 1 }      -- #ffb347
local RED = { 1.0, 0.302, 0.227, 1 }        -- #ff4d3a
local WHITE_TXT = { 0.91, 0.937, 0.941, 1 } -- #e8eef0
local MUTED = { 0.62, 0.70, 0.73, 1 }
local DIMTXT = { 0.42, 0.50, 0.53, 1 }
local GREEN = { 0.35, 0.95, 0.55, 1 }

local function font(kind, size)
    local ok, f = pcall(A.font, kind, size)
    if ok and f then
        love.graphics.setFont(f)
        return f
    end
    local f2 = love.graphics.newFont(math.max(8, size or 20))
    love.graphics.setFont(f2)
    return f2
end

local function textWidth(str, f)
    if not str or str == "" then return 0 end
    local ok, w = pcall(function() return f:getWidth(str) end)
    if ok and w then return w end
    return #tostring(str) * 10
end

-- Split a UTF-8 string into codepoints (as byte substrings).
local function chars(s)
    s = tostring(s or "")
    local out, i = {}, 1
    while i <= #s do
        local b = s:byte(i) or 0
        local len = 1
        if b >= 0xF0 then len = 4
        elseif b >= 0xE0 then len = 3
        elseif b >= 0xC0 then len = 2 end
        out[#out + 1] = s:sub(i, i + len - 1)
        i = i + len
    end
    return out
end

local function utf8Sub(s, n)
    if not s then return "" end
    if not n then return s end
    local cs = chars(s)
    if n >= #cs then return s end
    local parts = {}
    for i = 1, math.max(0, n) do parts[#parts + 1] = cs[i] end
    return table.concat(parts)
end

local function utf8Len(s) return #chars(s) end

local function spacedWidth(str, f, spacing)
    local w = 0
    for _, ch in ipairs(chars(str)) do w = w + textWidth(ch, f) + (spacing or 0) end
    return math.max(0, w - (spacing or 0))
end

-- Draw letter-spaced text. align: "left"|"center"|"right" (x is anchor).
local function drawSpaced(str, x, y, f, color, spacing, align)
    spacing = spacing or 4
    local total = spacedWidth(str, f, spacing)
    local cx = x
    if align == "center" then cx = x - total / 2
    elseif align == "right" then cx = x - total end
    setCol(color or WHITE_TXT)
    for _, ch in ipairs(chars(str)) do
        love.graphics.print(ch, cx, y)
        cx = cx + textWidth(ch, f) + spacing
    end
    return total
end

local function drawText(str, x, y, kind, size, color, align, maxW)
    local f = font(kind, size)
    setCol(color or WHITE_TXT)
    if maxW and align then
        love.graphics.printf(tostring(str or ""), x, y, maxW, align)
    elseif align == "center" then
        love.graphics.print(str or "", x - textWidth(str, f) / 2, y)
    elseif align == "right" then
        love.graphics.print(str or "", x - textWidth(str, f), y)
    else
        love.graphics.print(str or "", x, y)
    end
    return f
end

local function rect(x, y, w, h, color)
    setCol(color)
    love.graphics.rectangle("fill", x, y, w, h)
end

local function panel(x, y, w, h, fillA, border)
    setCol({ 0.03, 0.06, 0.08, fillA or 0.82 })
    love.graphics.rectangle("fill", x, y, w, h, 10, 10)
    setCol(border or colA(TEAL, 0.45))
    love.graphics.setLineWidth(2)
    love.graphics.rectangle("line", x, y, w, h, 10, 10)
end

local function cornerBrackets(x, y, w, h, len, color, lw)
    len = len or 26
    setCol(color or AMBER)
    love.graphics.setLineWidth(lw or 3)
    local L = love.graphics.line
    L(x, y + len, x, y, x + len, y)
    L(x + w - len, y, x + w, y, x + w, y + len)
    L(x + w, y + h - len, x + w, y + h, x + w - len, y + h)
    L(x + len, y + h, x, y + h, x, y + h - len)
end

local function hline(x, y, w, color, lw)
    setCol(color)
    love.graphics.setLineWidth(lw or 2)
    love.graphics.line(x, y, x + w, y)
end

-- Vertical/horizontal gradient strips for overlays (from dark to transparent).
local function gradientRect(x, y, w, h, color, maxA, direction)
    local steps = 18
    local base = { color[1], color[2], color[3] }
    for i = 0, steps - 1 do
        local t = i / (steps - 1)
        local a = maxA * (1 - t)
        local c = { base[1], base[2], base[3], a }
        if direction == "left" then
            rect(x + w * t, y, w / steps + 1, h, c)
        elseif direction == "right" then
            rect(x + w * (1 - t) - w / steps, y, w / steps + 1, h, c)
        elseif direction == "top" then
            rect(x, y + h * t, w, h / steps + 1, c)
        else -- bottom: strongest at bottom edge
            rect(x, y + h - h / steps * (i + 1), w, h / steps + 1, { base[1], base[2], base[3], maxA * (1 - t) })
        end
    end
end

local function vignetteEdges(color, alpha, thickness)
    if alpha <= 0.004 then return end
    local steps = 10
    local th = thickness or 150
    for i = 0, steps - 1 do
        local t = i / steps
        local a = alpha * (1 - t) * (1 - t)
        local c = { color[1], color[2], color[3], a }
        -- top / bottom
        rect(0, t * th, VW, th / steps + 1, c)
        rect(0, VH - (t * th) - th / steps, VW, th / steps + 1, c)
        -- left / right
        rect(t * th, 0, th / steps + 1, VH, c)
        rect(VW - t * th - th / steps, 0, th / steps + 1, VH, c)
    end
end

local function scanlines(alpha)
    setCol({ 0, 0, 0, alpha or 0.035 })
    for y = 0, VH, 6 do love.graphics.rectangle("fill", 0, y, VW, 1) end
end

local _uiCache = {}
local function uiImage(name)
    if _uiCache[name] == nil then
        local ok, img = pcall(A.ui, name)
        _uiCache[name] = (ok and img) or false
    end
    return _uiCache[name] or nil
end

local function sfx(name, vol)
    if Audio and Audio.sfx then pcall(Audio.sfx, name, vol or 0.7) end
end

--------------------------------------------------------------------------
-- settings
--------------------------------------------------------------------------
local function ensureSettings(game)
    if not game then return nil end
    if type(game.settings) ~= "table" then
        game.settings = { sensitivity = 1.0, master = 1.0, music = 0.55, sfx = 0.85 }
    end
    local s = game.settings
    if s.sensitivity == nil then s.sensitivity = 1.0 end
    if s.master == nil then s.master = 1.0 end
    if s.music == nil then s.music = s.musicVolume or 0.55 end
    if s.sfx == nil then s.sfx = s.sfxVolume or 0.85 end
    s.sensitivity = clamp(s.sensitivity, 0.3, 2.0)
    s.master = clamp(s.master, 0, 1)
    s.music = clamp(s.music, 0, 1)
    s.sfx = clamp(s.sfx, 0, 1)
    return s
end

local function applySettings(game, announceMusic)
    local s = ensureSettings(game)
    if not s or not Audio then return end
    Audio.master = s.master
    Audio.musicVolume = s.music
    Audio.sfxVolume = s.sfx
    if announceMusic and Audio.musicName and Audio.music then
        pcall(Audio.music, Audio.musicName, s.music)
    end
end

local SLIDERS = {
    { key = "sensitivity", label = "ĐỘ NHẠY CHUỘT", min = 0.3, max = 2.0, fmt = function(v) return string.format("%.2f×", v) end },
    { key = "master", label = "ÂM LƯỢNG TỔNG", min = 0, max = 1, fmt = function(v) return string.format("%d%%", math.floor(v * 100 + 0.5)) end },
    { key = "music", label = "NHẠC NỀN", min = 0, max = 1, fmt = function(v) return string.format("%d%%", math.floor(v * 100 + 0.5)) end },
    { key = "sfx", label = "HIỆU ỨNG ÂM THANH", min = 0, max = 1, fmt = function(v) return string.format("%d%%", math.floor(v * 100 + 0.5)) end },
}

local function setSlider(game, idx, value)
    local def = SLIDERS[idx]
    if not def then return end
    local s = ensureSettings(game)
    if not s then return end
    local v = clamp(value, def.min, def.max)
    v = math.floor(v * 100 + 0.5) / 100
    s[def.key] = v
    applySettings(game, true)
end

local function adjustSlider(game, idx, steps)
    local def = SLIDERS[idx]
    if not def then return end
    local s = ensureSettings(game)
    local cur = s and s[def.key] or def.min
    local step = (def.max - def.min) * 0.05
    setSlider(game, idx, cur + steps * step)
    sfx("ui_switch_0", 0.5)
end

--------------------------------------------------------------------------
-- story data (defensive)
--------------------------------------------------------------------------
local function getStory(game)
    if game and type(game.story) == "table" then return game.story end
    if game and game.world and type(game.world.story) == "table" then return game.world.story end
    if S.story then return S.story end
    local ok, m = pcall(require, "src.story")
    if ok and type(m) == "table" then
        S.story = m
        return m
    end
    return nil
end

local CHAPTER_FALLBACK = {
    { vi_title = "KHU TRO TÀN", en_title = "ASHEN QUARTER", vi_subtitle = "Mưa tro trên đường phố Meridian-17", tagline = "Tần số 17 // Tín hiệu còn sống" },
    { vi_title = "KÊNH KHÔ", en_title = "DRY CANAL", vi_subtitle = "Dưới đáy kênh cạn nước", tagline = "Giữ thấp. Đừng để bị phát hiện" },
    { vi_title = "DÂY CHUYỀN LÒ", en_title = "FOUNDRY LINE", vi_subtitle = "Nơi sự thật bị nung chảy", tagline = "Ba cầu dao. Một thang máy" },
    { vi_title = "THÁP TRUYỀN PHÁT", en_title = "RELAY SPIRE", vi_subtitle = "Đỉnh tháp và giọng nói cuối cùng", tagline = "Phá vỡ sự im lặng" },
}

local function getChapter(game)
    local zi = 1
    if game then zi = math.floor(tonumber(game.zoneIndex) or 1) end
    if zi < 1 then zi = 1 end
    local out = {}
    local fb = CHAPTER_FALLBACK[zi] or CHAPTER_FALLBACK[1]
    out.vi_title, out.en_title = fb.vi_title, fb.en_title
    out.vi_subtitle, out.tagline = fb.vi_subtitle, fb.tagline
    out.index = zi
    -- world meta (zone meta) wins over fallbacks when story data is absent
    local meta = game and game.world and game.world.meta
    if type(meta) == "table" then
        out.vi_title = meta.vi_title or meta.title_vi or out.vi_title
        out.en_title = meta.en_title or meta.title_en or meta.title or out.en_title
        out.vi_subtitle = meta.vi_subtitle or meta.subtitle_vi or meta.subtitle or out.vi_subtitle
        out.tagline = meta.tagline or out.tagline
    end
    local st = getStory(game)
    local ch = nil
    if st and type(st.chapters) == "table" then
        local list = st.chapters
        if type(list[zi]) == "table" then
            ch = list[zi]
        else
            for _, v in pairs(list) do
                if type(v) == "table" and (tonumber(v.index) == zi or tonumber(v.zone) == zi or tostring(v.id or "") == ("zone" .. zi)) then
                    ch = v
                    break
                end
            end
        end
    end
    if type(ch) == "table" then
        out.vi_title = ch.vi_title or ch.vi or out.vi_title
        out.en_title = ch.en_title or ch.en or ch.title or out.en_title
        out.vi_subtitle = ch.vi_subtitle or ch.vi_sub or ch.subtitle or out.vi_subtitle
        out.tagline = ch.tagline or out.tagline
    end
    return out
end

local OBJECTIVE_FALLBACK = {
    ch1_reach = { vi = "ĐẾN CỔNG KIỂM SOÁT PHÍA ĐÔNG", hint = "Đi dọc phố chính, giữ cảnh giác với tuần tra" },
    ch1_clamp = { vi = "NHẶT VECTOR CLAMP", hint = "Thiết bị phát sáng màu cyan gần điểm bắt đầu" },
    ch1_gate = { vi = "QUA CỔNG ĐÔNG", hint = "Đẩy canister nhiên liệu vào rào chắn rồi kích nổ" },
    ch2_sluice = { vi = "MỞ HAI VAN ĐIỀU ÁP", hint = "Tìm van ở hai bên thành kênh" },
    ch2_cross = { vi = "VƯỢT QUA CỬA XẢ ĐẾN THANG MÁY", hint = "Cửa xả đã mở — đi tiếp về phía trước" },
    ch3_breakers = { vi = "CẤP ĐIỆN CHO THANG MÁY", hint = "Kích hoạt 3 cầu dao trong nhà máy" },
    ch3_lift = { vi = "ĐI THANG MÁY LÊN THÁP TRUYỀN PHÁT", hint = "Thang máy ở cuối nhà xưởng" },
    ch4_reach = { vi = "ĐẾN ĐÀI PHÁT SÓNG", hint = "Vượt qua Warden ở sân thượng" },
    ch4_boss = { vi = "ĐÁNH BẠI WARDEN", hint = "Tấn công khi giáp năng lượng hạ xuống, nhắm lõi mở" },
    ch4_broadcast = { vi = "KÍCH HOẠT MÁY PHÁT", hint = "Truyền tín hiệu đi khắp Meridian-17" },
}

local function getObjective(game)
    local key = game and (game.objectiveKey or game.objective)
    if type(key) == "table" then key = key.key or key.id end
    local out = { key = key, vi = nil, hint = nil }
    local ot = game and (game.objectiveText or game.objectiveLabel)
    if type(ot) == "string" and ot ~= "" then out.vi = ot end
    if key and OBJECTIVE_FALLBACK[key] then
        out.vi = out.vi or OBJECTIVE_FALLBACK[key].vi
        out.hint = OBJECTIVE_FALLBACK[key].hint
    end
    local st = getStory(game)
    if st and key and type(st.objectives) == "table" then
        local o = st.objectives[key]
        if type(o) == "string" then
            out.vi = o
        elseif type(o) == "table" then
            out.vi = o.vi or o.text or out.vi
            out.hint = o.hint or out.hint
        end
    end
    if not out.vi and key then out.vi = tostring(key):upper() end
    return out
end

local RADIO_FALLBACK = {
    intro_1 = { speaker = "nightjar", vi = "Meridian Mười Bảy. Từng được gọi là thành phố kính. Giờ nó chỉ biết quỳ xuống." },
    intro_2 = { speaker = "nightjar", vi = "Tôi là Nightjar. Cậu là Relay Chín. Chiếc chìa khóa trong harness là giọng nói cuối cùng của thành phố này." },
    intro_3 = { speaker = "nightjar", vi = "Các chốt kiểm soát của Cục đang phong tỏa khu vực. Đến Khu Tro Tàn, và đừng để chúng quét trúng cậu." },
    ch1_start = { speaker = "nightjar", vi = "Chào mừng đến Khu Tro Tàn, Relay. Chốt phía trước mù ở phía đông. Tìm đường qua đó." },
    ch1_barricade = { speaker = "nightjar", vi = "Chúng đã chặn cổng. Dùng Vector Clamp kéo canister nhiên liệu, rồi phóng nó vào rào chắn." },
    ch1_clear = { speaker = "nightjar", vi = "Cổng mở rồi. Qua nhanh trước khi tuần tra Sentinel khóa lại mục tiêu." },
    ch2_start = { speaker = "nightjar", vi = "Kênh Khô. Giao thức Im Lặng đã rút cạn nó cho các lò đúc. Đi thấp, cẩn thận với Husk — chúng từng là công dân." },
    ch2_valve = { speaker = "nightjar", vi = "Cửa xả bị kẹt. Tìm hai van, tăng áp suất, kênh nước sẽ lo phần còn lại." },
    ch2_done = { speaker = "nightjar", vi = "Cửa xả mở rồi. Đến thang máy nhà đúc." },
    ch3_start = { speaker = "nightjar", vi = "Dây Chuyền Lò. Nơi chúng nung chảy sự thật. Đạn Pulse xuyên giáp Sentinel nhanh hơn tốc độ hồi giáp của chúng." },
    ch3_power = { speaker = "nightjar", vi = "Thang máy chết điện. Cấp điện cho bàn điều khiển. Ba cầu dao. Tôi sẽ đánh dấu chúng trên HUD." },
    ch3_lift = { speaker = "nightjar", vi = "Thang máy đã sống lại. Lên thẳng Tháp Truyền Phát. Cậu làm tốt lắm, Relay." },
    ch4_start = { speaker = "nightjar", vi = "Tháp Truyền Phát. Đài phát ở trên đỉnh. Warden giữ khóa. Hắn sẽ không để cậu qua bằng lời nói." },
    ch4_warden = { speaker = "nightjar", vi = "Đó là Warden. Đánh hắn khi giáp hạ xuống, và nhắm vào lõi khi nó mở." },
    ch4_core = { speaker = "nightjar", vi = "Giáp của hắn hạ rồi! Dồn hết hỏa lực vào lõi!" },
    ch4_win = { speaker = "nightjar", vi = "Tín hiệu đã lên sóng. Meridian, đây là Nightjar. Sự Im Lặng đã vỡ. Nếu các bạn nghe thấy, các bạn không đơn độc." },
    ["end"] = { speaker = "nightjar", vi = "Lửa của Meridian Mười Bảy vẫn cháy. Nhưng lần đầu tiên sau mười bảy năm, hy vọng cũng vậy. Đây là Relay Chín, xin kết thúc." },
    death_1 = { speaker = "nightjar", vi = "Relay? Relay, trả lời đi! Thôi nào..." },
    pickup_clamp = { speaker = "nightjar", vi = "Vector Clamp đã online. Giữ chuột phải để kéo vật được đánh dấu, thả chuột phải để phóng." },
    low_health = { speaker = "nightjar", vi = "Cậu sắp mất máu tới chết. Tìm stim, hoặc đừng bắt tôi làm một mình." },
    checkpoint = { speaker = "nightjar", vi = "Đồng bộ checkpoint xong. Tín hiệu vẫn của chúng ta." },
    warden_taunt = { speaker = "warden", vi = "Ngươi mang một giọng nói chúng sợ. Ta sẽ bẻ nó thành im lặng." },
    warden_phase = { speaker = "warden", vi = "Im lặng là lòng thương xót. Ngươi chỉ là tạp âm." },
    warden_death = { speaker = "warden", vi = "Không... tín hiệu... không thể nào..." },
}

local function radioLine(game, id)
    if not id then return nil end
    local st = getStory(game)
    if st and type(st.radio) == "table" and type(st.radio[id]) == "table" then
        return st.radio[id]
    end
    return RADIO_FALLBACK[id]
end

local function speakerColor(speaker)
    local s = tostring(speaker or ""):lower()
    if s:find("warden", 1, true) then return RED end
    if s:find("nightjar", 1, true) then return AMBER end
    return TEAL
end

local function speakerLabel(speaker)
    local s = tostring(speaker or ""):lower()
    if s:find("warden", 1, true) then return "WARDEN" end
    if s:find("nightjar", 1, true) then return "NIGHTJAR" end
    if speaker and tostring(speaker) ~= "" then return tostring(speaker):upper() end
    return "NIGHTJAR"
end

-- Resolve the active subtitle from game.subtitle in whatever shape Game
-- provides: {speaker, vi/text, en, t/elapsed, dur/duration, alpha, id}.
local function resolveSubtitle(game)
    local s = game and game.subtitle
    if not s or s == "" then return nil end
    if type(s) == "string" then
        return { vi = s, speaker = "nightjar", t = S.subT }
    end
    if type(s) ~= "table" then return nil end
    local id = s.id or s.voiceId or s.lineId or s.radioId
    local line = id and radioLine(game, id)
    local speaker = s.speaker or s.who or s.from or (line and (line.speaker or line.who))
    local vi = s.vi or s.text_vi or s.text or s.line or s.caption
        or (line and (line.vi or line.text))
    local en = s.en or s.text_en or (line and line.en)
    if not vi and not en then return nil end
    if not vi then vi = en end
    local t = s.t or s.elapsed or s.age or s.time
    local dur = s.dur or s.duration or s.ttl or s.total
    local alpha = s.alpha
    if alpha == nil and t and dur and dur > 0 then
        alpha = clamp(math.min((t or 0) / 0.25, (dur - t) / 0.6), 0, 1)
    end
    return { id = id, speaker = speaker, vi = vi, en = en, t = t, dur = dur, alpha = alpha }
end

local function resolveCaption(game)
    local cine = game and game.cine
    local cap = cine and (cine.caption or cine.captionText or cine.subtitle)
    if type(cap) == "string" and cap ~= "" then
        return { vi = cap, speaker = "nightjar", t = S.subT }
    end
    if type(cap) == "table" then
        local id = cap.id or cap.voiceId
        local line = id and radioLine(game, id)
        local vi = cap.vi or cap.text or cap.line or (line and (line.vi or line.text))
        local en = cap.en or (line and line.en)
        if vi or en then
            return {
                id = id, vi = vi or en, en = en,
                speaker = cap.speaker or cap.who or (line and line.speaker),
                t = cap.t, dur = cap.dur or cap.duration, alpha = cap.alpha,
            }
        end
    end
    return resolveSubtitle(game)
end

local function getBoss(game)
    local world = game and game.world
    if not world then return nil end
    local boss = nil
    local ok, Enemies = pcall(require, "src.enemies")
    if ok and Enemies and type(Enemies.getBoss) == "function" then
        local ok2, b = pcall(Enemies.getBoss, world)
        if ok2 then boss = b end
    end
    if not boss and world.boss then boss = world.boss end
    if not boss and type(world.enemies) == "table" then
        for i = 1, #world.enemies do
            local e = world.enemies[i]
            if e and (e.boss == true or e.kind == "warden" or tostring(e.name or ""):upper():find("WARDEN", 1, true)) then
                boss = e
                break
            end
        end
    end
    if boss and boss.alive ~= false and (boss.hp == nil or (tonumber(boss.hp) or 1) > 0) then
        return boss
    end
    return nil
end

local function bossShieldUp(boss)
    if not boss then return true end
    if boss.shieldUp ~= nil then return boss.shieldUp == true end
    if boss.shieldDown ~= nil then return boss.shieldDown ~= true end
    if boss.coreOpen ~= nil then return boss.coreOpen ~= true end
    if boss.vulnerable ~= nil then return boss.vulnerable ~= true end
    if boss.exposed ~= nil then return boss.exposed ~= true end
    if boss.shield ~= nil then return boss.shield == true end
    return true
end

local function bossFrac(boss)
    local hp = tonumber(boss.hp) or 0
    local mx = tonumber(boss.maxHp or boss.maxHP or boss.hpMax or boss.max_health) or hp
    if mx <= 0 then return 0 end
    return clamp(hp / mx, 0, 1)
end

local function hasSave(game)
    if game and type(game.hasSave) == "function" then
        local ok, v = pcall(game.hasSave, game)
        if ok then return v == true end
    end
    if game and type(game.saveExists) == "boolean" then return game.saveExists end
    return false
end

local function callGame(game, name, ...)
    if game and type(game[name]) == "function" then
        return pcall(game[name], game, ...)
    end
    return false
end

--------------------------------------------------------------------------
-- menus
--------------------------------------------------------------------------
local function menuItems(game)
    local state = game and game.state
    if state == "title" then
        local can = hasSave(game)
        return {
            { id = "start", label = "BẮT ĐẦU CHIẾN DỊCH" },
            { id = "continue", label = "TIẾP TỤC", enabled = can, note = can and "ĐỌC FILE LƯU" or "CHƯA CÓ DỮU LƯU" },
            { id = "settings", label = "CÀI ĐẶT" },
            { id = "help", label = "HƯỚNG DẪN" },
            { id = "quit", label = "THOÁT" },
        }
    elseif state == "paused" then
        return {
            { id = "resume", label = "TIẾP TỤC" },
            { id = "retry", label = "CHƠI LẠI CHECKPOINT" },
            { id = "restart", label = "CHƠI LẠI MÀN" },
            { id = "settings", label = "CÀI ĐẶT" },
            { id = "help", label = "HƯỚNG DẪN" },
            { id = "toTitle", label = "VỀ MÀN HÌNH CHÍNH" },
            { id = "quit", label = "THOÁT" },
        }
    elseif state == "dead" then
        return {
            { id = "retry", label = "THỬ LẠI TỪ CHECKPOINT" },
            { id = "toTitle", label = "VỀ MÀN HÌNH CHÍNH" },
        }
    elseif state == "ending" then
        return {
            { id = "toTitle", label = "VỀ MÀN HÌNH CHÍNH" },
            { id = "quit", label = "THOÁT" },
        }
    end
    return {}
end

local function activate(game, id)
    if not id then return false end
    if id == "settings" then
        S.page = "settings"
        S.sliderSel = 1
        sfx("ui_click_0", 0.7)
        return true
    end
    if id == "help" then
        S.page = "help"
        sfx("ui_click_0", 0.7)
        return true
    end
    if id == "back" then
        S.page = nil
        sfx("ui_back_0", 0.7)
        return true
    end
    local wasPage = S.page
    S.page = nil
    if id == "quit" then
        sfx("ui_back_0", 0.6)
        if not callGame(game, "quit") then
            if love and love.event then love.event.quit() end
        end
        return true
    end
    sfx("ui_click_0", 0.7)
    if id == "start" then callGame(game, "startNewGame")
    elseif id == "continue" then callGame(game, "continueGame")
    elseif id == "resume" then callGame(game, "resume")
    elseif id == "retry" then callGame(game, "retryCheckpoint")
    elseif id == "restart" then callGame(game, "restartZone")
    elseif id == "toTitle" then callGame(game, "toTitle")
    else
        S.page = wasPage
        return false
    end
    return true
end

local function normalizeSel(game)
    local items = menuItems(game)
    if #items == 0 then return items end
    if S.sel < 1 or S.sel > #items then S.sel = 1 end
    if items[S.sel] and items[S.sel].enabled == false then
        for i = 1, #items do
            if items[i].enabled ~= false then S.sel = i break end
        end
    end
    return items
end

local function moveSel(game, dir)
    local items = menuItems(game)
    if #items == 0 then return end
    normalizeSel(game)
    local idx = S.sel
    for _ = 1, #items do
        idx = idx + dir
        if idx < 1 then idx = #items end
        if idx > #items then idx = 1 end
        if items[idx].enabled ~= false then
            if idx ~= S.sel then sfx("ui_move_0", 0.55) end
            S.sel = idx
            return
        end
    end
end

-- Register + draw one button; rects are stored for mouse handling.
local function drawButton(x, y, w, h, id, label, opts)
    opts = opts or {}
    local enabled = opts.enabled ~= false
    local selected = opts.menuIndex ~= nil and opts.menuIndex == S.sel
    local hovered = S.hoverId == id
    local active = enabled and (selected or hovered)
    local idx = opts.menuIndex or (#S.buttons + 1)

    S.buttons[#S.buttons + 1] = {
        id = id, menuIndex = opts.menuIndex, index = idx,
        x = x, y = y, w = w, h = h, enabled = enabled,
    }

    local slide = active and 14 or 0
    if selected then
        setCol(colA(AMBER, 0.16))
        love.graphics.rectangle("fill", x, y, w, h, 8, 8)
        setCol(AMBER)
        love.graphics.rectangle("fill", x, y + 6, 8, h - 12)
    elseif hovered and enabled then
        setCol(colA(TEAL, 0.10))
        love.graphics.rectangle("fill", x, y, w, h, 8, 8)
    end

    local fsize = opts.fontSize or 44
    local f = font(opts.fontKind or "cond", fsize)
    local txtColor = WHITE_TXT
    if not enabled then txtColor = DIMTXT
    elseif active then txtColor = WHITE_TXT end
    local tx = x + 30 + slide
    if opts.align == "center" then
        tx = x + w / 2
        if active then
            drawText("[", tx - textWidth(label, f) / 2 - 34, y + (h - f:getHeight()) / 2 + 2, opts.fontKind or "cond", fsize, AMBER, "left")
            drawText("]", tx + textWidth(label, f) / 2 + 18, y + (h - f:getHeight()) / 2 + 2, opts.fontKind or "cond", fsize, AMBER, "left")
        end
        drawText(label, tx, y + (h - f:getHeight()) / 2 + 2, opts.fontKind or "cond", fsize, txtColor, "center")
    else
        if active then
            drawText("[", tx - 26, y + (h - f:getHeight()) / 2 + 2, opts.fontKind or "cond", fsize, AMBER, "left")
        end
        drawText(label, tx, y + (h - f:getHeight()) / 2 + 2, opts.fontKind or "cond", fsize, txtColor, "left")
        if opts.note then
            local nf = font("mono", 20)
            setCol(enabled and TEAL or DIMTXT)
            love.graphics.print(opts.note, x + w - textWidth(opts.note, nf) - 22, y + (h - nf:getHeight()) / 2 + 4)
        end
    end
    if selected and enabled then
        hline(x + w - 90, y + h - 5, 74, AMBER, 3)
    end
    return active
end

local function drawMenu(game, x, y, w, itemH, gap)
    local items = normalizeSel(game)
    itemH = itemH or 68
    gap = gap or 14
    for i, it in ipairs(items) do
        drawButton(x, y + (i - 1) * (itemH + gap), w, itemH, it.id, it.label, {
            menuIndex = i, enabled = it.enabled ~= false, note = it.note,
            fontSize = 44,
        })
    end
    return y + #items * (itemH + gap)
end

--------------------------------------------------------------------------
-- HUD pieces
--------------------------------------------------------------------------
local function segBar(x, y, w, h, frac, color, segments)
    segments = segments or 12
    local gap = 5
    local sw = (w - gap * (segments - 1)) / segments
    local filled = math.floor(clamp(frac, 0, 1) * segments + 0.5)
    for i = 1, segments do
        if i <= filled then
            setCol(color)
        else
            setCol({ color[1], color[2], color[3], 0.18 })
        end
        love.graphics.rectangle("fill", x + (i - 1) * (sw + gap), y, sw, h, 3, 3)
    end
    return filled
end

local function relayGlyph(x, y, s, color)
    setCol(color)
    love.graphics.setLineWidth(3)
    local c = {{x, y - s}, {x + s, y}, {x, y + s}, {x - s, y}}
    local pts = {}
    for i = 1, 4 do pts[#pts + 1] = c[i][1] pts[#pts + 1] = c[i][2] end
    love.graphics.line(pts)
    love.graphics.circle("fill", x, y, 4)
    local pulse = (S.time % 1.6) / 1.6
    setCol(colA(color, 1 - pulse))
    love.graphics.arc("line", x, y, s * (1.35 + pulse * 0.7), -0.7, 0.7)
    love.graphics.arc("line", x, y, s * (1.35 + pulse * 0.7), math.pi - 0.7, math.pi + 0.7)
end

local function drawChapterLabel(game)
    local ch = getChapter(game)
    local x, y, w, h = 36, 30, 540, 104
    panel(x, y, w, h, 0.62, colA(TEAL, 0.35))
    relayGlyph(x + 44, y + h / 2, 17, TEAL)
    local f = font("mono", 19)
    setCol(TEAL)
    love.graphics.print("CHƯƠNG " .. ch.index .. " // RELAY 9", x + 84, y + 14)
    f = font("cond", 38)
    setCol(WHITE_TXT)
    love.graphics.print(tostring(ch.en_title or ""):upper(), x + 82, y + 36)
    f = font("ui_semi", 21)
    setCol(AMBER)
    love.graphics.print(ch.vi_title or "", x + 84, y + 76)
end

local function drawObjective(game)
    local obj = getObjective(game)
    if not obj.vi then return 0 end
    local w = 760
    local wrapW = w - 48
    local x = VW / 2 - w / 2
    local y = 26
    -- Measure wrapped lines of the title and hint so long objectives grow the
    -- panel downward instead of spilling over its bottom border.
    local titleFont = font("ui_semi", 27)
    local lhT = math.max(24, math.floor(titleFont:getHeight() + 0.5))
    local okT, _, tLines = pcall(titleFont.getWrap, titleFont, tostring(obj.vi), wrapW)
    local nT = (okT and type(tLines) == "table" and #tLines) or 1
    if nT < 1 then nT = 1 end
    local hintText = obj.hint and tostring(obj.hint) or nil
    if hintText == "" then hintText = nil end
    local lhH, nH = 0, 0
    if hintText then
        local hintFont = font("ui", 21)
        lhH = math.max(20, math.floor(hintFont:getHeight() + 0.5))
        local okH, _, hLines = pcall(hintFont.getWrap, hintFont, hintText, wrapW)
        nH = (okH and type(hLines) == "table" and #hLines) or 1
        if nH < 1 then nH = 1 end
    end
    local titleY = y + 34
    local hintY = titleY + nT * lhT + 4
    local h = (hintY - y) + (hintText and (nH * lhH) or 0) + 14
    panel(x, y, w, h, 0.60, colA(AMBER, 0.30))
    local f = font("mono", 18)
    setCol(TEAL)
    local label = "MỤC TIÊU"
    love.graphics.print(label, VW / 2 - textWidth(label, f) / 2, y + 8)
    font("ui_semi", 27)
    setCol(WHITE_TXT)
    love.graphics.printf(tostring(obj.vi), x + 24, titleY, wrapW, "center")
    if hintText then
        font("ui", 21)
        setCol(MUTED)
        love.graphics.printf(hintText, x + 24, hintY, wrapW, "center")
    end
    hline(VW / 2 - 120, y + h + 7, 240, AMBER, 3)
    return y + h + 14
end

local function drawTimer(game)
    local t = U.formatTime(game and game.playTime or 0)
    local ch = getChapter(game)
    local x = VW - 36
    local f = font("mono", 40)
    setCol(WHITE_TXT)
    love.graphics.print(t, x - textWidth(t, f), 30)
    f = font("cond", 24)
    setCol(MUTED)
    local zone = tostring(ch.en_title or ""):upper()
    love.graphics.print(zone, x - textWidth(zone, f), 78)
    -- blinking signal dot
    local on = (S.time % 1.2) < 0.7
    setCol(on and GREEN or { 0.2, 0.3, 0.25, 1 })
    love.graphics.circle("fill", x - textWidth(zone, f) - 26, 92, 7)
    setCol(DIMTXT)
    font("mono", 17)
    love.graphics.print("SIGNAL", x - textWidth("SIGNAL", font("mono", 17)) - 44, 82)
end

local function drawBossBar(game, topY)
    local boss = getBoss(game)
    if not boss then return topY end
    local w, h = 680, 96
    local x, y = VW / 2 - w / 2, (topY or 160) + 8
    local shieldUp = bossShieldUp(boss)
    local frac = bossFrac(boss)
    panel(x, y, w, h, 0.72, shieldUp and colA(TEAL, 0.55) or colA(RED, 0.7))
    local name = tostring(boss.name or "WARDEN"):upper()
    local f = font("cond", 34)
    setCol(WHITE_TXT)
    love.graphics.print(name, x + 24, y + 12)
    local stateTxt = shieldUp and "GIÁP NĂNG LƯỢNG" or "LÕI MỞ — HÃY TẤN CÔNG!"
    local pulse = shieldUp and 1 or (0.65 + 0.35 * math.sin(S.time * 9))
    local sf = font("ui_bold", 23)
    setCol(colA(shieldUp and TEAL or RED, pulse))
    love.graphics.print(stateTxt, x + w - textWidth(stateTxt, sf) - 24, y + 20)
    -- segmented bar
    local segs = 14
    local bx, bw = x + 24, w - 48
    local gap = 4
    local sw = (bw - gap * (segs - 1)) / segs
    local filled = math.floor(frac * segs + 0.5)
    for i = 1, segs do
        if i <= filled then
            setCol(shieldUp and TEAL or RED)
        else
            setCol({ 0.5, 0.5, 0.5, 0.22 })
        end
        love.graphics.rectangle("fill", bx + (i - 1) * (sw + gap), y + 60, sw, 16, 3, 3)
    end
    if not shieldUp then
        -- shield-down pips flashing under the bar
        for i = 1, 3 do
            local a = (math.sin(S.time * 10 - i * 0.9) > 0) and 1 or 0.25
            setCol(colA(RED, a))
            love.graphics.circle("fill", x + w / 2 + (i - 2) * 34, y + h + 14, 6)
        end
    end
    return y + h + 22
end

local function drawVitals(game)
    local p = game and game.player
    local hp, maxHp = 100, 100
    if p then
        hp = tonumber(p.health) or hp
        maxHp = tonumber(p.maxHealth or p.maxHP) or maxHp
    end
    if maxHp <= 0 then maxHp = 100 end
    local frac = clamp(hp / maxHp, 0, 1)
    local low = frac < 0.3 and hp > 0
    local x, y, w, h = 36, VH - 196, 470, 160
    panel(x, y, w, h, 0.68, low and colA(RED, 0.75) or colA(TEAL, 0.4))
    local f = font("mono", 18)
    setCol(low and RED or TEAL)
    love.graphics.print("TÍNH MẠNG // RELAY 9", x + 24, y + 16)
    f = font("mono", 62)
    local hpTxt = tostring(math.max(0, math.floor(hp + 0.5)))
    local hpCol = low and colA(RED, 0.75 + 0.25 * math.sin(S.time * 8)) or WHITE_TXT
    setCol(hpCol)
    love.graphics.print(hpTxt, x + 22, y + 40)
    local nw = textWidth(hpTxt, f)
    font("mono", 24)
    setCol(MUTED)
    love.graphics.print("/ " .. math.floor(maxHp), x + 34 + nw, y + 78)
    if low then
        local wf = font("ui_bold", 20)
        setCol(colA(RED, 0.7 + 0.3 * math.sin(S.time * 8)))
        love.graphics.print("MẤT MÁU NHIỀU!", x + w - textWidth("MẤT MÁU NHIỀU!", wf) - 24, y + 66)
    end
    segBar(x + 24, y + 118, w - 48, 18, frac, low and RED or TEAL, 12)
    return frac
end

local function clampStatus(game)
    local p = game and game.player
    if not p then return "OFFLINE", DIMTXT, "" end
    if p.holding then
        local kind = p.holding.kind or p.holding.type or "VẬT"
        return "ĐANG GIỮ", TEAL, "THẢ CHUỘT PHẢI ĐỂ PHÓNG: " .. tostring(kind):upper()
    end
    if p.clampUnlocked then
        return "SẴN SÀNG", TEAL, "GIỮ CHUỘT PHẢI ĐỂ KÉO — THẢ ĐỂ PHÓNG"
    end
    return "OFFLINE", RED, "CHƯA NHẶT VECTOR CLAMP"
end

local function drawAmmoAndClamp(game)
    local p = game and game.player
    local ammo, maxAmmo = 0, 120
    if p then
        ammo = math.max(0, math.floor(tonumber(p.ammo) or 0))
        maxAmmo = tonumber(p.maxAmmo or p.maxAmmoCount) or maxAmmo
    end
    -- clamp chip (above ammo panel)
    local cw, ch2 = 540, 76
    local cx, cy = VW - 36 - cw, VH - 196 - 92
    local status, scol, hint = clampStatus(game)
    local holding = p and p.holding ~= nil
    panel(cx, cy, cw, ch2, holding and 0.85 or 0.68, colA(scol, holding and (0.65 + 0.3 * math.sin(S.time * 10)) or 0.5))
    local f = font("cond", 27)
    setCol(scol)
    love.graphics.print("VECTOR CLAMP", cx + 22, cy + 12)
    local sf = font("mono", 24)
    love.graphics.print(status, cx + cw - textWidth(status, sf) - 22, cy + 15)
    hline(cx + 22, cy + 48, cw - 44, colA(scol, 0.5), 2)
    font("ui", 20)
    setCol(holding and WHITE_TXT or MUTED)
    love.graphics.print(hint, cx + 22, cy + 54)

    -- ammo panel
    local x, y, w, h = VW - 36 - 470, VH - 196, 470, 160
    local lowAmmo = maxAmmo > 0 and ammo <= math.max(6, maxAmmo * 0.2)
    panel(x, y, w, h, 0.68, lowAmmo and colA(RED, 0.65) or colA(TEAL, 0.35))
    local af = font("mono", 62)
    local aTxt = tostring(ammo)
    setCol(lowAmmo and RED or WHITE_TXT)
    love.graphics.print(aTxt, x + w - textWidth(aTxt, af) - 116, y + 34)
    font("mono", 26)
    setCol(MUTED)
    love.graphics.print("/ " .. math.floor(maxAmmo), x + w - 108, y + 74)
    local lf = font("cond", 28)
    setCol(AMBER)
    local lab = "PULSE REPEATER"
    love.graphics.print(lab, x + 24, y + 22)
    if ammo <= 0 then
        local ef = font("ui_bold", 22)
        setCol(colA(RED, 0.7 + 0.3 * math.sin(S.time * 8)))
        love.graphics.print("HẾT ĐẠN", x + 24, y + 62)
    elseif lowAmmo then
        font("ui_bold", 22)
        setCol(RED)
        love.graphics.print("ĐẠN THẤP — NHẶT THÊM", x + 24, y + 62)
    end
    -- ammo pips
    local frac = maxAmmo > 0 and clamp(ammo / maxAmmo, 0, 1) or 0
    segBar(x + 24, y + 118, w - 48, 18, frac, lowAmmo and RED or AMBER, 10)
    -- flashlight indicator
    if game and game.flashlightOn ~= nil then
        local fl = game.flashlightOn and "ĐÈN PIN: BẬT [F]" or "ĐÈN PIN: TẮT [F]"
        local ff = font("mono", 17)
        setCol(game.flashlightOn and AMBER or DIMTXT)
        love.graphics.print(fl, x + w - textWidth(fl, ff) - 24, y + 96)
    end
end

local function drawToasts(game)
    local list = game and game.toasts
    if type(list) ~= "table" or #list == 0 then return end
    local x, y, w, h = 36, 152, 470, 92
    local shown = 0
    for i = 1, #list do
        if shown >= 4 then break end
        local t = list[i]
        if type(t) == "table" then
            shown = shown + 1
            local ty = y + (shown - 1) * (h + 12)
            local elapsed = tonumber(t.t or t.elapsed or t.age) or 0
            local dur = tonumber(t.dur or t.duration) or 3.5
            local remain = clamp(1 - elapsed / math.max(dur, 0.01), 0, 1)
            local slide = clamp(elapsed / 0.3, 0, 1)
            local alpha = clamp(math.min(slide, remain * 2), 0, 1)
            if alpha > 0.02 then
                local tx = x - (1 - slide) * 60
                panel(tx, ty, w, h, 0.82 * alpha, colA(AMBER, 0.55 * alpha))
                setCol(colA(AMBER, alpha))
                love.graphics.rectangle("fill", tx, ty + 12, 7, h - 24)
                local tf = font("cond", 30)
                setCol(colA(WHITE_TXT, alpha))
                love.graphics.print(tostring(t.title or ""):upper(), tx + 24, ty + 12)
                if t.sub and tostring(t.sub) ~= "" then
                    font("ui", 20)
                    setCol(colA(MUTED, alpha))
                    love.graphics.print(tostring(t.sub), tx + 24, ty + 50)
                end
                local pw = (w - 48) * remain
                setCol(colA(TEAL, 0.7 * alpha))
                love.graphics.rectangle("fill", tx + 24, ty + h - 14, pw, 5)
            end
        end
    end
end

local function markerPos(game)
    local m = game and game.marker
    if type(m) ~= "table" then return nil end
    local x = tonumber(m.x)
    local y = tonumber(m.y)
    local z = tonumber(m.z)
    if x == nil and type(m.pos) == "table" then
        x, y, z = tonumber(m.pos.x), tonumber(m.pos.y), tonumber(m.pos.z)
    end
    if x == nil and type(m.position) == "table" then
        x, y, z = tonumber(m.position.x), tonumber(m.position.y), tonumber(m.position.z)
    end
    if x == nil then return nil end
    return x, y or 0, z or 1, m
end

local function drawWaypoint(game)
    local mx, my, mz, m = markerPos(game)
    if not mx then return end
    local cam = game.cam
    if not cam or type(cam.project) ~= "function" then return end
    local colr = m.color
    local color = TEAL
    if type(colr) == "table" then
        color = { tonumber(colr[1]) or 0.37, tonumber(colr[2]) or 0.89, tonumber(colr[3]) or 0.88, 1 }
    end
    local dist = 0
    local p = game.player
    if p and p.x then dist = U.dist3(p.x, p.y, p.z, mx, my, mz)
    elseif cam.x then dist = U.dist3(cam.x, cam.y, cam.z, mx, my, mz) end
    local distTxt = string.format("%d m", math.floor(dist + 0.5))
    local label = m.label or m.text or m.title

    local ok, sx, sy = pcall(cam.project, cam, mx, my, mz, VW, VH)
    local onScreen = ok and sx ~= nil and sx >= 30 and sx <= VW - 30 and sy >= 60 and sy <= VH - 40
    local dx, dy = VW / 2, 150
    if onScreen then
        dx, dy = sx, sy
    else
        -- edge indicator: place by relative bearing
        local yaw = tonumber(cam.yaw) or 0
        local toYaw = math.atan2(my - (cam.y or 0), mx - (cam.x or 0))
        local diff = U.angleDiff(yaw, toYaw) -- + = toward +Y (screen left)
        dx = clamp(VW / 2 - diff * 620, 90, VW - 90)
        dy = 150
        if ok and sx and sy then
            dx = clamp(sx, 90, VW - 90)
            dy = clamp(sy, 110, VH - 220)
        end
    end
    local pulse = 1 + 0.16 * math.sin(S.time * 5)
    local s = 17 * pulse
    setCol(colA(color, 0.95))
    love.graphics.setLineWidth(3)
    love.graphics.line(dx, dy - s, dx + s, dy, dx, dy + s, dx - s, dy, dx, dy - s)
    love.graphics.circle("fill", dx, dy, 4)
    local f = font("mono", 24)
    setCol(color)
    local txt = distTxt
    if label and tostring(label) ~= "" then txt = tostring(label):upper() .. " • " .. distTxt end
    love.graphics.print(txt, dx - textWidth(txt, f) / 2, dy - s - 36)
    font("mono", 18)
    setCol(colA(WHITE_TXT, 0.9))
    love.graphics.print(distTxt, dx - textWidth(distTxt, font("mono", 18)) / 2, dy + s + 10)
end

local function drawPrompt(game, subtitlePresent)
    local pr = game and game.prompt
    if type(pr) ~= "string" or pr == "" then return end
    local y = VH - 470
    if subtitlePresent then y = VH - 545 end
    local f = font("ui_semi", 26)
    local hasBracket = pr:sub(1, 1) == "["
    local wText = textWidth(pr, f)
    local chipW = hasBracket and 0 or 58
    local w = wText + chipW + 56
    local x = VW / 2 - w / 2
    local h = 58
    setCol({ 0.03, 0.06, 0.08, 0.85 })
    love.graphics.rectangle("fill", x, y, w, h, 29, 29)
    setCol(colA(TEAL, 0.7))
    love.graphics.setLineWidth(2)
    love.graphics.rectangle("line", x, y, w, h, 29, 29)
    local tx = x + 28
    if not hasBracket then
        setCol(AMBER)
        love.graphics.rectangle("fill", tx, y + 9, 42, 40, 8, 8)
        local kf = font("cond", 28)
        setCol({ 0.08, 0.06, 0.03, 1 })
        love.graphics.print("E", tx + 16, y + 15)
        font("ui_semi", 26)
        tx = tx + 54
    end
    setCol(WHITE_TXT)
    love.graphics.print(pr, tx, y + 15)
end

local function drawSubtitleBox(game, opts)
    opts = opts or {}
    local sub = opts.caption or resolveSubtitle(game)
    if not sub or not sub.vi then return false end
    local speaker = sub.speaker or "nightjar"
    local scol = speakerColor(speaker)
    local elapsed = tonumber(sub.t) or S.subT or 0
    local dur = tonumber(sub.dur)
    local full = tostring(sub.vi)
    local totalChars = utf8Len(full)
    local shown = totalChars
    if sub.progress then
        shown = math.floor(clamp(tonumber(sub.progress) or 0, 0, 1) * totalChars)
    elseif elapsed > 0 then
        shown = math.min(totalChars, math.floor(elapsed * 42))
    end
    if dur and elapsed > dur * 0.85 then shown = totalChars end
    local display = utf8Sub(full, shown)
    local alpha = clamp(tonumber(sub.alpha) or 1, 0, 1)
    if dur and dur > 0 and elapsed > 0 then
        alpha = alpha * clamp(math.min(elapsed / 0.25, (dur - elapsed) / 0.6), 0, 1)
        if elapsed < 0.25 then alpha = clamp(elapsed / 0.25, 0, 1) end
    end
    if alpha <= 0.02 then return true end

    -- Layout: wrap the FULL text so the box keeps a stable height while the
    -- typewriter runs, and grow upward from a fixed bottom edge.
    local w = 1000
    local wrapW = w - 64
    local viFont = font("ui", 28)
    local lhVi = math.max(24, math.floor(viFont:getHeight() + 0.5))
    local okV, _, viLines = pcall(viFont.getWrap, viFont, full, wrapW)
    local nVi = (okV and type(viLines) == "table" and #viLines) or 1
    if nVi < 1 then nVi = 1 end
    local enText = nil
    if sub.en and tostring(sub.en) ~= "" and tostring(sub.en) ~= full then enText = tostring(sub.en) end
    local enFont = font("ui", 19)
    local lhEn = math.max(18, math.floor(enFont:getHeight() + 0.5))
    local nEn = 0
    if enText then
        local okE, _, enLines = pcall(enFont.getWrap, enFont, enText, wrapW)
        nEn = (okE and type(enLines) == "table" and #enLines) or 1
        if nEn < 1 then nEn = 1 end
    end
    local headH = 62
    local viH = nVi * lhVi
    local enH = enText and (8 + nEn * lhEn) or 0
    local h = headH + viH + enH + 20
    local x, bottom
    if opts.lower then
        -- Cinematics: centred above the skip hint.
        x = math.floor(VW / 2 - w / 2)
        bottom = VH - 132
    else
        -- HUD: centred in the free strip between the left margin and the
        -- Vector Clamp chip (VW - 36 - 540) so the two never overlap.
        local areaLeft, areaRight = 36, VW - 36 - 540 - 24
        x = areaLeft + math.floor((areaRight - areaLeft - w) / 2)
        bottom = VH - 224
    end
    local y = bottom - h
    panel(x, y, w, h, 0.86 * alpha, colA(scol, 0.65 * alpha))
    setCol(colA(scol, alpha))
    love.graphics.rectangle("fill", x, y + 14, 7, h - 28)
    -- speaker label
    local lab = speakerLabel(speaker) .. " // RADIO"
    local lf = font("cond", 26)
    setCol(colA(scol, alpha))
    love.graphics.print(lab, x + 28, y + 14)
    -- waveform bars (animated) at right of speaker line
    local waves = 22
    local wx = x + w - 28 - waves * 12
    for i = 1, waves do
        local active = shown < totalChars and (math.sin(S.time * 11 + i * 1.3) > -0.2)
        local hh = 4 + math.abs(math.sin(S.time * (6 + (i % 5)) + i * 0.9)) * 18
        if not active then hh = hh * 0.45 end
        setCol(colA(scol, alpha * (active and 0.95 or 0.4)))
        love.graphics.rectangle("fill", wx + (i - 1) * 12, y + 36 - hh / 2, 6, hh)
    end
    hline(x + 28, y + 50, w - 56, colA(scol, 0.35 * alpha), 2)
    -- typewriter text
    font("ui", 28)
    setCol(colA(WHITE_TXT, alpha))
    love.graphics.printf(display, x + 32, y + headH, wrapW, "left")
    if enText then
        font("ui", 19)
        setCol(colA(MUTED, alpha * 0.8))
        love.graphics.printf(enText, x + 32, y + headH + viH + 8, wrapW, "left")
    end
    return true
end

local function resolveCard(game)
    local ch = getChapter(game)
    local card = nil
    if game then card = game.card or game.currentCard end
    local out = {
        vi_title = ch.vi_title, en_title = ch.en_title,
        vi_subtitle = ch.vi_subtitle, tagline = ch.tagline, index = ch.index,
    }
    if type(card) == "string" and card ~= "" then
        out.en_title = card
    elseif type(card) == "table" then
        out.en_title = card.en_title or card.en or card.title_en or card.title or out.en_title
        out.vi_title = card.vi_title or card.vi or card.title_vi or out.vi_title
        out.vi_subtitle = card.vi_subtitle or card.vi_sub or card.subtitle or card.sub or out.vi_subtitle
        out.tagline = card.tagline or card.tag or out.tagline
        if card.index then out.index = card.index end
        if card.chapter then out.index = card.chapter end
    end
    return out
end

local function drawChapterCard(game)
    local timer = tonumber(game and game.cardTimer) or 0
    if timer <= 0 then return end
    local card = resolveCard(game)
    local t = S.cardT
    local appear = smooth(0, 0.7, t)
    local alpha = appear
    if timer < 0.7 then alpha = math.min(alpha, clamp(timer / 0.7, 0, 1)) end
    if alpha <= 0.02 then return end
    local cy = VH / 2 - 210 + (1 - appear) * -36
    -- centre band
    gradientRect(0, cy - 96, VW, 340, { 0.01, 0.03, 0.04 }, 0.55 * alpha, "top")
    local label = "CHƯƠNG " .. (card.index or 1)
    local lf = font("mono", 26)
    drawSpaced(label, VW / 2, cy - 64, lf, colA(TEAL, alpha), 8, "center")
    local ef = font("oswald", 118)
    local glitch = (t < 0.5 and math.sin(S.time * 67) > 0.82) and math.sin(S.time * 91) * 5 or 0
    setCol(colA(WHITE_TXT, alpha))
    local en = tostring(card.en_title or ""):upper()
    love.graphics.print(en, VW / 2 - textWidth(en, ef) / 2 + glitch, cy - 28)
    local vf = font("ui_bold", 52)
    setCol(colA(AMBER, alpha))
    local vi = tostring(card.vi_title or "")
    love.graphics.print(vi, VW / 2 - textWidth(vi, vf) / 2, cy + 104)
    if card.vi_subtitle and tostring(card.vi_subtitle) ~= "" then
        font("ui", 28)
        setCol(colA(MUTED, alpha))
        local st = tostring(card.vi_subtitle)
        love.graphics.print(st, VW / 2 - textWidth(st, font("ui", 28)) / 2, cy + 172)
    end
    local lineW = 520
    hline(VW / 2 - lineW / 2, cy + 92, 180, colA(TEAL, alpha), 3)
    hline(VW / 2 + lineW / 2 - 180, cy + 92, 180, colA(TEAL, alpha), 3)
    -- corner brackets around card band
    cornerBrackets(VW / 2 - 620, cy - 92, 1240, 320, 34, colA(AMBER, alpha * 0.8), 3)
end

local function drawCrosshair(game)
    local cx, cy = VW / 2, VH / 2
    local p = game and game.player
    local holding = p and (p.holding ~= nil)
    local clampReady = p and p.clampUnlocked
    local speed = 0
    if p then
        speed = tonumber(p.speed) or 0
        if speed == 0 and p.vx then
            speed = math.sqrt((p.vx or 0) ^ 2 + (p.vy or 0) ^ 2 + (p.vz or 0) ^ 2)
        end
    end
    local firing = false
    if love and love.mouse then
        local ok, v = pcall(love.mouse.isDown, 1)
        firing = ok and v == true
    end
    local size = 52 + clamp(speed / 6, 0, 1) * 14 + (firing and 8 or 0)
    if holding then size = size + 6 end
    local okImg = false
    local img = nil
    if holding or clampReady then img = uiImage("crosshair_clamp.png") end
    if not img then img = uiImage("crosshair.png") end
    if img then
        local iw, ih = img:getDimensions()
        local sc = size / math.max(iw, ih)
        setCol(colA(WHITE_TXT, 0.95))
        love.graphics.draw(img, cx - iw * sc / 2, cy - ih * sc / 2, 0, sc, sc)
        okImg = true
    end
    if not okImg then
        local gap = 10 + clamp(speed / 6, 0, 1) * 8 + (firing and 5 or 0)
        local len = 14
        local colr = holding and TEAL or WHITE_TXT
        setCol(colA(colr, 0.95))
        love.graphics.setLineWidth(3)
        love.graphics.line(cx - gap - len, cy, cx - gap, cy)
        love.graphics.line(cx + gap, cy, cx + gap + len, cy)
        love.graphics.line(cx, cy - gap - len, cx, cy - gap)
        love.graphics.line(cx, cy + gap, cx, cy + gap + len)
        love.graphics.circle("fill", cx, cy, 2.5)
    end
    -- hit marker
    local hm = tonumber(game and game.hitMarker) or 0
    if hm > 0 then
        local a = clamp(hm / 0.15, 0, 1)
        local s1, gap1 = 26, 10
        setCol(colA(RED, a))
        love.graphics.setLineWidth(4)
        love.graphics.line(cx - gap1 - s1, cy - gap1 - s1, cx - gap1, cy - gap1)
        love.graphics.line(cx + gap1, cy - gap1, cx + gap1 + s1, cy - gap1 - s1)
        love.graphics.line(cx - gap1 - s1, cy + gap1 + s1, cx - gap1, cy + gap1)
        love.graphics.line(cx + gap1, cy + gap1, cx + gap1 + s1, cy + gap1 + s1)
    end
end

local function drawFlashes(game, healthFrac)
    local dmg = clamp(tonumber(game and game.damageFlash) or 0, 0, 1)
    if dmg > 0.01 then vignetteEdges(RED, dmg * 0.55, 210) end
    local heal = clamp(tonumber(game and game.healFlash) or 0, 0, 1)
    if heal > 0.01 then vignetteEdges({ 0.3, 0.95, 0.6 }, heal * 0.4, 190) end
    if healthFrac ~= nil and healthFrac < 0.3 and healthFrac > 0 then
        local a = 0.16 + 0.13 * math.sin(S.time * 6)
        vignetteEdges(RED, math.max(0.05, a), 170)
    end
end

local CONTROLS_HINT = "WASD DI CHUYỂN  •  CHUỘT NGẮM  •  LMB BẮN  •  RMB: GIỮ ĐỂ KÉO, THẢ ĐỂ PHÓNG  •  SHIFT CHẠY  •  F ĐÈN PIN"

local function drawControlsHintLine(game, subtitlePresent)
    local show = false
    if S.showControls then show = true end
    if not show and game then
        local zi = tonumber(game.zoneIndex) or 1
        local pt = tonumber(game.playTime) or 0
        if zi == 1 and pt < 14 then show = true end
    end
    if not show then return end
    if subtitlePresent then return end
    if (tonumber(game and game.cardTimer) or 0) > 0 then return end
    local y = VH - 622
    local f = font("mono", 21)
    local w = textWidth(CONTROLS_HINT, f) + 64
    local x = VW / 2 - w / 2
    setCol({ 0.03, 0.06, 0.08, 0.72 })
    love.graphics.rectangle("fill", x, y, w, 52, 26, 26)
    setCol(colA(TEAL, 0.5))
    love.graphics.setLineWidth(2)
    love.graphics.rectangle("line", x, y, w, 52, 26, 26)
    setCol(MUTED)
    love.graphics.print(CONTROLS_HINT, x + 32, y + 15)
end

local HELP_ROWS = {
    { "W A S D", "Di chuyển" },
    { "CHUỘT", "Ngắm / nhìn xung quanh" },
    { "CHUỘT TRÁI", "Giữ để bắn Pulse Repeater" },
    { "CHUỘT PHẢI", "Vector Clamp: giữ kéo, thả phóng" },
    { "SPACE", "Nhảy" },
    { "SHIFT", "Chạy nhanh" },
    { "CTRL", "Ngồi xuống / nép người" },
    { "E", "Tương tác" },
    { "F", "Bật / tắt đèn pin" },
    { "ESC", "Tạm dừng" },
    { "M", "Tắt / bật tiếng" },
    { "TAB", "Hiện / ẩn bảng điều khiển" },
}

local HUD_HELP = {
    "Thanh máu & phân đoạn đạn ở hai góc dưới.",
    "Mục tiêu hiển thị ở trên cùng giữa màn hình.",
    "Điểm đánh dấu hình thoi chỉ hướng đi kèm khoảng cách.",
    "Phụ đề radio: khung vàng = Nightjar, đỏ = Warden.",
    "Khi giáp Warden hạ, lõi mở — dồn hết hỏa lực!",
    "Chip Vector Clamp báo OFFLINE / SẴN SÀNG / ĐANG GIỮ.",
}

local function drawControlsOverlay(game)
    local w, h = 1320, 640
    local x, y = VW / 2 - w / 2, VH / 2 - h / 2 - 40
    panel(x, y, w, h, 0.92, colA(TEAL, 0.6))
    cornerBrackets(x, y, w, h, 30, AMBER, 3)
    local f = font("cond", 44)
    setCol(WHITE_TXT)
    love.graphics.print("ĐIỀU KHIỂN", x + 40, y + 24)
    local hf = font("mono", 19)
    setCol(MUTED)
    love.graphics.print("[TAB] ĐỂ ĐÓNG", x + w - textWidth("[TAB] ĐỂ ĐÓNG", hf) - 40, y + 38)
    hline(x + 40, y + 86, w - 80, colA(TEAL, 0.5), 2)
    local leftW = 620
    for i, row in ipairs(HELP_ROWS) do
        local ry = y + 112 + (i - 1) * 40
        if i > 6 then
            -- second sub-column is folded into left column wrap; keep single column
        end
        local kf = font("mono", 21)
        setCol({ 0.05, 0.09, 0.11, 0.9 })
        love.graphics.rectangle("fill", x + 40, ry, 200, 32, 6, 6)
        setCol(colA(AMBER, 0.7))
        love.graphics.setLineWidth(1)
        love.graphics.rectangle("line", x + 40, ry, 200, 32, 6, 6)
        setCol(AMBER)
        love.graphics.print(row[1], x + 40 + (200 - textWidth(row[1], kf)) / 2, ry + 6)
        font("ui", 23)
        setCol(WHITE_TXT)
        love.graphics.print(row[2], x + 262, ry + 5)
        if ry > y + h - 70 then break end
    end
    local hx = x + leftW + 90
    font("cond", 32)
    setCol(TEAL)
    love.graphics.print("ĐỌC HUD", hx, y + 112)
    for i, line in ipairs(HUD_HELP) do
        font("ui", 22)
        setCol(MUTED)
        love.graphics.printf("• " .. line, hx, y + 162 + (i - 1) * 58, w - (hx - x) - 80, "left")
    end
    return x, y, w, h
end

local function drawHUD(game)
    local frac = drawVitals(game)
    drawAmmoAndClamp(game)
    drawChapterLabel(game)
    local topY = drawObjective(game)
    drawTimer(game)
    drawBossBar(game, topY > 0 and topY or 160)
    drawToasts(game)
    drawWaypoint(game)
    local hasSub = resolveSubtitle(game) ~= nil
    drawPrompt(game, hasSub)
    drawControlsHintLine(game, hasSub)
    drawSubtitleBox(game)
    drawCrosshair(game)
    if S.showControls then drawControlsOverlay(game) end
    drawChapterCard(game)
    drawFlashes(game, frac)
end

--------------------------------------------------------------------------
-- full screens
--------------------------------------------------------------------------
local function drawTitleBackground(game)
    -- live 3D diorama is rendered by Game behind us; we only grade it.
    gradientRect(0, 0, VW * 0.72, VH, { 0.01, 0.03, 0.045 }, 0.82, "left")
    gradientRect(0, VH - 320, VW, 320, { 0.01, 0.02, 0.03 }, 0.85, "bottom")
    gradientRect(0, 0, VW, 240, { 0.01, 0.03, 0.04 }, 0.55, "top")
    local vig = uiImage("vignette.png")
    if vig then
        setCol({ 1, 1, 1, 0.35 })
        local iw, ih = vig:getDimensions()
        love.graphics.draw(vig, 0, 0, 0, VW / iw, VH / ih)
    end
    scanlines(0.03)
end

local function drawLogoTitle(game)
    local img = uiImage("logo.png")
    local cx = VW / 2
    if img then
        local iw, ih = img:getDimensions()
        local sc = math.min(1060 / iw, 330 / ih)
        setCol({ 1, 1, 1, 0.98 })
        love.graphics.draw(img, cx - iw * sc / 2, 86, 0, sc, sc)
        -- the logo image already carries its own "MERIDIAN-17 // TẦN SỐ 17" tagline
        return 86 + ih * sc, true
    end
    local glitch = (math.sin(S.time * 13.7) > 0.94) and math.sin(S.time * 97) * 6 or 0
    local f = font("oswald", 168)
    local word = "CINDERLINE"
    local wWord = textWidth(word, f)
    local f17 = font("oswald", 168)
    local w17 = textWidth("17", f17)
    local total = wWord + w17 + 18
    setCol(WHITE_TXT)
    love.graphics.print(word, cx - total / 2 + glitch, 92)
    setCol(AMBER)
    love.graphics.print("17", cx - total / 2 + wWord + 18 + glitch, 92)
    return 92 + 190
end

local function drawSettingsPage(game)
    local s = ensureSettings(game)
    rect(0, 0, VW, VH, { 0.01, 0.02, 0.03, 0.55 })
    local w, h = 1040, 740
    local x, y = VW / 2 - w / 2, VH / 2 - h / 2
    panel(x, y, w, h, 0.94, colA(TEAL, 0.6))
    cornerBrackets(x, y, w, h, 32, AMBER, 3)
    local f = font("cond", 52)
    setCol(WHITE_TXT)
    love.graphics.print("CÀI ĐẶT", x + 48, y + 30)
    local sf = font("mono", 19)
    setCol(MUTED)
    local hint = "◀ ▶ HOẶC KÉO CHUỘT ĐỂ CHỈNH • ESC QUAY LẠI"
    love.graphics.print(hint, x + w - textWidth(hint, sf) - 48, y + 52)
    hline(x + 48, y + 108, w - 96, colA(TEAL, 0.45), 2)

    S.sliders = {}
    local trackX, trackW = x + 48, w - 96
    for i, def in ipairs(SLIDERS) do
        local ry = y + 140 + (i - 1) * 122
        local selected = S.sliderSel == i
        if selected then
            setCol(colA(AMBER, 0.10))
            love.graphics.rectangle("fill", x + 28, ry - 12, w - 56, 104, 10, 10)
            setCol(AMBER)
            love.graphics.rectangle("fill", x + 28, ry - 4, 7, 88)
        end
        local lf = font("ui_bold", 28)
        setCol(selected and WHITE_TXT or MUTED)
        love.graphics.print(def.label, x + 52, ry)
        local val = s and s[def.key] or def.min
        local vtxt = def.fmt(val)
        local vf = font("mono", 30)
        setCol(selected and AMBER or TEAL)
        love.graphics.print(vtxt, x + w - 52 - textWidth(vtxt, vf), ry - 2)
        local ty = ry + 52
        setCol({ 0.10, 0.16, 0.19, 1 })
        love.graphics.rectangle("fill", trackX, ty, trackW, 18, 9, 9)
        local frac = clamp((val - def.min) / (def.max - def.min), 0, 1)
        setCol(selected and AMBER or TEAL)
        love.graphics.rectangle("fill", trackX, ty, math.max(18, trackW * frac), 18, 9, 9)
        local kx = trackX + frac * trackW
        setCol(WHITE_TXT)
        love.graphics.circle("fill", kx, ty + 9, 15)
        setCol(selected and AMBER or TEAL)
        love.graphics.circle("fill", kx, ty + 9, 9)
        -- tick labels
        font("mono", 17)
        setCol(DIMTXT)
        love.graphics.print(tostring(def.min), trackX, ty + 26)
        local mxTxt = tostring(def.max)
        love.graphics.print(mxTxt, trackX + trackW - textWidth(mxTxt, font("mono", 17)), ty + 26)
        S.sliders[#S.sliders + 1] = {
            index = i, key = def.key,
            x = trackX, y = ry - 12, w = trackW, h = 104,
            trackY = ty, min = def.min, max = def.max,
        }
    end

    drawButton(x + w / 2 - 190, y + h - 118, 380, 64, "back", "QUAY LẠI", {
        align = "center", fontSize = 36,
    })
end

local function drawHelpPage(game)
    rect(0, 0, VW, VH, { 0.01, 0.02, 0.03, 0.55 })
    local w, h = 1280, 820
    local x, y = VW / 2 - w / 2, VH / 2 - h / 2
    panel(x, y, w, h, 0.94, colA(TEAL, 0.6))
    cornerBrackets(x, y, w, h, 32, AMBER, 3)
    local f = font("cond", 52)
    setCol(WHITE_TXT)
    love.graphics.print("HƯỚNG DẪN", x + 48, y + 28)
    local sf = font("mono", 19)
    setCol(MUTED)
    local hint = "ESC QUAY LẠI"
    love.graphics.print(hint, x + w - 48 - textWidth(hint, sf), y + 50)
    hline(x + 48, y + 102, w - 96, colA(TEAL, 0.45), 2)

    -- left column: controls
    font("cond", 32)
    setCol(TEAL)
    love.graphics.print("ĐIỀU KHIỂN", x + 48, y + 118)
    for i, row in ipairs(HELP_ROWS) do
        local ry = y + 162 + (i - 1) * 42
        local kf = font("mono", 20)
        setCol({ 0.05, 0.09, 0.11, 0.95 })
        love.graphics.rectangle("fill", x + 48, ry, 190, 32, 6, 6)
        setCol(colA(AMBER, 0.7))
        love.graphics.setLineWidth(1)
        love.graphics.rectangle("line", x + 48, ry, 190, 32, 6, 6)
        setCol(AMBER)
        love.graphics.print(row[1], x + 48 + (190 - textWidth(row[1], kf)) / 2, ry + 6)
        font("ui", 23)
        setCol(WHITE_TXT)
        love.graphics.print(row[2], x + 262, ry + 5)
    end

    -- right column: HUD explanation
    local hx = x + 730
    font("cond", 32)
    setCol(TEAL)
    love.graphics.print("ĐỌC HUD", hx, y + 118)
    local hudLines = {
        { "MỤC TIÊU", "Khung trên giữa: việc cần làm và gợi ý." },
        { "THỜI GIAN", "Góc trên phải: đồng hồ chạy màn và tên chương." },
        { "THỎI MÁU", "Góc dưới trái: số máu và các vạch phân đoạn." },
        { "ĐẠN", "Góc dưới phải: đạn Pulse Repeater còn lại." },
        { "VECTOR CLAMP", "Chip trên hộp đạn: OFFLINE / SẴN SÀNG / ĐANG GIỮ." },
        { "ĐIỂM ĐÁNH DẤU", "Hình thoi chỉ hướng mục tiêu kèm khoảng cách (m)." },
        { "PHỤ ĐỀ RADIO", "Vàng = Nightjar. Đỏ = Warden. Chữ chạy dần theo giọng." },
        { "TRÙM WARDEN", "Giáp năng lượng chặn sát thương — chờ lõi mở rồi bắn!" },
    }
    for i, row in ipairs(hudLines) do
        local ry = y + 162 + (i - 1) * 66
        font("ui_bold", 23)
        setCol(AMBER)
        love.graphics.print(row[1], hx, ry)
        font("ui", 22)
        setCol(MUTED)
        love.graphics.printf(row[2], hx, ry + 30, w - (hx - x) - 96, "left")
    end

    drawButton(x + w / 2 - 180, y + h - 96, 360, 62, "back", "QUAY LẠI", {
        align = "center", fontSize = 36,
    })
end

local function drawTitle(game)
    drawTitleBackground(game)
    if S.page == "settings" then
        drawSettingsPage(game)
        return
    end
    if S.page == "help" then
        drawHelpPage(game)
        return
    end
    local bottomY, hasTagline = drawLogoTitle(game)
    if not hasTagline then
        local tf = font("mono", 27)
        drawSpaced("MERIDIAN-17 // TẦN SỐ 17", VW / 2, bottomY + 8, tf, TEAL, 6, "center")
    end
    -- small status, top right
    local sf = font("mono", 19)
    setCol(MUTED)
    local stTxt = "RELAY 9 // NIGHTJAR LINK"
    love.graphics.print(stTxt, VW - 36 - textWidth(stTxt, sf), 34)
    setCol((S.time % 1.4) < 0.8 and GREEN or { 0.2, 0.3, 0.25, 1 })
    love.graphics.circle("fill", VW - 36 - textWidth(stTxt, sf) - 22, 44, 7)
    -- relay glyph top-left
    relayGlyph(64, 62, 20, TEAL)
    font("mono", 18)
    setCol(DIMTXT)
    love.graphics.print("ĐÀI PHÁT CÒN SỐNG", 96, 52)

    local menuY = math.max(bottomY + 64, 480)
    drawMenu(game, 240, menuY, 660, 70, 14)

    -- footer
    local ff = font("mono", 20)
    setCol(MUTED)
    love.graphics.print("WASD DI CHUYỂN • CHUỘT NGẮM • LMB BẮN • RMB KÉO/PHÓNG • ESC TẠM DỪNG", 240, VH - 52)
    local vf = font("mono", 20)
    setCol(DIMTXT)
    local vtxt = "v1.0 // LÖVE 11.5 + g3d"
    love.graphics.print(vtxt, VW - 36 - textWidth(vtxt, vf), VH - 52)
    local cf = font("mono", 18)
    setCol(colA(TEAL, 0.7))
    local ctxt = "↑↓ CHỌN • ENTER XÁC NHẬN"
    love.graphics.print(ctxt, VW - 36 - textWidth(ctxt, cf), VH - 88)
end

local function drawPause(game)
    setCol({ 0.01, 0.02, 0.03, 0.62 })
    love.graphics.rectangle("fill", 0, 0, VW, VH)
    if S.page == "settings" then
        drawSettingsPage(game)
        return
    end
    if S.page == "help" then
        drawHelpPage(game)
        return
    end
    local w, h = 840, 780
    local x, y = VW / 2 - w / 2, VH / 2 - h / 2
    panel(x, y, w, h, 0.94, colA(TEAL, 0.6))
    cornerBrackets(x, y, w, h, 32, AMBER, 3)
    local f = font("cond", 64)
    setCol(WHITE_TXT)
    local title = "TẠM DỪNG"
    love.graphics.print(title, VW / 2 - textWidth(title, f) / 2, y + 34)
    local ch = getChapter(game)
    local obj = getObjective(game)
    font("ui", 22)
    setCol(MUTED)
    local sub = "Chương " .. ch.index .. " — " .. tostring(ch.vi_title or "")
    if obj.vi then sub = sub .. "   •   " .. tostring(obj.vi) end
    love.graphics.printf(sub, x + 40, y + 112, w - 80, "center")
    hline(VW / 2 - 160, y + 148, 320, colA(AMBER, 0.8), 3)
    drawMenu(game, x + 110, y + 176, w - 220, 60, 12)
    local hf = font("mono", 18)
    setCol(DIMTXT)
    local ht = "W/S HOẶC ↑/↓ CHỌN • ENTER XÁC NHẬN • ESC TIẾP TỤC"
    love.graphics.print(ht, VW / 2 - textWidth(ht, hf) / 2, y + h - 38)
end

local DEATH_TIPS = {
    "Mẹo: bắn Sentinel khi chúng vừa xả đạn — chúng sẽ đứng yên nạp lại.",
    "Mẹo: canister phát nổ gây sát thương diện rộng. Đừng đứng gần!",
    "Mẹo: đạn Pulse xuyên giáp nhanh hơn tốc độ hồi giáp của Sentinel.",
    "Mẹo: giữ chuột phải để kéo vật, thả để phóng — vật bay trúng mục tiêu gây sát thương lớn.",
    "Mẹo: nhặt stim màu hồng để hồi máu. Đừng tiếc đạn khi máu thấp.",
    "Mẹo: Husk lao rất nhanh — lùi lại và bắn liên tục vào đầu.",
    "Mẹo: khi lõi Warden mở ra, hãy dồn toàn bộ hỏa lực vào đó.",
}

local function drawDead(game)
    rect(0, 0, VW, VH, { 0.05, 0.01, 0.01, 0.72 })
    gradientRect(0, 0, VW * 0.7, VH, { 0.08, 0.01, 0.01 }, 0.7, "left")
    gradientRect(0, VH - 340, VW, 340, { 0.05, 0.005, 0.005 }, 0.9, "bottom")
    vignetteEdges(RED, 0.5, 260)
    scanlines(0.05)
    local cx = VW / 2
    local glitch = (math.sin(S.time * 17.3) > 0.9) and math.sin(S.time * 83) * 7 or 0
    local f = font("oswald", 132)
    local title = "TÍN HIỆU ĐÃ MẤT"
    setCol(RED)
    love.graphics.print(title, cx - textWidth(title, f) / 2 + glitch, 150)
    setCol(colA(WHITE_TXT, 0.35))
    love.graphics.print(title, cx - textWidth(title, f) / 2 + glitch * 2.2 + 4, 154)
    setCol(WHITE_TXT)
    love.graphics.print(title, cx - textWidth(title, f) / 2 + glitch, 150)
    local sf = font("mono", 30)
    drawSpaced("RELAY 9 OFFLINE", cx, 308, sf, AMBER, 6, "center")
    local line = radioLine(game, "death_1")
    local vi = (line and (line.vi or line.text)) or "Relay? Relay, trả lời đi! Thôi nào..."
    font("ui", 30)
    setCol(WHITE_TXT)
    love.graphics.printf("“" .. tostring(vi) .. "” — Nightjar", cx - 560, 368, 1120, "center")
    -- stats
    local stats = game and game.stats or {}
    local kills = tonumber(stats.kills) or 0
    local deaths = tonumber(stats.deathsTotal or stats.deaths) or 0
    local timeTxt = U.formatTime(game and game.playTime or 0)
    local statTxt = string.format("HẠ GỤC: %d    •    NGÃ XUỐNG: %d    •    THỜI GIAN: %s", kills, deaths, timeTxt)
    local stf = font("mono", 25)
    setCol(MUTED)
    love.graphics.print(statTxt, cx - textWidth(statTxt, stf) / 2, 458)
    local tip = DEATH_TIPS[(math.floor(deaths) % #DEATH_TIPS) + 1]
    font("ui", 24)
    setCol(colA(TEAL, 0.9))
    love.graphics.printf(tip, cx - 620, 500, 1240, "center")
    hline(cx - 200, 566, 400, colA(RED, 0.7), 3)
    drawMenu(game, cx - 340, 600, 680, 68, 14)
    local hf = font("mono", 19)
    setCol(DIMTXT)
    local ht = "ENTER: THỬ LẠI TỪ CHECKPOINT"
    love.graphics.print(ht, cx - textWidth(ht, hf) / 2, VH - 48)
end

local function flattenCredits(game)
    local out = {}
    local function add(text, kind)
        if text == nil or tostring(text) == "" then return end
        out[#out + 1] = { text = tostring(text), kind = kind or "line" }
    end
    local function addBlock(item)
        if type(item) == "string" then
            add(item, "line")
        elseif type(item) == "table" then
            local heading = item.heading or item.title or item.head or item.name
            if heading then add(tostring(heading):upper(), "heading") end
            local lines = item.lines or item.items or item.body
            if type(lines) == "table" then
                for i = 1, #lines do add(lines[i], "line") end
            elseif type(lines) == "string" then
                add(lines, "line")
            end
            if item.text and not heading and not lines then add(item.text, "line") end
            if item.vi and not heading and not lines then add(item.vi, "line") end
        end
    end
    local st = getStory(game)
    local credits = st and st.credits
    if credits == nil and game and game.world and type(game.world.meta) == "table" then
        credits = game.world.meta.credits
    end
    if type(credits) == "string" then
        add(credits, "line")
    elseif type(credits) == "table" then
        if credits.heading or credits.title or credits.lines then
            addBlock(credits)
        else
            for i = 1, #credits do
                addBlock(credits[i])
                out[#out + 1] = { text = "", kind = "blank" }
            end
        end
    end
    if #out == 0 then
        addBlock({ heading = "CINDERLINE 17", lines = {
            "Một hành trình xuyên qua thành phố im lặng.",
            "Meridian-17 vẫn còn hy vọng.",
        } })
        addBlock({ heading = "PHÁT TRIỂN", lines = {
            "Thiết kế & lập trình — Đội Cinderline",
            "Kịch bản — Ban Biên Kịch Meridian",
            "Âm thanh & giọng đọc tổng hợp",
        } })
        addBlock({ heading = "CẢM ƠN", lines = {
            "Cảm ơn bạn đã lắng nghe tín hiệu.",
            "Nếu bạn nghe thấy điều này, bạn không đơn độc.",
        } })
    end
    out[#out + 1] = { text = "— HẾT —", kind = "heading" }
    out[#out + 1] = { text = "MERIDIAN-17 VẪN CÒN HY VỌNG", kind = "heading" }
    return out
end

local CREDITS_WRAP = 684

-- Wrapped body lines need as many rows as they actually wrap to, otherwise the
-- whole block collapses into overlapping text.
local function creditLineHeight(ln)
    local k = ln.kind
    if k == "heading" then return 58 end
    if k == "blank" then return 22 end
    local f = font("ui", 25)
    local _, wrapped = f:getWrap(ln.text, CREDITS_WRAP)
    local n = type(wrapped) == "table" and #wrapped or 1
    return math.max(38, n * 33 + 8)
end

local function creditsHeight(lines)
    local h = 0
    for i = 1, #lines do h = h + creditLineHeight(lines[i]) end
    return h
end

local function drawEndingCinematic(game)
    local cap = resolveCaption(game)
    if cap then
        drawSubtitleBox(game, { caption = cap, lower = true })
    end
    local hf = font("mono", 20)
    local blink = (S.time % 1.6) < 1.1
    if blink then
        setCol(colA(AMBER, 0.9))
        local ht = "ENTER / SPACE: BỎ QUA"
        love.graphics.print(ht, VW - 36 - textWidth(ht, hf), VH - 108)
    end
    local sf = font("mono", 19)
    setCol(colA(MUTED, 0.85))
    local st = "MERIDIAN-17 // TẦN SỐ 17"
    love.graphics.print(st, 36, VH - 104)
end

local function drawVictory(game)
    gradientRect(0, 0, VW, VH, { 0.01, 0.03, 0.04 }, 0.88, "top")
    gradientRect(0, VH - 360, VW, 360, { 0.01, 0.02, 0.03 }, 0.9, "bottom")
    local vig = uiImage("vignette.png")
    if vig then
        setCol({ 1, 1, 1, 0.3 })
        local iw, ih = vig:getDimensions()
        love.graphics.draw(vig, 0, 0, 0, VW / iw, VH / ih)
    end
    scanlines(0.03)
    local cx = VW / 2
    local f = font("oswald", 92)
    local title = "TÍN HIỆU ĐÃ ĐƯỢC TRUYỀN ĐI"
    setCol(WHITE_TXT)
    love.graphics.print(title, cx - textWidth(title, f) / 2, 64)
    local sf = font("mono", 28)
    drawSpaced("MERIDIAN-17 ĐÃ LẮNG NGHE", cx, 182, sf, AMBER, 5, "center")
    hline(cx - 340, 232, 680, colA(TEAL, 0.7), 3)

    -- stats panel (left)
    local stats = game and game.stats or {}
    local kills = math.floor(tonumber(stats.kills) or 0)
    local shots = math.floor(tonumber(stats.shots) or 0)
    local hits = math.floor(tonumber(stats.hits) or 0)
    local deaths = math.floor(tonumber(stats.deathsTotal or stats.deaths) or 0)
    local acc = shots > 0 and hits / shots or 0
    local bonus = 0
    if acc >= 0.5 then bonus = bonus + 500 elseif acc >= 0.3 then bonus = bonus + 250 end
    if deaths == 0 then bonus = bonus + 1000 end
    local score = kills * 120 + hits * 8 + bonus
    local playTime = tonumber(game and game.playTime) or 0

    local px, py, pw, ph = 150, 280, 790, 560
    panel(px, py, pw, ph, 0.82, colA(TEAL, 0.5))
    cornerBrackets(px, py, pw, ph, 28, colA(AMBER, 0.8), 3)
    font("cond", 40)
    setCol(AMBER)
    love.graphics.print("BÁO CÁO TRUYỀN PHÁT", px + 36, py + 26)
    hline(px + 36, py + 86, pw - 72, colA(TEAL, 0.4), 2)
    local rows = {
        { "THỜI GIAN HOÀN THÀNH", U.formatTime(playTime) },
        { "HẠ GỤC", string.format("%d", kills) },
        { "PHÁT BẮN / TRÚNG ĐÍCH", string.format("%d / %d", shots, hits) },
        { "ĐỘ CHÍNH XÁC", shots > 0 and string.format("%d%%", math.floor(acc * 100 + 0.5)) or "—" },
        { "SỐ LẦN NGÃ XUỐNG", string.format("%d", deaths) },
        { "THƯỞNG", string.format("+%s", U.comma(bonus)) },
    }
    for i, row in ipairs(rows) do
        local ry = py + 116 + (i - 1) * 56
        local lf = font("ui_semi", 26)
        setCol(MUTED)
        love.graphics.print(row[1], px + 40, ry)
        local vf = font("mono", 32)
        setCol(WHITE_TXT)
        love.graphics.print(row[2], px + pw - 40 - textWidth(row[2], vf), ry - 4)
        if i < #rows then hline(px + 40, ry + 40, pw - 80, colA(TEAL, 0.15), 1) end
    end
    local sy2 = py + 116 + #rows * 56 + 6
    hline(px + 36, sy2, pw - 72, colA(AMBER, 0.6), 2)
    local scf = font("cond", 38)
    setCol(AMBER)
    local scLabel = "ĐIỂM TỔNG"
    love.graphics.print(scLabel, px + 40, sy2 + 16)
    local scTxt = U.comma(score)
    local svf = font("mono", 56)
    setCol(WHITE_TXT)
    love.graphics.print(scTxt, px + pw - 40 - textWidth(scTxt, svf), sy2 + 4)
    font("ui", 20)
    setCol(DIMTXT)
    love.graphics.printf("Điểm = Hạ gục × 120 + Trúng × 8 + Thưởng (chính xác / không ngã xuống)", px + 40, sy2 + 82, pw - 80, "left")

    -- credits viewport (right), manual clipping by y-range
    local kx, ky, kw, kh = 990, 280, 780, 560
    panel(kx, ky, kw, kh, 0.82, colA(AMBER, 0.45))
    cornerBrackets(kx, ky, kw, kh, 28, colA(TEAL, 0.7), 3)
    font("cond", 40)
    setCol(TEAL)
    love.graphics.print("DANH SÁCH KÊNH / CREDITS", kx + 36, ky + 26)
    hline(kx + 36, ky + 86, kw - 72, colA(AMBER, 0.4), 2)
    local lines = flattenCredits(game)
    local totalH = creditsHeight(lines)
    local viewTop, viewBot = ky + 104, ky + kh - 26
    local viewH = viewBot - viewTop
    local scroll = S.creditsScroll
    if scroll > totalH + 160 then scroll = math.max(0, totalH + 160) end
    local cursorY = viewTop + 16 - scroll
    for i = 1, #lines do
        local ln = lines[i]
        local lh = creditLineHeight(ln)
        if cursorY + lh >= viewTop and cursorY <= viewBot then
            if ln.kind == "heading" then
                local hf = font("cond", 36)
                setCol(AMBER)
                love.graphics.print(ln.text, kx + kw / 2 - textWidth(ln.text, hf) / 2, cursorY)
                hline(kx + kw / 2 - 110, cursorY + 48, 220, colA(TEAL, 0.5), 2)
            elseif ln.kind == "line" then
                font("ui", 25)
                setCol(MUTED)
                love.graphics.printf(ln.text, kx + 48, cursorY, CREDITS_WRAP, "center")
            end
        end
        cursorY = cursorY + lh
    end
    if scroll <= 0 then
        local nf = font("mono", 17)
        setCol(colA(DIMTXT, 0.9))
        love.graphics.print("CUỘN TỰ ĐỘNG • ENTER ĐỂ VỀ MÀN HÌNH CHÍNH", kx + 36, ky + kh - 52)
    end

    -- buttons bottom centre
    local bw, bh = 420, 68
    drawButton(cx - bw - 18, VH - 150, bw, bh, "toTitle", "VỀ MÀN HÌNH CHÍNH", {
        menuIndex = 1, align = "center", fontSize = 36,
    })
    drawButton(cx + 18, VH - 150, bw, bh, "quit", "THOÁT", {
        menuIndex = 2, align = "center", fontSize = 36,
    })
end

--------------------------------------------------------------------------
-- public API
--------------------------------------------------------------------------
function UI.init(game)
    S.page, S.sel, S.sliderSel = nil, 1, 1
    S.dragSlider = nil
    S.subKey, S.subT = nil, 0
    S.cardKey, S.cardT = nil, 0
    S.creditsScroll, S.creditsWait = 0, 0
    S.endingMusic = false
    S.showControls = false
    S.hoverId = nil
    S.buttons, S.sliders = {}, {}
    UI._menuRects, UI._buttons = S.buttons, S.buttons
    ensureSettings(game)
    applySettings(game, false)
    -- warm caches (defensive)
    uiImage("logo.png")
    uiImage("crosshair.png")
    uiImage("crosshair_clamp.png")
    uiImage("vignette.png")
    uiImage("glow.png")
end

function UI.reset()
    S.page, S.sel, S.sliderSel = nil, 1, 1
    S.dragSlider = nil
    S.subKey, S.subT = nil, 0
    S.cardKey, S.cardT = nil, 0
    S.creditsScroll, S.creditsWait = 0, 0
    S.endingMusic = false
    S.showControls = false
    S.hoverId = nil
    S.buttons, S.sliders = {}, {}
    UI._menuRects, UI._buttons = S.buttons, S.buttons
end

function UI.notify(game, title, sub)
    if game and type(game.toast) == "function" then
        local ok = pcall(game.toast, game, title, sub, 3.5)
        if ok then return true end
        local ok2 = pcall(game.toast, game, title, sub)
        if ok2 then return true end
    end
    if game and type(game.toasts) == "table" then
        game.toasts[#game.toasts + 1] = { title = title, sub = sub, t = 0, dur = 3.5 }
        return true
    end
    return false
end

local function virtualMouse(x, y)
    local lw = love.graphics.getWidth()
    local lh = love.graphics.getHeight()
    local sx = S.sx or (lw / VW)
    local sy = S.sy or (lh / VH)
    if sx == 0 then sx = lw / VW end
    if sy == 0 then sy = lh / VH end
    return x / sx, y / sy
end

local function buttonAt(vx, vy)
    for i = #S.buttons, 1, -1 do
        local b = S.buttons[i]
        if vx >= b.x and vx <= b.x + b.w and vy >= b.y and vy <= b.y + b.h then
            return b
        end
    end
    return nil
end

local function sliderAt(vx, vy)
    for i = 1, #S.sliders do
        local r = S.sliders[i]
        if vx >= r.x - 8 and vx <= r.x + r.w + 8 and vy >= r.y and vy <= r.y + r.h then
            return r
        end
    end
    return nil
end

local function setSliderFromX(game, rec, vx)
    if not rec then return end
    local frac = clamp((vx - rec.x) / math.max(rec.w, 1), 0, 1)
    setSlider(game, rec.index, rec.min + frac * (rec.max - rec.min))
end

function UI.update(game, dt)
    dt = clamp(tonumber(dt) or 0, 0, 0.25)
    S.time = S.time + dt
    if game then
        ensureSettings(game)
        -- keep audio in sync if Game changed settings externally (cheap assigns)
        local s = game.settings
        if s and Audio then
            Audio.master = s.master
            Audio.musicVolume = s.music
            Audio.sfxVolume = s.sfx
        end
    end

    -- subtitle typewriter clock
    local sub = game and resolveSubtitle(game)
    local subKey = sub and (sub.id or sub.vi) or nil
    if subKey ~= S.subKey then
        S.subKey = subKey
        S.subT = 0
    elseif sub and not sub.t then
        S.subT = S.subT + dt
    end
    if sub and sub.t then S.subT = math.max(S.subT, tonumber(sub.t) or 0) end
    if not sub then S.subT = 0 end

    -- chapter-card clock
    local ct = game and tonumber(game.cardTimer) or 0
    if ct > 0 then
        local card = game and resolveCard(game)
        local key = card and ((card.en_title or "") .. "|" .. (card.vi_title or "") .. "|" .. tostring(card.index))
        if key ~= S.cardKey then
            S.cardKey = key
            S.cardT = 0
        else
            S.cardT = S.cardT + dt
        end
    else
        S.cardKey, S.cardT = nil, 0
    end

    local state = game and game.state
    local cineActive = game and type(game.cine) == "table" and game.cine.active == true

    -- credits scrolling + ending music (once per ending)
    if state == "ending" and not cineActive then
        if not S.endingMusic then
            S.endingMusic = true
            pcall(function() Audio.music("ending", 0.55) end)
        end
        local lines = flattenCredits(game)
        local totalH = creditsHeight(lines)
        S.creditsScroll = S.creditsScroll + dt * 44
        if S.creditsScroll > totalH + 160 then
            S.creditsWait = S.creditsWait + dt
            if S.creditsWait > 2.5 then
                S.creditsScroll, S.creditsWait = 0, 0
            end
        else
            S.creditsWait = 0
        end
    elseif state ~= "ending" then
        S.endingMusic = false
        S.creditsScroll, S.creditsWait = 0, 0
    end

    -- mouse hover / slider drag polling (Game also forwards mousemoved)
    if state and state ~= "playing" and state ~= "intro" then
        local mx, my = love.mouse.getPosition()
        local vx, vy = virtualMouse(mx, my)
        if S.page == "settings" then
            local rec = sliderAt(vx, vy)
            S.sliderSel = rec and rec.index or S.sliderSel
            local down = false
            local ok, v = pcall(love.mouse.isDown, 1)
            down = ok and v == true
            if S.dragSlider and down then
                local drec = S.sliders[S.dragSlider]
                if drec then setSliderFromX(game, drec, vx) end
            elseif not down then
                S.dragSlider = nil
            end
            local b = buttonAt(vx, vy)
            S.hoverId = b and b.id or nil
        else
            local b = buttonAt(vx, vy)
            S.hoverId = b and b.id or nil
            if b and b.menuIndex and b.enabled ~= false then
                S.sel = b.menuIndex
            end
            if S.dragSlider then S.dragSlider = nil end
        end
    end
end

function UI.draw(game)
    if not game then return end
    S.buttons, S.sliders = {}, {}
    UI._menuRects, UI._buttons = S.buttons, S.buttons
    local lw, lh = love.graphics.getDimensions()
    local sx, sy = lw / VW, lh / VH
    S.sx, S.sy = sx, sy
    love.graphics.push()
    love.graphics.scale(sx, sy)
    love.graphics.setLineStyle("smooth")
    font("ui", 20)
    setCol(WHITE_TXT)

    local state = game.state
    local cineActive = type(game.cine) == "table" and game.cine.active == true

    if state == "title" then
        drawTitle(game)
    elseif state == "intro" then
        local cap = resolveCaption(game)
        if cap then drawSubtitleBox(game, { caption = cap, lower = true }) end
        local hf = font("mono", 19)
        if (S.time % 1.6) < 1.1 then
            setCol(colA(AMBER, 0.85))
            local ht = "ENTER / SPACE: BỎ QUA"
            love.graphics.print(ht, VW - 36 - textWidth(ht, hf), VH - 96)
        end
    elseif state == "playing" then
        drawHUD(game)
    elseif state == "paused" then
        drawHUD(game)
        drawPause(game)
    elseif state == "dead" then
        drawDead(game)
    elseif state == "ending" then
        if cineActive then
            drawEndingCinematic(game)
        else
            drawVictory(game)
        end
    else
        -- unknown / transitional state: HUD is the safest fallback
        drawHUD(game)
    end

    love.graphics.pop()
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.setShader()
    love.graphics.setBlendMode("alpha")
    love.graphics.setScissor()
end

function UI.keypressed(game, key, scancode)
    if not game then return false end
    local k = key or scancode
    local state = game.state
    local cineActive = type(game.cine) == "table" and game.cine.active == true

    if state == "intro" then
        return Cinematics.keypressed(game, k)
    end
    if state == "ending" and cineActive then
        return Cinematics.keypressed(game, k)
    end

    if state == "playing" then
        if k == "m" then
            if Audio and Audio.toggleMute then
                pcall(Audio.toggleMute)
                UI.notify(game, Audio.muted and "ĐÃ TẮT TIẾNG" or "ĐÃ BẬT TIẾNG", "Nhấn M để bật/tắt tiếng")
            end
            return true
        end
        if k == "tab" then
            S.showControls = not S.showControls
            sfx("ui_switch_0", 0.5)
            return true
        end
        if k == "h" then
            S.showControls = not S.showControls
            return true
        end
        return false
    end

    -- settings subpage
    if S.page == "settings" and (state == "title" or state == "paused") then
        if k == "up" or k == "w" then
            S.sliderSel = S.sliderSel - 1
            if S.sliderSel < 1 then S.sliderSel = #SLIDERS end
            sfx("ui_move_0", 0.55)
            return true
        elseif k == "down" or k == "s" then
            S.sliderSel = S.sliderSel + 1
            if S.sliderSel > #SLIDERS then S.sliderSel = 1 end
            sfx("ui_move_0", 0.55)
            return true
        elseif k == "left" or k == "a" then
            adjustSlider(game, S.sliderSel, -1)
            return true
        elseif k == "right" or k == "d" then
            adjustSlider(game, S.sliderSel, 1)
            return true
        elseif k == "escape" or k == "backspace" then
            activate(game, "back")
            return true
        end
        return false
    end

    -- help page
    if S.page == "help" and (state == "title" or state == "paused") then
        if k == "escape" or k == "backspace" or k == "return" or k == "kpenter" or k == "space" then
            activate(game, "back")
            return true
        end
        return false
    end

    -- menus: title / paused / dead / ending-credits
    if state == "title" or state == "paused" or state == "dead" or state == "ending" then
        local items = normalizeSel(game)
        if k == "up" or k == "w" then
            moveSel(game, -1)
            return true
        elseif k == "down" or k == "s" then
            moveSel(game, 1)
            return true
        elseif k == "return" or k == "kpenter" or k == "space" then
            local it = items[S.sel]
            if it then
                if it.enabled == false then
                    sfx("ui_error_0", 0.6)
                else
                    activate(game, it.id)
                end
            end
            return true
        elseif k == "escape" then
            if state == "paused" then
                callGame(game, "resume")
                return true
            elseif state == "dead" then
                S.page = nil
                callGame(game, "toTitle")
                return true
            end
            return false
        else
            -- number-key shortcuts 1..5
            local n = tonumber(k)
            if n and n >= 1 and n <= #items then
                local it = items[math.floor(n)]
                if it and it.enabled ~= false then
                    S.sel = math.floor(n)
                    activate(game, it.id)
                    return true
                end
            end
        end
    end
    return false
end

function UI.mousepressed(game, x, y, button)
    if not game or button ~= 1 then return false end
    local vx, vy = virtualMouse(x, y)
    local state = game.state

    if state == "playing" or state == "intro" then return false end

    if S.page == "settings" and (state == "title" or state == "paused") then
        local rec = sliderAt(vx, vy)
        if rec then
            S.sliderSel = rec.index
            S.dragSlider = rec.index
            setSliderFromX(game, rec, vx)
            applySettings(game, true)
            return true
        end
        local b = buttonAt(vx, vy)
        if b then
            if b.id == "back" then activate(game, "back") end
            return true
        end
        return false
    end

    local b = buttonAt(vx, vy)
    if b then
        if b.id == "back" then
            activate(game, "back")
        elseif b.enabled == false then
            sfx("ui_error_0", 0.6)
        else
            if b.menuIndex then S.sel = b.menuIndex end
            activate(game, b.id)
        end
        return true
    end

    -- credits screen: any click elsewhere goes back to title (contract)
    if state == "ending" then
        activate(game, "toTitle")
        return true
    end
    return false
end

function UI.mousemoved(game, x, y, dx, dy)
    if not game then return false end
    local state = game.state
    if state == "playing" or state == "intro" then return false end
    local vx, vy = virtualMouse(x, y)
    if S.page == "settings" and (state == "title" or state == "paused") then
        local rec = sliderAt(vx, vy)
        if rec then S.sliderSel = rec.index end
        local down = false
        local ok, v = pcall(love.mouse.isDown, 1)
        down = ok and v == true
        if S.dragSlider and down then
            local drec = S.sliders[S.dragSlider]
            if drec then setSliderFromX(game, drec, vx) end
        end
        local b = buttonAt(vx, vy)
        S.hoverId = b and b.id or nil
        return true
    end
    local b = buttonAt(vx, vy)
    S.hoverId = b and b.id or nil
    if b and b.menuIndex and b.enabled ~= false then
        S.sel = b.menuIndex
    end
    return false
end

return UI;