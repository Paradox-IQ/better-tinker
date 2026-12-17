# Better Tinker (Umbrella Dota 2)

Better Tinker (Патч 7.42) для Umbrella (Dota 2): умный автофарм, 4 боевых стиля + Конструктор комбо, Осада (Марши + Турели), предикт Starforge, Смарт-Эскейп, Автододжер Турелями и автообновление.

Better Tinker (Patch 7.42) for Umbrella Dota 2: smart Auto-Farm, 4 Combat styles + Combo Constructor, Siege (March + Turrets), predicted Starforge, Smart Escape, Turret Auto-Dodger, and built-in auto-updater.

Latest Version: **v1.0.15** (`1033814` bytes, SHA-256 `5930BA011A56`)

## Download / Скачать

- **Direct Download (Latest):** [`tinker_pro.lua`](https://github.com/Paradox-IQ/better-tinker/releases/latest/download/tinker_pro.lua)
- **Changelog / История обновлений:** [`CHANGELOG.md` (RU + EN)](CHANGELOG.md)
- **Feature Guide / Описание функций:** [English (`FEATURES_EN.md`)](FEATURES_EN.md) | [Русский (`FEATURES.md`)](FEATURES.md)
- **Raw Mirror Fallback:** [`tinker_pro.lua` (raw)](https://raw.githubusercontent.com/Paradox-IQ/better-tinker/main/tinker_pro.lua)

---

## What's New in v1.0.15 / Что нового в v1.0.15

### Русский
- Оптимизация FPS в долгих матчах (60-80+ мин) и без фриза на старте: тяжелые тики фарма/боя/побега переведены на честные 30 Гц, поиск спотов разбит по кадрам (до 2мс/кадр без авто-F7), добавлен кэш в OnDraw и защита от краша на нерусской Windows (ASCII-проверка путей)
- Усилен Автофарм: на линиях Тинкер прячется в кусты/деревья вне обзора крипов, на Эншентах и стаках умно жмет Лазер (ускоряя зачистку и экономя Rearm+March), а MapHack учитывается точнее для состояния карты и побега из тумана
- Глубокая доработка Боя и MapHack: комбо-Блинк, шаг на каст и Турели теперь видят врагов из MapHack в тумане и не прыгают в засаду; добавлен реальный расчет EHP, барьеров и летального урона героев по живым KV (убран хардкод 380 на Лазер в Лотус)
- Закрыты боевые баги из аудита: убран холостой Rearm ради предметов в конструкторе, заработал Eul/Wind Waker с защитой союзного контроля (Хроно/Блэкхол/Дуэль/Арена), Лазер больше не тратится в БКБ, добавлена защита свежего Глиммера, починены Hurricane Pike (425), Mirror Shield, Turret Pull и встроен Debug Combat Trace

### English
- Major performance & crash-safety pass (60-80+ min matches): moved heavy farm/combat/escape loops to true 30 Hz server ticks, time-sliced camp/pair init (<= 2ms/frame to prevent match-start F7 freeze), cached OnDraw panels, and fixed non-Russian Windows Lua security crashes via strict ASCII path guards
- Upgraded Auto-Farm: lane farming now actively hides inside/behind side trees out of creep vision, Laser now accelerates Ancient camps and Splash/Aghs stacks (not only single survivors), and MapHack tracking feeds map safety and fog escape reliably
- MapHack-aware Combat & Dynamic Hero EHP: combat Blink, range-stepping, and Turret Push now respect MapHack fog enemies instead of blinking blindly into fog; added dynamic KV hero damage, barrier, and lethal burst math (removed hardcoded 380 Lotus Laser threshold)
- Fixed audited combat bugs: stopped wasted Rearm for items in Custom slots, implemented Eul/Wind Waker with ally CC protection (Chrono/Black Hole/Duel/Arena), blocked Laser into Debuff Immunity, added fresh Glimmer protection, fixed Hurricane Pike enemy range (425), Mirror Shield, Turret Pull, and added Debug Combat Trace
