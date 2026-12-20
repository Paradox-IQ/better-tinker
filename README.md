# Better Tinker (Umbrella Dota 2)

Better Tinker (Патч 7.42) для Umbrella (Dota 2): умный автофарм, 4 боевых стиля + Конструктор комбо, Осада (Марши + Турели), предикт Starforge, Смарт-Эскейп, Автододжер Турелями и автообновление.

Better Tinker (Patch 7.42) for Umbrella Dota 2: smart Auto-Farm, 4 Combat styles + Combo Constructor, Siege (March + Turrets), predicted Starforge, Smart Escape, Turret Auto-Dodger, and built-in auto-updater.

Latest Version: **v1.2.13** (`1187374` bytes, SHA-256 `288512905A5A`)

## Download / Скачать

- **Direct Download (Latest):** [`tinker_pro.lua`](https://github.com/Paradox-IQ/better-tinker/releases/latest/download/tinker_pro.lua)
- **Changelog / История обновлений:** [`CHANGELOG.md` (RU + EN)](CHANGELOG.md)
- **Feature Guide / Описание функций:** [English (`FEATURES_EN.md`)](FEATURES_EN.md) | [Русский (`FEATURES.md`)](FEATURES.md)
- **Raw Mirror Fallback:** [`tinker_pro.lua` (raw)](https://raw.githubusercontent.com/Paradox-IQ/better-tinker/main/tinker_pro.lua)

---

## What's New in v1.2.13 / Что нового в v1.2.13

### Русский
- Переработан планировщик маршрутов Автофарма: скрипт строго соблюдает отключенные линии, кемпы, режим фарма и якоря телепорта (вышки и крипы на выключенных линиях не используются), убраны лишние перелеты к :00 и хаотичные переключения целей в пути
- Улучшено принятие решений по автостакам начиная с 40-й секунды: учитываются время зачистки, расход маны, безопасность древних, риск пути отвода, занятые союзниками кемпы, лимит стаков и стоп-уровень; при этом зачищенные кемпы защищены от блокировки респавна в :00 на любом уровне, а на интерактивной карте кнопка автостака теперь показывает статус ПАУЗА при временном ограничении
- Улучшена дисциплина возврата на фонтан, расхода маны и Rearm: критически низкий HP приоритетнее стаков и добивания с руки, Bottle с руной не сбивает тайминг ухода, а выбор телепорта учитывает реальное время Rearm
- Исправлен подсчет GPM, CS/мин и XPM в режиме Сессия: ручной фарм до включения, после выключения и во время ручной паузы больше не искажает статистику автофарма
- Доработан Bloodstone: добавлен ползунок порога HP (0% оставляет пороги стилей 55% и 72% для Осады, 1-100% задает общий порог), поддержка Bloodstone в Конструкторе комбо, расширенная проверка боевого контакта на дальности умений и предметов, защита от повторного нажатия при активном баффе и диагностика в Combat Trace
- Исправлены переключатели предметов в инвентаре: при выборе врага или союзника бейджи Тинкера больше не накладываются на чужой инвентарь и не сбиваются при возврате, а Alt-клик всегда уходит в игру для пинга предметов

### English
- Reworked Auto-Farm route planner: strict enforcement of disabled lanes, camps, farm mode, and Keen Teleport anchors (towers and creeps on disabled lanes are skipped), with forced minute-end detours and mid-route target thrashing removed
- Upgraded Auto-Stack decision making starting at :40: weighs clear time, mana budget, ancient safety, pull-path risk, allied farmers, stack cap, and stop level; cleared camps stay protected from :00 spawn body-blocking at all levels, and the interactive map Auto-Stack button now displays PAUSED when temporarily inactive
- Improved fountain retreat, mana, and Rearm discipline: critically low HP overrides stacking and right-click finishing, a Bottle holding a rune no longer breaks fountain readiness, and Keen Teleport checks real Rearm channel time
- Fixed Session GPM, CS/min, and XPM tracking: manual farming before start, after stop, and during manual pauses is excluded from Auto-Farm session stats
- Upgraded Bloodstone: added HP threshold slider (0% uses style defaults 55% and Siege 72%, 1-100% overrides all styles), Custom Combo Constructor support, expanded ranged combat contact checks across spells and items, active-buff double-cast guard, and Combat Trace diagnostics
- Fixed Inventory ON/OFF Badges: inspecting an enemy or ally hero no longer leaves Tinker badges over their inventory or shifts layout when returning, and Alt-click always passes through to the game for item pings
