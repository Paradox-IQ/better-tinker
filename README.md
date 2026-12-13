# Better Tinker (Umbrella Dota 2)

Better Tinker (Патч 7.42) для Umbrella (Dota 2): умный автофарм, 4 боевых стиля + Конструктор комбо, Осада (Марши + Турели), предикт Starforge, Смарт-Эскейп, Автододжер Турелями и автообновление.

Better Tinker (Patch 7.42) for Umbrella Dota 2: smart Auto-Farm, 4 Combat styles + Combo Constructor, Siege (March + Turrets), predicted Starforge, Smart Escape, Turret Auto-Dodger, and built-in auto-updater.

Latest Version: **v1.0.4** (`798131` bytes, SHA-256 `EDFFA1128235`)

## Download / Скачать

- **Direct Download (Latest):** [`tinker_pro.lua`](https://github.com/Paradox-IQ/better-tinker/releases/latest/download/tinker_pro.lua)
- **Changelog / История обновлений:** [`CHANGELOG.md` (RU + EN)](CHANGELOG.md)
- **Feature Guide / Описание функций:** [English (`FEATURES_EN.md`)](FEATURES_EN.md) | [Русский (`FEATURES.md`)](FEATURES.md)
- **Raw Mirror Fallback:** [`tinker_pro.lua` (raw)](https://raw.githubusercontent.com/Paradox-IQ/better-tinker/main/tinker_pro.lua)

---

## What's New in v1.0.4 / Что нового в v1.0.4

### Русский
- Авто-восстановление биндов Комбо, Эскейпа, Фарма, Карты и Доджа после переноса вкладок в v1.0.3 + индикатор НЕТ БИНДА на панели слотов, если клавиша комбо не назначена
- Переключатель Включить в Автофарме больше не отключает Комбо и Автододж Турелями: боевой движок, панель слотов и бейджи инвентаря работают независимо
- Исправлена панель слотов и бейджи: убрано перекрытие ручки с Status HUD, добавлен захват KEY_UP и Alt+Клик по слотам, кастомные слоты К1-К3 не сбрасываются на слот 1
- Добавлен Eul / Wind Waker в список боевых предметов и бейджей инвентаря, а также локализованы подсказки иконок MultiSelect
- Убран режим Кайт (слот 4) - в боевой панели остались 4 основных стиля (Авто, Прокаст, Лок, Осада) и 3 кастомных слота К1-К3 (5-7) с авто-миграцией сохраненных цепочек
- Исправлен баг в Прокасте (слот 2): Кадуцей и Форс больше не кидаются на себя лицом к врагу под Starforge/Meteor Hammer
- Добавлены Ethereal Blade и Dagon (с учетом полета Этериала и тумблеров предметов) в режим Лок (слот 3)

### English
- Auto-restored Combo, Escape, Farm, Map, and Dodger keybinds after the v1.0.3 tab move plus a NO KEY indicator on the Combat Bar when unbound
- Decoupled Auto Farm -> Enable from Combat and Turret Dodger so turning off Auto-Farm no longer disables Combo, Combat Bar, or Inventory Badges
- Fixed Combat Bar grip overlap with Status HUD, added KEY_UP swallow and Alt+Click slot toggling, and stopped custom slots C1-C3 from resetting to slot 1
- Added Eul / Wind Waker to combat items and inventory badges, and localized MultiSelect item tooltips
- Removed Kite mode (slot 4) - Combat Bar now features 4 core styles (Auto, Burst, Lock, Siege) plus 3 custom slots C1-C3 (5-7) with automatic migration of saved sequences
- Fixed Burst mode (slot 2): Caduceus and Force Staff no longer self-cast toward enemies during Starforge/Meteor Hammer combos
- Added Ethereal Blade and Dagon (with EBlade flight sync and item toggles) to Perma-Lock mode (slot 3)
