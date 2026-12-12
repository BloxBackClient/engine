-- BloxBack Engine test suite.
-- Run from the repository root:  lua5.4 tests/run.lua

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
    local engine = newEngine("arena")
    expect(engine:stateName() == "loading", "expected loading")
end)

test("loads the arena and enters the playing state", function()
    local engine, _, api = newEngine("arena")
    expect(Harness.tickUntilPlaying(engine), "engine never started playing")
    expect(engine.world ~= nil, "world was not built")
    expect(engine.world.place.name == "BloxBack Arena", "wrong place name")
    expect(#engine.world.place.parts == 1, "arena must be a single flat surface")
    expect(api.title ~= nil and api.title:find("BloxBack Arena") ~= nil, "title missing")
end)

test("missing place reports a prop error", function()
    local engine = newEngine("does-not-exist")
    for _ = 1, 80 do
        Harness.safely(engine.tick, engine, 0.05)
    end
    expect(engine:stateName() == "error", "expected error state")
    expect(engine.errorSpec and engine.errorSpec.code == "WLERROR", "expected WLERROR")
end)

test("renders a full frame", function()
    local engine, _, api = newEngine("arena")
    expect(Harness.tickUntilPlaying(engine), "did not start")
    Harness.safely(engine.draw, engine)
    expect(api.calls.poly > 6, "expected world polys")
end)

test("chat and settings buttons live in the top-left corner", function()
    local engine = newEngine("arena")
    expect(Harness.tickUntilPlaying(engine), "did not start")
    engine:draw()
    engine:mouseDown(34, 34, 1)
    expect(engine.ui.chatOpen, "chat did not open")
    Harness.safely(engine.keyDown, engine, "escape")
    engine:draw()
    engine:mouseDown(81, 34, 1)
    expect(engine.ui.settingsOpen, "settings did not open")
end)

test("chat sends and logs messages", function()
    local engine = newEngine("arena")
    expect(Harness.tickUntilPlaying(engine), "did not start")
    Harness.safely(engine.keyDown, engine, "/")
    Harness.safely(engine.text, engine, "hello")
    Harness.safely(engine.keyDown, engine, "enter")
    local last = engine.chat[#engine.chat]
    expect(last and last.text == "hello", "message missing")
end)

test("U opens emotions and they can be selected", function()
    local engine = newEngine("arena")
    expect(Harness.tickUntilPlaying(engine), "did not start")
    Harness.safely(engine.keyDown, engine, "u")
    expect(engine.ui.emotionsOpen, "emotions did not open")
    engine:draw()
    engine:mouseDown(438, 604, 1)
    expect(engine.world.player.emote == "smile", "emote was not applied")
end)

test("wheel zooms the camera", function()
    local engine = newEngine("arena")
    expect(Harness.tickUntilPlaying(engine), "did not start")
    local before = engine.world.camera.distance
    engine:wheel(240)
    expect(engine.world.camera.distance > before, "camera did not zoom")
end)

test("pistol shoots and hits a remote player", function()
    local engine = newEngine("arena")
    expect(Harness.tickUntilPlaying(engine), "did not start")
    engine.world:addRemote(7, "Bot")
    engine.world.remotes[7].x = 0
    engine.world.remotes[7].y = 0
    engine.world.remotes[7].z = 12
    engine.world.camera.yaw = 0
    local target = engine.world:shoot(nil)
    expect(target == 7, "shot did not hit the bot")
    expect(#engine.world.tracers > 0, "no tracer")
end)

test("death spawns a ragdoll and respawns", function()
    local engine = newEngine("arena")
    expect(Harness.tickUntilPlaying(engine), "did not start")
    engine.world:localDied("PROP")
    expect(#engine.world.ragdolls == 1, "ragdoll missing")
    expect(engine.world.player.dead, "player should be dead")
    for _ = 1, 90 do
        Harness.safely(engine.tick, engine, 0.05)
    end
    expect(not engine.world.player.dead, "player did not respawn")
end)

test("developer console is gated by settings", function()
    local engine = newEngine("arena")
    expect(Harness.tickUntilPlaying(engine), "did not start")
    Harness.safely(engine.keyDown, engine, "`")
    expect(engine.console:active() == false, "console opened while disabled")
    engine.console:setEnabled(true)
    Harness.safely(engine.keyDown, engine, "`")
    expect(engine.console:active(), "console did not open")
    Harness.safely(engine.text, engine, "fpsshow 1")
    Harness.safely(engine.keyDown, engine, "enter")
    expect(engine.showFps == true, "fpsshow command failed")
end)

test("console chat logging uses colors", function()
    local engine = newEngine("arena")
    expect(Harness.tickUntilPlaying(engine), "did not start")
    engine.console:setEnabled(true)
    engine:sendChat("gg")
    local found
    for _, line in ipairs(engine.console.lines) do
        if line.text:find("gg") then
            found = line
        end
    end
    expect(found ~= nil, "chat was not logged")
    expect(found.color == require("engine.config").CONSOLE_COLORS.chat, "wrong chat color")
end)

test("get properr shows the place error", function()
    local engine = newEngine("arena")
    expect(Harness.tickUntilPlaying(engine), "did not start")
    engine.console:setEnabled(true)
    engine.console.input = "get properr"
    engine.console:run()
    expect(engine:stateName() == "error", "error screen missing")
    expect(engine.errorSpec.code == "WLERROR", "wrong error code")
end)

test("host relays chat and tracks peers", function()
    local engine = newEngine("arena", { mode = "host", username = "Host" })
    expect(Harness.tickUntilPlaying(engine), "did not start")
    engine:netSystem("peer_joined", 3, "Friend")
    expect(engine.net.peers[3] == "Friend", "peer not tracked")
    engine:netPeer(3, "c|hi")
    local found
    for _, message in ipairs(engine.chat) do
        if message.author == "Friend" and message.text == "hi" then
            found = true
        end
    end
    expect(found, "relayed chat missing")
end)

test("kick removes a peer through the host API", function()
    local engine = newEngine("arena", { mode = "host", username = "Host" })
    expect(Harness.tickUntilPlaying(engine), "did not start")
    engine:netSystem("peer_joined", 4, "Troll")
    local ok = engine.net:kickByName("Troll", "spam", "KICK")
    expect(ok, "kick failed")
end)

test("network close maps to a connection error", function()
    local engine = newEngine("arena", { mode = "client" })
    expect(Harness.tickUntilPlaying(engine), "did not start")
    engine:netClosed("502", "connection refused")
    expect(engine:stateName() == "error", "error state missing")
    expect(engine.errorSpec.code == "502", "wrong error code")
end)

io.write(string.format("\n%d tests, %d failed\n", total, failed))
if failed > 0 then
    os.exit(1)
end
