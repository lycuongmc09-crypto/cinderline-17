-- Cinderline 17 world runtime: static mesh batches, decor models, signs, pickups, lights, triggers, spawns.
local U = require("src.util")
local M = require("src.meshgen")
local Physics = require("src.physics")
local A = require("src.assets")
local Gfx = require("src.gfx")

local World = {}
World.__index = World

local WHITE = { 1, 1, 1, 1 }

function World.new(meta, module)
    local self = setmetatable({
        meta = meta or {},
        module = module,
        physics = Physics.new(8),
        batches = {},
        batchList = {},
        models = {},
        lights = {},
        props = {},
        pickups = {},
        triggers = {},
        spawns = {},
        enemies = {},
        flags = {},
        time = 0,
        env = {},
    }, World)
    if meta.env then
        for k, v in pairs(meta.env) do self.env[k] = v end
    end
    return self
end

local function batchKey(tex, shader, emissive, glow, tint)
    local t = tint and table.concat({ tint[1] or 1, tint[2] or 1, tint[3] or 1, tint[4] or 1 }, ",") or "1,1,1,1"
    return tostring(tex) .. "|" .. tostring(shader or "lit") .. "|" .. tostring(emissive or 0) .. "|" .. tostring(glow or 0) .. "|" .. t
end

-- Get or create a static geometry batch. tex is a texture name in assets/textures, or nil for white vertex-coloured geometry.
function World:batch(tex, opts)
    opts = opts or {}
    local shader = opts.shader or "lit"
    local key = batchKey(tex, shader, opts.emissive, opts.glow, opts.tint)
    local b = self.batches[key]
    if not b then
        b = { key = key, tex = tex, shader = shader, emissive = opts.emissive or 0, glow = opts.glow or 0,
              tint = opts.tint or WHITE, useFog = opts.useFog, alphaCut = opts.alphaCut, repeatTex = opts.repeatTex ~= false,
              verts = {} }
        self.batches[key] = b
        self.batchList[#self.batchList + 1] = b
    end
    return b
end

-- Solid box with collision + geometry. Returns physics box (or nil if collide=false).
function World:addBox(x1, y1, z1, x2, y2, z2, opts)
    opts = opts or {}
    local minx, maxx = math.min(x1, x2), math.max(x1, x2)
    local miny, maxy = math.min(y1, y2), math.max(y1, y2)
    local minz, maxz = math.min(z1, z2), math.max(z1, z2)
    local phys = nil
    if opts.collide ~= false then
        phys = self.physics:addBox(minx, miny, minz, maxx, maxy, maxz, {
            tag = opts.tag, data = opts.data, name = opts.name, solid = opts.solid,
        })
    end
    if opts.visible ~= false then
        local b = self:batch(opts.tex or "concrete", opts)
        M.pushBox(b.verts, { minx = minx, miny = miny, minz = minz, maxx = maxx, maxy = maxy, maxz = maxz }, {
            tile = opts.tile or 2.5, color = opts.color or opts.vertexColor or WHITE,
            uvOffX = opts.uvOffX, uvOffY = opts.uvOffY,
        })
    end
    return phys
end

function World:floor(x1, y1, x2, y2, z, opts)
    opts = opts or {}
    local thick = opts.thick or 0.4
    local tex = opts.tex or "asphalt"
    return self:addBox(x1, y1, z - thick, x2, y2, z, {
        tex = tex, tile = opts.tile or 3.5, color = opts.color, tag = opts.tag or "floor", name = opts.name,
        uvOffX = opts.uvOffX, uvOffY = opts.uvOffY, collide = opts.collide, data = opts.data,
    })
end

function World:ceiling(x1, y1, x2, y2, z, opts)
    opts = opts or {}
    local thick = opts.thick or 0.5
    return self:addBox(x1, y1, z, x2, y2, z + thick, {
        tex = opts.tex or "concrete_dark", tile = opts.tile or 3.0, color = opts.color, tag = opts.tag or "ceiling",
        uvOffX = opts.uvOffX, uvOffY = opts.uvOffY, collide = opts.collide,
    })
end

-- Wall centred on coordinate x (normal along X), spanning y1..y2, z1..z2.
function World:wallX(x, y1, y2, z1, z2, thick, opts)
    opts = opts or {}
    thick = thick or 0.5
    return self:addBox(x - thick * 0.5, y1, z1, x + thick * 0.5, y2, z2, {
        tex = opts.tex or "concrete_dark", tile = opts.tile or 2.5, color = opts.color, tag = opts.tag or "wall",
        uvOffX = opts.uvOffX, uvOffY = opts.uvOffY,
    })
end

-- Wall centred on coordinate y (normal along Y), spanning x1..x2, z1..z2.
function World:wallY(y, x1, x2, z1, z2, thick, opts)
    opts = opts or {}
    thick = thick or 0.5
    return self:addBox(x1, y - thick * 0.5, z1, x2, y + thick * 0.5, z2, {
        tex = opts.tex or "concrete_dark", tile = opts.tile or 2.5, color = opts.color, tag = opts.tag or "wall",
        uvOffX = opts.uvOffX, uvOffY = opts.uvOffY,
    })
end

-- Emissive flat-colour geometry (unlit). opts.glow default 1.4; opts.collide optional.
function World:glowBox(x1, y1, z1, x2, y2, z2, color, opts)
    opts = opts or {}
    local b = self:batch(nil, { shader = "unlit", glow = opts.glow or 1.4 })
    M.pushBox(b.verts, { minx = math.min(x1, x2), miny = math.min(y1, y2), minz = math.min(z1, z2),
        maxx = math.max(x1, x2), maxy = math.max(y1, y2), maxz = math.max(z1, z2) }, { color = color, tile = 1 })
    if opts.collide then
        return self.physics:addBox(math.min(x1, x2), math.min(y1, y2), math.min(z1, z2),
            math.max(x1, x2), math.max(y1, y2), math.max(z1, z2), { tag = opts.tag or "glow" })
    end
    return nil
end

-- Dynamic terrain edits: rebuild batches after mutating boxes is not supported; use removeBox for collision changes.
function World:removeBox(phys) self.physics:removeBox(phys) end

-- Place a pack model (see Assets.spawn). opts: height/scale/yaw/rx/ry/rz + visual opts (tint, emissive, shader, glow, flicker, useFog).
function World:model(pack, name, x, y, z, opts)
    opts = opts or {}
    local m, s = A.spawn(pack, name, x, y, z, opts)
    if not m then return nil end
    local entry = {
        model = m, pack = pack, name = name, x = x, y = y, z = z,
        tint = opts.tint or WHITE, emissive = opts.emissive or 0,
        shader = opts.shader or "lit", glow = opts.glow or 0,
        useFog = opts.useFog, alphaCut = opts.alphaCut, flicker = opts.flicker or 0,
        additive = opts.additive,
    }
    self.models[#self.models + 1] = entry
    return entry
end

-- Add an existing g3d model instance with visual options.
function World:addModel(model, opts)
    opts = opts or {}
    local entry = {
        model = model, tint = opts.tint or WHITE, emissive = opts.emissive or 0,
        shader = opts.shader or "lit", glow = opts.glow or 0, useFog = opts.useFog,
        alphaCut = opts.alphaCut, flicker = opts.flicker or 0, additive = opts.additive,
        dynamic = true,
    }
    self.models[#self.models + 1] = entry
    return entry
end

-- Transparent / emissive billboard-style sign quad (plane facing local +X rotated by yaw around Z).
function World:sign(texName, x, y, z, w, h, yaw, opts)
    opts = opts or {}
    local tex = A.tex(texName)
    if not tex then return nil end
    local verts = M.sign(w, h, { color = opts.color or WHITE })
    local model = A.modelFromVerts(verts, tex)
    model:setTranslation(x, y, z)
    model:setRotation(0, 0, yaw or 0)
    local entry = {
        model = model, pack = "__sign", name = texName, x = x, y = y, z = z,
        tint = opts.tint or WHITE, shader = "unlit", glow = opts.glow or 0.55,
        useFog = opts.useFog or false, alphaCut = opts.alphaCut or false,
        flicker = opts.flicker or 0, additive = opts.additive or false, sign = true,
    }
    self.models[#self.models + 1] = entry
    return entry
end

function World:addLight(x, y, z, opts)
    opts = opts or {}
    local l = {
        x = x, y = y, z = z, r = opts.r or 1.0, g = opts.g or 0.72, b = opts.b or 0.42,
        radius = opts.radius or 6, intensity = opts.intensity or 1.0,
        flicker = opts.flicker or 0, phase = opts.phase or math.random() * 6.28,
        kind = opts.kind or "halo",
    }
    self.lights[#self.lights + 1] = l
    return l
end

function World:addPickup(kind, x, y, z, opts)
    opts = opts or {}
    local p = { kind = kind, x = x, y = y, z = z, amount = opts.amount, taken = false, bob = opts.bob or 0, spin = opts.spin or 1.4, model = nil, entry = nil }
    self.pickups[#self.pickups + 1] = p
    return p
end

function World:addTrigger(x, y, z, radius, data)
    local t = data or {}
    t.x, t.y, t.z, t.radius = x, y, z, radius
    t.fired = false
    if t.once == nil then t.once = true end
    self.triggers[#self.triggers + 1] = t
    return t
end

function World:addProp(kind, x, y, z, opts)
    local Props = require("src.props")
    local prop = Props.spawn(self, kind, x, y, z, opts)
    return prop
end

function World:addSpawn(kind, x, y, z, opts)
    local s = opts or {}
    s.kind, s.x, s.y, s.z = kind, x, y, z
    self.spawns[#self.spawns + 1] = s
    return s
end

function World:setEnv(overrides)
    for k, v in pairs(overrides or {}) do self.env[k] = v end
end

-- Pickup visuals: small emissive procedural boxes built from vertex-coloured meshes.
local function pickupVerts(kind)
    local out = {}
    local function box(x1, y1, z1, x2, y2, z2, c) M.pushBox(out, { minx = x1, miny = y1, minz = z1, maxx = x2, maxy = y2, maxz = z2 }, { color = c, tile = 1 }) end
    if kind == "health" then
        box(-0.20, -0.20, -0.12, 0.20, 0.20, 0.12, { 0.82, 0.86, 0.84, 1 })
        box(-0.06, -0.17, -0.135, 0.06, 0.17, 0.135, { 0.15, 1.0, 0.45, 1 })
        box(-0.17, -0.06, -0.135, 0.17, 0.06, 0.135, { 0.15, 1.0, 0.45, 1 })
    elseif kind == "ammo" then
        box(-0.18, -0.14, -0.16, 0.18, 0.14, 0.16, { 0.30, 0.24, 0.16, 1 })
        for i = -1, 1 do
            box(-0.10, i * 0.085 - 0.022, -0.175, 0.10, i * 0.085 + 0.022, 0.175, { 1.0, 0.62, 0.18, 1 })
        end
    elseif kind == "clamp" then
        box(-0.16, -0.16, -0.16, 0.16, 0.16, 0.16, { 0.12, 0.52, 0.62, 1 })
        box(-0.21, -0.05, -0.05, 0.21, 0.05, 0.05, { 1.0, 0.58, 0.2, 1 })
        box(-0.05, -0.21, -0.05, 0.05, 0.21, 0.05, { 0.3, 0.95, 1.0, 1 })
    else
        box(-0.16, -0.16, -0.10, 0.16, 0.16, 0.10, { 0.8, 0.8, 0.8, 1 })
    end
    return out
end

function World:finalize()
    -- static batches
    for _, b in ipairs(self.batchList) do
        local img
        if b.tex then
            img = A.tex(b.tex, b.repeatTex)
            if not img then img = A.fallbackImage(0.4, 0.4, 0.42) end
        else
            img = A.fallbackImage(1, 1, 1)
        end
        if #b.verts > 0 then
            b.model = A.modelFromVerts(b.verts, img)
        end
        b.verts = nil
    end
    -- pickup models
    local white = A.fallbackImage(1, 1, 1)
    for _, p in ipairs(self.pickups) do
        if not p.entry then
            local m = A.modelFromVerts(pickupVerts(p.kind), white)
            p.entry = { model = m, shader = "unlit", glow = 0.9, tint = WHITE, x = p.x, y = p.y, z = p.z, flicker = 0, pickup = p }
            p.model = m
        end
    end
    return self
end

local function applyEntry(entry, Gfx, f)
    local t = entry.tint
    local tint = { t[1] * f, t[2] * f, t[3] * f, t[4] or 1 }
    if entry.shader == "unlit" then
        Gfx.drawUnlit(entry.model, { tint = tint, glow = (entry.glow or 0), useFog = entry.useFog, alphaCut = entry.alphaCut })
    else
        Gfx.drawLit(entry.model, { tint = tint, emissive = entry.emissive or 0 })
    end
end
World.applyEntry = applyEntry

function World:drawStatic()
    local time = self.time
    -- lit batches
    for _, b in ipairs(self.batchList) do
        if b.model and b.shader ~= "unlit" then
            Gfx.drawLit(b.model, { tint = b.tint, emissive = b.emissive })
        end
    end
    -- lit custom models
    for i = 1, #self.models do
        local e = self.models[i]
        if e.shader ~= "unlit" then
            local f = 1
            if (e.flicker or 0) > 0 then f = 1 - e.flicker * (0.5 + 0.5 * math.sin(time * 21 + i * 2.1)) end
            applyEntry(e, Gfx, f)
        end
    end
    -- unlit batches, signs, unlit models, pickups (depth-tested, not depth-writing)
    love.graphics.setDepthMode("lequal", false)
    for _, b in ipairs(self.batchList) do
        if b.model and b.shader == "unlit" then
            Gfx.drawUnlit(b.model, { tint = b.tint, glow = b.glow, useFog = b.useFog })
        end
    end
    for i = 1, #self.models do
        local e = self.models[i]
        if e.shader == "unlit" and not e.additive then
            local f = 1
            if (e.flicker or 0) > 0 then f = 1 - e.flicker * (0.5 + 0.5 * math.sin(time * 19 + i * 1.7)) end
            applyEntry(e, Gfx, f)
        end
    end
    for i = 1, #self.pickups do
        local p = self.pickups[i]
        if not p.taken and p.entry then
            local m = p.entry.model
            local bob = math.sin(time * 2.2 + i * 1.3) * 0.07
            m:setTranslation(p.x, p.y, p.z + 0.75 + bob)
            m:setRotation(0, 0, time * p.spin)
            Gfx.drawUnlit(m, { tint = { 1, 1, 1, 1 }, glow = 0.75, useFog = false })
        end
    end
    -- additive unlit models
    local hasAdd = false
    for i = 1, #self.models do if self.models[i].additive and self.models[i].shader == "unlit" then hasAdd = true break end end
    if hasAdd then
        love.graphics.setBlendMode("add")
        for i = 1, #self.models do
            local e = self.models[i]
            if e.shader == "unlit" and e.additive then applyEntry(e, Gfx, 1) end
        end
        love.graphics.setBlendMode("alpha")
    end
    love.graphics.setDepthMode("lequal", true)
    love.graphics.setColor(1, 1, 1, 1)
end

function World:update(dt, game)
    self.time = self.time + dt
    self.game = game
    for i = 1, #self.pickups do
        local p = self.pickups[i]
        p.bob = p.bob + dt
    end
    if self.module and self.module.update then
        self.module.update(self, game, dt)
    end
end

function World:event(id, data)
    self.flags[id] = true
    if self.module and self.module.onEvent then
        self.module.onEvent(self, self.game, id, data)
    end
end

function World:getFlag(id) return self.flags[id] end

function World:raycast(ox, oy, oz, dx, dy, dz, maxDist, opts)
    return self.physics:raycast(ox, oy, oz, dx, dy, dz, maxDist, opts)
end

function World:destroy()
    -- GPU resources are released by GC; drop references promptly.
    for _, b in ipairs(self.batchList) do
        if b.model and b.model.mesh and b.model.mesh.release then pcall(b.model.mesh.release, b.model.mesh) end
    end
    for _, e in ipairs(self.models) do
        if e.model and e.model.mesh and e.model.mesh.release and e.pack == "__sign" then pcall(e.model.mesh.release, e.model.mesh) end
    end
    for _, p in ipairs(self.pickups) do
        if p.model and p.model.mesh and p.model.mesh.release then pcall(p.model.mesh.release, p.model.mesh) end
    end
end

return World;
