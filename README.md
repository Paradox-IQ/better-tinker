# Better Tinker (Umbrella Dota 2)

Better Tinker (Патч 7.42) для Umbrella (Dota 2): умный автофарм, 4 боевых стиля + Конструктор комбо, Осада (Марши + Турели), предикт Starforge, Смарт-Эскейп, Автододжер Турелями и автообновление.

Better Tinker (Patch 7.42) for Umbrella Dota 2: smart Auto-Farm, 4 Combat styles + Combo Constructor, Siege (March + Turrets), predicted Starforge, Smart Escape, Turret Auto-Dodger, and built-in auto-updater.

Latest Version: **v1.0.10** (`973313` bytes, SHA-256 `F2BCA5CD7D95`)

## Download / Скачать

- **Direct Download (Latest):** [`tinker_pro.lua`](https://github.com/Paradox-IQ/better-tinker/releases/latest/download/tinker_pro.lua)
- **Changelog / История обновлений:** [`CHANGELOG.md` (RU + EN)](CHANGELOG.md)
- **Feature Guide / Описание функций:** [English (`FEATURES_EN.md`)](FEATURES_EN.md) | [Русский (`FEATURES.md`)](FEATURES.md)
- **Raw Mirror Fallback:** [`tinker_pro.lua` (raw)](https://raw.githubusercontent.com/Paradox-IQ/better-tinker/main/tinker_pro.lua)

---

## What's New in v1.0.10 / Что нового в v1.0.10

### Русский
- Крупная переработка Автофарма: убраны простои на фонтане (быстрый вылет с учетом 3с ауры, сброс кэша кемпов ровно в :00 и ранний пре-ТП к респавну), починен игнор 3x-4x стакнутой тройки (мульти-заходы с быстрым рефилом и реальная оценка голды стаков), ускорен ранний фарм на 6-11 ур. и кэширование спотов без фризов
- Добавлен Помощник фарма (клик по метке двойного спота в мире сам встает и кастует Марши + шахматная подсказка лучшего спота/стака при ручной игре), Анти-фейл Rearm и ТП + буфер следующей кнопки, тумблер Защита автофарма и отдельный бинд Спам Маршей
- Усилена защита от ганков и AoE: ловит инвизников по VBE (на себе, союзниках и крипах) и точкам ухода в инвиз на MapHack, обходит союзные и вражеские Хроносферы/Блэкхолы, активно вылезает из Static Storm, тучки Рики и опасных зон, отменяет опасный ТП и Rearm
- Починено Умное комбо (1: Авто / Прокаст / Лок): аккуратный подход на край дальности Лазера, Шарда и предметов вместо спама одних турелей; ручка перетаскивания панели комбо теперь работает без Ctrl; обновлены HUD пилюля и 3 стиля Карты фарма

### English
- Major Auto-Farm overhaul: eliminated Fountain idle stalls (faster departure using full linger aura, instant :00 camp cache reset, earlier pre-respawn TP), fixed ignored 3x-4x stacked Triangles (multi-trip clearing + true stack gold valuation), boosted early-game lvl 6-11 tempo, and cached pair building
- Added Farm Assistant (click double-camp world badges for instant auto-clear + best-spot/stack hints in manual play), Anti-Fail Rearm & TP with Next-Action Queue, Auto-Farm Input Lock, and dedicated March Spam keybind
- Upgraded threat & AoE defense: catches invisible enemies via VBE (self/allies/creeps) and MapHack invis-cast positions, avoids ally & enemy Chronosphere/Black Hole, actively escapes Static Storm, Riki Smoke Screen and lethal AoEs, and reliably aborts Rearm/TP
- Fixed Smart Combo (1: Auto / Burst / Lock): steps safely to outer edge of Laser, Shard, and item range instead of spamming only Turrets; Combo Bar top grip drags directly without Ctrl; added magnetic edge-dock Status Pill and 3 Farm Map styles
