-- Local player, remote players, block physics, pistol and ragdolls.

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
local USERNAME_WIDTH = 1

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

local function newPlayer(place, username)
    local spawn = place.spawn or { x = 0, y = 0, z = 0 }
    return {
        x = spawn.x,
        y = spawn.y,
        z = spawn.z,
        vy = 0,
        facing = place.spawnYaw or 0,
        grounded = true,
        walk = 0,
        moving = false,
        speed = WALK_SPEED,
        hp = Config.PLAYER_HP,
        dead = false,
        respawnAt = 0,
        emote = nil,
        emoteUntil = 0,
        emoteStarted = 0,
    }
end

function World.new(place, username)
    local world = setmetatable({
        place = place,
        username = username or "Player",
        player = newPlayer(place, username),
        camera = {
            yaw = place.spawnYaw or 0,
            lift = 0,
            distance = CAMERA_DISTANCE,
            recoil = 0,
        },
        time = 0,
        remotes = {},
        ragdolls = {},
        tracers = {},
        events = {},
        shotCooldown = 0,
        muzzleUntil = 0,
        muzzleX = 0, muzzleY = 0, muzzleZ = 0,
        inventory = { pistol = 1 },
        weapon = "pistol",
        score = 0,
        deaths = 0,
    }, World)
    world.camera.yaw = world.player.facing
    return world
end

function World:log(text, kind)
    self.events[#self.events + 1] = { text = text, kind = kind or "info" }
end

function World:setEmote(id)
    if id == nil then
        self.player.emote = nil
        self.player.emoteUntil = 0
        return
    end
    self.player.emote = id
    self.player.emoteStarted = self.time
    self.player.emoteUntil = self.time + Config.EMOTE_SECONDS
end

function World:activeEmote()
    if self.player.emote and self.time < self.player.emoteUntil then
        return self.player.emote
    end
    return nil
end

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
        y = self.player.y + 3.4 + self.camera.lift * 0.5 + self.camera.recoil * 6,
        z = self.player.z + forward.z * 4,
    }
    local dx, dy, dz = target.x - eye.x, target.y - eye.y, target.z - eye.z
    local length = math.sqrt(dx * dx + dy * dy + dz * dz)
    if length < 0.001 then
        return eye, { x = 0, y = 0, z = 1 }, { x = 1, y = 0, z = 0 }
    end
    local dir = { x = dx / length, y = dy / length, z = dz / length }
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

function World:muzzlePosition()
    local yaw = self.player.facing
    local fx, fz = math.sin(yaw), math.cos(yaw)
    local rx, rz = math.cos(yaw), -math.sin(yaw)
    return self.player.x + fx * 1.1 + rx * 1.2,
        self.player.y + 3.6,
        self.player.z + fz * 1.1 + rz * 1.2
end

function World:addTracer(x1, y1, z1, x2, y2, z2, owner)
    self.tracers[#self.tracers + 1] = {
        x1 = x1, y1 = y1, z1 = z1,
        x2 = x2, y2 = y2, z2 = z2,
        untilTime = self.time + Config.SHOT_TTL,
        owner = owner,
    }
end

function World:rayHit(ox, oy, oz, dx, dy, dz, maxDistance, ignoreId)
    local best, bestDistance = nil, maxDistance
    for id, remote in pairs(self.remotes) do
        if id ~= ignoreId and not remote.dead then
            local cx, cy, cz = remote.x, remote.y + 3, remote.z
            local ex, ey, ez = cx - ox, cy - oy, cz - oz
            local along = ex * dx + ey * dy + ez * dz
            if along > 0 and along < bestDistance then
                local px, py, pz = ox + dx * along, oy + dy * along, oz + dz * along
                local d2 = (px - cx) ^ 2 + (py - cy) ^ 2 + (pz - cz) ^ 2
                if d2 <= 2.6 * 2.6 then
                    best, bestDistance = id, along
                end
            end
        end
    end
    return best, bestDistance
end

