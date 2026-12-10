-- Place loading. A place is a Lua file (see places/*.lua) that returns a
-- table describing the world. The engine sandbox-loads it so place files
-- cannot touch the engine or host.

local Place = {}

local function geomValid(number)
    return type(number) == "number" and number == number -- not NaN
end

local function normalizePart(raw, index)
    local part = {
        x = geomValid(raw.x) and raw.x or 0,
        y = geomValid(raw.y) and raw.y or 0,
        z = geomValid(raw.z) and raw.z or 0,
        sx = geomValid(raw.sx) and math.abs(raw.sx) or 1,
        sy = geomValid(raw.sy) and math.abs(raw.sy) or 1,
        sz = geomValid(raw.sz) and math.abs(raw.sz) or 1,
        color = type(raw.color) == "string" and raw.color or "#A4A6A9",
        name = type(raw.name) == "string" and raw.name or ("Part " .. index),
        solid = raw.solid ~= false,
        bump = raw.bump == true,
    }
    if part.sx < 0.1 then part.sx = 0.1 end
    if part.sy < 0.1 then part.sy = 0.1 end
    if part.sz < 0.1 then part.sz = 0.1 end
    return part
end

function Place.load(id, readSource)
    local source, readError = readSource(id)
    if not source then
        return nil, readError or ("Place '" .. id .. "' not found")
    end

    local chunk, loadError = load(source, "@places/" .. id .. ".lua", "t", {})
    if not chunk then
        return nil, ("Place '" .. id .. "' failed to compile: " .. tostring(loadError))
    end

    local ok, data = pcall(chunk)
    if not ok then
        return nil, ("Place '" .. id .. "' failed to run: " .. tostring(data))
    end
    if type(data) ~= "table" then
        return nil, ("Place '" .. id .. "' did not return a table")
    end

    local parts = {}
    if type(data.parts) == "table" then
        for index, raw in ipairs(data.parts) do
            if type(raw) == "table" then
                parts[#parts + 1] = normalizePart(raw, index)
            end
        end
    end
    table.sort(parts, function(a, b)
        return a.sy > b.sy
    end)

    local spawn = data.spawn
    if type(spawn) ~= "table" then
        spawn = { x = 0, y = 0, z = 0 }
    end

    return {
        id = id,
        name = type(data.name) == "string" and data.name or id,
        creator = type(data.creator) == "string" and data.creator or "BloxBack",
        description = type(data.description) == "string" and data.description or "",
        skyTop = type(data.skyTop) == "string" and data.skyTop or "#5AA9DB",
        skyBottom = type(data.skyBottom) == "string" and data.skyBottom or "#CFE9F7",
        ground = type(data.ground) == "string" and data.ground or "#A4A6A9",
        groundLine = type(data.groundLine) == "string" and data.groundLine or "#B4B7BA",
        spawn = { x = spawn.x or 0, y = spawn.y or 0, z = spawn.z or 0 },
        spawnYaw = geomValid(spawn.yaw) and spawn.yaw or 0,
        parts = parts,
    }
end

return Place