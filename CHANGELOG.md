# Better Tinker - Changelog / История обновлений

Русский | English - [README](README.md) | [Гайд (RU)](FEATURES.md) | [Feature Guide (EN)](FEATURES_EN.md) | [Direct Download](https://github.com/Paradox-IQ/better-tinker/releases/latest/download/tinker_pro.lua)

## v1.0.2

### Русский
- Исправлен баг, из-за которого после ТП с фонтана на мид/лайн Тинкер сначала нажимал лишний Rearm вместо мгновенного каста March (3-секундная остаточная аура фонтана ошибочно считалась нахождением на базе)
- Также в первые 3 секунды после ТП с базы теперь корректно работают Автододжер Турелями, Смарт-Эскейп и абуз Bottle
- Убран лишний Rearm -> TP сразу после телепортации, когда до пачки крипов осталось пару шагов пешком

### English
- Fixed a bug where Tinker cast an unnecessary Rearm instead of instant March right after teleporting from Fountain to mid/lane (lingering 3s Fountain aura buff was falsely treated as still being in Fountain)
- Turret Auto-Dodger, Smart Escape, and Bottle linger logic now work immediately in the first 3 seconds after leaving Fountain
- Prevented redundant Rearm -> TP right after arriving when the wave is already within short walking distance

## v1.0.1

### Русский
- Убраны лишние иконки у вкладок меню (Додж турелями и Боевая логика) - теперь все 4 вкладки в едином чистом стиле
- Добавлен общий стек карточек автообновления (_G.__better_upd_cards): при одновременном апдейте нескольких скриптов линейки Better карточки выстраиваются столбиком друг под другом без наложения и закрываются по одной

### English
- Removed extra icons from menu tabs (Turret Dodger and Combat) so all 4 top tabs match Umbrella's clean style
- Added shared auto-updater card stack (_G.__better_upd_cards): simultaneous update cards from multiple Better scripts now stack vertically without overlapping and close one by one

## v1.0.0

### Русский
- Первый публичный релиз Better Tinker (патч 7.42): умный автофарм линий, двойных кемпов, автостаки :53-:55, прекаст пачек, Алтарь мудрости и деф вышек
- Боевой движок из 5 стилей + Конструктор: Авто-Динамик, Прокаст/Starforge (с предиктом бегущей свинки и кастом под контроль тимы), Перма-Лок Шард+Турели, Орбитальный Кайт и Осада (Марши + дальние Турели + Аганим-хил)
- Умный боевой Блинк с проверкой линии видимости и обходом Хроносферы, Блэкхола и других опасных AoE
- Рабочее сбитие Линки, Глиммер в канале Rearm, Смарт-Эскейп (к курсору, фонтану или башне), Автододжер Турелями с антифейл-синергией к Auto-Disabler и быстрые бейджи ВКЛ/ВЫКЛ на инвентаре
- Интерактивная карта спотов, живой трекер GPM, профили конфигов с кодами TNK1 и встроенное автообновление

### English
- First public release of Better Tinker (Patch 7.42): smart Auto-Farm for safe lanes, double camps, :53-:55 auto-stacking, wave precast, Wisdom Shrine, and tower defense
- 5 tactical combat styles + Constructor: Dynamic Auto, Burst/Starforge (with moving Hex prediction and allied CC follow-up), Perma-Lock (Shard+Turrets), Orbital Kite, and Siege (smart-aimed March + max-range Turrets + Aghs Heal)
- Line-of-sight safe Blink and automatic avoidance of Chronosphere, Black Hole, and enemy AoE danger zones
- Reliable Linken Breaker, Glimmer during Rearm channel, Smart Escape (Cursor/Fountain/Tower), Turret Auto-Dodger synced with Auto-Disabler, and inventory ON/OFF badges
- Interactive Farm Map HUD, live GPM tracker, TNK1 config profiles, and built-in auto-updater