-- Returns targetId or nil plus shot origin/direction for the network layer.
function World:shoot(ignoreId)
    if self.player.dead or self.shotCooldown > 0 then
        return nil
    end
    self.shotCooldown = 0.22
    local eye, dir = self:cameraBasis()
    local ox, oy, oz = self:muzzlePosition()
    local target, distance = self:rayHit(ox, oy, oz, dir.x, dir.y, dir.z,
        Config.PISTOL_RANGE, ignoreId)
    local ex, ey, ez
    if target then
        ex, ey, ez = ox + dir.x * distance, oy + dir.y * distance, oz + dir.z * distance
    else
        ex, ey, ez = ox + dir.x * Config.PISTOL_RANGE, oy + dir.y * Config.PISTOL_RANGE,
            oz + dir.z * Config.PISTOL_RANGE
    end
    self:addTracer(ox, oy, oz, ex, ey, ez, 0)
    self.muzzleUntil = self.time + 0.06
    self.muzzleX, self.muzzleY, self.muzzleZ = ox, oy, oz
    self.camera.recoil = math.min(0.4, self.camera.recoil + 0.09)
    self.player.walk = self.player.walk + 0.6
    return target, ox, oy, oz, dir.x, dir.y, dir.z
end

local RAGDOLL_COLORS = {
    Config.COLORS.skin, Config.COLORS.shirt, Config.COLORS.pants,
    Config.COLORS.skin, Config.COLORS.pants, Config.COLORS.skin,
}

