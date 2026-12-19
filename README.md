# Better Tinker (Umbrella Dota 2)

Better Tinker (Патч 7.42) для Umbrella (Dota 2): умный автофарм, 4 боевых стиля + Конструктор комбо, Осада (Марши + Турели), предикт Starforge, Смарт-Эскейп, Автододжер Турелями и автообновление.

Better Tinker (Patch 7.42) for Umbrella Dota 2: smart Auto-Farm, 4 Combat styles + Combo Constructor, Siege (March + Turrets), predicted Starforge, Smart Escape, Turret Auto-Dodger, and built-in auto-updater.

Latest Version: **v1.2.5** (`1121461` bytes, SHA-256 `D5500D70FF4B`)

## Download / Скачать

- **Direct Download (Latest):** [`tinker_pro.lua`](https://github.com/Paradox-IQ/better-tinker/releases/latest/download/tinker_pro.lua)
- **Changelog / История обновлений:** [`CHANGELOG.md` (RU + EN)](CHANGELOG.md)
- **Feature Guide / Описание функций:** [English (`FEATURES_EN.md`)](FEATURES_EN.md) | [Русский (`FEATURES.md`)](FEATURES.md)
- **Raw Mirror Fallback:** [`tinker_pro.lua` (raw)](https://raw.githubusercontent.com/Paradox-IQ/better-tinker/main/tinker_pro.lua)

---

## What's New in v1.2.5 / Что нового в v1.2.5

### Русский
- Крупная волна исправлений по итогам глубокого аудита кода и механик Dota 2:
- Бой, доджер и сейв: убран срыв канала из-за чужой цели Doom/Winter's Curse, исправлены ключи Clockwerk и Pit of Malice, добавлена конечная длина линейных снарядов, Блинк теперь выпрыгивает из Kinetic Field и Arena, исправлен расчёт lethal по реальной мане/дальности, усилен Auto-Blind через точную цель атаки, защищены Counterspell/Mirror и полёт EBlade перед Dagon
- Управление и интерфейсы: ручной Smart Escape и Bottle работают даже при выключенном автофарме, новый клик после канала сбрасывает старую очередь, пустой Custom-слот больше не запускает Burst, исправлена пересборка темы на закрытом меню (сильный прирост FPS), разнесены клики между панелями и сохранение режима Blink на бейджах
- Автофарм, Bottle и апдейтер: Марш перед домом больше не съедает ману на Rearm+Keen, исправлены условия пары Древних и пред-Реарма TP перед :00, сохранение адреса при отмене опасного TP, стаки не срываются в :54, Bottle не пьёт хранимую руну, исправлены ордера и дальности нейтралок, а апдейтер защищает оригинал и локальные правки при обновлении

### English
- Major reliability, FPS, and mechanics fix wave from deep code & KV audit:
- Combat, Dodger & Escape: stopped cancelling channels on allied Doom/Winter's Curse, fixed Clockwerk and Pit of Malice keys, bounded linear projectile length, enabled Blink out of Kinetic Field/Arena, made lethal math respect real mana/range, improved Auto-Blind target tracking, protected Counterspell/Mirror, and fixed EBlade flight wait before Dagon
- Controls & UI: manual Smart Escape and Bottle now work with Auto-Farm off, fresh manual clicks clear stale channel queue, empty Custom slot shows EMPTY SLOT instead of firing Burst, fixed closed-menu theme rebuild every frame (major FPS gain), isolated panel mouse ownership, and preserved Cursor Blink on badge toggle
- Auto-Farm, Bottle & Updater: return-home March reserves real Rearm+Keen mana, fixed Ancient pair and pre-spawn Rearm logic bugs, preserved TP destination before abort ban, stopped :54 stack cancellations, prevented drinking stored Bottle runes, fixed neutral item orders/ranges, and hardened updater backups and duplicate checks
