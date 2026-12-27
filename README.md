# Better Tinker (Umbrella Dota 2)

Better Tinker (Патч 7.42) для Umbrella (Dota 2): умный автофарм, 4 боевых стиля + Конструктор комбо, Осада (Марши + Турели), предикт Starforge, Смарт-Эскейп, Автододжер Турелями и автообновление.

Better Tinker (Patch 7.42) for Umbrella Dota 2: smart Auto-Farm, 4 Combat styles + Combo Constructor, Siege (March + Turrets), predicted Starforge, Smart Escape, Turret Auto-Dodger, and built-in auto-updater.

Latest Version: **v1.2.18** (`1238547` bytes, SHA-256 `8120276578F7`)

## Download / Скачать

- **Direct Download (Latest):** [`tinker_pro.lua`](https://github.com/Paradox-IQ/better-tinker/releases/latest/download/tinker_pro.lua)
- **Changelog / История обновлений:** [`CHANGELOG.md` (RU + EN)](CHANGELOG.md)
- **Feature Guide / Описание функций:** [English (`FEATURES_EN.md`)](FEATURES_EN.md) | [Русский (`FEATURES.md`)](FEATURES.md)
- **Raw Mirror Fallback:** [`tinker_pro.lua` (raw)](https://raw.githubusercontent.com/Paradox-IQ/better-tinker/main/tinker_pro.lua)

---

## What's New in v1.2.18 / Что нового в v1.2.18

### Русский
- Исправлено исчезновение переключателей предметов в инвентаре (включая Blink Dagger): проверка своего HUD переведена на нативный override_selection_entity с необязательной проверкой LIB_HEROES_DATA, исправлен резервный поиск нижней панели и восстановлен поиск слотов через Panorama.GetPanelByName.
- Исправлен выбор одиночной половины живого двойного кемпа в автофарме: при нехватке остаточной маны или в конце минуты скрипт больше не забирает один лагерь из включенной пары, допускает пре-респавн пары при зачищенной одной половине и уходит на фонтан за маной вместо простоя.
- Оптимизирована производительность и FPS: тяжелое размытие фона за HUD-панелями вынесено в отдельную настройку и выключено по умолчанию, убраны лишние сканы карты и объектов при отсутствии опасных героев, снижена нагрузка на отрисовку кругов/карты фарма и добавлено кэширование проверок частиц, звуков и маршрутов.
- Ускорена цепочка комбо и исправлен порядок Dagon с Ethereal Blade: убраны искусственные паузы после мгновенных предметов при взгляде на цель, поджаты окна каста Турелей, Шарда и Блинка, а в Авто, Прокасте и Локе нелетальный Dagon теперь уходит после основных скиллов перед Rearm с повторной проверкой Ethereal Blade и кастом Лазера/Турелей во время его полета.

### English
- Fixed missing Inventory ON/OFF Badges (including Blink Dagger): switched own-HUD detection to native override_selection_entity with safe optional LIB_HEROES_DATA checks, fixed invalid lower HUD panel fallback, and restored Panorama.GetPanelByName slot fallback.
- Fixed Auto-Farm taking solo halves of live enabled double camps: no longer farms a single half from an active pair when low on leftover mana or near minute end, allows :50.5+ pair pre-respawn when either half is cleared, and refills at Fountain when leftover mana cannot afford a 3W pair.
- Optimized FPS and performance: moved GPU blur behind HUD panels to a dedicated toggle (off by default), gated full-map danger zone scans by actual match heroes, reduced circle/farm-map draw overhead, and memoized particle, sound, and route lookups.
- Faster combo chaining and fixed Dagon vs Ethereal Blade order: removed artificial pauses after instant items when already facing the target, tightened Turrets, Shard, and Blink cast windows, and in Auto, Burst, and Lock non-lethal Dagon now fires after core spells before Rearm while re-checking Ethereal Blade and casting Laser or Turrets during its flight.
