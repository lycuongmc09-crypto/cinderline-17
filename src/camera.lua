-- Cinderline 17 first-person camera rig. Pure math; g3d camera is updated in :apply().
local U = require("src.util")
local Camera = {}
Camera.__index = Camera

function Camera.new(x, y, z, yaw, pitch)
    return setmetatable({
        x = x or 0, y = y or 0, z = z or 1.7,
        yaw = yaw or 0, pitch = pitch or 0,
        fov = 72, baseFov = 72, zoom = 1,
        near = 0.05, far = 260, aspect = 16 / 9,
        time = 0,
        shake = 0, shakeTime = 0,
        recoilYaw = 0, recoilPitch = 0,
        bobPhase = 0, bobAmp = 0,
        roll = 0,
        appliedYaw = yaw or 0, appliedPitch = pitch or 0, appliedFov = 72,
    }, Camera)
end

function Camera:setPose(x, y, z, yaw, pitch)
    self.x, self.y, self.z = x, y, z
    if yaw then self.yaw = yaw end
    if pitch then self.pitch = pitch end
end

function Camera:addShake(amount)
    self.shake = math.max(self.shake, amount)
    self.shakeTime = 0
end

function Camera:kick(pitch, yaw)
    self.recoilPitch = self.recoilPitch + (pitch or 0)
    self.recoilYaw = self.recoilYaw + (yaw or 0)
end

function Camera:update(dt)
    self.time = self.time + dt
    self.shake = U.approach(self.shake, 0, dt * math.max(1.2, self.shake * 4.5) + 0.8)
    if self.shake < 0.001 then self.shake = 0 end
    self.recoilPitch = U.approach(self.recoilPitch, 0, dt * 1.8)
    self.recoilYaw = U.approach(self.recoilYaw, 0, dt * 1.8)
    -- bob amplitude is driven by the player, decay naturally
    self.bobAmp = U.approach(self.bobAmp, 0, dt * 2.5)
end

function Camera:aimYaw() return self.yaw + self.recoilYaw end
function Camera:aimPitch() return U.clamp(self.pitch + self.recoilPitch, -1.45, 1.45) end

function Camera:forward()
    return U.forwardFromAngles(self:aimYaw(), self:aimPitch())
end

function Camera:right() return U.rightFromYaw(self:aimYaw()) end
function Camera:up() return U.upFromAngles(self:aimYaw(), self:aimPitch()) end

-- Render-space basis (including shake).
function Camera:appliedForward()
    return U.forwardFromAngles(self.appliedYaw, self.appliedPitch)
end
function Camera:appliedRight() return U.rightFromYaw(self.appliedYaw) end
function Camera:appliedUp() return U.upFromAngles(self.appliedYaw, self.appliedPitch) end

function Camera:apply(dt, g3d, override)
    local t = self.time
    local s = self.shake
    local sy = 0
    local sp = 0
    if s > 0 then
        sy = (math.sin(t * 37.1) + math.sin(t * 61.7) * 0.5) * s * 0.018
        sp = (math.cos(t * 43.3) + math.sin(t * 71.9) * 0.4) * s * 0.014
    end
    override = override or {}
    local yaw = override.yaw or (self:aimYaw() + sy)
    local pitch = override.pitch or (self:aimPitch() + sp)
    local eyeZ = (override.z or self.z)
    if not override.yaw then
        local bob = math.sin(self.bobPhase) * self.bobAmp
        local bob2 = math.cos(self.bobPhase * 2) * self.bobAmp * 0.35
        eyeZ = eyeZ + bob * 0.045 - 0.01
        yaw = yaw + bob2 * 0.003
    end
    self.appliedYaw, self.appliedPitch = yaw, pitch
    local fov = override.fov or (self.fov * self.zoom)
    self.appliedFov = fov
    if g3d then
        g3d.camera.fov = math.rad(fov)
        g3d.camera.aspectRatio = self.aspect
        g3d.camera.nearClip = self.near
        g3d.camera.farClip = self.far
        g3d.camera:updateProjectionMatrix()
        g3d.camera.lookInDirection(self.x, self.y, eyeZ, yaw, pitch)
    end
    return yaw, pitch, eyeZ
end

-- Project a world point to pixel coordinates in a w x h viewport. Returns sx, sy, depth or nil if behind near plane.
function Camera:project(wx, wy, wz, w, h)
    local rx = self.x - wx
    local ry = self.y - wy
    local rz = self.z - wz
    local fx, fy, fz = self:appliedForward()
    local rrx, rry = self:appliedRight()
    local ux, uy, uz = self:appliedUp()
    -- vector from camera to point
    local dx, dy, dz = wx - self.x, wy - self.y, wz - self.z
    local cz = dx * fx + dy * fy + dz * fz
    if cz <= 0.05 then return nil end
    local cx = dx * rrx + dy * rry
    local cy = dx * ux + dy * uy + dz * uz
    local tanHalf = math.tan(math.rad(self.appliedFov) * 0.5)
    local aspect = w / h
    local nx = cx / (cz * tanHalf * aspect)
    local ny = cy / (cz * tanHalf)
    return (nx * 0.5 + 0.5) * w, (0.5 - ny * 0.5) * h, cz
end

function Camera:dirToAngles(dx, dy, dz)
    local yaw = math.atan2(dy, dx)
    local pitch = math.atan2(dz, math.sqrt(dx * dx + dy * dy))
    return yaw, pitch
end

return Camera;
