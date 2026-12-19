# Better Tinker (Umbrella Dota 2)

Better Tinker (Патч 7.42) для Umbrella (Dota 2): умный автофарм, 4 боевых стиля + Конструктор комбо, Осада (Марши + Турели), предикт Starforge, Смарт-Эскейп, Автододжер Турелями и автообновление.

Better Tinker (Patch 7.42) for Umbrella Dota 2: smart Auto-Farm, 4 Combat styles + Combo Constructor, Siege (March + Turrets), predicted Starforge, Smart Escape, Turret Auto-Dodger, and built-in auto-updater.

Latest Version: **v1.2.9** (`1153998` bytes, SHA-256 `8E12DC5B06AF`)

## Download / Скачать

- **Direct Download (Latest):** [`tinker_pro.lua`](https://github.com/Paradox-IQ/better-tinker/releases/latest/download/tinker_pro.lua)
- **Changelog / История обновлений:** [`CHANGELOG.md` (RU + EN)](CHANGELOG.md)
- **Feature Guide / Описание функций:** [English (`FEATURES_EN.md`)](FEATURES_EN.md) | [Русский (`FEATURES.md`)](FEATURES.md)
- **Raw Mirror Fallback:** [`tinker_pro.lua` (raw)](https://raw.githubusercontent.com/Paradox-IQ/better-tinker/main/tinker_pro.lua)

---

## What's New in v1.2.9 / Что нового в v1.2.9

### Русский
- Срочный фикс Bottle и новый визуал захвата цели (спасибо bonov2083 за репорт!):
- Исправлен критический баг с v1.2.5, из-за которого Bottle вообще перестал питься (несовпадение знакового -1 и беззнакового DOTA_RUNE_INVALID): снова корректно пьется в Rearm, TP, на фонтане, в автофарме и спаме Маршей, а хранимые руны по-прежнему защищены
- Разблокированы переключатели Умного Bottle и безопасных предметов в канале, когда выключен Автофарм (логика уже работала независимо)
- Переработан визуал захваченной цели в комбо (рисуется только при зажатой кнопке комбо, в цветах текущей темы меню): плавная линия от Тинкера к цели, двойное пульсирующее кольцо с вращающимися рисками прицела и компактный шеврон над головой цели

### English
- Critical Smart Bottle fix and upgraded combo target lock visual (thanks to bonov2083 for the report!):
- Fixed critical v1.2.5 regression that stopped Bottle from drinking anywhere (signed -1 vs unsigned DOTA_RUNE_INVALID mismatch): Bottle now drinks properly during Rearm, TP, Fountain, Auto-Farm, and March Spam while still preserving stored runes
- Unlocked Smart Bottle and safe channel item controls in menu when Auto-Farm is disabled (they already worked independently)
- Upgraded active combo target lock visual (shown strictly while holding Combo key, synced to live menu theme): glowing tether line from Tinker to target, pulsing double reticle with rotating crosshair ticks, and minimal overhead chevron
