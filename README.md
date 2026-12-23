# Better Tinker (Umbrella Dota 2)

Better Tinker (Патч 7.42) для Umbrella (Dota 2): умный автофарм, 4 боевых стиля + Конструктор комбо, Осада (Марши + Турели), предикт Starforge, Смарт-Эскейп, Автододжер Турелями и автообновление.

Better Tinker (Patch 7.42) for Umbrella Dota 2: smart Auto-Farm, 4 Combat styles + Combo Constructor, Siege (March + Turrets), predicted Starforge, Smart Escape, Turret Auto-Dodger, and built-in auto-updater.

Latest Version: **v1.2.17** (`1217084` bytes, SHA-256 `29C355FDB74F`)

## Download / Скачать

- **Direct Download (Latest):** [`tinker_pro.lua`](https://github.com/Paradox-IQ/better-tinker/releases/latest/download/tinker_pro.lua)
- **Changelog / История обновлений:** [`CHANGELOG.md` (RU + EN)](CHANGELOG.md)
- **Feature Guide / Описание функций:** [English (`FEATURES_EN.md`)](FEATURES_EN.md) | [Русский (`FEATURES.md`)](FEATURES.md)
- **Raw Mirror Fallback:** [`tinker_pro.lua` (raw)](https://raw.githubusercontent.com/Paradox-IQ/better-tinker/main/tinker_pro.lua)

---

## What's New in v1.2.17 / Что нового в v1.2.17

### Русский
- Переработан Смарт-Эскейп по ручному бинду и в автофарме: теперь уважаются порядок побега (сначала сейв или Блинк) и все галочки инструментов побега, а Glimmer, Wind Waker и Eul срабатывают и без видимого врага поблизости.
- Умная синхронизация Eul и Wind Waker с откатом Блинка: герой поднимает себя в ветерок только когда Блинк успеет откатиться до приземления, заранее буферизирует мгновенный Блинк на выходе (а при близкой угрозе выбирает быстрый вектор без лишнего разворота), а когда Блинк далеко в откате при близком враге подкидывает одиночного преследователя.
- Сохранение инвиза Glimmer и усиленные сейвы: ручной побег больше не сбивает собственный нераскрытый Glimmer турелями или Реармом, добавлен безопасный каст Glimmer внутри каналов Rearm и Keen Teleport, а также добавлены Lotus Orb для снятия рута/отражения и Shiva's Guard для замедления погони.

### English
- Overhauled manual and Auto-Farm Smart Escape: respects your escape item sequence (save first or Blink first) and all escape tool toggles, and casts Glimmer, Wind Waker, and Eul even when no enemy is currently visible nearby.
- Smart Eul and Wind Waker Blink-CD sync: self-cyclones only when Blink will be ready before landing, buffers an instant post-cyclone Blink (picking a fast zero-turn cone when danger is close), and defensively cyclones a solo nearby chaser when Blink is on long cooldown.
- Glimmer invisibility hold and extra saves: manual escape no longer breaks unrevealed Glimmer with Turrets or Rearm, casts Glimmer safely inside Rearm and Keen Teleport channels, and adds Lotus Orb dispel/reflect plus Shiva's Guard slow against close chasers.
