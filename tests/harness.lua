-- Headless host used by the test suite. It captures draw calls and exposes
-- the same surface as the real Qt host, so engine logic runs anywhere Lua
-- runs.

local Harness = {}

function Harness.new(root)
    root = root or "."
    local api = {
        settings = {},
        calls = { draw = 0, rect = 0, poly = 0, circle = 0, line = 0, gradient = 0 },
        title = nil,
        quit = false,
    }

    local host = {}

    function host.now()
        return 0
    end

    function host.setTitle(value)
        api.title = value
    end

    function host.quit()
        api.quit = true
    end

    function host.setting_get(key, fallback)
        if api.settings[key] == nil then
            return fallback
        end
        return api.settings[key]
    end

    function host.setting_set(key, value)
        api.settings[key] = value
    end

    function host.readplace(id)
        local path = root .. "/places/" .. tostring(id) .. ".lua"
        local file = io.open(path, "r")
        if not file then
            return nil, "place not found: " .. id
        end
        local source = file:read("*a")
        file:close()
        return source
    end

    function host.clear()
        api.calls.draw = api.calls.draw + 1
        api.calls.rect = api.calls.rect + 1
    end

    function host.gradient()
        api.calls.gradient = api.calls.gradient + 1
        api.calls.draw = api.calls.draw + 1
    end

    function host.rect() api.calls.rect = api.calls.rect + 1 end
    function host.text() api.calls.text = (api.calls.text or 0) + 1 end
    function host.poly() api.calls.poly = api.calls.poly + 1 end
    function host.circle() api.calls.circle = api.calls.circle + 1 end
    function host.line() api.calls.line = api.calls.line + 1 end
    function host.clip() end
    function host.clipOff() end
    function host.measure(text, size, bold)
        return #tostring(text) * (size or 12) * 0.55
    end

    return host, api
end

local function safely(operation, ...)
    local ok, result = pcall(operation, ...)
    assert(ok, tostring(result))
    return result
end

local function tickUntilPlaying(engine, maxTicks)
    local ticks = maxTicks or 200
    for _ = 1, ticks do
        safely(engine.tick, engine, 0.05)
        if engine:stateName() == "playing" then
            return true
        end
    end
    return false
end

Harness.safely = safely
Harness.tickUntilPlaying = tickUntilPlaying

return Harness
