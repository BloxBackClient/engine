-- Small helpers shared by the engine modules.

local Util = {}

local colorCache = {}

-- Converts "#RRGGBB" into cached r, g, b numbers (0..255).
function Util.rgb(hex)
    local cached = colorCache[hex]
    if cached then
        return cached[1], cached[2], cached[3]
    end
    local r = tonumber(hex:sub(2, 3), 16) or 255
    local g = tonumber(hex:sub(4, 5), 16) or 255
    local b = tonumber(hex:sub(6, 7), 16) or 255
    colorCache[hex] = { r, g, b }
    return r, g, b
end

function Util.clamp(value, low, high)
    if value < low then
        return low
    end
    if value > high then
        return high
    end
    return value
end

function Util.lerp(a, b, t)
    return a + (b - a) * t
end

function Util.round(value)
    return math.floor(value + 0.5)
end

function Util.shade(hex, factor)
    local r, g, b = Util.rgb(hex)
    return Util.round(Util.clamp(r * factor, 0, 255)),
        Util.round(Util.clamp(g * factor, 0, 255)),
        Util.round(Util.clamp(b * factor, 0, 255))
end

-- Text with a soft drop shadow for readable HUD labels.
function Util.shadowText(host, x, y, text, size, hex, bold, alpha)
    local r, g, b = Util.rgb(hex)
    local a = alpha or 255
    host.text(x + 1.5, y + 1.5, text, size, 0, 0, 0, math.floor(a * 0.45), bold)
    host.text(x, y, text, size, r, g, b, a, bold)
end

-- Draws one emote face into a circle. Used by the emotes menu, the
-- floating bubble above the avatar and the chat avatars.
function Util.face(host, cx, cy, radius, emoteId, alpha)
    local a = alpha or 255
    local skin = { 255, 213, 79 }
    local ink = { 38, 46, 54 }

    host.circle(cx, cy, radius, skin[1], skin[2], skin[3], a)
    host.circle(cx, cy, radius, 0, 0, 0, math.floor(a * 0.10))
    host.circle(cx, cy, radius - 1, skin[1], skin[2], skin[3], a)

    local eyeR = math.max(2, radius * 0.13)
    local eyeX = radius * 0.38
    local eyeY = cy - radius * 0.22
    local wink = emoteId == "wink"

    if wink then
        host.line(cx - eyeX - eyeR, eyeY, cx - eyeX + eyeR, eyeY, math.max(2, radius * 0.07),
            ink[1], ink[2], ink[3], a)
    else
        host.circle(cx - eyeX, eyeY, eyeR, ink[1], ink[2], ink[3], a)
    end
    host.circle(cx + eyeX, eyeY, eyeR, ink[1], ink[2], ink[3], a)

    local mouthY = cy + radius * 0.28
    local width = radius * 0.52
    local stroke = math.max(2, radius * 0.08)

    if emoteId == "sad" then
        host.line(cx - width, mouthY + stroke * 2, cx, mouthY - stroke, stroke, ink[1], ink[2], ink[3], a)
        host.line(cx, mouthY - stroke, cx + width, mouthY + stroke * 2, stroke, ink[1], ink[2], ink[3], a)
    elseif emoteId == "laugh" then
        host.rect(cx - width, mouthY - stroke, width * 2, stroke * 4.5, ink[1], ink[2], ink[3], a, stroke)
        host.rect(cx - width * 0.7, mouthY - stroke, width * 1.4, stroke * 1.2,
            255, 255, 255, a, 1)
    elseif emoteId == "angry" then
        host.line(cx - eyeX - eyeR, eyeY - eyeR * 2.4, cx - eyeX + eyeR, eyeY - eyeR * 1.2, stroke,
            ink[1], ink[2], ink[3], a)
        host.line(cx + eyeX + eyeR, eyeY - eyeR * 2.4, cx + eyeX - eyeR, eyeY - eyeR * 1.2, stroke,
            ink[1], ink[2], ink[3], a)
        host.line(cx - width, mouthY + stroke, cx + width, mouthY + stroke, stroke, ink[1], ink[2], ink[3], a)
    elseif emoteId == "shocked" then
        host.circle(cx, mouthY + stroke, stroke * 1.6, ink[1], ink[2], ink[3], a)
    elseif emoteId == "wink" then
        host.line(cx - width, mouthY, cx + width * 0.2, mouthY - stroke, stroke, ink[1], ink[2], ink[3], a)
        host.line(cx + width * 0.2, mouthY - stroke, cx + width, mouthY - stroke * 2.2, stroke,
            ink[1], ink[2], ink[3], a)
    else
        host.line(cx - width, mouthY - stroke, cx - width * 0.5, mouthY + stroke, stroke,
            ink[1], ink[2], ink[3], a)
        host.line(cx - width * 0.5, mouthY + stroke, cx + width * 0.5, mouthY + stroke, stroke,
            ink[1], ink[2], ink[3], a)
        host.line(cx + width * 0.5, mouthY + stroke, cx + width, mouthY - stroke, stroke,
            ink[1], ink[2], ink[3], a)
    end
end

-- Speech bubble with a pointer, used for the active emote.
function Util.bubble(host, cx, cy, radius, emoteId, alpha)
    local a = alpha or 255
    host.circle(cx, cy + radius * 1.35, radius * 0.22, 255, 255, 255, a)
    host.circle(cx, cy + radius * 1.75, radius * 0.12, 255, 255, 255, a)
    host.circle(cx, cy, radius + 5, 15, 23, 30, math.floor(a * 0.28))
    host.circle(cx, cy, radius + 2, 255, 255, 255, a)
    Util.face(host, cx, cy, radius, emoteId, a)
end

function Util.textWidth(host, text, size, bold)
    local ok, width = pcall(host.measure, text, size, bold)
    if ok and type(width) == "number" then
        return width
    end
    return #tostring(text) * size * 0.55
end

function Util.trim(text)
    return (tostring(text):gsub("^%s+", ""):gsub("%s+$", ""))
end

function Util.utf8Length(text)
    local ok, count = pcall(utf8.len, text)
    if ok and count then
        return count
    end
    return #text
end

function Util.utf8RemoveLast(text)
    if text == "" then
        return text
    end
    local offset = utf8.offset(text, -1)
    if not offset then
        return text:sub(1, -2)
    end
    return text:sub(1, offset - 1)
end

return Util
