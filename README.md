# Better Tinker (Umbrella Dota 2)

Better Tinker (Патч 7.42) для Umbrella (Dota 2): умный автофарм, 4 боевых стиля + Конструктор комбо, Осада (Марши + Турели), предикт Starforge, Смарт-Эскейп, Автододжер Турелями и автообновление.

Better Tinker (Patch 7.42) for Umbrella Dota 2: smart Auto-Farm, 4 Combat styles + Combo Constructor, Siege (March + Turrets), predicted Starforge, Smart Escape, Turret Auto-Dodger, and built-in auto-updater.

Latest Version: **v1.0.12** (`996535` bytes, SHA-256 `FBB6EC69E166`)

## Download / Скачать

- **Direct Download (Latest):** [`tinker_pro.lua`](https://github.com/Paradox-IQ/better-tinker/releases/latest/download/tinker_pro.lua)
- **Changelog / История обновлений:** [`CHANGELOG.md` (RU + EN)](CHANGELOG.md)
- **Feature Guide / Описание функций:** [English (`FEATURES_EN.md`)](FEATURES_EN.md) | [Русский (`FEATURES.md`)](FEATURES.md)
- **Raw Mirror Fallback:** [`tinker_pro.lua` (raw)](https://raw.githubusercontent.com/Paradox-IQ/better-tinker/main/tinker_pro.lua)

---

## What's New in v1.0.12 / Что нового в v1.0.12

### Русский
- Починен ложный побег и срыв ТП от глобальных способностей (ульта Зевса, Global Silence, Wrath of Nature, Rocket Flare, Thirst, Track, Amplify): глобальные партиклы, звуки и временный обзор больше не принимаются за врага/инвизника рядом и не сбивают Keen Teleport
- Устранены суицидальные прыжки и ТП на опасные линии: запрещены блинки и ТП за реку на темной карте и вблизи вражеских вышек, починен обход опции Беречь Blink в темноте на дальней дистанции, добавлена строгая проверка безопасности в перехвате волны
- Переработан точный расчет маны в Автофарме: единая формула с учетом активного тика Bottle, реального лимита глотков за время каста (60 маны/2.7с), Mana Draught и Arcane Ring; убран слив последней маны в Rearm без запаса на ТП домой
- Добавлено умное опциональное добивание нейтралов Лазером (в шестеренке Умное добивание, с настраиваемым мин. уровнем, по умолчанию с 12 ур.): добивает одиночных жирных крипов только когда Лазер убивает, экономит Rearm+March и сохраняет ману на ТП

### English
- Fixed false panic-escapes and TP cancels from global abilities (Zeus Thundergod's Wrath, Global Silence, Wrath of Nature, Rocket Flare, Thirst, Track, Amplify): global particles, sounds, and temporary reveals no longer spoof a nearby fog/invis enemy or abort Keen Teleport
- Eliminated suicidal lane jumps and TPs: blocked cross-river blinks and creep TPs on dark/cautious maps and near enemy towers, fixed dark-map Blink hold bypass at long distance, and gated lane wave hijack with full safety checks
- Reworked Auto-Farm mana math into one accurate source of truth: accounts for active Bottle buff, realistic sip rate (60 mana/2.7s), Mana Draught and Arcane Ring; fixed spending final mana on Rearm without leaving Keen TP reserve
- Added optional smart Laser neutral finisher (in Smart Finishers gear with configurable min hero level, default lvl 12): finishes lone tanky survivors only when Laser kills them, saves a full Rearm+March, and preserves home TP mana
