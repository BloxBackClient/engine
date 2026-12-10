-- Local player, camera and lightweight physics for the simple block world.

local Config = require("engine.config")
local Util = require("engine.util")

local World = {}
World.__index = World

local GRAVITY = 196.2
local JUMP_SPEED = 48
local WALK_SPEED = 16.5
local RUN_SPEED = 26
local PLAYER_RADIUS = 1.55
local STEP_HEIGHT = 1.15
local EYE_HEIGHT = 4.6
local CAMERA_DISTANCE = 13
local TURN_SPEED = 2.4

local function groundHeight(parts, x, z, feetY)
    local best = 0
    for _, part in ipairs(parts) do
        if part.solid then
            local top = part.y + part.sy * 0.5
            if math.abs(x - part.x) <= part.sx * 0.5
                and math.abs(z - part.z) <= part.sz * 0.5
                and top <= feetY + STEP_HEIGHT
                and top > best then
                best = top
            end
        end
    end
    return best
end

local function blocked(parts, x, z, feetY)
    for _, part in ipairs(parts) do
        if part.solid then
            local top = part.y + part.sy * 0.5
            local bottom = part.y - part.sy * 0.5
            local overlapsHeight = feetY + 5.0 > bottom and feetY < top - 0.01
            if overlapsHeight and top > feetY + STEP_HEIGHT then
                local halfX = part.sx * 0.5 + PLAYER_RADIUS
                local halfZ = part.sz * 0.5 + PLAYER_RADIUS
                if math.abs(x - part.x) < halfX and math.abs(z - part.z) < halfZ then
                    return true
                end
            end
        end
    end
    return false
end

function World.new(place, username)
    local spawn = place.spawn or { x = 0, y = 0, z = 0 }
    local world = setmetatable({
        place = place,
        username = username or "Player",
        player = {
            x = spawn.x,
            y = spawn.y,
            z = spawn.z,
            vy = 0,
            facing = place.spawnYaw or 0,
            grounded = true,
            walk = 0,
            moving = false,
            speed = 0,
        },
        camera = {
            yaw = place.spawnYaw or 0,
            lift = 0,
            distance = CAMERA_DISTANCE,
        },
        time = 0,
        emote = nil,
        emoteUntil = 0,
        emoteStarted = 0,
    }, World)
    world.camera.yaw = world.player.facing
    return world
end

function World:setEmote(id)
    if id == nil then
        self.emote = nil
        self.emoteUntil = 0
        return
    end
    self.emote = id
    self.emoteStarted = self.time
    self.emoteUntil = self.time + Config.EMOTE_SECONDS
end

function World:activeEmote()
    if self.emote and self.time < self.emoteUntil then
        return self.emote
    end
    return nil
end

-- Returns the eye position, forward vector and right vector of the camera.
function World:cameraBasis()
    local yaw = self.camera.yaw
    local forward = { x = math.sin(yaw), y = 0, z = math.cos(yaw) }
    local eye = {
        x = self.player.x - forward.x * self.camera.distance,
        y = self.player.y + EYE_HEIGHT + self.camera.lift,
        z = self.player.z - forward.z * self.camera.distance,
    }
    local target = {
        x = self.player.x + forward.x * 4,
        y = self.player.y + 3.4 + self.camera.lift * 0.5,
        z = self.player.z + forward.z * 4,
    }
    local dx, dy, dz = target.x - eye.x, target.y - eye.y, target.z - eye.z
    local length = math.sqrt(dx * dx + dy * dy + dz * dz)
    if length < 0.001 then
        return eye, { x = 0, y = 0, z = 1 }, { x = 1, y = 0, z = 0 }
    end
    local dir = { x = dx / length, y = dy / length, z = dz / length }
    -- right = dir x worldUp
    local right = { x = -dir.z, y = 0, z = dir.x }
    local rightLength = math.sqrt(right.x * right.x + right.z * right.z)
    if rightLength < 0.001 then
        right = { x = 1, y = 0, z = 0 }
    else
        right.x = right.x / rightLength
        right.z = right.z / rightLength
    end
    local up = {
        x = right.y * dir.z - right.z * dir.y,
        y = right.z * dir.x - right.x * dir.z,
        z = right.x * dir.y - right.y * dir.x,
    }
    return eye, dir, right, up
end

function World:update(dt, keys)
    if dt > 0.1 then
        dt = 0.1
    end
    if dt < 0 then
        dt = 0
    end
    self.time = self.time + dt

    local turn = 0
    if keys["left"] then turn = turn + 1 end
    if keys["right"] then turn = turn - 1 end
    self.camera.yaw = self.camera.yaw + turn * TURN_SPEED * dt
    self.camera.lift = Util.clamp(self.camera.lift, -1.2, 2.4)

    local forwardInput = 0
    local strafeInput = 0
    if keys["w"] then forwardInput = forwardInput + 1 end
    if keys["s"] then forwardInput = forwardInput - 1 end
    if keys["a"] then strafeInput = strafeInput - 1 end
    if keys["d"] then strafeInput = strafeInput + 1 end

    local moving = forwardInput ~= 0 or strafeInput ~= 0
    local speed = keys["shift"] and RUN_SPEED or WALK_SPEED

    if moving then
        local yaw = self.camera.yaw
        local fx, fz = math.sin(yaw), math.cos(yaw)
        local rx, rz = math.cos(yaw), -math.sin(yaw)
        local dx = fx * forwardInput + rx * strafeInput
        local dz = fz * forwardInput + rz * strafeInput
        local length = math.sqrt(dx * dx + dz * dz)
        if length > 0.001 then
            dx, dz = dx / length, dz / length
            local step = speed * dt
            local player = self.player
            local nx = player.x + dx * step
            local nz = player.z + dz * step
            if not blocked(self.place.parts, nx, player.z, player.y) then
                player.x = nx
            end
            if not blocked(self.place.parts, player.x, nz, player.y) then
                player.z = nz
            end
            player.facing = math.atan(dx, dz)
            player.walk = player.walk + dt * speed * 0.9
        end
    end

    local player = self.player
    player.moving = moving
    player.speed = speed

    player.vy = player.vy - GRAVITY * dt
    player.y = player.y + player.vy * dt

    local support = groundHeight(self.place.parts, player.x, player.z, player.y)
    if player.vy <= 0 and player.y <= support then
        player.y = support
        player.vy = 0
        player.grounded = true
    else
        player.grounded = false
    end

    if keys["space"] and player.grounded then
        player.vy = JUMP_SPEED
        player.grounded = false
    end

    if player.y < -60 then
        player.x = self.place.spawn.x
        player.y = self.place.spawn.y
        player.z = self.place.spawn.z
        player.vy = 0
    end

    if self.emote and self.time >= self.emoteUntil then
        self.emote = nil
    end
end

function World:rotateCamera(deltaX)
    self.camera.yaw = self.camera.yaw - deltaX * 0.006
end

function World:zoom(deltaY)
    self.camera.distance = Util.clamp(self.camera.distance + deltaY * 0.02, 7, 22)
end

return World