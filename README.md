# Better Tinker (Umbrella Dota 2)

Better Tinker (Патч 7.42) для Umbrella (Dota 2): умный автофарм, 4 боевых стиля + Конструктор комбо, Осада (Марши + Турели), предикт Starforge, Смарт-Эскейп, Автододжер Турелями и автообновление.

Better Tinker (Patch 7.42) for Umbrella Dota 2: smart Auto-Farm, 4 Combat styles + Combo Constructor, Siege (March + Turrets), predicted Starforge, Smart Escape, Turret Auto-Dodger, and built-in auto-updater.

Latest Version: **v1.0.5** (`823628` bytes, SHA-256 `9A961D08EFC6`)

## Download / Скачать

- **Direct Download (Latest):** [`tinker_pro.lua`](https://github.com/Paradox-IQ/better-tinker/releases/latest/download/tinker_pro.lua)
- **Changelog / История обновлений:** [`CHANGELOG.md` (RU + EN)](CHANGELOG.md)
- **Feature Guide / Описание функций:** [English (`FEATURES_EN.md`)](FEATURES_EN.md) | [Русский (`FEATURES.md`)](FEATURES.md)
- **Raw Mirror Fallback:** [`tinker_pro.lua` (raw)](https://raw.githubusercontent.com/Paradox-IQ/better-tinker/main/tinker_pro.lua)

---

## What's New in v1.0.5 / Что нового в v1.0.5

### Русский
- Починен боевой Блинк и защита канала Rearm: убран штраф фермерского риска, добавлены тумблеры Блинк к курсору в комбо и Бежать к курсору в комбо, комбо больше не сбивает собственный Rearm
- Переработан полноценный Hit & Run (догоняет цель на точную ренжу с предиктом) + строгий порядок шагов в Конструкторе, режим Авто (слот 1) не залипает в Осаде, убраны дубли турелей (18 иконок)
- Исправлены фантомные ~TP WAVE и беготня у Т3/Фонтана: убран слепой TP WAVE, добавлены проверки линии фронта, базы и наличия крипов, снят лок старой точки линии и цикл PRE-WAVE
- Исправлен фарм в лейте и тройке: убраны тычки по кемпам в лейте (учтен уровень и LATE-фаза), убраны подвисания WAIT / CHECK / PEEK и лишний кайт при высоком ХП, согласованы точки тройки и прыжок турелями
- Исправлены зоны фарма нижнего леса (слияние Camps.GetAll и JungleCampsManager, правильное деление сторон у реки, пары до 2180, дефолты v4) и стак боковых кемпов рядом с тройкой

### English
- Fixed Combat Blink and Rearm channel shield: removed farm risk penalty, added Blink to Cursor and Move to Cursor in Combo toggles, and prevented Combo orders from canceling Rearm
- Rebuilt full Hit & Run chasing into exact cast range + strict sequential execution in Combo Constructor, fixed Auto mode (slot 1) falling into Siege, and merged duplicate Turret icons (18 clean icons)
- Fixed Auto-Farm phantom ~TP WAVE and T3/Fountain loops (removed blind TP WAVE, added frontline/base/creep checks, unlocked stale lane stand_pos, fixed PRE-WAVE loop)
- Fixed late-game Auto-Farm and Triangle routing: disabled camp auto-attacks in LATE/high-level phase, removed WAIT / CHECK / PEEK stalls and unnecessary high-HP camp kiting, and synced Triangle safe-stand + turret jump
- Fixed bottom jungle farm zones (merged Camps.GetAll + JungleCampsManager, fixed river team split, 2180u pair range, v4 defaults) and side-camp stacking next to the triangle
