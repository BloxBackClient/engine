-- Flat-shaded software renderer for blocky 2017-style worlds.
-- Everything is drawn through the host primitives so the client only
-- supplies a canvas.

local Config = require("engine.config")
local Util = require("engine.util")

local Scene = {}

local FACE_SHADE = {
    top = 1.00,
    south = 0.88,
    north = 0.80,
    east = 0.72,
    west = 0.64,
    bottom = 0.55,
}

local function pushFace(faces, ax, ay, az, bx, by, bz, cx, cy, cz, dx, dy, dz, color, shade, project)
    local p1x, p1y, p1z = project(ax, ay, az)
    if not p1x then return end
    local p2x, p2y, p2z = project(bx, by, bz)
    if not p2x then return end
    local p3x, p3y, p3z = project(cx, cy, cz)
    if not p3x then return end
    local p4x, p4y, p4z = project(dx, dy, dz)
    if not p4x then return end

    local depth = (p1z + p2z + p3z + p4z) * 0.25
    if depth <= Config.NEAR then return end

    local r, g, b = Util.shade(color, shade)
    faces[#faces + 1] = {
        x1 = p1x, y1 = p1y,
        x2 = p2x, y2 = p2y,
        x3 = p3x, y3 = p3y,
        x4 = p4x, y4 = p4y,
        depth = depth,
        r = r, g = g, b = b,
    }
end

local function addBox(faces, cx, cy, cz, sx, sy, sz, color, project)
    local x1, x2 = cx - sx * 0.5, cx + sx * 0.5
    local y1, y2 = cy - sy * 0.5, cy + sy * 0.5
    local z1, z2 = cz - sz * 0.5, cz + sz * 0.5

    pushFace(faces, x1, y2, z1, x2, y2, z1, x2, y2, z2, x1, y2, z2, color, FACE_SHADE.top, project)
    pushFace(faces, x1, y1, z2, x2, y1, z2, x2, y2, z2, x1, y2, z2, color, FACE_SHADE.south, project)
    pushFace(faces, x2, y1, z1, x1, y1, z1, x1, y2, z1, x2, y2, z1, color, FACE_SHADE.north, project)
    pushFace(faces, x2, y1, z2, x2, y1, z1, x2, y2, z1, x2, y2, z2, color, FACE_SHADE.east, project)
    pushFace(faces, x1, y1, z1, x1, y1, z2, x1, y2, z2, x1, y2, z1, color, FACE_SHADE.west, project)
    pushFace(faces, x1, y1, z1, x2, y1, z1, x2, y1, z2, x1, y1, z2, color, FACE_SHADE.bottom, project)
end

local function addAvatar(faces, player, project)
    local swing = 0
    if player.moving then
        swing = math.sin(player.walk) * 0.55
    end
    local yaw = player.facing
    local fx, fz = math.sin(yaw), math.cos(yaw)

    -- Limbs are shifted along the facing axis to fake a walk cycle.
    addBox(faces, player.x - 0.55 + fx * swing, player.y + 1, player.z - 0.55 + fz * swing,
        1, 2, 1, Config.COLORS.pants, project)
    addBox(faces, player.x + 0.55 - fx * swing, player.y + 1, player.z + 0.55 - fz * swing,
        1, 2, 1, Config.COLORS.pants, project)

    addBox(faces, player.x, player.y + 3, player.z, 2.1, 2, 1.1, Config.COLORS.shirt, project)

    addBox(faces, player.x - 1.55 - fx * swing * 0.8, player.y + 3, player.z - 1.55 - fz * swing * 0.8,
        1, 2, 1, Config.COLORS.skin, project)
    addBox(faces, player.x + 1.55 + fx * swing * 0.8, player.y + 3, player.z + 1.55 + fz * swing * 0.8,
        1, 2, 1, Config.COLORS.skin, project)

    addBox(faces, player.x, player.y + 4.75, player.z, 1.4, 1.4, 1.4, Config.COLORS.skin, project)
end

