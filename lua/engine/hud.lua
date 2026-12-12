-- 2017-style in-game HUD: chat, settings, emotes, player list and banners.

local Config = require("engine.config")
local Util = require("engine.util")

local HUD = {}

local COLORS = Config.COLORS
local PAD = 14
local BUTTON = 40
local GAP = 7
local CHAT_WIDTH = 396
local CHAT_LINE = 19
local CHAT_VISIBLE = 7

local hitRects = {}

local function hit(x, y, w, h, id)
    hitRects[#hitRects + 1] = { id = id, x = x, y = y, w = w, h = h }
end

function HUD.beginFrame()
    hitRects = {}
end

function HUD.hitTest(x, y)
    for index = #hitRects, 1, -1 do
        local rect = hitRects[index]
        if x >= rect.x and x <= rect.x + rect.w and y >= rect.y and y <= rect.y + rect.h then
            return rect.id
        end
    end
    return nil
end

local function panel(host, x, y, w, h, alpha, radius)
    host.rect(x, y, w, h, 12, 18, 24, alpha or 205, radius or 5)
end

local function buttonBase(host, x, y, size, hovered, active)
    local alpha = hovered and 245 or 210
    if active then
        host.rect(x, y, size, size, 0, 120, 190, 235, 4)
    else
        host.rect(x, y, size, size, 10, 18, 25, alpha, 4)
    end
    host.rect(x, y, size, 1, 255, 255, 255, hovered and 40 or 22, 0)
end

local function chatIcon(host, cx, cy, color, alpha)
    host.rect(cx - 10, cy - 8, 20, 13, color[1], color[2], color[3], alpha, 3)
    host.poly(cx - 4, cy + 5, cx + 3, cy + 5, cx - 6, cy + 10, cx - 6, cy + 5,
        color[1], color[2], color[3], alpha)
    host.rect(cx - 6, cy - 4, 12, 2, 10, 18, 25, alpha, 0)
    host.rect(cx - 6, cy - 0.5, 8, 2, 10, 18, 25, alpha, 0)
end

local function cogIcon(host, cx, cy, color, alpha)
    for index = 0, 7 do
        local angle = index * math.pi / 4
        local x1 = cx + math.cos(angle) * 4
        local y1 = cy + math.sin(angle) * 4
        local x2 = cx + math.cos(angle) * 11
        local y2 = cy + math.sin(angle) * 11
        host.line(x1, y1, x2, y2, 3, color[1], color[2], color[3], alpha)
    end
    host.circle(cx, cy, 8, color[1], color[2], color[3], alpha)
    host.circle(cx, cy, 3.4, 10, 18, 25, alpha)
end

local function drawTopLeft(host, engine)
    local ui = engine.ui
    local x = PAD
    local y = PAD
    local chatHover = ui.hover == "btn.chat"
    buttonBase(host, x, y, BUTTON, chatHover, ui.chatOpen)
    chatIcon(host, x + BUTTON / 2, y + BUTTON / 2 - 1, { 255, 255, 255 }, 240)
    hit(x, y, BUTTON, BUTTON, "btn.chat")

    x = x + BUTTON + GAP
    local gearHover = ui.hover == "btn.settings"
    buttonBase(host, x, y, BUTTON, gearHover, ui.settingsOpen)
    cogIcon(host, x + BUTTON / 2, y + BUTTON / 2, { 255, 255, 255 }, 240)
    hit(x, y, BUTTON, BUTTON, "btn.settings")
end

local function trimToWidth(host, text, size, bold, maxWidth)
    if Util.textWidth(host, text, size, bold) <= maxWidth then
        return text
    end
    local suffix = "..."
    local low, high = 0, Util.utf8Length(text)
    while low < high do
        local middle = math.floor((low + high + 1) / 2)
        local candidate = utf8.offset(text, middle + 1)
        local slice = candidate and text:sub(1, candidate - 1) or text
        if Util.textWidth(host, slice .. suffix, size, bold) <= maxWidth then
            low = middle
        else
            high = middle - 1
        end
    end
    local cut = utf8.offset(text, low + 1)
    local slice = cut and text:sub(1, cut - 1) or text
    return slice .. suffix
end

local function drawChat(host, engine)
    local ui = engine.ui
    if not ui.showChat then
        return
    end
    local width = math.min(CHAT_WIDTH, engine.w - PAD * 2)
    local x = PAD
    local y = PAD + BUTTON + GAP + 2
    local inputHeight = ui.chatOpen and 30 or 0
    local height = CHAT_VISIBLE * CHAT_LINE + 12 + inputHeight

    panel(host, x, y, width, height, 175, 4)
    hit(x, y, width, height, "chat.panel")

    host.clip(x + 2, y + 2, width - 4, height - inputHeight - 4)
    local textY = y + 6
    local first = math.max(1, #engine.chat - CHAT_VISIBLE + 1)
    for index = first, #engine.chat do
        local message = engine.chat[index]
        local prefix = ""
        local nameColor = "#7FD3FF"
        if message.kind == "system" then
            prefix = "[System] "
            nameColor = "#F5C542"
        elseif message.kind == "me" then
            prefix = "* " .. message.author .. " "
            nameColor = "#FFB3C7"
        else
            prefix = "[All] " .. message.author .. ": "
        end
        local lineWidth = width - 16
        local full = prefix .. message.text
        local r, g, b = Util.rgb(nameColor)
        local prefixWidth = Util.textWidth(host, prefix, 13, false)
        if Util.textWidth(host, full, 13, false) > lineWidth then
            local room = math.max(20, lineWidth - prefixWidth)
            full = prefix .. trimToWidth(host, message.text, 13, false, room)
        end
        local prefixText = full:sub(1, #prefix)
        Util.shadowText(host, x + 8, textY, prefixText, 13, nameColor, false, 245)
        Util.shadowText(host, x + 8 + prefixWidth, textY, full:sub(#prefix + 1), 13, "#FFFFFF", false, 240)
        textY = textY + CHAT_LINE
    end
    host.clipOff()

    if ui.chatOpen then
        local inputY = y + height - 26
        host.rect(x + 8, inputY, width - 16, 20, 0, 0, 0, 120, 3)
        local caret = (math.floor(engine.time * 2) % 2 == 0) and "|" or ""
        local text = ui.chatText
        if #text == 0 then
            Util.shadowText(host, x + 14, inputY + 3, "Type a message...", 13, "#9FB0C0", false, 220)
        else
            Util.shadowText(host, x + 14, inputY + 3, text .. caret, 13, "#FFFFFF", false, 245)
        end
    end
end

local function drawEmotes(host, engine)
    local ui = engine.ui
    if not ui.emotionsOpen then
        return
    end
    local count = #Config.EMOTES
    local cell = 74
    local width = count * cell + 28
    local height = 132
    local x = (engine.w - width) * 0.5
    local y = engine.h - height - 42

    panel(host, x, y, width, height, 225, 6)
    host.rect(x, y, width, 30, 0, 0, 0, 60, 0)
    Util.shadowText(host, x + 14, y + 8, "Emotions", 14, "#FFFFFF", true, 245)
    local hint = "Press U to close"
    local hintWidth = Util.textWidth(host, hint, 11, false)
    Util.shadowText(host, x + width - hintWidth - 14, y + 10, hint, 11, "#9FB0C0", false, 220)

    for index, emote in ipairs(Config.EMOTES) do
        local bx = x + 14 + (index - 1) * cell
        local by = y + 38
        local id = "emote:" .. emote.id
        local hovered = ui.hover == id
        local active = engine.world and engine.world.emote == emote.id
        host.rect(bx, by, cell - 6, 62, hovered and 38 or 24, hovered and 52 or 34,
            hovered and 66 or 46, 210, 4)
        if active then
            host.rect(bx, by, cell - 6, 62, 0, 120, 190, 90, 4)
        end
        Util.face(host, bx + (cell - 6) * 0.5, by + 24, 17, emote.id, 255)
        local labelWidth = Util.textWidth(host, emote.label, 11, false)
        Util.shadowText(host, bx + (cell - 6 - labelWidth) * 0.5, by + 45, emote.label, 11,
            "#E8F2FB", false, 235)
        hit(bx, by, cell - 6, 62, id)
    end
end

local function drawPlayers(host, engine)
    local ui = engine.ui
    if not ui.showPlayers or not engine.world then
        return
    end
    local names = engine.world:playerNames()
    local width = 172
    local x = engine.w - width - PAD
    local y = PAD
    local height = 30 + #names * 18 + 6
    panel(host, x, y, width, height, 185, 4)
    Util.shadowText(host, x + 10, y + 7, "Players (" .. #names .. ")", 12, "#C8D3DE", true, 235)
    host.rect(x + 8, y + 25, width - 16, 1, 255, 255, 255, 30, 0)
    for index, name in ipairs(names) do
        local rowY = y + 32 + (index - 1) * 18
        host.circle(x + 19, rowY + 8, 5, 15, 98, 166, 255)
        local label = name
        if #label > 20 then
            label = label:sub(1, 19) .. "..."
        end
        Util.shadowText(host, x + 30, rowY, label, 12, "#FFFFFF", false, 240)
    end
end

local function drawTitle(host, engine)
    if not engine.world then
        return
    end
    local elapsed = engine.time - engine.joinedAt
    local alpha = 255
    if elapsed > Config.TITLE_SECONDS - 1.5 then
        alpha = math.max(0, math.floor(255 * (Config.TITLE_SECONDS - elapsed) / 1.5))
    end
    if alpha <= 0 then
        return
    end
    local title = engine.world.place.name
    local subtitle = "by " .. engine.world.place.creator
    local titleWidth = Util.textWidth(host, title, 22, true)
    local subWidth = Util.textWidth(host, subtitle, 12, false)
    local boxWidth = math.max(titleWidth, subWidth) + 44
    local x = (engine.w - boxWidth) * 0.5
    host.rect(x, 16, boxWidth, 58, 8, 14, 20, math.floor(alpha * 0.42), 5)
    Util.shadowText(host, x + (boxWidth - titleWidth) * 0.5, 23, title, 22, "#FFFFFF", true, alpha)
    Util.shadowText(host, x + (boxWidth - subWidth) * 0.5, 49, subtitle, 12, "#C8D3DE", false,
        math.floor(alpha * 0.9))
end

local function toggleRow(host, engine, x, y, width, id, label, value)
    local hovered = engine.ui.hover == id
    if hovered then
        host.rect(x, y - 3, width, 28, 255, 255, 255, 12, 3)
    end
    Util.shadowText(host, x + 4, y + 2, label, 13, "#E8F2FB", false, 240)
    local boxX = x + width - 26
    host.rect(boxX, y, 20, 20, 255, 255, 255, 35, 3)
    if value then
        host.rect(boxX + 3, y + 3, 14, 14, 0, 166, 81, 255, 2)
        host.line(boxX + 6, y + 10, boxX + 9, y + 14, 2, 255, 255, 255, 255)
        host.line(boxX + 9, y + 14, boxX + 15, y + 6, 2, 255, 255, 255, 255)
    end
    hit(x, y - 3, width, 28, id)
end

local function drawCombat(host, engine)
    local world = engine.world
    if not world then
        return
    end

    -- Crosshair.
    if not world.player.dead and not engine.ui.settingsOpen and not engine.ui.emotionsOpen
        and not (engine.console and engine.console:active()) then
        local cx, cy = engine.w * 0.5, engine.h * 0.5
        local gap, length = 5, 9
        host.line(cx - gap - length, cy, cx - gap, cy, 1.5, 255, 255, 255, 190)
        host.line(cx + gap, cy, cx + gap + length, cy, 1.5, 255, 255, 255, 190)
        host.line(cx, cy - gap - length, cx, cy - gap, 1.5, 255, 255, 255, 190)
        host.line(cx, cy + gap, cx, cy + gap + length, 1.5, 255, 255, 255, 190)
    end

    -- Health and the single pistol slot.
    local x = PAD
    local y = engine.h - 66
    host.rect(x, y, 236, 50, 10, 18, 25, 195, 5)
    Util.shadowText(host, x + 12, y + 6, "HP " .. math.max(0, math.floor(world.player.hp)),
        13, "#FFFFFF", true, 240)
    local barX, barY, barW, barH = x + 62, y + 8, 158, 12
    host.rect(barX, barY, barW, barH, 0, 0, 0, 140, 3)
    local health = Util.clamp(world.player.hp / Config.PLAYER_HP, 0, 1)
    local r, g, b = 0, 190, 85
    if health < 0.35 then
        r, g, b = 220, 60, 50
    elseif health < 0.7 then
        r, g, b = 240, 195, 60
    end
    host.rect(barX, barY, barW * health, barH, r, g, b, 245, 3)

    local slotX, slotY = x + 12, y + 26
    host.rect(slotX, slotY, 30, 16, 40, 46, 52, 220, 2)
    host.rect(slotX + 6, slotY + 4, 18, 6, 20, 22, 25, 255, 1)
    host.rect(slotX + 22, slotY + 2, 6, 10, 20, 22, 25, 255, 1)
    Util.shadowText(host, slotX + 40, slotY - 1, "Pistol", 12, "#C8D3DE", false, 225)
    Util.shadowText(host, slotX + 40, slotY + 13, "1 in inventory", 10, "#7F93A6", false, 200)

    local kills = world.score or 0
    local deaths = world.deaths or 0
    local scoreText = string.format("K %d / D %d", kills, deaths)
    local scoreWidth = Util.textWidth(host, scoreText, 11, false)
    Util.shadowText(host, x + 236 - scoreWidth - 12, y + 30, scoreText, 11, "#9FB0C0", false, 210)
end

local function drawSettings(host, engine)
    local ui = engine.ui
    if not ui.settingsOpen then
        return
    end
    local width = math.min(470, engine.w - 60)
    local height = 438
    local x = (engine.w - width) * 0.5
    local y = (engine.h - height) * 0.5

    host.rect(0, 0, engine.w, engine.h, 0, 0, 0, 90, 0)
    panel(host, x, y, width, height, 242, 6)
    host.rect(x, y, width, 40, 0, 118, 178, 255, 6)

    Util.shadowText(host, x + 16, y + 11, "Settings", 16, "#FFFFFF", true, 250)
    local closeSize = 26
    local closeX = x + width - closeSize - 10
    local closeY = y + 7
    if ui.hover == "settings.close" then
        host.rect(closeX, closeY, closeSize, closeSize, 255, 255, 255, 35, 3)
    end
    host.line(closeX + 8, closeY + 8, closeX + 18, closeY + 18, 2, 255, 255, 255, 240)
    host.line(closeX + 18, closeY + 8, closeX + 8, closeY + 18, 2, 255, 255, 255, 240)
    hit(closeX, closeY, closeSize, closeSize, "settings.close")

    local rowX = x + 16
    local rowWidth = width - 32
    local rowY = y + 56
    toggleRow(host, engine, rowX, rowY, rowWidth, "settings.chat", "Show chat", ui.showChat)
    rowY = rowY + 32
    toggleRow(host, engine, rowX, rowY, rowWidth, "settings.players", "Show player list", ui.showPlayers)

    rowY = rowY + 38
    Util.shadowText(host, rowX + 4, rowY + 4, "Camera sensitivity", 13, "#E8F2FB", false, 240)
    local minusX = rowX + rowWidth - 96
    local plusX = rowX + rowWidth - 40
    for _, spec in ipairs({ { id = "settings.sens-", x = minusX, text = "-" },
        { id = "settings.sens+", x = plusX, text = "+" } }) do
        local hovered = ui.hover == spec.id
        host.rect(spec.x, rowY, 28, 26, hovered and 45 or 26, hovered and 60 or 38,
            hovered and 74 or 50, 220, 3)
        local textWidth = Util.textWidth(host, spec.text, 16, true)
        Util.shadowText(host, spec.x + (28 - textWidth) * 0.5, rowY + 3, spec.text, 16,
            "#FFFFFF", true, 245)
        hit(spec.x, rowY, 28, 26, spec.id)
    end
    local valueText = string.format("%.1fx", engine.sensitivity)
    local valueWidth = Util.textWidth(host, valueText, 13, false)
    Util.shadowText(host, minusX - valueWidth - 12, rowY + 4, valueText, 13, "#C8D3DE", false, 240)

    rowY = rowY + 44
    host.rect(rowX, rowY, rowWidth, 1, 255, 255, 255, 28, 0)
    Util.shadowText(host, rowX + 4, rowY + 8, "Other", 12, "#7FD3FF", true, 235)
    rowY = rowY + 28
    toggleRow(host, engine, rowX, rowY, rowWidth, "settings.console",
        "Developer console (~)", engine.console and engine.console.enabled)

    rowY = rowY + 40
    host.rect(rowX, rowY, rowWidth, 1, 255, 255, 255, 28, 0)
    rowY = rowY + 10
    Util.shadowText(host, rowX + 4, rowY, "BloxBack Engine", 12, "#C8D3DE", false, 230)
    Util.shadowText(host, rowX + 4, rowY + 16, Config.VERSION .. "  ·  client " ..
        (engine.clientVersion or "1.0.3"), 11, "#8FA2B4", false, 220)

    local leaveWidth = 128
    local leaveX = x + width - leaveWidth - 16
    local leaveY = y + height - 46
    local hovered = ui.hover == "settings.leave"
    host.rect(leaveX, leaveY, leaveWidth, 30, hovered and 214 or 172, 41, 28, 255, 3)
    local leaveText = "Закрыть плейс"
    local leaveTextWidth = Util.textWidth(host, leaveText, 13, true)
    Util.shadowText(host, leaveX + (leaveWidth - leaveTextWidth) * 0.5, leaveY + 8, leaveText, 13,
        "#FFFFFF", true, 245)
    hit(leaveX, leaveY, leaveWidth, 30, "settings.leave")

    Util.shadowText(host, rowX + 4, y + height - 30, "Esc closes this window", 11, "#8FA2B4", false, 220)
end

local function drawToast(host, engine)
    local ui = engine.ui
    if not ui.toast or engine.time > ui.toastUntil then
        return
    end
    local alpha = 235
    local remaining = ui.toastUntil - engine.time
    if remaining < 0.4 then
        alpha = math.floor(235 * remaining / 0.4)
    end
    local width = math.min(engine.w - 80, Util.textWidth(host, ui.toast, 13, true) + 34)
    local x = (engine.w - width) * 0.5
    local y = engine.h - 84
    host.rect(x, y, width, 32, 8, 14, 20, math.floor(alpha * 0.9), 4)
    Util.shadowText(host, x + 17, y + 9, ui.toast, 13, "#FFFFFF", true, alpha)
end

function HUD.draw(host, engine)
    HUD.beginFrame()

    drawTopLeft(host, engine)
    drawChat(host, engine)
    drawPlayers(host, engine)
    drawTitle(host, engine)
    drawEmotes(host, engine)
    drawSettings(host, engine)
    drawCombat(host, engine)
    drawToast(host, engine)

    local watermark = "BloxBack " .. (engine.clientVersion or "1.0.2") .. "  ·  Engine " .. Config.VERSION
    local width = Util.textWidth(host, watermark, 11, false)
    Util.shadowText(host, engine.w - width - 12, engine.h - 20, watermark, 11, "#FFFFFF", false, 130)
end

return HUD