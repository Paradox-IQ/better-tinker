# Better Tinker (Umbrella Dota 2)

Better Tinker (Патч 7.42) для Umbrella (Dota 2): умный автофарм, 4 боевых стиля + Конструктор комбо, Осада (Марши + Турели), предикт Starforge, Смарт-Эскейп, Автододжер Турелями и автообновление.

Better Tinker (Patch 7.42) for Umbrella Dota 2: smart Auto-Farm, 4 Combat styles + Combo Constructor, Siege (March + Turrets), predicted Starforge, Smart Escape, Turret Auto-Dodger, and built-in auto-updater.

Latest Version: **v1.2.10** (`1164888` bytes, SHA-256 `93652E866630`)

## Download / Скачать

- **Direct Download (Latest):** [`tinker_pro.lua`](https://github.com/Paradox-IQ/better-tinker/releases/latest/download/tinker_pro.lua)
- **Changelog / История обновлений:** [`CHANGELOG.md` (RU + EN)](CHANGELOG.md)
- **Feature Guide / Описание функций:** [English (`FEATURES_EN.md`)](FEATURES_EN.md) | [Русский (`FEATURES.md`)](FEATURES.md)
- **Raw Mirror Fallback:** [`tinker_pro.lua` (raw)](https://raw.githubusercontent.com/Paradox-IQ/better-tinker/main/tinker_pro.lua)

---

## What's New in v1.2.10 / Что нового в v1.2.10

### Русский
- Фикс добивания Лазером и реальной дальности каста (спасибо zivanov1 и fazeee за репорты!):
- Учтена реальная сумма радиусов моделей (хитбоксов) для всех таргет-кнопок (Лазер, Шард, Дагон, Хекс, Етерил, Орчид, Алебарда, Нуллифаер, Форс, Еул): убрана мертвая зона на максимальной дистанции, где скрипт зря шел пешком вместо мгновенного каста
- Добавлено безопасное добивание в 1-2 шага для летального Лазера, Шарда, Дагона и Кадуцея в Прокасте и Локе (Осада всегда бьет только с места): отдает каст напрямую с защитой от толпы, опасных зон, отводящего курсора и мгновенной разблокировкой при Блинке врага
- Исправлен баг в Прокасте, когда Шард на перезарядке мешал сближению под летальный Лазер и тратил время на Турели и Марши до добивания цели с лоу HP

### English
- Fixed lethal Laser finishing and true cast range (thanks to zivanov1 and fazeee for the reports!):
- Added true hull-radius padding for all unit-target spells and items (Laser, Warp Flare, Dagon, Hex, EBlade, Orchid, Halberd, Nullifier, Force, Eul), eliminating the max-range dead zone that caused unnecessary walking instead of instant casts
- Added safe native 1-2 step walk-cast lethal execute for Laser, Warp Flare, Dagon, and Caduceus in Burst and Lock (Siege stays strictly in place), guarded against crowds, danger zones, retreating cursor, and instant unlock if target blinks away
- Fixed Burst range and priority bug where Warp Flare on cooldown blocked closing distance for lethal Laser and wasted time on Turrets or March before finishing low-HP targets
