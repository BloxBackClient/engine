-- BloxBack Engine 1.0.0
-- Arena core: place loading, local and remote players, pistol, ragdolls,
-- 2017-style HUD, chat, emotes, developer console and local network play.

local Config = require("engine.config")
local Place = require("engine.place")
local World = require("engine.world")
local Scene = require("engine.scene")
local HUD = require("engine.hud")
local Console = require("engine.console")
local Net = require("engine.net")
local Util = require("engine.util")

local Engine = {}
Engine.VERSION = Config.VERSION
Engine.API = Config.API
Engine.__index = Engine

local function newUi()
    return {
        chatOpen = false,
        chatText = "",
        settingsOpen = false,
        emotionsOpen = false,
        showChat = true,
        showPlayers = true,
        hover = nil,
        cursor = "arrow",
        toast = nil,
        toastUntil = 0,
        hitUntil = 0,
    }
end

function Engine.new(host, options)
    assert(type(host) == "table", "Engine.new expects a host table")
    local self = setmetatable({
        host = host,
        options = options or {},
        state = "idle",
        w = 1280,
        h = 720,
        time = 0,
        startedAt = 0,
        joinedAt = 0,
        ui = newUi(),
        chat = {},
        keys = {},
        mouse = { x = 0, y = 0, down = false },
        dragging = false,
        dragX = 0,
        sensitivity = 1.0,
        clientVersion = (options and options.clientVersion) or "1.0.3",
        username = (options and options.username) or "Player",
        place = nil,
        world = nil,
        placeId = nil,
        loadElapsed = 0,
        loadProgress = 0,
        errorMessage = nil,
        errorSpec = nil,
        errorId = nil,
        pending = {},
        fps = 60,
        showFps = false,
        score = 0,
    }, Engine)
    self.console = Console.new(self)
    self:loadPreferences()
    return self
end

function Engine:loadPreferences()
    local host = self.host
    if host.setting_get then
        local chatValue = host.setting_get("engine.showChat", "1")
        local playersValue = host.setting_get("engine.showPlayers", "1")
        local sensValue = tonumber(host.setting_get("engine.sensitivity", "1.0"))
        local consoleValue = host.setting_get("engine.devconsole", "0")
        self.ui.showChat = chatValue ~= "0"
        self.ui.showPlayers = playersValue ~= "0"
        self.console.enabled = consoleValue == "1"
        if sensValue then
            self.sensitivity = Util.clamp(sensValue, 0.4, 2.0)
        end
    end
end

function Engine:savePreference(key, value)
    if self.host.setting_set then
        self.host.setting_set(key, tostring(value))
    end
end

