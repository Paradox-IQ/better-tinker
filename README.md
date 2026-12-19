# Better Tinker (Umbrella Dota 2)

Better Tinker (Патч 7.42) для Umbrella (Dota 2): умный автофарм, 4 боевых стиля + Конструктор комбо, Осада (Марши + Турели), предикт Starforge, Смарт-Эскейп, Автододжер Турелями и автообновление.

Better Tinker (Patch 7.42) for Umbrella Dota 2: smart Auto-Farm, 4 Combat styles + Combo Constructor, Siege (March + Turrets), predicted Starforge, Smart Escape, Turret Auto-Dodger, and built-in auto-updater.

Latest Version: **v1.2.7** (`1142868` bytes, SHA-256 `E3F614A934DD`)

## Download / Скачать

- **Direct Download (Latest):** [`tinker_pro.lua`](https://github.com/Paradox-IQ/better-tinker/releases/latest/download/tinker_pro.lua)
- **Changelog / История обновлений:** [`CHANGELOG.md` (RU + EN)](CHANGELOG.md)
- **Feature Guide / Описание функций:** [English (`FEATURES_EN.md`)](FEATURES_EN.md) | [Русский (`FEATURES.md`)](FEATURES.md)
- **Raw Mirror Fallback:** [`tinker_pro.lua` (raw)](https://raw.githubusercontent.com/Paradox-IQ/better-tinker/main/tinker_pro.lua)

---

## What's New in v1.2.7 / Что нового в v1.2.7

### Русский
- Анти-суицид боевого Блинка и умный приоритет Шарда (спасибо bonov2083 и fazeee за репорты!):
- Жесткий анти-суицид фильтр боевого Блинка: больше не прыгает в центр замеса под 2+ врагов без BKB, выбирает безопасный внешний край дальности каста или отменяет прыжок, а также честно считает врагов вокруг цели на всей дистанции
- Усилен Блинк к курсору: не залезает в клещи между 2+ врагами и учитывает Мишку, панды, Аганим Vengeful Spirit и Tempest Double как живые угрозы
- Умный приоритет Шарда (Warp Flare) в Burst и Lock: если цель чуть дальше Лазера, но достается Шардом, сразу кидает Шард первым для 100% замедления и добирает Турелями и Лазером; вблизи оставляет Шард последним, чтобы не выталкивать из-под Лазера

### English
- Anti-suicide Combat Blink and smart Warp Flare priority (thanks to bonov2083 and fazeee for the reports!):
- Hard anti-suicide filter for Combat Blink: no longer blinks into 2+ enemies without BKB, prefers outer cast-range positions or cancels unsafe blinks, and counts enemies around the target at full range
- Improved Cursor Blink safety: avoids blinking into a 2+ enemy sandwich and treats Spirit Bear, Brewlings, Venge Aghs, and Tempest Double as live blink-avoidance threats
- Smart Warp Flare (Shard) priority in Burst and Lock: opens with Shard when target is outside Laser range but inside Shard range for instant 100% slow, and keeps Shard after Laser at close range
