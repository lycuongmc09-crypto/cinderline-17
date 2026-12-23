-- Cinderline 17: math and small helpers. Pure Lua (no love dependency).
local U = {}

U.TWO_PI = math.pi * 2
U.EPS = 1e-6

function U.clamp(v, a, b)
    if v < a then return a elseif v > b then return b end
    return v
end

function U.lerp(a, b, t) return a + (b - a) * t end
function U.sign(x) return x < 0 and -1 or (x > 0 and 1 or 0) end
function U.round(x) return math.floor(x + 0.5) end

function U.smoothstep(a, b, x)
    if a == b then return x < a and 0 or 1 end
    local t = U.clamp((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)
end

function U.approach(cur, target, delta)
    if cur < target then return math.min(cur + delta, target) end
    return math.max(cur - delta, target)
end

function U.wrapAngle(a)
    a = (a + math.pi) % U.TWO_PI
    if a < 0 then a = a + U.TWO_PI end
    return a - math.pi
end

-- Shortest signed delta from a to b.
function U.angleDiff(a, b) return U.wrapAngle(b - a) end
function U.angleLerp(a, b, t) return a + U.angleDiff(a, b) * t end

function U.len(x, y, z) return math.sqrt(x * x + y * y + z * z) end
function U.len2(x, y) return math.sqrt(x * x + y * y) end
function U.dist2(x1, y1, x2, y2) return U.len2(x2 - x1, y2 - y1) end
function U.dist3(x1, y1, z1, x2, y2, z2) return U.len(x2 - x1, y2 - y1, z2 - z1) end

function U.norm(x, y, z)
    local l = math.sqrt(x * x + y * y + z * z)
    if l < 1e-9 then return 0, 0, 0 end
    return x / l, y / l, z / l
end

function U.norm2(x, y)
    local l = math.sqrt(x * x + y * y)
    if l < 1e-9 then return 0, 0 end
    return x / l, y / l
end

function U.dot(ax, ay, az, bx, by, bz) return ax * bx + ay * by + az * bz end

function U.cross(ax, ay, az, bx, by, bz)
    return ay * bz - az * by, az * bx - ax * bz, ax * by - ay * bx
end

-- Coordinate convention: X forward, Y right, Z up. yaw 0 faces +X, positive yaw turns toward +Y (CCW seen from above).
function U.forwardFromAngles(yaw, pitch)
    local cp = math.cos(pitch or 0)
    return math.cos(yaw) * cp, math.sin(yaw) * cp, math.sin(pitch or 0)
end

function U.rightFromYaw(yaw)
    return math.sin(yaw), -math.cos(yaw), 0
end

function U.upFromAngles(yaw, pitch)
    local sp, cp = math.sin(pitch or 0), math.cos(pitch or 0)
    return -math.cos(yaw) * sp, -math.sin(yaw) * sp, cp
end

-- Deterministic LCG for repeatable decor and tests.
function U.rng(seed)
    local s = (tonumber(seed) or 1) % 2147483647
    if s <= 0 then s = s + 2147483646 end
    return function(a, b)
        s = (s * 16807) % 2147483647
        local r = (s - 1) / 2147483646
        if a and b then return a + (b - a) * r end
        if a then return r * a end
        return r
    end
end

function U.pick(t, rand)
    if #t == 0 then return nil end
    local r = rand and rand() or math.random()
    return t[math.max(1, math.min(#t, math.floor(r * #t) + 1))]
end

function U.shuffle(t, rand)
    rand = rand or math.random
    for i = #t, 2, -1 do
        local j = math.floor(rand() * i) + 1
        t[i], t[j] = t[j], t[i]
    end
    return t
end

function U.formatTime(seconds)
    seconds = math.max(0, math.floor(seconds or 0))
    local m = math.floor(seconds / 60)
    local s = seconds % 60
    return string.format("%02d:%02d", m, s)
end

function U.deepcopy(orig, seen)
    if type(orig) ~= "table" then return orig end
    seen = seen or {}
    if seen[orig] then return seen[orig] end
    local copy = {}
    seen[orig] = copy
    for k, v in pairs(orig) do copy[U.deepcopy(k, seen)] = U.deepcopy(v, seen) end
    return copy
end

function U.pointInBox(x, y, z, b)
    return x >= b.minx and x <= b.maxx and y >= b.miny and y <= b.maxy and z >= b.minz and z <= b.maxz
end

-- Format a number with thousands separators (for stats).
function U.comma(n)
    local s = tostring(math.floor(tonumber(n) or 0))
    local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    out = out:gsub("^,", "")
    return out
end

return U