function Engine:addMessage(message)
    self.chat[#self.chat + 1] = message
    while #self.chat > Config.CHAT_LIMIT do
        table.remove(self.chat, 1)
    end
end

function Engine:addSystem(text)
    self:addMessage({ kind = "system", author = "System", text = text })
end

function Engine:addToast(text)
    self.ui.toast = text
    self.ui.toastUntil = self.time + 2.4
end

function Engine:consoleLog(text, kind)
    if self.console then
        self.console:log(kind or "info", text)
    end
end

function Engine:chatFrom(name, text, id)
    self:addMessage({ kind = "chat", author = name, text = text })
    self:consoleLog(name .. ": " .. text, "chat")
end

function Engine:readPlace(id)
    if self.host.readplace then
        return self.host.readplace(id)
    end
    return nil, "host does not provide readplace()"
end

function Engine:netMode()
    return (self.options and self.options.mode) or "offline"
end

function Engine:start(width, height)
    self.w = width or 1280
    self.h = height or 720
    self.startedAt = self.host.now()
    self:join(self.options.place or Config.DEFAULT_PLACE)
end

function Engine:join(placeId)
    self.placeId = placeId or Config.DEFAULT_PLACE
    self.state = "loading"
    self.loadElapsed = 0
    self.loadProgress = 0
    self.world = nil
    self.place = nil
    self.errorMessage = nil
    self.errorSpec = nil
    self.net = nil
    self.pending = {}
    self.chat = {}
    self:addSystem("Joining " .. self.placeId .. "...")
    if self.host.setTitle then
        self.host.setTitle("BloxBack")
    end
end

function Engine:finishLoading()
    local place, err = Place.load(self.placeId, function(id)
        return self:readPlace(id)
    end)
    if not place then
        self:showError("prop", err)
        return
    end
    self.place = place
    self.world = World.new(place, self.username)

    local mode = self:netMode()
    self.net = Net.new(self, mode)
    if mode == "host" then
        self.console:log("action", "Локальный сервер запущен. Ждём игроков.")
    elseif mode == "client" then
        self.console:log("action", "Подключение к локальному серверу...")
    end

    self.state = "playing"
    self.joinedAt = self.time
    if self.host.setTitle then
        self.host.setTitle(place.name .. " — BloxBack")
    end
    self:addSystem("Welcome to " .. place.name .. "!")
    self:addSystem("U — эмоции, / — чат, ЛКМ — выстрел, ПКМ — камера, Esc — настройки.")

    local pending = self.pending
    self.pending = {}
    for _, item in ipairs(pending) do
        if item.kind == "peer" then
            self:netPeer(item.id, item.line)
        elseif item.kind == "server" then
            self:netServerLine(item.line)
        elseif item.kind == "system" then
            self:netSystem(item.type, item.a, item.b)
        elseif item.kind == "closed" then
            self:netClosed(item.code, item.reason)
        end
    end
end

function Engine:tick(dt)
    if dt == nil then
        dt = 1 / 60
    end
    if dt < 0 then dt = 0 end
    if dt > 0.25 then dt = 0.25 end
    self.time = self.time + dt
    if dt > 0 then
        self.fps = self.fps * 0.9 + (1 / dt) * 0.1
    end

    if self.state == "loading" then
        self.loadElapsed = self.loadElapsed + dt
        self.loadProgress = Util.clamp(self.loadElapsed / Config.LOAD_SECONDS, 0, 1)
        if self.loadElapsed >= Config.LOAD_SECONDS then
            self:finishLoading()
        end
    elseif self.state == "playing" and self.world then
        self.world:update(dt, self.keys)
        if self.net then
            self.net:update(dt)
        end
        for _, event in ipairs(self.world.events) do
            self.console:log(event.kind, event.text)
        end
        self.world.events = {}
    end
end

local function drawLoading(host, engine)
    local w, h = engine.w, engine.h
    host.gradient(0, 0, w, h, 11, 17, 24, 26, 39, 54)
    local cx = w * 0.5
    local cy = h * 0.5 - 40

    host.rect(cx - 26, cy - 118, 52, 52, 0, 118, 178, 255, 8)
    local letterWidth = Util.textWidth(host, "B", 30, true)
    Util.shadowText(host, cx - letterWidth * 0.5, cy - 111, "B", 30, "#FFFFFF", true, 255)

    local brand = "BLOXBACK"
    local brandWidth = Util.textWidth(host, brand, 30, true)
    Util.shadowText(host, cx - brandWidth * 0.5, cy - 48, brand, 30, "#FFFFFF", true, 250)

    local subtitle = engine.place and engine.place.name or ("Joining " .. tostring(engine.placeId))
    local subtitleWidth = Util.textWidth(host, subtitle, 15, false)
    Util.shadowText(host, cx - subtitleWidth * 0.5, cy - 6, subtitle, 15, "#C8D3DE", false, 235)

    local barWidth = math.min(420, w - 120)
    local barX = cx - barWidth * 0.5
    local barY = cy + 36
    host.rect(barX, barY, barWidth, 10, 255, 255, 255, 28, 5)
    host.rect(barX, barY, barWidth * engine.loadProgress, 10, 0, 162, 255, 255, 5)
    host.rect(barX, barY, barWidth * engine.loadProgress, 4, 120, 220, 255, 140, 2)

    local phase = Config.LOAD_PHASES[1].label
    for _, item in ipairs(Config.LOAD_PHASES) do
        if engine.loadProgress >= item.at then
            phase = item.label
        end
    end
    Util.shadowText(host, barX, barY + 20, phase .. "...", 12, "#9FB0C0", false, 230)
    local percent = string.format("%d%%", math.floor(engine.loadProgress * 100))
    local percentWidth = Util.textWidth(host, percent, 12, false)
    Util.shadowText(host, barX + barWidth - percentWidth, barY + 20, percent, 12, "#C8D3DE", false, 230)

    for index = 0, 7 do
        local angle = engine.time * 2.2 + index * (math.pi * 2 / 8)
        local alpha = 40 + math.floor(170 * (index / 8))
        host.circle(cx + math.cos(angle) * 16, cy + 84 + math.sin(angle) * 16, 2.4,
            255, 255, 255, alpha)
    end

    local tipIndex = (math.floor(engine.time / 5) % #Config.TIPS) + 1
    local tip = Config.TIPS[tipIndex]
    local tipWidth = Util.textWidth(host, tip, 12, false)
    Util.shadowText(host, (w - tipWidth) * 0.5, h - 46, tip, 12, "#7F93A6", false, 220)
    local version = "BloxBack Engine " .. Config.VERSION
    local versionWidth = Util.textWidth(host, version, 11, false)
    Util.shadowText(host, (w - versionWidth) * 0.5, h - 26, version, 11, "#5E7285", false, 200)
end

local function drawError(host, engine)
    local w, h = engine.w, engine.h
    host.gradient(0, 0, w, h, 26, 14, 16, 12, 17, 23)
    local spec = engine.errorSpec or Config.ERRORS.internet

    local code = spec.code
    local codeWidth = Util.textWidth(host, code, 46, true)
    Util.shadowText(host, (w - codeWidth) * 0.5, h * 0.5 - 130, code, 46, "#FF6B5E", true, 255)
    local kindWidth = Util.textWidth(host, spec.kind, 14, true)
    Util.shadowText(host, (w - kindWidth) * 0.5, h * 0.5 - 70, spec.kind, 14, "#F5C542", true, 240)

    local title = spec.title
    local titleWidth = Util.textWidth(host, title, 22, true)
    Util.shadowText(host, (w - titleWidth) * 0.5, h * 0.5 - 32, title, 22, "#FFFFFF", true, 250)

    local text = spec.text
    local textWidth = Util.textWidth(host, text, 13, false)
    if textWidth > w - 120 then
        text = text:sub(1, 120) .. "..."
        textWidth = Util.textWidth(host, text, 13, false)
    end
    Util.shadowText(host, (w - textWidth) * 0.5, h * 0.5 + 10, text, 13, "#C8D3DE", false, 235)

    if engine.errorMessage and engine.errorMessage ~= "" then
        local detail = tostring(engine.errorMessage)
        local detailWidth = Util.textWidth(host, detail, 11, false)
        Util.shadowText(host, (w - detailWidth) * 0.5, h * 0.5 + 32, detail, 11, "#8FA2B4", false, 210)
    end

    local hint = "Esc — выйти из плейса"
    local hintWidth = Util.textWidth(host, hint, 12, false)
    Util.shadowText(host, (w - hintWidth) * 0.5, h * 0.5 + 72, hint, 12, "#9FB0C0", false, 220)
end

function Engine:draw()
    local host = self.host
    if self.state == "loading" then
        drawLoading(host, self)
        return
    end
    if self.state == "error" then
        drawError(host, self)
        return
    end
    if self.state ~= "playing" or not self.world then
        host.clear(0, 0, 0)
        return
    end
    Scene.render(host, self.world, self.w, self.h)
    HUD.draw(host, self)
    self.console:draw(host, self)
end

function Engine:resize(width, height)
    self.w = math.max(320, width or self.w)
    self.h = math.max(240, height or self.h)
end

function Engine:showError(id, detail)
    local spec = Config.ERRORS[id] or Config.ERRORS.internet
    self.state = "error"
    self.errorId = id
    self.errorSpec = spec
    self.errorMessage = detail
    self.console:log("error", spec.code .. " (" .. spec.kind .. "): " .. spec.text)
    if self.host.net_shutdown then
        pcall(self.host.net_shutdown)
    end
end

function Engine:isTextInputActive()
    if self.state ~= "playing" then
        return false
    end
    return self.ui.chatOpen or (self.console and self.console:active())
end

function Engine:cursor()
    return self.ui.cursor or "arrow"
end

function Engine:stateName()
    return self.state
end

function Engine:title()
    if self.world then
        return self.world.place.name
    end
    return "BloxBack"
end

function Engine:chatInsert(text)
    text = tostring(text or ""):gsub("[%c]", "")
    if text == "" then
        return
    end
    if Util.utf8Length(self.ui.chatText) >= Config.CHAT_MAX_INPUT then
        return
    end
    self.ui.chatText = self.ui.chatText .. text
end

function Engine:chatBackspace()
    self.ui.chatText = Util.utf8RemoveLast(self.ui.chatText)
end

function Engine:findEmote(name)
    local needle = tostring(name or ""):lower()
    for _, emote in ipairs(Config.EMOTES) do
        if emote.id == needle then
            return emote
        end
    end
    return nil
end

function Engine:selectEmote(id)
    if not self.world or self.world.player.dead then
        return false
    end
    local emote = self:findEmote(id)
    if not emote then
        return false
    end
    self.world:setEmote(emote.id)
    self:addMessage({ kind = "me", author = self.username, text = "использует " .. emote.label })
    self:addToast("Emote: " .. emote.label)
    if self.net then
        self.net:sendEmote(emote.id)
    end
    self.console:log("action", self.username .. " использовал эмоцию " .. emote.id)
    return true
end

function Engine:sendChat(raw)
    local text = Util.trim(raw)
    if text == "" then
        return
    end

    if text:sub(1, 3) == "/e " then
        local emote = self:findEmote(Util.trim(text:sub(4)))
        if emote then
            self:selectEmote(emote.id)
        else
            self:addSystem("Unknown emote. Try /e smile or press U.")
        end
    elseif text == "/clear" then
        self.chat = {}
        self:addSystem("Chat cleared.")
    elseif text == "/help" then
        self:addSystem("Commands: /e <emote>, /clear, /help")
        self:addSystem("WASD move, Space jump, LMB shoot, RMB camera, U emotes.")
    elseif text:sub(1, 1) == "/" then
        self:addSystem("Unknown command: " .. text)
    else
        self:addMessage({ kind = "chat", author = self.username, text = text })
        self.console:log("chat", self.username .. ": " .. text)
        if self.net then
            self.net:sendChat(text)
        end
    end
end

function Engine:keyDown(name)
    name = tostring(name or "")
    local ui = self.ui

    if self.state == "error" then
        if name == "escape" and self.host.quit then
            self.host.quit()
        end
        return true
    end
    if self.state == "loading" then
        if name == "escape" and self.host.quit then
            self.host.quit()
        end
        return true
    end
    if self.state ~= "playing" then
        return false
    end

    if self.console and self.console:active() then
        if name == "escape" or name == "`" then
            self.console:close()
        elseif name == "enter" or name == "return" or name == "kp_enter" then
            self.console:run()
        elseif name == "backspace" then
            self.console:backspace()
        end
        return true
    end

    if name == "`" then
        self.console:toggle()
        return true
    end

    if ui.chatOpen then
        if name == "escape" then
            ui.chatOpen = false
            ui.chatText = ""
        elseif name == "enter" or name == "return" or name == "kp_enter" then
            self:sendChat(ui.chatText)
            ui.chatOpen = false
            ui.chatText = ""
        elseif name == "backspace" then
            self:chatBackspace()
        end
        return true
    end

    if name == "escape" then
        if ui.settingsOpen then
            ui.settingsOpen = false
        elseif ui.emotionsOpen then
            ui.emotionsOpen = false
        else
            ui.settingsOpen = true
            ui.emotionsOpen = false
        end
        return true
    end

    if name == "u" then
        ui.emotionsOpen = not ui.emotionsOpen
        ui.settingsOpen = false
        return true
    end

    if name == "enter" or name == "return" or name == "kp_enter" or name == "/" then
        ui.chatOpen = true
        ui.chatText = ""
        ui.emotionsOpen = false
        ui.settingsOpen = false
        return true
    end

    self.keys[name] = true
    return true
end

function Engine:keyUp(name)
    self.keys[tostring(name or "")] = nil
end

function Engine:text(text)
    if self.state ~= "playing" then
        return false
    end
    if self.console and self.console:active() then
        self.console:insert(text)
        return true
    end
    if not self.ui.chatOpen then
        return false
    end
    self:chatInsert(text)
    return true
end

function Engine:updateHover()
    local id = HUD.hitTest(self.mouse.x, self.mouse.y)
    self.ui.hover = id
    if id then
        self.ui.cursor = "hand"
    elseif self:isTextInputActive() then
        self.ui.cursor = "text"
    else
        self.ui.cursor = "arrow"
    end
    return id
end

function Engine:mouseMoved(x, y)
    x, y = tonumber(x) or 0, tonumber(y) or 0
    local dx = x - self.mouse.x
    self.mouse.x, self.mouse.y = x, y
    if self.dragging and self.world and self.state == "playing" then
        self.world:rotateCamera(dx * self.sensitivity)
    end
    self:updateHover()
    return true
end

function Engine:applyToggle(id, field, settingKey)
    self.ui[field] = not self.ui[field]
    self:savePreference(settingKey, self.ui[field] and "1" or "0")
    self:addToast((field == "showChat" and "Chat" or "Player list") .. (self.ui[field] and ": on" or ": off"))
end

function Engine:tryShoot()
    if not self.world or self.world.player.dead then
        return
    end
    local target, ox, oy, oz, dx, dy, dz = self.world:shoot(self.net and self.net.myId or nil)
    if not ox then
        return
    end
    if self.net then
        self.net:sendShot(ox, oy, oz, dx, dy, dz)
        if target then
            self.net:sendHit(target, Config.PISTOL_DAMAGE)
        end
    end
    if target then
        self.ui.hitUntil = self.time + 0.18
    end
end

function Engine:mouseDown(x, y, button)
    x, y = tonumber(x) or 0, tonumber(y) or 0
    self.mouse.x, self.mouse.y = x, y
    local id = self:updateHover()
    local ui = self.ui

    if self.state ~= "playing" then
        return true
    end

    if self.console and self.console:active() then
        return true
    end

    if id == "btn.settings" then
        ui.settingsOpen = not ui.settingsOpen
        ui.emotionsOpen = false
        ui.chatOpen = false
        return true
    elseif id == "btn.chat" then
        ui.chatOpen = not ui.chatOpen
        ui.chatText = ""
        ui.settingsOpen = false
        return true
    elseif id == "chat.panel" then
        ui.chatOpen = true
        return true
    elseif id == "settings.close" then
        ui.settingsOpen = false
        return true
    elseif id == "settings.chat" then
        self:applyToggle(id, "showChat", "engine.showChat")
        return true
    elseif id == "settings.players" then
        self:applyToggle(id, "showPlayers", "engine.showPlayers")
        return true
    elseif id == "settings.console" then
        self.console:setEnabled(not self.console.enabled)
        return true
    elseif id == "settings.sens-" then
        self.sensitivity = Util.clamp(self.sensitivity - 0.1, 0.4, 2.0)
        self:savePreference("engine.sensitivity", string.format("%.1f", self.sensitivity))
        return true
    elseif id == "settings.sens+" then
        self.sensitivity = Util.clamp(self.sensitivity + 0.1, 0.4, 2.0)
        self:savePreference("engine.sensitivity", string.format("%.1f", self.sensitivity))
        return true
    elseif id == "settings.leave" then
        if self.host.quit then
            self.host.quit()
        end
        return true
    elseif id and id:sub(1, 6) == "emote:" then
        self:selectEmote(id:sub(7))
        return true
    end

    if ui.settingsOpen or ui.emotionsOpen then
        ui.settingsOpen = false
        ui.emotionsOpen = false
        return true
    end

    if button == 1 then
        self:tryShoot()
        return true
    end

    self.dragging = button == 2
    self.dragX = x
    return false
end

function Engine:mouseUp()
    self.dragging = false
    return true
end

function Engine:wheel(delta)
    if self.state == "playing" and self.world then
        self.world:zoom(tonumber(delta) or 0)
        return true
    end
    return false
end

-- Network callbacks from the client transport.

function Engine:netPeer(id, line)
    if self.state ~= "playing" then
        self.pending[#self.pending + 1] = { kind = "peer", id = id, line = line }
        return
    end
    if self.net then
        self.net:hostMessage(id, line)
    end
end

function Engine:netServerLine(line)
    if self.state ~= "playing" then
        self.pending[#self.pending + 1] = { kind = "server", line = line }
        return
    end
    if self.net then
        self.net:clientMessage(line)
    end
end

function Engine:netSystem(kind, a, b)
    if self.state ~= "playing" then
        self.pending[#self.pending + 1] = { kind = "system", type = kind, a = a, b = b }
        return
    end
    if not self.net then
        return
    end
    if kind == "peer_joined" then
        self.net:peerJoined(tonumber(a) or -1, tostring(b or "Player"))
    elseif kind == "peer_left" then
        self.net:peerLeft(tonumber(a) or -1)
    elseif kind == "host_ready" then
        self.console:log("action", "Сервер готов: " .. tostring(a or ""))
    end
end

function Engine:netClosed(code, reason)
    if self.state ~= "playing" and self.state ~= "loading" then
        return
    end
    if self.state == "error" then
        return
    end
    local mapping = {
        KICK = "kick",
        BAN = "ban",
        ["404"] = "notfound",
        ["502"] = "internet",
        DIED = "died",
        WLERROR = "prop",
    }
    self:showError(mapping[code] or "internet", reason)
end

-- Host wrappers used by net.lua.

function Engine:netBroadcast(line)
    if self.host.net_broadcast then
        self.host.net_broadcast(line)
    end
end

function Engine:broadcastExcept(id, line)
    if self.host.net_broadcast_except then
        self.host.net_broadcast_except(id, line)
    end
end

function Engine:sendToPeer(id, line)
    if self.host.net_send_to then
        self.host.net_send_to(id, line)
    end
end

function Engine:netSend(line)
    if self.host.net_send then
        self.host.net_send(line)
    end
end

function Engine:netKick(id, code, reason)
    if self.host.net_kick then
        self.host.net_kick(id, code, reason)
    end
end

function Engine:netBan(id, code, reason, minutes)
    if self.host.net_ban then
        self.host.net_ban(id, code, reason, minutes)
    end
end

return Engine
