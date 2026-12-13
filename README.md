# Better Tinker (Umbrella Dota 2)

Better Tinker (Патч 7.42) для Umbrella (Dota 2): умный автофарм, 4 боевых стиля + Конструктор комбо, Осада (Марши + Турели), предикт Starforge, Смарт-Эскейп, Автододжер Турелями и автообновление.

Better Tinker (Patch 7.42) for Umbrella Dota 2: smart Auto-Farm, 4 Combat styles + Combo Constructor, Siege (March + Turrets), predicted Starforge, Smart Escape, Turret Auto-Dodger, and built-in auto-updater.

Latest Version: **v1.0.8** (`844784` bytes, SHA-256 `F7FA90B5678E`)

## Download / Скачать

- **Direct Download (Latest):** [`tinker_pro.lua`](https://github.com/Paradox-IQ/better-tinker/releases/latest/download/tinker_pro.lua)
- **Changelog / История обновлений:** [`CHANGELOG.md` (RU + EN)](CHANGELOG.md)
- **Feature Guide / Описание функций:** [English (`FEATURES_EN.md`)](FEATURES_EN.md) | [Русский (`FEATURES.md`)](FEATURES.md)
- **Raw Mirror Fallback:** [`tinker_pro.lua` (raw)](https://raw.githubusercontent.com/Paradox-IQ/better-tinker/main/tinker_pro.lua)

---

## What's New in v1.0.8 / Что нового в v1.0.8

### Русский
- Починен критический баг расчета урона в тройке и на двойных кемпах: Тинкер больше не улетает на ТП после 1 Марша с полной маной и не оставляет недобитых эншентов, добавлен запас урона для жирных эншентов и запрещен ранний сброс Реарма в лесу
- Починен перекрестный каст Маршей на двойных кемпах (включая 7+21): убраны дублирующиеся углы в одном направлении, выбор точки стояния теперь требует перпендикулярную пару углов (влево + вверх под 90 градусов)
- Улучшено разбиение кемпов на пары (оптимальный подбор максимума пар вместо жадного) и авто-переключение соло-цели в пару при респавне соседа, чтобы скрипт не фармил кемп в соло рядом с живым парным кемпом

### English
- Fixed critical double-camp and Triangle damage calculation bug: Tinker no longer TPs out after 1 March with full mana or leaves tanky Ancients alive, added extra damage buffer for Ancients and disabled early Rearm skip on neutral camps
- Fixed cross-hatch March angles on double camps (including 7+21): removed near-duplicate angles and required genuinely non-parallel perpendicular cast directions (e.g. left + up at 90 degrees) when picking stand spots
- Upgraded double-camp pairing to maximum-cardinality matching plus automatic solo-to-pair upgrade on respawn so Tinker never farms a camp solo when its pair partner is alive nearby