function World:spawnRagdoll(x, y, z, facing)
    local parts = {}
    local offsets = {
        { 0, 4.9, 0, 1.4, 1.4, 1.4 },
        { 0, 3.1, 0, 2.1, 2, 1.1 },
        { 0, 1.1, 0, 1, 2, 1 },
        { 0.6, 1.1, 0, 1, 2, 1 },
        { -1.6, 3.1, 0, 1, 2, 1 },
        { 1.6, 3.1, 0, 1, 2, 1 },
    }
    local fx, fz = math.sin(facing or 0), math.cos(facing or 0)
    for index, spec in ipairs(offsets) do
        local side = (index % 2 == 0) and 1 or -1
        parts[index] = {
            x = x + spec[1] * fx + side * 0.4,
            y = y + spec[2],
            z = z + spec[1] * fz,
            vx = fx * (4 + index * 0.6) + side * (1.2 + index * 0.2),
            vy = 6 + index * 0.8,
            vz = fz * (4 + index * 0.6) + side * 0.7,
            sx = spec[4], sy = spec[5], sz = spec[6],
            color = RAGDOLL_COLORS[index],
            spin = (index % 2 == 0) and 1 or -1,
        }
    end
    self.ragdolls[#self.ragdolls + 1] = { parts = parts, ttl = 3.2, age = 0 }
end

function World:respawnLocal()
    local spawn = self.place.spawn or { x = 0, y = 0, z = 0 }
    self.player.x, self.player.y, self.player.z = spawn.x, spawn.y, spawn.z
    self.player.vy = 0
    self.player.hp = Config.PLAYER_HP
    self.player.dead = false
    self.player.respawnAt = 0
    self.player.facing = self.place.spawnYaw or 0
    self.camera.yaw = self.player.facing
end

function World:localDied(killer)
    if self.player.dead then
        return
    end
    self.player.dead = true
    self.player.hp = 0
    self.player.respawnAt = self.time + Config.RESPAWN_SECONDS
    self:spawnRagdoll(self.player.x, self.player.y, self.player.z, self.player.facing)
    self.deaths = self.deaths + 1
    self:log(self.username .. " умер от " .. tostring(killer or "PROP"), "action")
end

function World:damageRemote(id, damage, killer, killerId)
    local remote = self.remotes[id]
    if not remote or remote.dead then
        return false, remote and remote.hp or 0
    end
    remote.hp = math.max(0, remote.hp - damage)
    if remote.hp <= 0 then
        self:remoteDied(id, killer or ("# " .. tostring(killerId)))
        return true, 0
    end
    return false, remote.hp
end

function World:remoteDied(id, killer)
    local remote = self.remotes[id]
    if not remote or remote.dead then
        return
    end
    remote.dead = true
    remote.hp = 0
    remote.respawnAt = self.time + Config.RESPAWN_SECONDS
    self:spawnRagdoll(remote.x, remote.y, remote.z, remote.yaw)
    self:log(remote.name .. " убит: " .. tostring(killer or "PROP"), "action")
end

function World:spawnPointFor(id)
    local spawn = self.place.spawn or { x = 0, y = 0, z = 0 }
    if id and id > 0 then
        local angle = (id % 8) * (math.pi / 4)
        return spawn.x + math.cos(angle) * 9, spawn.y, spawn.z + math.sin(angle) * 9
    end
    return spawn.x, spawn.y, spawn.z
end

function World:placeLocal(id)
    local x, y, z = self:spawnPointFor(id)
    self.player.x, self.player.y, self.player.z = x, y, z
    self.player.vy = 0
end

function World:playerNames()
    local names = { self.username }
    for _, remote in pairs(self.remotes) do
        names[#names + 1] = remote.name
    end
    table.sort(names)
    return names
end

function World:addRemote(id, name)
    if self.remotes[id] then
        self.remotes[id].name = name
        return
    end
    local spawnX, spawnY, spawnZ = self:spawnPointFor(id)
    self.remotes[id] = {
        id = id,
        name = name,
        x = spawnX, y = spawnY, z = spawnZ,
        tx = spawnX, ty = spawnY, tz = spawnZ,
        yaw = 0, tyaw = 0,
        hp = Config.PLAYER_HP,
        dead = false,
        emote = nil,
        emoteUntil = 0,
        walk = 0,
    }
end

function World:removeRemote(id)
    self.remotes[id] = nil
end

function World:remoteName(id)
    local remote = self.remotes[id]
    return remote and remote.name or nil
end

function World:applyRemoteState(id, x, y, z, yaw, hp, dead, emote)
    local remote = self.remotes[id]
    if not remote then
        return
    end
    remote.tx, remote.ty, remote.tz = tonumber(x) or remote.tx, tonumber(y) or remote.ty,
        tonumber(z) or remote.tz
    remote.tyaw = tonumber(yaw) or remote.tyaw
    remote.hp = tonumber(hp) or remote.hp
    local isDead = dead == "1" or dead == 1 or dead == true
    if isDead and not remote.dead then
        remote.dead = true
        self:spawnRagdoll(remote.x, remote.y, remote.z, remote.yaw)
    elseif not isDead and remote.dead then
        remote.dead = false
        remote.hp = Config.PLAYER_HP
        remote.x, remote.y, remote.z = remote.tx, remote.ty, remote.tz
    end
    local emoteId = (emote and emote ~= "") and emote or nil
    if emoteId and emoteId ~= remote.emote then
        remote.emote = emoteId
        remote.emoteUntil = self.time + Config.EMOTE_SECONDS
    end
end

function World:setRemoteHp(id, hp)
    local remote = self.remotes[id]
    if remote then
        remote.hp = tonumber(hp) or remote.hp
        if remote.hp <= 0 and not remote.dead then
            remote.dead = true
            self:spawnRagdoll(remote.x, remote.y, remote.z, remote.yaw)
        end
    end
end

function World:setRemoteEmote(id, emote)
    local remote = self.remotes[id]
    if remote then
        remote.emote = (emote ~= "" and emote) or nil
        remote.emoteUntil = self.time + Config.EMOTE_SECONDS
    end
end

function World:addTracerFor(id, ox, oy, oz, dx, dy, dz)
    local length = math.sqrt(dx * dx + dy * dy + dz * dz)
    if length < 0.001 then
        return
    end
    local ex, ey, ez = ox + dx / length * Config.PISTOL_RANGE,
        oy + dy / length * Config.PISTOL_RANGE,
        oz + dz / length * Config.PISTOL_RANGE
    self:addTracer(ox, oy, oz, ex, ey, ez, id)
    local remote = self.remotes[id]
    if remote then
        remote.yaw = math.atan(dx, dz)
        remote.walk = remote.walk + 0.6
        self.muzzleUntil = self.time + 0.06
        self.muzzleX, self.muzzleY, self.muzzleZ = ox, oy, oz
    end
end

function World:snapshotPlayers()
    local list = {}
    list[#list + 1] = {
        id = 0,
        name = self.username,
        x = self.player.x, y = self.player.y, z = self.player.z,
        facing = self.player.facing,
        hp = self.player.hp,
        dead = self.player.dead,
        emote = self.player.emote,
    }
    for id, remote in pairs(self.remotes) do
        list[#list + 1] = {
            id = id,
            name = remote.name,
            x = remote.x, y = remote.y, z = remote.z,
            facing = remote.yaw,
            hp = remote.hp,
            dead = remote.dead,
            emote = remote.emote,
        }
    end
    return list
end

local function updateRagdolls(self, dt)
    local index = 1
    while index <= #self.ragdolls do
        local ragdoll = self.ragdolls[index]
        ragdoll.age = ragdoll.age + dt
        local alive = ragdoll.age < ragdoll.ttl
        for _, part in ipairs(ragdoll.parts) do
            part.vy = part.vy - GRAVITY * dt
            part.x = part.x + part.vx * dt
            part.y = part.y + part.vy * dt
            part.z = part.z + part.vz * dt
            local half = part.sy * 0.5
            if part.y - half < 0 then
                part.y = half
                part.vy = -part.vy * 0.35
                part.vx = part.vx * 0.7
                part.vz = part.vz * 0.7
                if math.abs(part.vy) < 1.5 then
                    part.vy = 0
                    part.vx = 0
                    part.vz = 0
                end
            end
        end
        if not alive then
            table.remove(self.ragdolls, index)
        else
            index = index + 1
        end
    end
end

function World:update(dt, keys)
    if dt > 0.1 then
        dt = 0.1
    end
    if dt < 0 then
        dt = 0
    end
    self.time = self.time + dt
    self.shotCooldown = math.max(0, self.shotCooldown - dt)

    local turn = 0
    if keys["left"] then turn = turn + 1 end
    if keys["right"] then turn = turn - 1 end
    self.camera.yaw = self.camera.yaw + turn * TURN_SPEED * dt
    self.camera.lift = Util.clamp(self.camera.lift, -1.2, 2.4)
    self.camera.recoil = math.max(0, self.camera.recoil - dt * 0.9)

    local player = self.player

    if not player.dead then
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
            self:localDied("PROP")
        end
        if player.emote and self.time >= player.emoteUntil then
            player.emote = nil
        end
    elseif self.time >= player.respawnAt then
        self:respawnLocal()
    end

    for _, remote in pairs(self.remotes) do
        local blend = math.min(1, dt * 12)
        remote.x = Util.lerp(remote.x, remote.tx, blend)
        remote.y = Util.lerp(remote.y, remote.ty, blend)
        remote.z = Util.lerp(remote.z, remote.tz, blend)
        local difference = (remote.tyaw - remote.yaw + math.pi) % (math.pi * 2) - math.pi
        remote.yaw = remote.yaw + difference * blend
        if math.abs(remote.tx - remote.x) + math.abs(remote.tz - remote.z) > 0.05 then
            remote.walk = remote.walk + dt * 14
        end
        if remote.emote and self.time >= remote.emoteUntil then
            remote.emote = nil
        end
        if remote.dead and remote.respawnAt and self.time >= remote.respawnAt then
            remote.dead = false
            remote.hp = Config.PLAYER_HP
            remote.respawnAt = nil
        end
    end

    updateRagdolls(self, dt)

    local trace = 1
    while trace <= #self.tracers do
        if self.time >= self.tracers[trace].untilTime then
            table.remove(self.tracers, trace)
        else
            trace = trace + 1
        end
    end
end

function World:rotateCamera(deltaX)
    self.camera.yaw = self.camera.yaw - deltaX * 0.006
end

function World:zoom(deltaY)
    self.camera.distance = Util.clamp(self.camera.distance + deltaY * 0.02, 6, 22)
end

return World
