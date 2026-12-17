# Better Tinker (Umbrella Dota 2)

Better Tinker (Патч 7.42) для Umbrella (Dota 2): умный автофарм, 4 боевых стиля + Конструктор комбо, Осада (Марши + Турели), предикт Starforge, Смарт-Эскейп, Автододжер Турелями и автообновление.

Better Tinker (Patch 7.42) for Umbrella Dota 2: smart Auto-Farm, 4 Combat styles + Combo Constructor, Siege (March + Turrets), predicted Starforge, Smart Escape, Turret Auto-Dodger, and built-in auto-updater.

Latest Version: **v1.2.3** (`1088072` bytes, SHA-256 `E37BB797D6EE`)

## Download / Скачать

- **Direct Download (Latest):** [`tinker_pro.lua`](https://github.com/Paradox-IQ/better-tinker/releases/latest/download/tinker_pro.lua)
- **Changelog / История обновлений:** [`CHANGELOG.md` (RU + EN)](CHANGELOG.md)
- **Feature Guide / Описание функций:** [English (`FEATURES_EN.md`)](FEATURES_EN.md) | [Русский (`FEATURES.md`)](FEATURES.md)
- **Raw Mirror Fallback:** [`tinker_pro.lua` (raw)](https://raw.githubusercontent.com/Paradox-IQ/better-tinker/main/tinker_pro.lua)

---

## What's New in v1.2.3 / Что нового в v1.2.3

### Русский
- Починен бесконечный цикл Rearm -> срыв -> Glimmer в Автофарме (спасибо 666999dark за репорт!): партиклы и звук собственного или союзного Глиммера/инвиза больше не принимаются за вражеского инвизника под ногами, а Smart Escape больше не сбивает Rearm ради Глиммера (жмет его прямо в канале) и не обрывает только что запущенный Rearm/Keen TP под Глиммером

### English
- Fixed infinite Rearm -> abort -> Glimmer loop during Auto-Farm (thanks 666999dark for reporting!): self and allied Glimmer/invis particles and sounds are no longer misclassified as an enemy invis hero at Tinker's feet, Smart Escape casts Glimmer channel-safely during Rearm instead of cancelling it, and escape Rearm/Keen TP start/keep conditions are now fully consistent under Glimmer
