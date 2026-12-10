-- BloxBack Engine test suite.
-- Run from the repository root:  lua tests/run.lua

package.path = "./lua/?.lua;./lua/?/init.lua;./?.lua;" .. package.path

local Harness = require("tests.harness")

local total = 0
local failed = 0

local function test(name, fn)
    total = total + 1
    io.write(string.format("  %-52s", name))
    local ok, err = pcall(fn)
    if ok then
        io.write("ok\n")
    else
        failed = failed + 1
        io.write("FAIL\n")
        io.write("      " .. tostring(err) .. "\n")
    end
end

local function expect(condition, message)
    if not condition then
        error(message or "expectation failed", 2)
    end
end

local function newEngine(place, options)
    local Engine = require("engine")
    local host, api = Harness.new(".")
    options = options or {}
    options.place = place
    local engine = Engine.new(host, options)
    engine:start(1280, 720)
    return engine, host, api
end

print("BloxBack Engine " .. require("engine.config").VERSION .. " tests")

test("starts in the loading state", function()
    local engine = newEngine("baseplate")
    expect(engine:stateName() == "loading", "expected loading, got " .. tostring(engine:stateName()))
end)

test("loads places and enters the playing state", function()
    local engine, _, api = newEngine("baseplate")
    expect(Harness.tickUntilPlaying(engine), "engine never started playing")
    expect(engine.world ~= nil, "world was not built")
    expect(engine.world.place.name == "BloxBack Test Place", "wrong place name")
    expect(api.title ~= nil and api.title:find("BloxBack Test Place") ~= nil, "window title was not set")
end)

test("loads the demo island place", function()
    local engine = newEngine("demo-island")
    expect(Harness.tickUntilPlaying(engine), "demo island did not load")
    expect(engine.world.place.name == "BloxBack Demo Island", "wrong place")
    expect(#engine.world.place.parts > 10, "place parts missing")
end)

test("missing place reports an error instead of crashing", function()
    local engine = newEngine("does-not-exist")
    for _ = 1, 80 do
        Harness.safely(engine.tick, engine, 0.05)
    end
    expect(engine:stateName() == "error", "expected error state")
end)

test("renders a full frame after loading", function()
    local engine, _, api = newEngine("baseplate")
    expect(Harness.tickUntilPlaying(engine), "did not start")
    Harness.safely(engine.draw, engine)
    expect(api.calls.poly > 40, "expected polys for the block world, got " .. api.calls.poly)
    expect(api.calls.rect > 5, "expected HUD rectangles")
end)

test("hud exposes chat and settings in the top-left corner", function()
    local engine, _, api = newEngine("baseplate")
    expect(Harness.tickUntilPlaying(engine), "did not start")
    engine:draw()
    expect(engine:mouseDown(34, 34, 1), "chat button click was not handled")
    expect(engine.ui.chatOpen, "chat did not open from the top-left button")
    Harness.safely(engine.keyDown, engine, "escape")
    engine:mouseDown(81, 34, 1)
    expect(engine.ui.settingsOpen, "settings did not open from the top-left button")
    expect(api.calls.rect > 0, "nothing was drawn")
end)

test("chat sends a message with Enter", function()
    local engine = newEngine("baseplate")
    expect(Harness.tickUntilPlaying(engine), "did not start")
    Harness.safely(engine.keyDown, engine, "/")
    expect(engine.ui.chatOpen, "chat input did not open")
    Harness.safely(engine.text, engine, "hello world")
    expect(engine.ui.chatText == "hello world", "text was not captured")
    Harness.safely(engine.keyDown, engine, "enter")
    local last = engine.chat[#engine.chat]
    expect(last ~= nil and last.text == "hello world", "message missing from chat")
    expect(engine.ui.chatOpen == false, "chat did not close after Enter")
end)

test("U opens the emotions menu and emotes can be selected", function()
    local engine = newEngine("baseplate")
    expect(Harness.tickUntilPlaying(engine), "did not start")
    Harness.safely(engine.keyDown, engine, "u")
    expect(engine.ui.emotionsOpen, "emotions menu did not open on U")
    engine:draw()
    engine:mouseDown(438, 604, 1)
    expect(engine.world.emote == "smile", "emote was not applied")
    Harness.safely(engine.keyDown, engine, "u")
    expect(engine.ui.emotionsOpen == false, "emotions menu did not close on U")
end)

test("/e command triggers an emote", function()
    local engine = newEngine("baseplate")
    expect(Harness.tickUntilPlaying(engine), "did not start")
    engine:sendChat("/e laugh")
    expect(engine.world.emote == "laugh", "emote command failed")
end)

test("settings toggle persists through the host", function()
    local engine, _, api = newEngine("baseplate")
    expect(Harness.tickUntilPlaying(engine), "did not start")
    engine:draw()
    engine:mouseDown(81, 34, 1)
    expect(engine.ui.settingsOpen, "settings did not open")
    engine:draw()
    engine:mouseDown(431, 260, 1)
    expect(engine.ui.showChat == false, "showChat did not toggle")
    expect(api.settings["engine.showChat"] == "0", "preference was not saved")
end)

test("WASD moves the local player", function()
    local engine = newEngine("baseplate")
    expect(Harness.tickUntilPlaying(engine), "did not start")
    local startZ = engine.world.player.z
    Harness.safely(engine.keyDown, engine, "w")
    for _ = 1, 30 do
        Harness.safely(engine.tick, engine, 1 / 60)
    end
    expect(math.abs(engine.world.player.z - startZ) > 1, "player did not move")
end)

test("leaving through settings calls host.quit", function()
    local engine, _, api = newEngine("baseplate")
    expect(Harness.tickUntilPlaying(engine), "did not start")
    engine:draw()
    engine:mouseDown(81, 34, 1)
    expect(engine.ui.settingsOpen, "settings did not open")
    engine:draw()
    engine:mouseDown(781, 497, 1)
    expect(api.quit == true, "quit was not requested")
end)

test("mouse drag rotates the camera", function()
    local engine = newEngine("baseplate")
    expect(Harness.tickUntilPlaying(engine), "did not start")
    local before = engine.world.camera.yaw
    engine:mouseDown(700, 400, 2)
    engine:mouseMoved(800, 400)
    engine:mouseUp()
    expect(math.abs(engine.world.camera.yaw - before) > 0.1, "camera did not rotate")
end)

io.write(string.format("\n%d tests, %d failed\n", total, failed))
if failed > 0 then
    os.exit(1)
end
