-- Cinderline 17: AABB collision world, movement sweeps and raycasts. Pure Lua.
-- Coordinate convention: Z up. Bodies are upright boxes with feet at (x,y,z), radius r and height h.
local P = {}

local EPS = 1e-4

local World = {}
World.__index = World

function P.new(cellSize)
    return setmetatable({
        cell = cellSize or 8,
        statics = {},
        grid = {},
        nextId = 0,
        _stamp = 0,
        _mark = {},
        _cells = {},
        _tmp = {},
        _tmp2 = {},
    }, World)
end

local function cellKey(cx, cy) return cx * 8192 + cy end

function World:addBox(x1, y1, z1, x2, y2, z2, opts)
    opts = opts or {}
    local minx, maxx = math.min(x1, x2), math.max(x1, x2)
    local miny, maxy = math.min(y1, y2), math.max(y1, y2)
    local minz, maxz = math.min(z1, z2), math.max(z1, z2)
    self.nextId = self.nextId + 1
    local box = {
        id = self.nextId, minx = minx, miny = miny, minz = minz, maxx = maxx, maxy = maxy, maxz = maxz,
        tag = opts.tag, enabled = opts.enabled ~= false, solid = opts.solid ~= false,
        data = opts.data, name = opts.name,
    }
    self.statics[#self.statics + 1] = box
    if box.enabled and box.solid then
        local c = self.cell
        local cx0, cx1 = math.floor(minx / c), math.floor(maxx / c)
        local cy0, cy1 = math.floor(miny / c), math.floor(maxy / c)
        for cx = cx0, cx1 do
            for cy = cy0, cy1 do
                local k = cellKey(cx, cy)
                local cell = self.grid[k]
                if not cell then cell = {}; self.grid[k] = cell end
                cell[#cell + 1] = box
            end
        end
    end
    return box
end

-- Alias taking a bounds table {minx,miny,minz,maxx,maxy,maxz}
function World:addBounds(b, opts) return self:addBox(b.minx, b.miny, b.minz, b.maxx, b.maxy, b.maxz, opts) end

function World:removeBox(box)
    if box then box.enabled = false end
end

-- Overlapping solid enabled boxes, written into out (cleared first).
function World:queryAABB(minx, miny, minz, maxx, maxy, maxz, out)
    out = out or {}
    for i = #out, 1, -1 do out[i] = nil end
    self._stamp = self._stamp + 1
    local stamp = self._stamp
    local mark = self._mark
    local c = self.cell
    local cx0, cx1 = math.floor(minx / c), math.floor(maxx / c)
    local cy0, cy1 = math.floor(miny / c), math.floor(maxy / c)
    local grid = self.grid
    for cx = cx0, cx1 do
        for cy = cy0, cy1 do
            local cell = grid[cellKey(cx, cy)]
            if cell then
                for i = 1, #cell do
                    local b = cell[i]
                    if b.enabled and b.solid and mark[b.id] ~= stamp then
                        mark[b.id] = stamp
                        if minx <= b.maxx and maxx >= b.minx and miny <= b.maxy and maxy >= b.miny and minz <= b.maxz and maxz >= b.minz then
                            out[#out + 1] = b
                        end
                    end
                end
            end
        end
    end
    return out
end

function World:overlaps(x, y, z, r, h, out)
    return self:queryAABB(x - r + EPS, y - r + EPS, z + EPS, x + r - EPS, y + r - EPS, z + h - EPS, out)
end

function World:pointSolid(x, y, z)
    self:queryAABB(x, y, z, x, y, z, self._tmp2)
    return #self._tmp2 > 0
end

-- Ray vs axis aligned box. Returns t, nx, ny, nz or nil.
function P.rayAABB(ox, oy, oz, dx, dy, dz, b, maxDist)
    local tmin, tmax = 0, maxDist or math.huge
    local nx, ny, nz = 0, 0, 0
    local function slab(o, d, mn, mx)
        if math.abs(d) < 1e-9 then
            if o < mn or o > mx then return false end
            return true
        end
        local inv = 1 / d
        local t1, t2 = (mn - o) * inv, (mx - o) * inv
        local sign = -1
        if t1 > t2 then t1, t2 = t2, t1; sign = 1 end
        if t1 > tmin then tmin = t1; nx, ny, nz = 0, 0, 0; if math.abs(dx) >= math.abs(dy) and math.abs(dx) >= math.abs(dz) and d == dx then nx = sign elseif math.abs(dy) >= math.abs(dz) and d == dy then ny = sign else nz = sign end end
        if t2 < tmax then tmax = t2 end
        return tmin <= tmax
    end
    -- explicit axis order so the normal is attributed correctly
    local axes = {
        {ox, dx, b.minx, b.maxx, 1},
        {oy, dy, b.miny, b.maxy, 2},
        {oz, dz, b.minz, b.maxz, 3},
    }
    tmin, tmax = 0, maxDist or math.huge
    nx, ny, nz = 0, 0, 0
    for _, a in ipairs(axes) do
        local o, d, mn, mx = a[1], a[2], a[3], a[4]
        if math.abs(d) < 1e-9 then
            if o < mn or o > mx then return nil end
        else
            local inv = 1 / d
            local t1, t2 = (mn - o) * inv, (mx - o) * inv
            local sign = -1
            if t1 > t2 then t1, t2 = t2, t1; sign = 1 end
            if t1 > tmin then
                tmin = t1
                if a[5] == 1 then nx, ny, nz = sign, 0, 0 elseif a[5] == 2 then nx, ny, nz = 0, sign, 0 else nx, ny, nz = 0, 0, sign end
            end
            if t2 < tmax then tmax = t2 end
            if tmin > tmax then return nil end
        end
    end
    if tmax < 0 then return nil end
    if nx == 0 and ny == 0 and nz == 0 then
        -- started inside: face opposite the ray's dominant axis
        local ax, ay, az = math.abs(dx), math.abs(dy), math.abs(dz)
        if ax >= ay and ax >= az then nx = dx > 0 and -1 or 1 elseif ay >= az then ny = dy > 0 and -1 or 1 else nz = dz > 0 and -1 or 1 end
    end
    return tmin, nx, ny, nz
end

-- Raycast against the static world. dx,dy,dz do not need to be normalized.
function World:raycast(ox, oy, oz, dx, dy, dz, maxDist, opts)
    opts = opts or {}
    maxDist = maxDist or 100
    local l = math.sqrt(dx * dx + dy * dy + dz * dz)
    if l < 1e-9 then return nil end
    dx, dy, dz = dx / l, dy / l, dz / l
    self._stamp = self._stamp + 1
    local stamp = self._stamp
    local mark = self._mark
    local grid = self.grid
    local c = self.cell
    local ignoreTag, ignoreBox, filter = opts.ignoreTag, opts.ignoreBox, opts.filter
    local best, bestT, bnx, bny, bnz, bbox = nil, maxDist, 0, 0, 0, nil
    local stepLen = c * 0.5
    local sampled = {}
    local function testCell(cx, cy)
        local k = cellKey(cx, cy)
        if sampled[k] then return end
        sampled[k] = true
        local cell = grid[k]
        if not cell then return end
        for i = 1, #cell do
            local b = cell[i]
            if b.enabled and b.solid and mark[b.id] ~= stamp then
                mark[b.id] = stamp
                if not (ignoreBox and b == ignoreBox) and not (ignoreTag and b.tag and ignoreTag[b.tag]) then
                    local okFilter = true
                    if filter then okFilter = filter(b) end
                    if okFilter then
                        local t, nx, ny, nz = P.rayAABB(ox, oy, oz, dx, dy, dz, b, bestT)
                        if t and t < bestT then bestT, bnx, bny, bnz, bbox = t, nx, ny, nz, b end
                    end
                end
            end
        end
    end
    local dist = 0
    while dist <= maxDist + stepLen do
        local px, py = ox + dx * math.min(dist, maxDist), oy + dy * math.min(dist, maxDist)
        local ccx, ccy = math.floor(px / c), math.floor(py / c)
        for oxi = -1, 1 do for oyi = -1, 1 do testCell(ccx + oxi, ccy + oyi) end end
        if dist > maxDist then break end
        dist = dist + stepLen
    end
    if not bbox then return nil end
    return {
        box = bbox, dist = bestT, x = ox + dx * bestT, y = oy + dy * bestT, z = oz + dz * bestT,
        nx = bnx, ny = bny, nz = bnz, tag = bbox.tag,
    }
end

function World:hasLOS(ax, ay, az, bx, by, bz, opts)
    local dx, dy, dz = bx - ax, by - ay, bz - az
    local d = math.sqrt(dx * dx + dy * dy + dz * dz)
    if d < 1e-6 then return true end
    local hit = self:raycast(ax, ay, az, dx, dy, dz, d, opts)
    return hit == nil
end

-- Highest box top under the footprint that is <= zTop + tolerance, searching down to zTop - searchDown.
function World:floorBelow(x, y, r, zTop, searchDown)
    self:queryAABB(x - r, y - r, zTop - (searchDown or 4), x + r, y + r, zTop + 0.01, self._tmp2)
    local best = nil
    for i = 1, #self._tmp2 do
        local b = self._tmp2[i]
        if b.maxz <= zTop + 0.02 and (not best or b.maxz > best) then best = b.maxz end
    end
    return best
end

-- Move an upright AABB body through the static world with collision response and step-up.
-- dx/dy/dz are displacements. Returns body with updated pos, onGround, hitX, hitY, hitZ.
function P.moveBody(world, body, dx, dy, dz, dt)
    local r, h = body.r or 0.35, body.h or 1.8
    local stepH = body.stepHeight or 0.42
    local x, y, z = body.x, body.y, body.z
    local hitX, hitY, hitZ = nil, nil, nil
    local onGround = false
    local tmp = world._tmp
    local function overlapsAt(px, py, pz)
        return world:queryAABB(px - r + EPS, py - r + EPS, pz + EPS, px + r - EPS, py + r - EPS, pz + h - EPS, tmp)
    end
    local function moveHorizontal(axis, delta)
        if math.abs(delta) < 1e-9 then return 0 end
        local dir = delta > 0 and 1 or -1
        local remaining = math.abs(delta)
        local moved = 0
        local blocked = false
        while remaining > 1e-7 do
            local step = dir * math.min(remaining, 0.16)
            local nx, ny = x, y
            if axis == 1 then nx = x + step else ny = y + step end
            local boxes = overlapsAt(nx, ny, z)
            local count = #boxes
            if count == 0 then
                x, y = nx, ny
            else
                -- find allowed coordinate along this axis
                local allowed = (axis == 1) and nx or ny
                local first = boxes[1]
                if dir > 0 then
                    for i = 1, count do
                        local b = boxes[i]
                        local lim = (axis == 1 and b.minx or b.miny) - r
                        if lim < allowed then allowed = lim end
                    end
                else
                    for i = 1, count do
                        local b = boxes[i]
                        local lim = (axis == 1 and b.maxx or b.maxy) + r
                        if lim > allowed then allowed = lim end
                    end
                end
                local ox, oy, oz = x, y, z
                if axis == 1 then x = allowed else y = allowed end
                -- if still overlapping, revert
                if #overlapsAt(x, y, z) > 0 then x, y = ox, oy; allowed = (axis == 1) and ox or oy end
                -- try step-up once per blocking event
                if stepH > 0 and (axis == 1 and allowed == ox or axis == 2 and allowed == oy or true) then
                    local sx, sy = ox, oy
                    if axis == 1 then sx = ox + step else sy = oy + step end
                    if #overlapsAt(sx, sy, oz + stepH) == 0 then
                        local floor = world:floorBelow(sx, sy, r, oz + stepH, stepH + 0.15)
                        if floor and floor >= oz - 0.02 and floor <= oz + stepH + 0.02 and #overlapsAt(sx, sy, floor) == 0 then
                            x, y, z = sx, sy, floor
                            onGround = true
                            moved = moved + math.abs(step)
                            remaining = remaining - math.abs(step)
                            goto continue_h
                        end
                    end
                end
                if axis == 1 then hitX = first else hitY = first end
                blocked = true
                break
            end
            moved = moved + math.abs(step)
            remaining = remaining - math.abs(step)
            ::continue_h::
        end
        return moved
    end

    -- horizontal: X then Y
    local movedX = moveHorizontal(1, dx)
    local movedY = moveHorizontal(2, dy)

    -- vertical
    if dz > 1e-9 then
        local remaining = dz
        while remaining > 1e-7 do
            local step = math.min(remaining, 0.2)
            local nz = z + step
            local boxes = overlapsAt(x, y, nz)
            if #boxes > 0 then
                local lim = math.huge
                for i = 1, #boxes do
                    local b = boxes[i]
                    if b.minz - h < lim then lim = b.minz - h; hitZ = b end
                end
                if lim > z then z = lim end
                remaining = 0
            else
                z = nz; remaining = remaining - step
            end
        end
    elseif dz < -1e-9 then
        local remaining = -dz
        while remaining > 1e-7 do
            local step = -math.min(remaining, 0.2)
            local nz = z + step
            local boxes = overlapsAt(x, y, nz)
            if #boxes > 0 then
                local top = -math.huge
                for i = 1, #boxes do
                    local b = boxes[i]
                    if b.maxz > top then top = b.maxz; hitZ = b end
                end
                if top >= z - math.abs(step) - 0.05 and top <= z + 0.05 then z = top end
                onGround = true
                remaining = 0
            else
                z = nz; remaining = remaining + step
            end
        end
    end

    body.x, body.y, body.z = x, y, z
    body.onGround = onGround
    body.hitX, body.hitY, body.hitZ = hitX, hitY, hitZ
    return body, movedX, movedY
end

-- Convenience: check if body fits at a position.
function P.canStand(world, x, y, z, r, h)
    return #world:overlaps(x, y, z, r, h, world._tmp2) == 0
end

return P;
