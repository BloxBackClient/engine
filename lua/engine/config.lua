-- BloxBack Engine 1.0.0
-- Central configuration: version, palette, emotes and UI constants.

local Config = {}

Config.VERSION = "1.0.0"
Config.API = 1
Config.DEFAULT_PLACE = "baseplate"
Config.CHAT_LIMIT = 80
Config.CHAT_MAX_INPUT = 120
Config.NEAR = 0.4
Config.TITLE_SECONDS = 6
Config.EMOTE_SECONDS = 4

Config.COLORS = {
    text = "#FFFFFF",
    textMuted = "#C8D3DE",
    textDark = "#22303C",
    hud = "#101820",
    panel = "#161F28",
    panelLight = "#1F2C39",
    accent = "#00A2FF",
    accentDark = "#0076BD",
    green = "#00A651",
    red = "#DA291C",
    blue = "#2F7EC4",
    gold = "#F5C542",
    white = "#FFFFFF",
    shadow = "#000000",
    skyTop = "#5AA9DB",
    skyBottom = "#CFE9F7",
    ground = "#A4A6A9",
    groundDark = "#8E9093",
    groundLine = "#B4B7BA",
    chat = "#0B1218",
    bubble = "#FFFFFF",
    skin = "#F1C27D",
    shirt = "#0F62A6",
    pants = "#38424E",
}

Config.EMOTES = {
    { id = "smile", label = "Smile", mouth = "smile" },
    { id = "sad", label = "Sad", mouth = "frown" },
    { id = "laugh", label = "Laugh", mouth = "open" },
    { id = "angry", label = "Angry", mouth = "grit" },
    { id = "wink", label = "Wink", mouth = "smirk" },
    { id = "shocked", label = "Shocked", mouth = "o" },
}

Config.TIPS = {
    "Press U to open the emotions menu.",
    "Use WASD to move and Space to jump.",
    "Drag with the mouse to look around.",
    "Press / to open chat and type a message.",
    "Press Esc to close menus or leave the place.",
    "The gear button in the top-left corner opens settings.",
    "Try /e wave? Only six emotions are in this build.",
}

Config.LOAD_PHASES = {
    { at = 0.00, label = "Joining place" },
    { at = 0.35, label = "Loading place data" },
    { at = 0.62, label = "Building world" },
    { at = 0.86, label = "Starting engine" },
}

Config.LOAD_SECONDS = 1.6

return Config
