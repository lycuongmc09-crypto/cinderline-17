-- Procedural vertex generation for g3d. Vertex row layout:
-- {x, y, z, u, v, nx, ny, nz, r, g, b, a}
local M = {}

local function col(c)
    c = c or {1, 1, 1, 1}
    return c[1] or 1, c[2] or 1, c[3] or 1, c[4] or 1
end

local function pushVert(out, x, y, z, u, v, nx, ny, nz, r, g, b, a)
    out[#out + 1] = {x, y, z, u, v, nx, ny, nz, r, g, b, a}
end

local function quad(out, p1, p2, p3, p4, n, uv, r, g, b, a)
    local function v(p, u, vv) pushVert(out, p[1], p[2], p[3], u, vv, n[1], n[2], n[3], r, g, b, a) end
    v(p1, uv[1][1], uv[1][2]); v(p2, uv[2][1], uv[2][2]); v(p3, uv[3][1], uv[3][2])
    v(p1, uv[1][1], uv[1][2]); v(p3, uv[3][1], uv[3][2]); v(p4, uv[4][1], uv[4][2])
end

-- Axis-aligned box with world-scaled UVs. opts: tile (default 2), color {r,g,b,a}, uvOffX/uvOffY, faces
function M.pushBox(out, bx, opts)
    opts = opts or {}
    local tile = opts.tile or 2
    local r, g, b, a = col(opts.color)
    local x1, y1, z1, x2, y2, z2 = bx.minx, bx.miny, bx.minz, bx.maxx, bx.maxy, bx.maxz
    local ou = opts.uvOffX or 0
    local ov = opts.uvOffY or 0
    local function tu(v) return v / tile + ou end
    local function tv(v) return v / tile + ov end
    local w, d, h = x2 - x1, y2 - y1, z2 - z1
    -- +X
    quad(out, {x2, y1, z2}, {x2, y2, z2}, {x2, y2, z1}, {x2, y1, z1}, {1, 0, 0},
        {{tu(0), tv(0)}, {tu(d), tv(0)}, {tu(d), tv(h)}, {tu(0), tv(h)}}, r, g, b, a)
    -- -X
    quad(out, {x1, y2, z2}, {x1, y1, z2}, {x1, y1, z1}, {x1, y2, z1}, {-1, 0, 0},
        {{tu(0), tv(0)}, {tu(d), tv(0)}, {tu(d), tv(h)}, {tu(0), tv(h)}}, r, g, b, a)
    -- +Y
    quad(out, {x2, y2, z2}, {x1, y2, z2}, {x1, y2, z1}, {x2, y2, z1}, {0, 1, 0},
        {{tu(0), tv(0)}, {tu(w), tv(0)}, {tu(w), tv(h)}, {tu(0), tv(h)}}, r, g, b, a)
    -- -Y
    quad(out, {x1, y1, z2}, {x2, y1, z2}, {x2, y1, z1}, {x1, y1, z1}, {0, -1, 0},
        {{tu(0), tv(0)}, {tu(w), tv(0)}, {tu(w), tv(h)}, {tu(0), tv(h)}}, r, g, b, a)
    -- +Z (top)
    quad(out, {x1, y1, z2}, {x2, y1, z2}, {x2, y2, z2}, {x1, y2, z2}, {0, 0, 1},
        {{tu(0), tv(0)}, {tu(w), tv(0)}, {tu(w), tv(d)}, {tu(0), tv(d)}}, r, g, b, a)
    -- -Z (bottom)
    quad(out, {x1, y2, z1}, {x2, y2, z1}, {x2, y1, z1}, {x1, y1, z1}, {0, 0, -1},
        {{tu(0), tv(0)}, {tu(w), tv(0)}, {tu(w), tv(d)}, {tu(0), tv(d)}}, r, g, b, a)
end

function M.box(x1, y1, z1, x2, y2, z2, opts)
    local out = {}
    M.pushBox(out, {minx = math.min(x1, x2), miny = math.min(y1, y2), minz = math.min(z1, z2),
        maxx = math.max(x1, x2), maxy = math.max(y1, y2), maxz = math.max(z1, z2)}, opts)
    return out
end

-- Single floor/ceiling plane in XY facing up (or down).
function M.pushPlane(out, x1, y1, x2, y2, z, opts)
    opts = opts or {}
    local tile = opts.tile or 2
    local r, g, b, a = col(opts.color)
    local nx, ny, nz = 0, 0, opts.down and -1 or 1
    local ou, ov = opts.uvOffX or 0, opts.uvOffY or 0
    local w, d = x2 - x1, y2 - y1
    local p1 = {x1, y1, z}; local p2 = {x2, y1, z}; local p3 = {x2, y2, z}; local p4 = {x1, y2, z}
    local uv1 = {ou, ov}; local uv2 = {w / tile + ou, ov}; local uv3 = {w / tile + ou, d / tile + ov}; local uv4 = {ou, d / tile + ov}
    local function v(p, uv) pushVert(out, p[1], p[2], p[3], uv[1], uv[2], nx, ny, nz, r, g, b, a) end
    local orderP, orderUV = {p1, p2, p3, p4}, {uv1, uv2, uv3, uv4}
    if opts.down then orderP = {p1, p4, p3, p2}; orderUV = {uv1, uv4, uv3, uv2} end
    v(orderP[1], orderUV[1]); v(orderP[2], orderUV[2]); v(orderP[3], orderUV[3])
    v(orderP[1], orderUV[1]); v(orderP[3], orderUV[3]); v(orderP[4], orderUV[4])
end

-- Cylinder along Z from z1 to z2, radii r1 at bottom, r2 at top. opts: tile, color, segments, caps(bool), capColor
function M.pushCylinder(out, cx, cy, z1, z2, r1, r2, opts)
    opts = opts or {}
    local seg = opts.segments or 12
    local tile = opts.tile or 1.5
    local r, g, b, a = col(opts.color)
    local rr1, rr2 = r1, r2 or r1
    local height = z2 - z1
    local circ = math.pi * math.max(rr1, rr2)
    for i = 0, seg - 1 do
        local a0 = (i / seg) * math.pi * 2
        local a1 = ((i + 1) / seg) * math.pi * 2
        local c0, s0, c1, s1 = math.cos(a0), math.sin(a0), math.cos(a1), math.sin(a1)
        local p1 = {cx + c0 * rr1, cy + s0 * rr1, z1}
        local p2 = {cx + c1 * rr1, cy + s1 * rr1, z1}
        local p3 = {cx + c1 * rr2, cy + s1 * rr2, z2}
        local p4 = {cx + c0 * rr2, cy + s0 * rr2, z2}
        local n0x, n0y = c0, s0
        local n1x, n1y = c1, s1
        local u0, u1 = (i / seg) * (circ / tile), ((i + 1) / seg) * (circ / tile)
        local v0, v1 = 0, height / tile
        -- two triangles with per-vertex normals
        pushVert(out, p1[1], p1[2], p1[3], u0, v0, n0x, n0y, 0, r, g, b, a)
        pushVert(out, p2[1], p2[2], p2[3], u1, v0, n1x, n1y, 0, r, g, b, a)
        pushVert(out, p3[1], p3[2], p3[3], u1, v1, n1x, n1y, 0, r, g, b, a)
        pushVert(out, p1[1], p1[2], p1[3], u0, v0, n0x, n0y, 0, r, g, b, a)
        pushVert(out, p3[1], p3[2], p3[3], u1, v1, n1x, n1y, 0, r, g, b, a)
        pushVert(out, p4[1], p4[2], p4[3], u0, v1, n0x, n0y, 0, r, g, b, a)
    end
    if opts.caps ~= false then
        local cr, cg, cb, ca = col(opts.capColor or opts.color)
        for i = 0, seg - 1 do
            local a0 = (i / seg) * math.pi * 2
            local a1 = ((i + 1) / seg) * math.pi * 2
            local c0, s0, c1, s1 = math.cos(a0), math.sin(a0), math.cos(a1), math.sin(a1)
            pushVert(out, cx, cy, z2, 0.5, 0.5, 0, 0, 1, cr, cg, cb, ca)
            pushVert(out, cx + c0 * rr2, cy + s0 * rr2, z2, 0.5 + c0 * 0.5, 0.5 + s0 * 0.5, 0, 0, 1, cr, cg, cb, ca)
            pushVert(out, cx + c1 * rr2, cy + s1 * rr2, z2, 0.5 + c1 * 0.5, 0.5 + s1 * 0.5, 0, 0, 1, cr, cg, cb, ca)
            pushVert(out, cx, cy, z1, 0.5, 0.5, 0, 0, -1, cr, cg, cb, ca)
            pushVert(out, cx + c1 * rr1, cy + s1 * rr1, z1, 0.5 + c1 * 0.5, 0.5 + s1 * 0.5, 0, 0, -1, cr, cg, cb, ca)
            pushVert(out, cx + c0 * rr1, cy + s0 * rr1, z1, 0.5 + c0 * 0.5, 0.5 + s0 * 0.5, 0, 0, -1, cr, cg, cb, ca)
        end
    end
end

function M.cylinder(cx, cy, z1, z2, r1, r2, opts)
    local out = {}
    M.pushCylinder(out, cx, cy, z1, z2, r1, r2, opts)
    return out
end

-- Vertical quad centred at origin, normal +X, width along Y, height along Z. u increases with +Y, v with -Z.
function M.pushSign(out, w, h, opts)
    opts = opts or {}
    local r, g, b, a = col(opts.color)
    local hw, hh = w * 0.5, h * 0.5
    local zc = opts.zCenter or 0
    quad(out, {0, -hw, zc + hh}, {0, hw, zc + hh}, {0, hw, zc - hh}, {0, -hw, zc - hh}, {1, 0, 0},
        {{0, 0}, {1, 0}, {1, 1}, {0, 1}}, r, g, b, a)
end

function M.sign(w, h, opts)
    local out = {}
    M.pushSign(out, w, h, opts)
    return out
end

-- Concatenate vertex arrays in place into out.
function M.merge(out, ...)
    for _, arr in ipairs({...}) do
        for i = 1, #arr do out[#out + 1] = arr[i] end
    end
    return out
end

return M
