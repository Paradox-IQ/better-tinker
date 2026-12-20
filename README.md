# Better Tinker (Umbrella Dota 2)

Better Tinker (Патч 7.42) для Umbrella (Dota 2): умный автофарм, 4 боевых стиля + Конструктор комбо, Осада (Марши + Турели), предикт Starforge, Смарт-Эскейп, Автододжер Турелями и автообновление.

Better Tinker (Patch 7.42) for Umbrella Dota 2: smart Auto-Farm, 4 Combat styles + Combo Constructor, Siege (March + Turrets), predicted Starforge, Smart Escape, Turret Auto-Dodger, and built-in auto-updater.

Latest Version: **v1.2.12** (`1174353` bytes, SHA-256 `2A4E5B1DFECA`)

## Download / Скачать

- **Direct Download (Latest):** [`tinker_pro.lua`](https://github.com/Paradox-IQ/better-tinker/releases/latest/download/tinker_pro.lua)
- **Changelog / История обновлений:** [`CHANGELOG.md` (RU + EN)](CHANGELOG.md)
- **Feature Guide / Описание функций:** [English (`FEATURES_EN.md`)](FEATURES_EN.md) | [Русский (`FEATURES.md`)](FEATURES.md)
- **Raw Mirror Fallback:** [`tinker_pro.lua` (raw)](https://raw.githubusercontent.com/Paradox-IQ/better-tinker/main/tinker_pro.lua)

---

## What's New in v1.2.12 / Что нового в v1.2.12

### Русский
- Обновлен список нейтральных артефактов строго под патч 7.42 (спасибо lordthecharlie за репорт!):
- Убраны 14 удаленных из игры нейтралок и пустышка Stonefeather Satchel; добавлена умная поддержка Brick, Metamorphic Mandible, Idol of Scree'Auk, Witchbane, Riftshadow Prism и Demonicon в бою, фарме и эскейпе
- Psychic Headband в бою больше не отталкивает цель за пределы Лазера на дистанции и работает только как сейв-отталкивание вблизи
- Фикс приоритета Шарда на дистанции при добивании (спасибо fazeee за репорт!): если лоу-ХП цель без контроля стоит дальше Лазера, но уже в ренже Шарда, Тинкер сначала дает Шард с места вместо подбега пешком, а сам каст Шарда защищен от срыва шагом на развороте

### English
- Updated neutral artifacts strictly for Patch 7.42 (thanks to lordthecharlie for the report!):
- Removed 14 deprecated neutral items and no-op Stonefeather Satchel; added smart support for Brick, Metamorphic Mandible, Idol of Scree'Auk, Witchbane, Riftshadow Prism, and Demonicon across combat, farm, and escape
- Psychic Headband in combat now only peels close divers instead of knocking targets out of Laser and Starforge range
- Fixed ranged Shard priority on lethal execute (thanks to fazeee for the report!): when an uncontrolled low-HP target is outside Laser range but inside Shard range, Tinker casts Warp Flare from place instead of walking in, with turn-aware cast locks on all Warp Flare casts
