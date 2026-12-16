# Better Tinker (Umbrella Dota 2)

Better Tinker (Патч 7.42) для Umbrella (Dota 2): умный автофарм, 4 боевых стиля + Конструктор комбо, Осада (Марши + Турели), предикт Starforge, Смарт-Эскейп, Автододжер Турелями и автообновление.

Better Tinker (Patch 7.42) for Umbrella Dota 2: smart Auto-Farm, 4 Combat styles + Combo Constructor, Siege (March + Turrets), predicted Starforge, Smart Escape, Turret Auto-Dodger, and built-in auto-updater.

Latest Version: **v1.0.11** (`975899` bytes, SHA-256 `0E89FBD78AA2`)

## Download / Скачать

- **Direct Download (Latest):** [`tinker_pro.lua`](https://github.com/Paradox-IQ/better-tinker/releases/latest/download/tinker_pro.lua)
- **Changelog / История обновлений:** [`CHANGELOG.md` (RU + EN)](CHANGELOG.md)
- **Feature Guide / Описание функций:** [English (`FEATURES_EN.md`)](FEATURES_EN.md) | [Русский (`FEATURES.md`)](FEATURES.md)
- **Raw Mirror Fallback:** [`tinker_pro.lua` (raw)](https://raw.githubusercontent.com/Paradox-IQ/better-tinker/main/tinker_pro.lua)

---

## What's New in v1.0.11 / Что нового в v1.0.11

### Русский
- Починен баг ручного отступления (Smart Escape): скрипт больше не сбивает собственный ультимейт Rearm на следующем тике после его запуска для отката турелей и блинка
- Умный анти-оверконтроль Шарда (Warp Grenade), Хекса и Атоса в 1: Авто, 2: Прокаст и 3: Лок: не тратит 0.2с на Шард поверх долгого стана/Хроно/Блэкхола/Хекса (выше ДПС), но автоматически продлевает контроль стык-в-стык за ~0.5с до окончания (Хекс за 0.35с, только поверх жесткого стана)
- Усилен Автододж Турелями через внутренний LinearProjectilesManager Umbrella: теперь ловит и уклоняется от партикловых снарядов вроде Bushwhack (Hoodwink), Blast Off (Techies) и Celestial Hammer (Dawnbreaker)

### English
- Fixed manual Smart Escape bug: no longer self-aborts its own Rearm on the next tick after starting Rearm to refresh Turrets and Blink
- Smart chain-CC anti-overcontrol for Shard (Warp Grenade), Hex, and Atos across 1: Auto, 2: Burst, and 3: Lock: skips wasting 0.2s cast point on Warp over long stuns/Chrono/Black Hole/Hex for higher DPS, then seamlessly chains it right before CC expires (~0.5s window; Hex at 0.35s over hard stuns only)
- Upgraded Turret Auto-Dodger with Umbrella's internal LinearProjectilesManager to catch particle-based projectiles like Hoodwink Bushwhack, Techies Blast Off, and Dawnbreaker Celestial Hammer