local function drawGround(host, world, project, width, height)
    local horizonY = height * 0.32
    -- A point on the ground plane far along the view direction.
    local yaw = world.camera.yaw
    local farX = math.sin(yaw) * 3000
    local farZ = math.cos(yaw) * 3000
    local hx, hy = project(world.player.x + farX, 0, world.player.z + farZ)
    if hx then
        horizonY = Util.clamp(hy, -height, height)
    end

    local groundHeight = height - horizonY
    if groundHeight <= 1 then
        return
    end

    local gr, gg, gb = Util.rgb(world.place.ground)
    local dr, dg, db = Util.shade(world.place.ground, 0.92)
    host.gradient(0, horizonY, width, groundHeight, dr, dg, db, gr, gg, gb)

    local lineR, lineG, lineB = Util.rgb(world.place.groundLine)
    local px, pz = world.player.x, world.player.z
    local extent = 112
    local cell = 16

    local function line(x1, z1, x2, z2)
        local ax, ay = project(x1, 0.02, z1)
        local bx, by = project(x2, 0.02, z2)
        if ax and bx then
            host.line(ax, ay, bx, by, 1.4, lineR, lineG, lineB, 110)
        end
    end

    local baseX = math.floor(px / cell) * cell
    local baseZ = math.floor(pz / cell) * cell

    for i = -7, 7 do
        local x = baseX + i * cell
        for seg = -7, 6 do
            local z1 = baseZ + seg * cell
            local z2 = z1 + cell
            if z2 > pz - extent and z1 < pz + extent then
                line(x, z1, x, z2)
            end
        end
    end
    for i = -7, 7 do
        local z = baseZ + i * cell
        for seg = -7, 6 do
            local x1 = baseX + seg * cell
            local x2 = x1 + cell
            if x2 > px - extent and x1 < px + extent then
                line(x1, z, x2, z)
            end
        end
    end
end

function Scene.render(host, world, width, height)
    local w = width or 1280
    local h = height or 720

    local topR, topG, topB = Util.rgb(world.place.skyTop)
    local botR, botG, botB = Util.rgb(world.place.skyBottom)
    host.gradient(0, 0, w, h, topR, topG, topB, botR, botG, botB)

    local eye, dir, right, up = world:cameraBasis()
    local focal = h * 1.05

    local function project(x, y, z)
        local vx, vy, vz = x - eye.x, y - eye.y, z - eye.z
        local depth = vx * dir.x + vy * dir.y + vz * dir.z
        if depth < Config.NEAR then
            return nil
        end
        local sx = vx * right.x + vy * right.y + vz * right.z
        local sy = vx * up.x + vy * up.y + vz * up.z
        local f = focal / depth
        return w * 0.5 + sx * f, h * 0.5 - sy * f, depth
    end

    drawGround(host, world, project, w, h)

    local faces = {}
    for _, part in ipairs(world.place.parts) do
        addBox(faces, part.x, part.y, part.z, part.sx, part.sy, part.sz, part.color, project)
    end
    addAvatar(faces, world.player, project)

    table.sort(faces, function(a, b)
        return a.depth > b.depth
    end)

    for _, face in ipairs(faces) do
        host.poly(face.x1, face.y1, face.x2, face.y2, face.x3, face.y3, face.x4, face.y4,
            face.r, face.g, face.b, 255)
    end

    -- Name tag and floating emote above the avatar.
    local headY = world.player.y + 6.2
    local nx, ny = project(world.player.x, headY, world.player.z)
    if nx then
        local label = world.username
        local size = 14
        local textW = Util.textWidth(host, label, size, true)
        Util.shadowText(host, nx - textW * 0.5, ny - size, label, size, "#FFFFFF", true, 235)

        local emote = world:activeEmote()
        if emote then
            local progress = (world.time - world.emoteStarted) / Config.EMOTE_SECONDS
            local alpha = 255
            if progress > 0.8 then
                alpha = math.floor(255 * (1 - (progress - 0.8) / 0.2))
            end
            local bx, by = project(world.player.x, headY + 2.4, world.player.z)
            if bx then
                Util.bubble(host, bx, by, 24, emote, Util.clamp(alpha, 0, 255))
            end
        end
    end
end

return Scene