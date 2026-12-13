# Better Tinker (Umbrella Dota 2)

Better Tinker (Патч 7.42) для Umbrella (Dota 2): умный автофарм, 4 боевых стиля + Конструктор комбо, Осада (Марши + Турели), предикт Starforge, Смарт-Эскейп, Автододжер Турелями и автообновление.

Better Tinker (Patch 7.42) for Umbrella Dota 2: smart Auto-Farm, 4 Combat styles + Combo Constructor, Siege (March + Turrets), predicted Starforge, Smart Escape, Turret Auto-Dodger, and built-in auto-updater.

Latest Version: **v1.0.7** (`838463` bytes, SHA-256 `A5170A962275`)

## Download / Скачать

- **Direct Download (Latest):** [`tinker_pro.lua`](https://github.com/Paradox-IQ/better-tinker/releases/latest/download/tinker_pro.lua)
- **Changelog / История обновлений:** [`CHANGELOG.md` (RU + EN)](CHANGELOG.md)
- **Feature Guide / Описание функций:** [English (`FEATURES_EN.md`)](FEATURES_EN.md) | [Русский (`FEATURES.md`)](FEATURES.md)
- **Raw Mirror Fallback:** [`tinker_pro.lua` (raw)](https://raw.githubusercontent.com/Paradox-IQ/better-tinker/main/tinker_pro.lua)

---

## What's New in v1.0.7 / Что нового в v1.0.7

### Русский
- Починен Лазер в режиме 1: Авто (и в Локе/Осаде/Конструкторе): снят запрет на каст Лазера с Шардом, Лазер в Локе дается до Warp Grenade, уточнена базовая дальность 600 и добавлена защита анимации каста 0.4с с учетом разворота и пинга
- Починен ТП на союзных крипов и перебежки в автофарме: Keen Conveyance 2+ ур. и тревел-Блинк теперь работают при врагах в тумане с проверкой риска, поправлена оценка времени ТП на крипов и убраны лишние пробежки пешком к далеким и умирающим пачкам
- Улучшено расположение карточек автообновления между скриптами серии Better, чтобы окна обновлений выстраивались аккуратно друг под другом без наложения

### English
- Fixed Laser in 1: Auto (and Lock/Siege/Constructor): removed the Shard restriction in Lock, cast Laser before Warp Grenade knockback, fixed base cast range to 600, and added turn/ping-aware 0.4s cast-point protection
- Fixed allied lane-creep Keen Conveyance TPs and pathing in Auto-Farm: lvl 2+ creep TP and lane travel Blink now work cleanly when enemies are in fog with risk checks, fixed creep TP ETA math, and stopped long on-foot walks or ping-ponging to dying waves
- Improved shared update card stacking across Better scripts so multiple update windows stack neatly without overlapping
