# Better Tinker (Umbrella Dota 2)

Better Tinker (Патч 7.42) для Umbrella (Dota 2): умный автофарм, 4 боевых стиля + Конструктор комбо, Осада (Марши + Турели), предикт Starforge, Смарт-Эскейп, Автододжер Турелями и автообновление.

Better Tinker (Patch 7.42) for Umbrella Dota 2: smart Auto-Farm, 4 Combat styles + Combo Constructor, Siege (March + Turrets), predicted Starforge, Smart Escape, Turret Auto-Dodger, and built-in auto-updater.

Latest Version: **v1.2.4** (`1107146` bytes, SHA-256 `EEBE4FB0DCD5`)

## Download / Скачать

- **Direct Download (Latest):** [`tinker_pro.lua`](https://github.com/Paradox-IQ/better-tinker/releases/latest/download/tinker_pro.lua)
- **Changelog / История обновлений:** [`CHANGELOG.md` (RU + EN)](CHANGELOG.md)
- **Feature Guide / Описание функций:** [English (`FEATURES_EN.md`)](FEATURES_EN.md) | [Русский (`FEATURES.md`)](FEATURES.md)
- **Raw Mirror Fallback:** [`tinker_pro.lua` (raw)](https://raw.githubusercontent.com/Paradox-IQ/better-tinker/main/tinker_pro.lua)

---

## What's New in v1.2.4 / Что нового в v1.2.4

### Русский
- Крупный рефакторинг боевого движка и доджера (спасибо за разборы и репорты 666999dark и xakaer1007!):
- Исправлен провал Блинк-врыва и задержка 1.5-3с перед комбо: добавлены умный учет разворота, синхронизация с Humanizer, анти-спам и фолбэк Блинка в бой
- Переработана логика Starforge / Meteor Hammer и связка прокаста (Патч 7.42): больше не летит в свободно бегущую цель без контроля; сначала летят Hex/Atos и Ethereal Blade, и только потом Starforge с точным расчетом тайминга, за ним сразу Dagon до Rearm
- Починен затык Dagon после Rearm и спам Glimmer в Rearm: Dagon больше не откладывается за Rearm и не перебивается другими приказами за 1 тик
- Доджер Турелями пофиксил добег Бары (и других рывков): турели больше не тратятся впустую с другого конца карты, а ставятся на перехват прямо под Бару перед ударом для сбития разгона
- Автофарм: усилен приоритет стака и фарма своего Треугольника с Древними (споты 3 и 28 за Свет и зеркало за Тьму)

### English
- Major Combat & Turret Dodger overhaul (special thanks to 666999dark and xakaer1007 for reports!):
- Fixed 1.5-3s Blink engage freeze & dropped orders: unified turn-aware Blink casting, cooldown-sync unlock, camera-bounds scoring, and anti-spam fallback
- Overhauled Starforge / Meteor Hammer & Patch 7.42 combo sequence: never wastes Starforge on uncontrolled walking targets; casts Hex/Atos + Ethereal Blade before Starforge, followed immediately by Dagon before Rearm
- Fixed Dagon firing after Rearm and Glimmer-in-Rearm queue flooding: targeted items lock cleanly until server cooldown instead of overwriting each other in 1 tick
- Turret Auto-Dodger overhaul for Spirit Breaker Charge and dashes: stops wasting Turrets cross-map and drops them directly on Charge's predicted path to cancel it
- Auto-Farm: boosted proactive stacking and farming priority for own Ancient + Large Triangle double camp (spots 3 & 28)
