-- BloxBack Demo Island
-- The showcase place: grass, a spawn plaza, a red bridge and a small hut.

return {
    name = "BloxBack Demo Island",
    creator = "BloxBack Team",
    description = "Showcase island with a red bridge, spawn plaza and a couple of secrets.",
    skyTop = "#6FC3EF",
    skyBottom = "#E9F7FD",
    ground = "#78B96A",
    groundLine = "#8ED07B",
    spawn = { x = 0, y = 0.4, z = 8, yaw = 3.14159 },
    parts = {
        { name = "SpawnPlaza", x = 0, y = 0.2, z = 4, sx = 26, sy = 0.8, sz = 22,
          color = "#C9C3B4", solid = true },
        { name = "PlazaTrim", x = 0, y = 0.3, z = -8, sx = 26, sy = 0.9, sz = 2,
          color = "#A8A294", solid = true },

        -- Red bridge heading north.
        { name = "BridgeDeck", x = 0, y = 2, z = -24, sx = 8, sy = 0.8, sz = 26,
          color = "#C0392B", solid = true },
        { name = "BridgeRailL", x = -4.2, y = 3, z = -24, sx = 0.8, sy = 2, sz = 26,
          color = "#A93226", solid = true },
        { name = "BridgeRailR", x = 4.2, y = 3, z = -24, sx = 0.8, sy = 2, sz = 26,
          color = "#A93226", solid = true },
        { name = "BridgePostL1", x = -4.2, y = 4.4, z = -12, sx = 1.2, sy = 4, sz = 1.2,
          color = "#8E2A20", solid = true },
        { name = "BridgePostL2", x = -4.2, y = 4.4, z = -36, sx = 1.2, sy = 4, sz = 1.2,
          color = "#8E2A20", solid = true },
        { name = "BridgePostR1", x = 4.2, y = 4.4, z = -12, sx = 1.2, sy = 4, sz = 1.2,
          color = "#8E2A20", solid = true },
        { name = "BridgePostR2", x = 4.2, y = 4.4, z = -36, sx = 1.2, sy = 4, sz = 1.2,
          color = "#8E2A20", solid = true },

        -- River under the bridge (decor only).
        { name = "River", x = 0, y = -0.2, z = -24, sx = 60, sy = 0.4, sz = 70,
          color = "#3E8EC4", solid = false },
        { name = "RiverBankL", x = -33, y = 0.1, z = -24, sx = 6, sy = 0.6, sz = 74,
          color = "#C2B280", solid = true },
        { name = "RiverBankR", x = 33, y = 0.1, z = -24, sx = 6, sy = 0.6, sz = 74,
          color = "#C2B280", solid = true },

        -- Small hut on the east side.
        { name = "HutFloor", x = 32, y = 0.5, z = 18, sx = 14, sy = 1, sz = 14,
          color = "#B08968", solid = true },
        { name = "HutWallBack", x = 32, y = 3, z = 25, sx = 14, sy = 5, sz = 1,
          color = "#D2B48C", solid = true },
        { name = "HutWallLeft", x = 25.5, y = 3, z = 18, sx = 1, sy = 5, sz = 14,
          color = "#D2B48C", solid = true },
        { name = "HutWallRight", x = 38.5, y = 3, z = 18, sx = 1, sy = 5, sz = 14,
          color = "#D2B48C", solid = true },
        { name = "HutRoof", x = 32, y = 6, z = 18, sx = 16, sy = 1.2, sz = 16,
          color = "#8E5A3C", solid = true },

        -- Trees.
        { name = "TrunkA", x = -20, y = 3, z = 20, sx = 1.6, sy = 6, sz = 1.6,
          color = "#7A5230", solid = true },
        { name = "LeavesA", x = -20, y = 8.2, z = 20, sx = 8, sy = 6, sz = 8,
          color = "#3E8E41", solid = false },
        { name = "TrunkB", x = 20, y = 3, z = -2, sx = 1.6, sy = 6, sz = 1.6,
          color = "#7A5230", solid = true },
        { name = "LeavesB", x = 20, y = 8.2, z = -2, sx = 8, sy = 6, sz = 8,
          color = "#3E8E41", solid = false },
        { name = "TrunkC", x = -16, y = 3, z = -14, sx = 1.6, sy = 6, sz = 1.6,
          color = "#7A5230", solid = true },
        { name = "LeavesC", x = -16, y = 8.2, z = -14, sx = 8, sy = 6, sz = 8,
          color = "#3E8E41", solid = false },

        -- Secret block hidden behind the north bridge post.
        { name = "Secret", x = -10, y = 2.5, z = -40, sx = 3, sy = 3, sz = 3,
          color = "#F5C542", solid = true },

        { name = "SignFrame", x = 0, y = 2, z = 12, sx = 8, sy = 3, sz = 1,
          color = "#5B4636", solid = true },
        { name = "SignBoard", x = 0, y = 2.2, z = 12.6, sx = 7, sy = 2.2, sz = 0.3,
          color = "#E9D8A6", solid = false },
    },
}