-- Local network session (Radmin / LAN). The transport lives in the client;
-- this module owns the message protocol and the shared player state.

local Config = require("engine.config")

local Net = {}
Net.__index = Net

local function encode(text)
    local value = tostring(text or "")
    value = value:gsub("%%", "%%25")
    value = value:gsub("|", "%%7C")
    value = value:gsub("\n", "%%0A")
    return value
end

local function decode(text)
    return (tostring(text or ""):gsub("%%(%x%x)", function(hex)
        return string.char(tonumber(hex, 16))
    end))
end

local function split(line)
    local fields = {}
    for field in (line .. "|"):gmatch("(.-)|") do
        fields[#fields + 1] = field
    end
    return fields
end

function Net.new(engine, mode)
    return setmetatable({
        engine = engine,
        mode = mode or "offline", -- offline | host | client
        myId = mode == "host" and 0 or -1,
        peers = {},               -- host: id -> name
        stateClock = 0,
        queue = {},
    }, Net)
end

function Net:isOnline()
    return self.mode == "host" or self.mode == "client"
end

function Net:isHost()
    return self.mode == "host"
end

local function playerLine(id, player, dead, hp)
    return string.format("p|%d|%.2f|%.2f|%.2f|%.3f|%d|%d|%s", id, player.x, player.y,
        player.z, player.facing, hp or 100, dead and 1 or 0, player.emote or "")
end

function Net:peerJoined(id, name)
    if self.mode ~= "host" then
        return
    end
    self.peers[id] = name
    self.engine.world:addRemote(id, name)
    self.engine:addSystem(name .. " joined the server")
    self.engine:consoleLog("Игрок " .. name .. " подключился (id " .. id .. ")", "action")

    local world = self.engine.world
    for _, player in ipairs(world:snapshotPlayers()) do
        self.engine:sendToPeer(id, string.format("join|%d|%s", player.id, encode(player.name)))
        self.engine:sendToPeer(id, playerLine(player.id, player, player.dead, player.hp))
    end
    for otherId, otherName in pairs(self.peers) do
        if otherId ~= id then
            self.engine:sendToPeer(otherId, string.format("join|%d|%s", id, encode(name)))
        end
    end
end

function Net:peerLeft(id)
    if self.mode ~= "host" then
        return
    end
    local name = self.peers[id] or ("# " .. id)
    self.peers[id] = nil
    self.engine.world:removeRemote(id)
    self.engine:addSystem(name .. " left the server")
    self.engine:consoleLog("Игрок " .. name .. " отключился", "info")
    self.engine:broadcastExcept(id, "left|" .. id)
end

function Net:sendState()
    if not self:isOnline() or self.myId < 0 then
        return
    end
    local world = self.engine.world
    local line = playerLine(self.myId, world.player, world.player.dead, world.player.hp)
    if self.mode == "client" then
        self.engine:netSend(line)
    else
        self.engine:netBroadcast(line)
    end
end

function Net:update(dt)
    if not self:isOnline() or not self.engine.world then
        return
    end
    self.stateClock = self.stateClock + dt
    if self.stateClock >= 0.1 then
        self.stateClock = 0
        self:sendState()
    end
end

function Net:hostMessage(id, line)
    local fields = split(line)
    local kind = fields[1]
    local world = self.engine.world

    if kind == "p" then
        world:applyRemoteState(id, fields[2], fields[3], fields[4], fields[5], fields[6],
            fields[7], fields[8])
        self.engine:broadcastExcept(id, string.format("p|%d|%s|%s|%s|%s|%s|%s|%s", id,
            fields[2], fields[3], fields[4], fields[5], fields[6], fields[7], fields[8]))
    elseif kind == "c" then
        local text = decode(fields[2] or "")
        local name = self.peers[id] or ("# " .. id)
        self.engine:chatFrom(name, text, id)
        self.engine:broadcastExcept(id, string.format("c|%d|%s|%s", id, encode(name), encode(text)))
    elseif kind == "e" then
        local emote = fields[2] or ""
        world:setRemoteEmote(id, emote)
        self.engine:broadcastExcept(id, string.format("e|%d|%s", id, emote))
        self.engine:consoleLog((self.peers[id] or id) .. " использовал эмоцию " .. emote, "action")
    elseif kind == "shot" then
        world:addTracerFor(id, tonumber(fields[2]) or 0, tonumber(fields[3]) or 0,
            tonumber(fields[4]) or 0, tonumber(fields[5]) or 0, tonumber(fields[6]) or 0,
            tonumber(fields[7]) or 0)
        self.engine:broadcastExcept(id, string.format("shot|%d|%s|%s|%s|%s|%s|%s", id,
            fields[2], fields[3], fields[4], fields[5], fields[6], fields[7]))
    elseif kind == "hit" then
        local target = tonumber(fields[2]) or -1
        local damage = tonumber(fields[3]) or Config.PISTOL_DAMAGE
        local killer = self.peers[id] or ("# " .. id)
        if target == 0 then
            local player = world.player
            player.hp = math.max(0, player.hp - damage)
            self.engine:broadcastExcept(-1, string.format("hp|0|%d", player.hp))
            if player.hp <= 0 then
                world:localDied(killer)
                self.engine:broadcastExcept(-1, string.format("d|0|%s", encode(killer)))
            end
        else
            local dead, hp = world:damageRemote(target, damage, killer, id)
            self.engine:broadcastExcept(-1, string.format("hp|%d|%d", target, hp))
            if dead then
                world.score = world.score + 1
                self.engine:broadcastExcept(-1, string.format("d|%d|%s", target, encode(killer)))
            end
        end
    end
end

function Net:clientMessage(line)
    local fields = split(line)
    local kind = fields[1]
    local world = self.engine.world

    if kind == "welcome" then
        self.myId = tonumber(fields[2]) or 1
        world:placeLocal(self.myId)
        self.engine:consoleLog("Подключено к серверу (id " .. self.myId .. ")", "action")
    elseif kind == "join" then
        local id = tonumber(fields[2]) or -1
        if id ~= self.myId then
            local name = decode(fields[3] or ("Player " .. id))
            world:addRemote(id, name)
            self.engine:consoleLog(name .. " на сервере", "info")
        end
    elseif kind == "left" then
        local id = tonumber(fields[2]) or -1
        if id ~= self.myId then
            world:removeRemote(id)
        end
    elseif kind == "p" then
        local id = tonumber(fields[2]) or -1
        if id ~= self.myId then
            world:applyRemoteState(id, fields[3], fields[4], fields[5], fields[6], fields[7],
                fields[8], fields[9])
        end
    elseif kind == "c" then
        self.engine:chatFrom(decode(fields[3] or "?"), decode(fields[4] or ""),
            tonumber(fields[2]) or -1)
    elseif kind == "e" then
        local emoteId = tonumber(fields[2]) or -1
        if emoteId ~= self.myId then
            world:setRemoteEmote(emoteId, fields[3] or "")
        end
    elseif kind == "shot" then
        local id = tonumber(fields[2]) or -1
        world:addTracerFor(id, tonumber(fields[3]) or 0, tonumber(fields[4]) or 0,
            tonumber(fields[5]) or 0, tonumber(fields[6]) or 0, tonumber(fields[7]) or 0,
            tonumber(fields[8]) or 0)
    elseif kind == "hp" then
        local id = tonumber(fields[2]) or -1
        local hp = tonumber(fields[3]) or 0
        if id == self.myId then
            world.player.hp = hp
            if hp <= 0 and not world.player.dead then
                world:localDied("PROP")
            end
        else
            world:setRemoteHp(id, hp)
        end
    elseif kind == "d" then
        local id = tonumber(fields[2]) or -1
        local killer = decode(fields[3] or "PROP")
        if killer == self.engine.username then
            world.score = world.score + 1
        end
        world:remoteDied(id, killer)
        if id == self.myId then
            world:localDied(killer)
        end
    elseif kind == "kicked" then
        self.engine:showError(fields[2] or "kick", decode(fields[3] or ""))
    end
end

function Net:sendChat(text)
    if not self:isOnline() then
        return false
    end
    if self.mode == "client" then
        self.engine:netSend("c|" .. encode(text))
    else
        self.engine:broadcastExcept(-1, string.format("c|0|%s|%s", encode(self.engine.username),
            encode(text)))
    end
    return true
end

function Net:sendEmote(emote)
    if not self:isOnline() then
        return
    end
    if self.mode == "client" then
        self.engine:netSend("e|" .. encode(emote))
    else
        self.engine:broadcastExcept(-1, "e|0|" .. encode(emote))
    end
end

function Net:sendShot(ox, oy, oz, dx, dy, dz)
    if not self:isOnline() then
        return
    end
    if self.mode == "client" then
        self.engine:netSend(string.format("shot|%.2f|%.2f|%.2f|%.3f|%.3f|%.3f",
            ox, oy, oz, dx, dy, dz))
    else
        self.engine:broadcastExcept(-1, string.format("shot|0|%.2f|%.2f|%.2f|%.3f|%.3f|%.3f",
            ox, oy, oz, dx, dy, dz))
    end
end

function Net:sendHit(target, damage)
    if not self:isOnline() then
        return
    end
    if self.mode == "client" then
        self.engine:netSend(string.format("hit|%d|%d", target, damage))
    else
        local dead, hp = self.engine.world:damageRemote(target, damage, self.engine.username, 0)
        self.engine:broadcastExcept(-1, string.format("hp|%d|%d", target, hp))
        if dead then
            self.engine:broadcastExcept(-1, string.format("d|%d|%s", target,
                encode(self.engine.username)))
        end
    end
end

function Net:nameOf(id)
    if id == self.myId then
        return self.engine.username
    end
    return self.peers[id] or (self.engine.world and self.engine.world.remoteName(id)) or ("# " .. tostring(id))
end

function Net:peerIdByName(name)
    local needle = tostring(name or ""):lower()
    if self.mode ~= "host" then
        return nil
    end
    for id, peerName in pairs(self.peers) do
        if peerName:lower() == needle then
            return id
        end
    end
    return nil
end

function Net:kickByName(name, reason, code, minutes)
    if self.mode ~= "host" then
        return false, "Kick доступен только владельцу сервера"
    end
    local id = self:peerIdByName(name)
    if not id then
        return false, "Игрок не найден: " .. tostring(name)
    end
    local peerName = self.peers[id] or name
    local finalCode = code or "KICK"
    if finalCode == "BAN" then
        self.engine:netBan(id, finalCode, reason or "Banned by host", minutes or 60)
        self.engine:consoleLog("BAN " .. peerName .. ": " .. (reason or ""), "error")
    else
        self.engine:netKick(id, finalCode, reason or "Kicked by host")
        self.engine:consoleLog("KICK " .. peerName .. ": " .. (reason or ""), "warn")
    end
    return true
end

return Net
