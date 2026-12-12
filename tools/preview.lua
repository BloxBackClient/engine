-- Headless SVG preview: renders one engine frame into an SVG file.
-- Run: lua tools/preview.lua [place] [state] [out.svg]
-- state: playing | loading | emotions | settings

package.path = "./lua/?.lua;./lua/?/init.lua;./?.lua;" .. package.path

local placeId = arg[1] or "baseplate"
local state = arg[2] or "playing"
local output = arg[3] or "preview.svg"

local W, H = 1280, 720
local defs = {}
local clipDefs = {}
local body = {}
local clipStack = {}
local clipCounter = 0
local gradientCounter = 0
local measureScale = 0.56

local function esc(text)
    text = tostring(text)
    text = text:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"):gsub('"', "&quot;")
    return text
end

local function colorAttrs(r, g, b, a)
    return string.format('fill="rgb(%d,%d,%d)" fill-opacity="%.3f"', r or 0, g or 0, b or 0, (a or 255) / 255)
end

local host = {}
local recorded = {}

function host.now() return os.clock() end
function host.setTitle() end
function host.quit() end
function host.setting_get(_, fallback) return fallback end
function host.setting_set() end
function host.readplace(id)
    local file = io.open("places/" .. id .. ".lua", "r")
    if not file then return nil, "not found" end
    local src = file:read("*a")
    file:close()
    return src
end
function host.clear() end
function host.measure(text, size)
    return #tostring(text) * (size or 12) * measureScale
end

local function openClip(x, y, w, h)
    clipCounter = clipCounter + 1
    local id = "clip" .. clipCounter
    clipDefs[#clipDefs + 1] = string.format(
        '<clipPath id="%s"><rect x="%.1f" y="%.1f" width="%.1f" height="%.1f"/></clipPath>',
        id, x, y, math.max(0, w), math.max(0, h))
    body[#body + 1] = '<g clip-path="url(#' .. id .. ')">'
    clipStack[#clipStack + 1] = true
end

function host.clip(x, y, w, h) openClip(x, y, w, h) end
function host.clipOff()
    if #clipStack > 0 then
        clipStack[#clipStack] = nil
        body[#body + 1] = "</g>"
    end
end

function host.rect(x, y, w, h, r, g, b, a, radius)
    if w < 0 or h < 0 then return end
    body[#body + 1] = string.format(
        '<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="%.1f" %s/>',
        x, y, w, h, radius or 0, colorAttrs(r, g, b, a))
end

function host.circle(cx, cy, radius, r, g, b, a)
    body[#body + 1] = string.format('<circle cx="%.1f" cy="%.1f" r="%.1f" %s/>',
        cx, cy, radius, colorAttrs(r, g, b, a))
end

function host.line(x1, y1, x2, y2, width, r, g, b, a)
    body[#body + 1] = string.format(
        '<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="rgb(%d,%d,%d)" stroke-opacity="%.3f" stroke-width="%.1f" stroke-linecap="round"/>',
        x1, y1, x2, y2, r or 0, g or 0, b or 0, (a or 255) / 255, width or 1)
end

function host.poly(x1, y1, x2, y2, x3, y3, x4, y4, r, g, b, a)
    body[#body + 1] = string.format(
        '<polygon points="%.1f,%.1f %.1f,%.1f %.1f,%.1f %.1f,%.1f" %s/>',
        x1, y1, x2, y2, x3, y3, x4, y4, colorAttrs(r, g, b, a))
end

function host.text(x, y, text, size, r, g, b, a, bold)
    if text == nil or text == "" then return end
    size = size or 12
    local weight = bold and 'font-weight="700"' or 'font-weight="400"'
    body[#body + 1] = string.format(
        '<text x="%.1f" y="%.1f" font-family="Segoe UI, Source Sans 3, sans-serif" font-size="%.1f" %s fill="rgb(%d,%d,%d)" fill-opacity="%.3f">%s</text>',
        x, y + size * 0.84, size, weight, r or 0, g or 0, b or 0, (a or 255) / 255, esc(text))
end

function host.gradient(x, y, w, h, r1, g1, b1, r2, g2, b2)
    if w <= 0 or h <= 0 then return end
    gradientCounter = gradientCounter + 1
    local id = "grad" .. gradientCounter
    defs[#defs + 1] = string.format(
        '<linearGradient id="%s" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="rgb(%d,%d,%d)"/><stop offset="1" stop-color="rgb(%d,%d,%d)"/></linearGradient>',
        id, r1, g1, b1, r2, g2, b2)
    body[#body + 1] = string.format(
        '<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="url(#%s)"/>', x, y, w, h, id)
end

local Engine = require("engine")
local engine = Engine.new(host, { place = placeId, username = "JunDevX", clientVersion = "1.0.2" })
engine:start(W, H)

if state == "loading" then
    for _ = 1, 11 do
        engine:tick(0.06)
    end
else
    for _ = 1, 60 do
        engine:tick(0.05)
        if engine:stateName() == "playing" then break end
    end
end

if state == "emotions" then
    engine:keyDown("u")
elseif state == "settings" then
    engine:draw()
    engine:mouseDown(81, 34, 1)
elseif state == "console" then
    engine.console:setEnabled(true)
    engine:keyDown("`")
    engine:sendChat("gg")
    engine.console.input = "fpsshow 1"
    engine.console:run()
    engine.console:log("action", "Игрок Host убит: Bot")
    engine.console:log("error", "Пример ошибки")
    engine.console:log("warn", "fpsshow = 1")
elseif state == "error" then
    engine:showError("ban")
end

engine:draw()

while #clipStack > 0 do
    clipStack[#clipStack] = nil
    body[#body + 1] = "</g>"
end

local svg = {
    string.format('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">', W, H, W, H),
    "<defs>", table.concat(defs, "\n"), table.concat(clipDefs, "\n"), "</defs>",
    table.concat(body, "\n"),
    "</svg>",
}

local content = table.concat(svg, "\n")
if type(writeFile) == "function" then
    writeFile(output, content)
else
    local file = assert(io.open(output, "w"))
    file:write(content)
    file:close()
end
print("wrote " .. output .. " (" .. #body .. " primitives)")
