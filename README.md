# BloxBack Engine

**v1.0.0** · Lua 5.4 · MIT

Игровое ядро клиента BloxBack: загрузка плейса, блочный мир, пистолет,
ragdoll-физика, чат, эмоции, консоль разработчика и локальная сеть.
Ядро не знает, где запущено: клиент даёт ему `host` с примитивами рисования,
вводом и транспортом.

```
lua/engine/     init, config, place, world, scene, hud, console, net, util
places/         arena (один ровный плейс), baseplate, demo-island
tests/          headless-тесты на фейковом host
tools/          preview.lua — рендер кадра в SVG
docs/API.md     контракт host ↔ engine
```

## Возможности

- **Прогрузка плейсов** — экран загрузки с прогрессом, затем арена.
- **Арена** — одна ровная поверхность 240×240.
- **Пистолет** — один у каждого, hitscan, трассеры, отдача, урон 34,
  здоровье 100, смерть с ragdoll и возрождение через 3 секунды.
- **Камера** — ПКМ-вращение, колесо мыши 6–22 студов (как в Roblox).
- **Чат** — панель в левом верхнем углу, команды `/e`, `/clear`, `/help`.
- **Настройки по Esc** — чат, список игроков, чувствительность камеры,
  раздел «Другое» с консолью разработчика, кнопка закрытия плейса.
- **Эмоции по U** — шесть лиц, всплывают над аватаром и пишутся в чат.
- **Консоль разработчика** — включается в настройках, открывается на `~`:
  логи, цвета, `exit`, `fpsshow 1/0`, `kick`, `ban`, `get <error>`.
- **Локальная сеть** — сообщения состояния, чат, эмоции, выстрелы, урон и
  смерти; сервер релеит их между игроками.

## Управление

`WASD` — движение, `Shift` — бег, `Space` — прыжок, `ЛКМ` — выстрел,
`ПКМ` — камера, колесо — зум, `U` — эмоции, `/` — чат, `Esc` — настройки,
`~` — консоль.

## Быстрый старт

```bash
lua5.4 tests/run.lua
lua5.4 tools/preview.lua arena playing preview.svg
```

## Плейс

```lua
return {
    name = "BloxBack Arena",
    creator = "BloxBack Team",
    spawn = { x = 0, y = 0, z = 0, yaw = 0 },
    parts = {
        { x = 0, y = -1, z = 0, sx = 240, sy = 2, sz = 240,
          color = "#9EA1A5", solid = true },
    },
}
```

Плейс исполняется в пустом окружении: только литералы.

## Встраивание

Клиент кладёт `lua/` и `places/` в Qt-ресурсы под префиксом `/engine`,
регистрирует `package.searcher` и вызывает:

```lua
local Engine = require("engine")
local engine = Engine.new(host, { place = "arena", username = "Player", mode = "host" })
engine:start(1280, 720)
```

Сетевые сообщения клиент передаёт через `engine:netPeer(id, line)`,
`engine:netServerLine(line)`, `engine:netSystem(kind, a, b)` и
`engine:netClosed(code, reason)`.

## Лицензия

MIT, см. `LICENSE`.
