# Better Tinker (Umbrella Dota 2)

Better Tinker (Патч 7.42) для Umbrella (Dota 2): умный автофарм, 4 боевых стиля + Конструктор комбо, Осада (Марши + Турели), предикт Starforge, Смарт-Эскейп, Автододжер Турелями и автообновление.

Better Tinker (Patch 7.42) for Umbrella Dota 2: smart Auto-Farm, 4 Combat styles + Combo Constructor, Siege (March + Turrets), predicted Starforge, Smart Escape, Turret Auto-Dodger, and built-in auto-updater.

Latest Version: **v1.2.0** (`1078437` bytes, SHA-256 `8BAF60F4DC37`)

## Download / Скачать

- **Direct Download (Latest):** [`tinker_pro.lua`](https://github.com/Paradox-IQ/better-tinker/releases/latest/download/tinker_pro.lua)
- **Changelog / История обновлений:** [`CHANGELOG.md` (RU + EN)](CHANGELOG.md)
- **Feature Guide / Описание функций:** [English (`FEATURES_EN.md`)](FEATURES_EN.md) | [Русский (`FEATURES.md`)](FEATURES.md)
- **Raw Mirror Fallback:** [`tinker_pro.lua` (raw)](https://raw.githubusercontent.com/Paradox-IQ/better-tinker/main/tinker_pro.lua)

---

## What's New in v1.2.0 / Что нового в v1.2.0

### Русский
- Прокаст в 1 тик без искусственных пауз: мгновенные предметы (BKB, Hex, Orchid, Atos/Gleipnir, Nullifier, EBlade, Shiva, Dagon и боевые нейтралки) теперь жмутся одной пачкой за 1 тик при развороте к цели с защитой от дабл-каста и полета EBlade; бэксвинг Лазера сразу обнуляется при уходе скилла в КД, а в Конструкторе заработала та же быстрая связка
- Мгновенное добивание (Instant Execute) и ротация 7.42: если цель умирает сразу от Дагона, Кадуцея, Шарда или Лазера, скрипт добивает ее моментально без лишних Турелей/Маршей; в полном прокасте Турели (0.10с) летят раньше Лазера (0.40с) с предиктом движения цели (+0.48с) и защитой от случайного самоотталкивания
- Живой Блинк Тинкера и анти-суицид Блинк к курсору: добавлен Блинк-репозишн перед Rearm (уход на безопасный угол/в деревья, если герой виден, вплотную к врагу или реармит в той же точке), приоритет деревьев и хайграунда теперь работает во всех стилях боя, а Блинк к курсору больше не прыгает в хитбокс врага и жмется только по делу (сближение, репоз после Rearm или далекий курсор)
- Живое движение в бою и четкая разница стилей: Тинкер плавно скользит к курсору между кастами, не тратит время на бесполезные тычки с руки в мид/лейте (11+ ур.), делает шаг-кайт перед Rearm в упор; Авто теперь сам переключается на Лок против мобильных героев с эскейпами, а Политика Маршей честно отрабатывает все режимы (Умно, Rearm 2+/контроль, Всегда, Выкл)

### English
- 1-tick instant item burst with zero artificial sleeps: 0-cast-point items (BKB, Hex, Orchid, Atos/Gleipnir, Nullifier, EBlade, Shiva, Dagon, offensive neutrals) now chain in a single tick when facing target with per-item debounce and EBlade flight sync; Laser backswing cancels the instant it enters cooldown, and Custom Builder chains instant items the same way
- Instant Lethal Execute & true Patch 7.42 spell order: lethal targets are executed immediately with Dagon, Caduceus, Warp Grenade, or Laser without wasting slow Turrets/March/Starforge; Deploy Turrets (0.10s) now fires before Laser (0.40s) with velocity prediction (+0.48s) and self-knockback safety clamp
- Live Tinker Blink-Repositioning & anti-suicide Cursor Blink: added pre-Rearm Reposition Blink when exposed, too close, or repeating the same Rearm spot; tree-edge & high-ground preference now works across all combat styles, and Cursor Blink clamps outside enemy hitboxes while triggering only when engaging, repositioning after Rearm, or aiming cursor far
- Fluid combat movement & sharper slot roles: continuous cursor gliding during Hit & Run and cast windows, no more useless late-game right-clicks (lvl 11+ with Rearm), pre-Rearm melee kite step, Auto now routes to Lock against escape-ready mobile heroes, and Combat March Policy cleanly honors Smart / Rearm Lv2+ / Always / Off
