# Better Tinker (Umbrella Dota 2)

Better Tinker (Патч 7.42) для Umbrella (Dota 2): умный автофарм, 4 боевых стиля + Конструктор комбо, Осада (Марши + Турели), предикт Starforge, Смарт-Эскейп, Автододжер Турелями и автообновление.

Better Tinker (Patch 7.42) for Umbrella Dota 2: smart Auto-Farm, 4 Combat styles + Combo Constructor, Siege (March + Turrets), predicted Starforge, Smart Escape, Turret Auto-Dodger, and built-in auto-updater.

Latest Version: **v1.2.14** (`1193142` bytes, SHA-256 `2DE2849086AC`)

## Download / Скачать

- **Direct Download (Latest):** [`tinker_pro.lua`](https://github.com/Paradox-IQ/better-tinker/releases/latest/download/tinker_pro.lua)
- **Changelog / История обновлений:** [`CHANGELOG.md` (RU + EN)](CHANGELOG.md)
- **Feature Guide / Описание функций:** [English (`FEATURES_EN.md`)](FEATURES_EN.md) | [Русский (`FEATURES.md`)](FEATURES.md)
- **Raw Mirror Fallback:** [`tinker_pro.lua` (raw)](https://raw.githubusercontent.com/Paradox-IQ/better-tinker/main/tinker_pro.lua)

---

## What's New in v1.2.14 / Что нового в v1.2.14

### Русский
- Автофарм больше не телепортируется через отключенную тройку к другой цели. Если оба кемпа выключены или выбран фарм только линий, скрипт пропустит аванпост, вышку и крипов в этой зоне.
- При выборе одиночных и двойных кемпов автофарм проверяет пеший путь, в том числе после TP. Если путь слишком длинный, он ищет другую цель. После сорванного TP на стак заново проверяет время подхода.
- На интерактивной карте добавлена индикация доступности тройки (цвет точки 2/2, 1/2, 0/2 и статус TP в подсказке), а пеший лимит и блинк в пути защищены от зависаний на деревьях и до получения телепорта на 6-м уровне.

### English
- Auto-Farm no longer teleports through a disabled triangle to reach another target. With both camps disabled or Lanes Only selected, it skips the outpost, towers and creeps in that area.
- Auto-Farm checks walking distance to single and double camps, including the walk after TP. It looks for another target if the route is too long and rechecks the timing after a failed TP for a stack.
- Added triangle availability indicators on the interactive map (2/2, 1/2, 0/2 dot colors and TP status in tooltip), plus obstacle-aware travel Blink fallback and pre-level-6 walk safety so Auto-Farm does not stall.
