-- Developer console: logs, colors, fps overlay and commands.

local Config = require("engine.config")
local Util = require("engine.util")

local Console = {}
Console.__index = Console

local COLORS = Config.CONSOLE_COLORS

function Console.new(engine)
    return setmetatable({
        engine = engine,
        enabled = false,
        open = false,
        input = "",
        lines = {},
        fpsVisible = false,
        scroll = 0,
        toastUntil = 0,
    }, Console)
end

function Console:log(kind, text)
    local color = COLORS[kind] or COLORS.info
    self.lines[#self.lines + 1] = {
        text = tostring(text),
        color = color,
        time = self.engine.time,
    }
    while #self.lines > Config.CONSOLE_LIMIT do
        table.remove(self.lines, 1)
    end
end

function Console:clear()
    self.lines = {}
end

function Console:setEnabled(value)
    self.enabled = value and true or false
    if not self.enabled then
        self.open = false
    end
    self.engine:savePreference("engine.devconsole", self.enabled and "1" or "0")
    self:log("action", "Developer console " .. (self.enabled and "включена" or "выключена"))
end

function Console:toggle()
    if not self.enabled then
        self.engine:addToast("Консоль выключена: Settings → Other")
        return
    end
    self.open = not self.open
    if self.open then
        self.engine.ui.settingsOpen = false
        self.engine.ui.emotionsOpen = false
        self.engine.ui.chatOpen = false
    end
end

function Console:close()
    self.open = false
end

function Console:active()
    return self.enabled and self.open
end

function Console:insert(text)
    text = tostring(text or ""):gsub("[%c]", "")
    if #self.input >= 160 then
        return
    end
    self.input = self.input .. text
end

function Console:backspace()
    self.input = Util.utf8RemoveLast(self.input)
end

local function trim(text)
    return (tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

function Console:run()
    local command = trim(self.input)
    self.input = ""
    if command == "" then
        return
    end
    self:log("warn", "> " .. command)

    local name, rest = command:match("^(%S+)%s*(.*)$")
    name = (name or ""):lower()

    if name == "exit" then
        self:log("action", "Закрываю плейс...")
        self.engine.host.quit()
    elseif name == "help" then
        self:log("warn", "exit | fpsshow 1/0 | kick <ник> <причина> | ban <ник> <причина> [минуты]")
        self:log("warn", "get kickerr|banerr|404err|ineterr|servererr|properr | clear")
    elseif name == "clear" then
        self:clear()
    elseif name == "fpsshow" then
        local value = trim(rest)
        self.fpsVisible = value == "1"
        self.engine.showFps = self.fpsVisible
        self:log("warn", "fpsshow = " .. (self.fpsVisible and "1" or "0"))
    elseif name == "kick" then
        local nick, reason = trim(rest):match("^(%S+)%s*(.*)$")
        local ok, err = self.engine.net:kickByName(nick, reason ~= "" and reason or "Kicked by host",
            "KICK", nil)
        self:log(ok and "warn" or "error", ok and ("KICK " .. tostring(nick) .. " выполнен")
            or tostring(err))
    elseif name == "ban" then
        local nick, tail = trim(rest):match("^(%S+)%s*(.*)$")
        local reason, minutes = tail, 60
        local base, number = tail:match("^(.-)%s+(%d+)$")
        if base and base ~= "" then
            reason = base
            minutes = tonumber(number) or 60
        end
        local ok, err = self.engine.net:kickByName(nick, reason ~= "" and reason or "Banned by host",
            "BAN", minutes)
        self:log(ok and "warn" or "error", ok and ("BAN " .. tostring(nick) .. " на "
            .. tostring(minutes) .. " мин.") or tostring(err))
    elseif name == "get" then
        local key = trim(rest):lower()
        local mapping = {
            kickerr = "kick",
            banerr = "ban",
            ["404err"] = "notfound",
            ineterr = "internet",
            servererr = "died",
            properr = "prop",
        }
        local errorId = mapping[key]
        if errorId then
            self:log("action", "Показываю ошибку " .. Config.ERRORS[errorId].code)
            self.engine:showError(errorId)
        else
            self:log("error", "Неизвестная ошибка: " .. key)
        end
    elseif name == "kill" then
        self.engine.world:localDied("PROP")
        self:log("action", "Локальный игрок умер")
    else
        self:log("error", "Неизвестная команда: " .. name)
    end
end

function Console:draw(host, engine)
    if not self.open then
        if self.fpsVisible then
            local text = string.format("FPS %d", math.floor(engine.fps + 0.5))
            local width = Util.textWidth(host, text, 12, true)
            host.rect(engine.w - width - 24, engine.h - 44, width + 12, 22, 0, 0, 0, 170, 3)
            Util.shadowText(host, engine.w - width - 18, engine.h - 41, text, 12, "#7EDB8B", true, 235)
        end
        return
    end

    local top = math.floor(engine.h * 0.42)
    host.rect(0, top, engine.w, engine.h - top, 6, 10, 14, 240, 0)
    host.rect(0, top, engine.w, 30, 20, 30, 40, 255, 0)
    Util.shadowText(host, 14, top + 7, "Developer console", 14, "#FFFFFF", true, 245)
    local hint = "~ закрыть · clear · help"
    local hintWidth = Util.textWidth(host, hint, 11, false)
    Util.shadowText(host, engine.w - hintWidth - 14, top + 10, hint, 11, "#9FB0C0", false, 220)

    local lineHeight = 17
    local inputHeight = 30
    local textTop = top + 36
    local textBottom = engine.h - inputHeight - 8
    local maxLines = math.max(1, math.floor((textBottom - textTop) / lineHeight))
    local shown = math.min(#self.lines, maxLines)
    local start = #self.lines - shown + 1

    host.clip(0, top + 30, engine.w, engine.h - top - 30 - inputHeight)
    local y = textTop
    for index = start, #self.lines do
        local line = self.lines[index]
        local stamp = string.format("%02d:%02d", math.floor(line.time / 60) % 60,
            math.floor(line.time) % 60)
        Util.shadowText(host, 14, y, stamp, 11, "#5E7285", false, 220)
        Util.shadowText(host, 60, y, line.text, 12, line.color, false, 240)
        y = y + lineHeight
    end
    host.clipOff()

    local inputY = engine.h - inputHeight - 4
    host.rect(0, inputY, engine.w, inputHeight, 12, 18, 24, 255, 0)
    Util.shadowText(host, 14, inputY + 7, ">", 14, "#7EDB8B", true, 245)
    local caret = (math.floor(engine.time * 2) % 2 == 0) and "|" or ""
    local input = self.input
    if input == "" then
        Util.shadowText(host, 34, inputY + 8, "команда...", 12, "#6B7A88", false, 200)
    else
        Util.shadowText(host, 34, inputY + 8, input, 12, "#FFFFFF", false, 240)
    end
    local inputWidth = Util.textWidth(host, input, 12, false)
    Util.shadowText(host, 34 + inputWidth, inputY + 8, caret, 12, "#FFFFFF", false, 240)
end

return Console
