-- BloxBack Engine 1.0.0
-- A small Lua game core embedded by the BloxBack client. It owns place
-- loading, the local player, chat, the 2017-style HUD, settings and emotes.
-- Rendering and input come from the host (see docs/API.md).

local Config = require("engine.config")
local Place = require("engine.place")
local World = require("engine.world")
local Scene = require("engine.scene")
local HUD = require("engine.hud")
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
        clientVersion = (options and options.clientVersion) or "1.0.2",
        username = (options and options.username) or "Player",
        place = nil,
        world = nil,
        placeId = nil,
        loadElapsed = 0,
        loadProgress = 0,
        errorMessage = nil,
    }, Engine)
    self:loadPreferences()
    return self
end

function Engine:loadPreferences()
    local host = self.host
    if host.setting_get then
        local chatValue = host.setting_get("engine.showChat", "1")
        local playersValue = host.setting_get("engine.showPlayers", "1")
        local sensValue = tonumber(host.setting_get("engine.sensitivity", "1.0"))
        self.ui.showChat = chatValue ~= "0"
        self.ui.showPlayers = playersValue ~= "0"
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

function Engine:readPlace(id)
    if self.host.readplace then
        return self.host.readplace(id)
    end
    return nil, "host does not provide readplace()"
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
        self.state = "error"
        self.errorMessage = err or "Place failed to load"
        self:addSystem(self.errorMessage)
        return
    end
    self.place = place
    self.world = World.new(place, self.username)
    self.state = "playing"
    self.joinedAt = self.time
    if self.host.setTitle then
        self.host.setTitle(place.name .. " — BloxBack")
    end
    self:addSystem("Welcome to " .. place.name .. "!")
    self:addSystem("Press U for emotions, / for chat.")
end

function Engine:tick(dt)
    if dt == nil then
        dt = 1 / 60
    end
    if dt < 0 then dt = 0 end
    if dt > 0.25 then dt = 0.25 end
    self.time = self.time + dt

    if self.state == "loading" then
        self.loadElapsed = self.loadElapsed + dt
        self.loadProgress = Util.clamp(self.loadElapsed / Config.LOAD_SECONDS, 0, 1)
        if self.loadElapsed >= Config.LOAD_SECONDS then
            self:finishLoading()
        end
    elseif self.state == "playing" and self.world then
        self.world:update(dt, self.keys)
    end
end

local function drawLoading(host, engine)
    local w, h = engine.w, engine.h
    host.gradient(0, 0, w, h, 11, 17, 24, 26, 39, 54)

    local cx = w * 0.5
    local cy = h * 0.5 - 40

    host.rect(cx - 26, cy - 118, 52, 52, 0, 118, 178, 255, 8)
    local letter = "B"
    local letterWidth = Util.textWidth(host, letter, 30, true)
    Util.shadowText(host, cx - letterWidth * 0.5, cy - 111, letter, 30, "#FFFFFF", true, 255)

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

    -- Rotating dots.
    local dots = 8
    for index = 0, dots - 1 do
        local angle = engine.time * 2.2 + index * (math.pi * 2 / dots)
        local alpha = 40 + math.floor(170 * (index / dots))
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
    host.gradient(0, 0, w, h, 12, 17, 23, 32, 20, 22)
    local title = "Something went wrong"
    local titleWidth = Util.textWidth(host, title, 26, true)
    Util.shadowText(host, (w - titleWidth) * 0.5, h * 0.5 - 60, title, 26, "#FFFFFF", true, 250)
    local message = engine.errorMessage or "Unknown error"
    local messageWidth = Util.textWidth(host, message, 14, false)
    Util.shadowText(host, (w - messageWidth) * 0.5, h * 0.5 - 16, message, 14, "#C8D3DE", false, 235)
    local hint = "Press Esc to return to the client"
    local hintWidth = Util.textWidth(host, hint, 12, false)
    Util.shadowText(host, (w - hintWidth) * 0.5, h * 0.5 + 24, hint, 12, "#8FA2B4", false, 220)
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
end

function Engine:resize(width, height)
    self.w = math.max(320, width or self.w)
    self.h = math.max(240, height or self.h)
end

function Engine:isTextInputActive()
    return self.state == "playing" and self.ui.chatOpen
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
    text = tostring(text or "")
    text = text:gsub("[%c]", "")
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
    if not self.world then
        return false
    end
    local emote = self:findEmote(id)
    if not emote then
        return false
    end
    self.world:setEmote(emote.id)
    self:addMessage({ kind = "me", author = self.username, text = emote.label })
    self:addToast("Emote: " .. emote.label)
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
            self:addSystem("Unknown emote. Try /e smile, /e sad or press U.")
        end
    elseif text == "/clear" then
        self.chat = {}
        self:addSystem("Chat cleared.")
    elseif text == "/help" then
        self:addSystem("Commands: /e <emote>, /clear, /help")
        self:addSystem("WASD move, Space jump, Shift run, U emotions, / chat.")
    elseif text:sub(1, 1) == "/" then
        self:addSystem("Unknown command: " .. text)
    else
        self:addMessage({ kind = "chat", author = self.username, text = text })
    end
end

function Engine:keyDown(name)
    name = tostring(name or "")
    local ui = self.ui

    if self.state == "loading" or self.state == "error" then
        if name == "escape" and self.host.quit then
            self.host.quit()
        end
        return true
    end
    if self.state ~= "playing" then
        return false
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
        elseif self.host.quit then
            self.host.quit()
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
        return true
    end

    self.keys[name] = true
    return true
end

function Engine:keyUp(name)
    name = tostring(name or "")
    if name == "space" then
        name = "space"
    end
    self.keys[name] = nil
end

function Engine:text(text)
    if not self:isTextInputActive() then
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
    elseif self.ui.chatOpen then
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

function Engine:mouseDown(x, y, button)
    x, y = tonumber(x) or 0, tonumber(y) or 0
    self.mouse.x, self.mouse.y = x, y
    local id = self:updateHover()
    local ui = self.ui

    if self.state ~= "playing" then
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

    self.dragging = button == 2 or button == 1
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

return Engine