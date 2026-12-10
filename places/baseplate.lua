-- BloxBack Test Place
-- Tiny sandbox used to check the engine: spawn, a few blocks, steps and trees.

return {
    name = "BloxBack Test Place",
    creator = "BloxBack Team",
    description = "Super simple test place: flat baseplate, colored blocks and a small tower.",
    skyTop = "#4E9FD4",
    skyBottom = "#CDE8F7",
    ground = "#A4A6A9",
    groundLine = "#B7BABD",
    spawn = { x = 0, y = 0, z = 0, yaw = 0 },
    parts = {
        { name = "Baseplate", x = 0, y = -1, z = 0, sx = 140, sy = 2, sz = 140,
          color = "#A4A6A9", solid = true },

        { name = "SpawnPad", x = 0, y = 0.4, z = 0, sx = 14, sy = 0.8, sz = 14,
          color = "#8E9194", solid = true },

        -- Simple staircase up to the viewing platform.
        { name = "Step1", x = -12, y = 0.5, z = 14, sx = 6, sy = 1, sz = 6,
          color = "#7FB3D5", solid = true },
        { name = "Step2", x = -12, y = 1.5, z = 8, sx = 6, sy = 3, sz = 6,
          color = "#6FA8CE", solid = true },
        { name = "Step3", x = -12, y = 2.5, z = 2, sx = 6, sy = 5, sz = 6,
          color = "#5F9DC7", solid = true },
        { name = "Platform", x = -12, y = 4, z = -8, sx = 12, sy = 8, sz = 12,
          color = "#7A8794", solid = true },

        -- Colored tower in the middle-right.
        { name = "TowerBase", x = 18, y = 3, z = -10, sx = 10, sy = 6, sz = 10,
          color = "#DA291C", solid = true },
        { name = "TowerMid", x = 18, y = 8, z = -10, sx = 7, sy = 4, sz = 7,
          color = "#F5C542", solid = true },
        { name = "TowerTop", x = 18, y = 12, z = -10, sx = 4, sy = 4, sz = 4,
          color = "#00A651", solid = true },

        -- Small parkour blocks.
        { name = "Jump1", x = 8, y = 1, z = 16, sx = 5, sy = 2, sz = 5,
          color = "#3D8BD4", solid = true },
        { name = "Jump2", x = 15, y = 1.5, z = 20, sx = 5, sy = 3, sz = 5,
          color = "#4C9A8E", solid = true },
        { name = "Jump3", x = 22, y = 2, z = 16, sx = 5, sy = 4, sz = 5,
          color = "#C46A4A", solid = true },

        -- Trees around the baseplate.
        { name = "Trunk1", x = -24, y = 3, z = 20, sx = 1.4, sy = 6, sz = 1.4,
          color = "#7A5230", solid = true },
        { name = "Leaves1", x = -24, y = 8, z = 20, sx = 7, sy = 5, sz = 7,
          color = "#3E8E41", solid = false },
        { name = "Trunk2", x = 26, y = 3, z = 22, sx = 1.4, sy = 6, sz = 1.4,
          color = "#7A5230", solid = true },
        { name = "Leaves2", x = 26, y = 8, z = 22, sx = 7, sy = 5, sz = 7,
          color = "#3E8E41", solid = false },
        { name = "Trunk3", x = -28, y = 3, z = -22, sx = 1.4, sy = 6, sz = 1.4,
          color = "#7A5230", solid = true },
        { name = "Leaves3", x = -28, y = 8, z = -22, sx = 7, sy = 5, sz = 7,
          color = "#3E8E41", solid = false },

        -- Boundary markers so the edge of the baseplate is visible.
        { name = "MarkerNorth", x = 0, y = 1.5, z = -66, sx = 30, sy = 3, sz = 2,
          color = "#F5C542", solid = true },
        { name = "MarkerSouth", x = 0, y = 1.5, z = 66, sx = 30, sy = 3, sz = 2,
          color = "#F5C542", solid = true },
        { name = "MarkerEast", x = 66, y = 1.5, z = 0, sx = 2, sy = 3, sz = 30,
          color = "#F5C542", solid = true },
        { name = "MarkerWest", x = -66, y = 1.5, z = 0, sx = 2, sy = 3, sz = 30,
          color = "#F5C542", solid = true },
    },
}