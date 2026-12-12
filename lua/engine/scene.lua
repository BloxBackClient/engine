-- Flat-shaded software renderer for the arena and its players.

local Config = require("engine.config")
local Util = require("engine.util")

local Scene = {}

local FACE_SHADE = {
    top = 1.00, south = 0.88, north = 0.80,
    east = 0.72, west = 0.64, bottom = 0.55,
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
        x1 = p1x, y1 = p1y, x2 = p2x, y2 = p2y,
        x3 = p3x, y3 = p3y, x4 = p4x, y4 = p4y,
        depth = depth, r = r, g = g, b = b,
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

local function addAvatar(faces, player, project, showGun)
    local swing = 0
    if player.moving then
        swing = math.sin(player.walk) * 0.55
    end
    local yaw = player.yaw or player.facing or 0
    local fx, fz = math.sin(yaw), math.cos(yaw)
    local rx, rz = math.cos(yaw), -math.sin(yaw)

    addBox(faces, player.x - 0.55 + fx * swing, player.y + 1, player.z - 0.55 + fz * swing,
        1, 2, 1, Config.COLORS.pants, project)
    addBox(faces, player.x + 0.55 - fx * swing, player.y + 1, player.z + 0.55 - fz * swing,
        1, 2, 1, Config.COLORS.pants, project)
    addBox(faces, player.x, player.y + 3, player.z, 2.1, 2, 1.1, Config.COLORS.shirt, project)
    addBox(faces, player.x - 1.55 - fx * swing * 0.8, player.y + 3,
        player.z - 1.55 - fz * swing * 0.8, 1, 2, 1, Config.COLORS.skin, project)
    addBox(faces, player.x + 1.55 + fx * swing * 0.8, player.y + 3,
        player.z + 1.55 + fz * swing * 0.8, 1, 2, 1, Config.COLORS.skin, project)
    addBox(faces, player.x, player.y + 4.75, player.z, 1.4, 1.4, 1.4, Config.COLORS.skin, project)

    if showGun then
        addBox(faces, player.x + rx * 1.3 + fx * 0.8, player.y + 3.3,
            player.z + rz * 1.3 + fz * 0.8, 0.34, 0.34, 1.15, "#2B2F33", project)
    end
end

local function drawGround(host, world, project, width, height)
    local horizonY = height * 0.32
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

local function drawTracers(host, world, project)
    for _, tracer in ipairs(world.tracers) do
        local ax, ay = project(tracer.x1, tracer.y1, tracer.z1)
        local bx, by = project(tracer.x2, tracer.y2, tracer.z2)
        if ax and bx then
            local ttl = math.max(0, tracer.untilTime - world.time) / Config.SHOT_TTL
            host.line(ax, ay, bx, by, 2.2, 255, 220, 120, math.floor(120 + 120 * ttl))
        end
    end
end

local function drawMuzzle(host, world, project)
    if world.time >= world.muzzleUntil then
        return
    end
    local mx, my = project(world.muzzleX, world.muzzleY, world.muzzleZ)
    if mx then
        host.circle(mx, my, 9, 255, 220, 120, 150)
        host.circle(mx, my, 4, 255, 255, 235, 230)
    end
end

local function drawNameTag(host, x, y, z, name, emote, hp, showHealth, project, isLocal)
    local nx, ny = project(x, y, z)
    if not nx then
        return
    end
    local size = 14
    local width = Util.textWidth(host, name, size, true)
    Util.shadowText(host, nx - width * 0.5, ny - size, name, size, "#FFFFFF", true, 235)
    if showHealth then
        local barWidth = 54
        local barHeight = 5
        host.rect(nx - barWidth * 0.5, ny - size - 12, barWidth, barHeight, 0, 0, 0, 150, 2)
        local health = Util.clamp((hp or 0) / Config.PLAYER_HP, 0, 1)
        local r, g, b = 0, 200, 90
        if health < 0.35 then
            r, g, b = 220, 60, 50
        elseif health < 0.7 then
            r, g, b = 240, 200, 60
        end
        host.rect(nx - barWidth * 0.5, ny - size - 12, barWidth * health, barHeight, r, g, b, 240, 2)
    end
    if emote and not isLocal then
        Util.bubble(host, nx, ny - size - 34, 20, emote, 255)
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
    local firstPerson = world.camera.distance <= 7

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

    if not world.player.dead and not firstPerson then
        addAvatar(faces, {
            x = world.player.x, y = world.player.y, z = world.player.z,
            yaw = world.player.facing, walk = world.player.walk,
            moving = world.player.moving,
        }, project, true)
    end

    for _, remote in pairs(world.remotes) do
        if not remote.dead then
            addAvatar(faces, {
                x = remote.x, y = remote.y, z = remote.z,
                yaw = remote.yaw, walk = remote.walk,
                moving = true,
            }, project, true)
        end
    end

    for _, ragdoll in ipairs(world.ragdolls) do
        for _, part in ipairs(ragdoll.parts) do
            addBox(faces, part.x, part.y, part.z, part.sx, part.sy, part.sz, part.color, project)
        end
    end

    table.sort(faces, function(a, b)
        return a.depth > b.depth
    end)
    for _, face in ipairs(faces) do
        host.poly(face.x1, face.y1, face.x2, face.y2, face.x3, face.y3, face.x4, face.y4,
            face.r, face.g, face.b, 255)
    end

    drawTracers(host, world, project)
    drawMuzzle(host, world, project)

    if not world.player.dead then
        drawNameTag(host, world.player.x, world.player.y + 6.2, world.player.z,
            world.username, world:activeEmote(), world.player.hp, false, project, true)
    end
    for _, remote in pairs(world.remotes) do
        if not remote.dead then
            drawNameTag(host, remote.x, remote.y + 6.2, remote.z, remote.name,
                (remote.emote and world.time < remote.emoteUntil) and remote.emote or nil,
                remote.hp, true, project, false)
        end
    end

    if firstPerson and not world.player.dead then
        -- Simple first-person pistol in the bottom-right corner.
        local baseX, baseY = w - 150, h - 40
        host.rect(baseX, baseY - 84, 30, 84, 43, 47, 51, 255, 4)
        host.rect(baseX + 6, baseY - 74, 18, 26, 30, 33, 36, 255, 3)
        host.rect(baseX + 9, baseY - 120, 12, 40, 43, 47, 51, 255, 3)
        host.rect(baseX + 12, baseY - 132, 6, 14, 60, 64, 68, 255, 2)
    end
end

return Scene
