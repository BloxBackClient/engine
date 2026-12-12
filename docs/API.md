# Engine API 1.0.0

Ядро вызывается из клиента (C++/Qt) и рисует только через `host`.
Строки — UTF-8. Цвета передаются четырьмя числами `r, g, b, a` (0–255).

## Методы движка

| Метод | Описание |
|---|---|
| `Engine.new(host, options)` | Создаёт движок. `options.place`, `options.username`, `options.clientVersion`. |
| `engine:start(w, h)` | Запускает загрузку плейса из `options.place`. |
| `engine:resize(w, h)` | Новый размер области рисования. |
| `engine:tick(dt)` | Шаг симуляции в секундах. |
| `engine:draw()` | Кадр; вызывает примитивы `host` (нужен активный painter). |
| `engine:keyDown(name)` | `w`, `a`, `s`, `d`, `space`, `shift`, `u`, `/`, `enter`, `escape`, `backspace`, `left`, `right`. |
| `engine:keyUp(name)` | Отпускание клавиши. |
| `engine:text(text)` | Ввод символа, когда `isTextInputActive() == true`. |
| `engine:mouseMoved(x, y)` | Движение мыши и вращение камеры при перетаскивании. |
| `engine:mouseDown(x, y, button)` | `1` — ЛКМ, `2` — ПКМ, `3` — СКМ. |
| `engine:mouseUp()` | Отпускание кнопки. |
| `engine:wheel(delta)` | Зум камеры. |
| `engine:stateName()` | `idle`, `loading`, `playing`, `error`. |
| `engine:title()` | Имя плейса для заголовка окна. |
| `engine:isTextInputActive()` | Открыт ли ввод чата. |
| `engine:cursor()` | `arrow`, `hand`, `text`, `cross`. |

`Engine.VERSION` — `"1.0.0"`, `Engine.API` — `1`.

## Сеть

Клиент вызывает у движка:

| Метод | Описание |
|---|---|
| `engine:netPeer(id, line)` | строка от пира (режим host) |
| `engine:netServerLine(line)` | строка от сервера (режим client) |
| `engine:netSystem(kind, a, b)` | `peer_joined` / `peer_left` |
| `engine:netClosed(code, reason)` | обрыв или отказ транспорта |

Движок вызывает у host:

```
host.net_broadcast(line)
host.net_broadcast_except(peerId, line)
host.net_send_to(peerId, line)
host.net_send(line)
host.net_kick(peerId, code, reason)
host.net_ban(peerId, code, reason, minutes)
host.net_shutdown()
host.net_peers() -> number
```

Протокол — строки UTF-8, поля через `|`, текст percent-encoded:
`p` состояние, `c` чат, `e` эмоция, `shot` выстрел, `hit` попадание,
`hp` здоровье, `d` смерть, `join`/`left` игроки, `kicked` выгон.

## Host, который обязан предоставить клиент

```
host.clear(r, g, b)
host.rect(x, y, w, h, r, g, b, a, radius)
host.poly(x1, y1, x2, y2, x3, y3, x4, y4, r, g, b, a)
host.circle(cx, cy, radius, r, g, b, a)
host.line(x1, y1, x2, y2, width, r, g, b, a)
host.text(x, y, text, size, r, g, b, a, bold)   -- x, y — верхний левый угол
host.gradient(x, y, w, h, r1, g1, b1, r2, g2, b2)
host.clip(x, y, w, h)
host.clipOff()
host.measure(text, size, bold) -> number
host.now() -> seconds
host.setTitle(text)
host.quit()
host.log(text)
host.setting_get(key, fallback) -> string
host.setting_set(key, value)
host.readplace(id) -> source | nil, error
```

`readplace` получает только `[A-Za-z0-9_-]{1,64}`; клиент сам решает, откуда
читать файл (в сборке — из Qt-ресурсов).

## Ограничения окружения

- `io`, `os`, `debug`, `dofile`, `loadfile` удалены.
- `package.path` и `package.cpath` пусты; модули ищутся кастомным
  searcher'ом клиента только в `/engine`.
- Плейсы исполняются через `load(source, name, "t", {})` — без глобальных
  функций.
