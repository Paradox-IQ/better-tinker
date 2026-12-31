# Better Tinker (Umbrella Dota 2)

Better Tinker (Патч 7.42) для Umbrella (Dota 2): умный автофарм, 4 боевых стиля + Конструктор комбо, Осада (Марши + Турели), предикт Starforge, Смарт-Эскейп, Автододжер Турелями и автообновление.

Better Tinker (Patch 7.42) for Umbrella Dota 2: smart Auto-Farm, 4 Combat styles + Combo Constructor, Siege (March + Turrets), predicted Starforge, Smart Escape, Turret Auto-Dodger, and built-in auto-updater.

Latest Version: **v1.2.20** (`1298608` bytes, SHA-256 `1E1322DE7FC6`)

## Download / Скачать

- **Direct Download (Latest):** [`tinker_pro.lua`](https://github.com/Paradox-IQ/better-tinker/releases/latest/download/tinker_pro.lua)
- **Changelog / История обновлений:** [`CHANGELOG.md` (RU + EN)](CHANGELOG.md)
- **Feature Guide / Описание функций:** [English (`FEATURES_EN.md`)](FEATURES_EN.md) | [Русский (`FEATURES.md`)](FEATURES.md)
- **Raw Mirror Fallback:** [`tinker_pro.lua` (raw)](https://raw.githubusercontent.com/Paradox-IQ/better-tinker/main/tinker_pro.lua)

---

## What's New in v1.2.20 / Что нового в v1.2.20

### Русский
- Автофарм сохраняет ману на March, Rearm и возврат. Учитывает время полета волны Shiva и не тратит лишний March, если ее урона хватает.
- Живые крипы важнее пустого кеша. При выборе стака учитываются ожидание, обратный путь и время зачистки. Отвод проверяет цель выстрела.
- Отмененный March больше не засчитывается. В подсказке статуса видны маршрут, запас маны и результат стака. Исправлен расчет GPM при пропаже статистики.
- В слотах 5-7 метка предмета временно отключает его только в выбранном комбо. Порядок сохраняется. Расчет урона учитывает ману по шагам до Rearm.
- Добавлен раздельный выбор боевых нейтралок. Blood Grenade и Essence Distiller доступны по желанию и изначально выключены.
- Уточнены проверки Auto Blind, Bottle и ожидания Dagon при смене цели. Инвентарь подтверждает клик при отпускании. Названия клавиш обновляются при смене языка.

### English
- Auto-Farm reserves mana for March, Rearm and the return trip. It waits for a lethal Shiva wave before spending another March.
- Visible creeps take priority over an empty cache. Stack planning accounts for waiting, walking back and clearing. Pulls check the actual attack target.
- Cancelled March casts no longer count. Hover over the status bar for the planned route, mana and stack results. Fixed GPM tracking across missing samples.
- Inventory badges in slots 5-7 temporarily mute items in the selected combo without editing the saved sequence. Damage estimates follow the action order up to Rearm.
- Added individual offensive neutral preferences. Blood Grenade and Essence Distiller are available as optional items, both off by default.
- Improved Auto Blind, Bottle and Dagon wait checks on target changes. Inventory clicks confirm on release. Bind names now follow the selected language.
