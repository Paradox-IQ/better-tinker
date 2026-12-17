# Better Tinker (Umbrella Dota 2)

Better Tinker (Патч 7.42) для Umbrella (Dota 2): умный автофарм, 4 боевых стиля + Конструктор комбо, Осада (Марши + Турели), предикт Starforge, Смарт-Эскейп, Автододжер Турелями и автообновление.

Better Tinker (Patch 7.42) for Umbrella Dota 2: smart Auto-Farm, 4 Combat styles + Combo Constructor, Siege (March + Turrets), predicted Starforge, Smart Escape, Turret Auto-Dodger, and built-in auto-updater.

Latest Version: **v1.2.1** (`1084051` bytes, SHA-256 `A4A48A9632A9`)

## Download / Скачать

- **Direct Download (Latest):** [`tinker_pro.lua`](https://github.com/Paradox-IQ/better-tinker/releases/latest/download/tinker_pro.lua)
- **Changelog / История обновлений:** [`CHANGELOG.md` (RU + EN)](CHANGELOG.md)
- **Feature Guide / Описание функций:** [English (`FEATURES_EN.md`)](FEATURES_EN.md) | [Русский (`FEATURES.md`)](FEATURES.md)
- **Raw Mirror Fallback:** [`tinker_pro.lua` (raw)](https://raw.githubusercontent.com/Paradox-IQ/better-tinker/main/tinker_pro.lua)

---

## What's New in v1.2.1 / Что нового в v1.2.1

### Русский
- Починен Glimmer Cape в Конструкторе комбо и после Rearm: связка Глиммер -> Rearm теперь жмет Rearm сразу за 1 тик без паузы на 1.35с, а в кастомном слоте с ручным Глиммером авто-Глиммер в Rearm больше не перебивает порядок; также убрана задержка следующего цикла комбо после окончания Rearm с Глиммером
- Усилена защита канала Rearm и мгновенный выход из него: поправлен битовый флаг поведения предметов при касте во время канала (для Glimmer/Shiva/Shadow Blade больше никогда не отключается защита канала), закрыто микро-окно между тиками старта Rearm, а при завершении или сбитии Rearm кулдаун приказов и шага сбрасывается моментально без простоя
- Точный цикл прокаста и Конструктора: комбо больше не уходит в преждевременный Rearm во время полета Ethereal Blade (скорость снаряда обновлена под 7.42) или на тике шага к дистанции каста, защитный Блинк от БКБ/Осады всегда отходит безопасно даже в режиме Блинка к курсору, а в список эскейпов Авто -> Лок добавлены Kez, Slark, Dark Willow, Ringmaster и Ember

### English
- Fixed Glimmer Cape in Custom Combo Builder and post-Rearm cycles: placing Glimmer before Rearm now chains directly into Rearm with zero 1.35s invis stall, Custom slots with manual Glimmer before Rearm are no longer hijacked by auto Glimmer-in-Rearm, and normal combos no longer pause after finishing Rearm under Glimmer
- Hardened Rearm channel protection & instant recovery: fixed bitwise behavior checks for channel-safe item casting (native IGNORE_CHANNEL items like Glimmer/Shiva never toggle halt flags and now pass real target origin), unified Rearm pending guard across order/move/anti-fail, and cleared order/move locks immediately when Rearm finishes or gets interrupted
- Tighter burst & Custom Builder flow: blocked premature Rearm while Ethereal Blade is mid-flight (updated to Patch 7.42 projectile speed) or while stepping into cast range, forced defensive BKB/Siege Blinks to disengage safely even in Cursor Blink mode, and added Kez, Slark, Dark Willow, Ringmaster, and Ember escapes to Auto -> Lock
