# Better Tinker (Umbrella Dota 2)

Better Tinker (Патч 7.42) для Umbrella (Dota 2): умный автофарм, 5 боевых стилей + Конструктор комбо, орбитальный Кайт, Осада (Марши + Турели), предикт Starforge, Смарт-Эскейп, Автододжер Турелями и автообновление.

Better Tinker (Patch 7.42) for Umbrella Dota 2: smart Auto-Farm, 5 Combat styles + Combo Constructor, Orbital Kite, Siege (March + Turrets), predicted Starforge, Smart Escape, Turret Auto-Dodger, and built-in auto-updater.

Latest Version: **v1.0.2** (`773563` bytes, SHA-256 `A5B7E3471EF2`)

## Download / Скачать

- **Direct Download (Latest):** [`tinker_pro.lua`](https://github.com/Paradox-IQ/better-tinker/releases/latest/download/tinker_pro.lua)
- **Changelog / История обновлений:** [`CHANGELOG.md` (RU + EN)](CHANGELOG.md)
- **Feature Guide / Описание функций:** [English (`FEATURES_EN.md`)](FEATURES_EN.md) | [Русский (`FEATURES.md`)](FEATURES.md)
- **Raw Mirror Fallback:** [`tinker_pro.lua` (raw)](https://raw.githubusercontent.com/Paradox-IQ/better-tinker/main/tinker_pro.lua)

---

## What's New in v1.0.2 / Что нового в v1.0.2

### Русский
- Исправлен баг, из-за которого после ТП с фонтана на мид/лайн Тинкер сначала нажимал лишний Rearm вместо мгновенного каста March (3-секундная остаточная аура фонтана ошибочно считалась нахождением на базе)
- Также в первые 3 секунды после ТП с базы теперь корректно работают Автододжер Турелями, Смарт-Эскейп и абуз Bottle
- Убран лишний Rearm -> TP сразу после телепортации, когда до пачки крипов осталось пару шагов пешком

### English
- Fixed a bug where Tinker cast an unnecessary Rearm instead of instant March right after teleporting from Fountain to mid/lane (lingering 3s Fountain aura buff was falsely treated as still being in Fountain)
- Turret Auto-Dodger, Smart Escape, and Bottle linger logic now work immediately in the first 3 seconds after leaving Fountain
- Prevented redundant Rearm -> TP right after arriving when the wave is already within short walking distance
