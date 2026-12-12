-- BloxBack Arena
-- One flat surface. That is the whole map.

return {
    name = "BloxBack Arena",
    creator = "BloxBack Team",
    description = "Ровная арена: один пистолет в инвентаре, локальные серверы.",
    skyTop = "#4E9FD4",
    skyBottom = "#CDE8F7",
    ground = "#9EA1A5",
    groundLine = "#B6B9BD",
    spawn = { x = 0, y = 0, z = 0, yaw = 0 },
    parts = {
        { name = "Arena", x = 0, y = -1, z = 0, sx = 240, sy = 2, sz = 240,
          color = "#9EA1A5", solid = true },
    },
}
