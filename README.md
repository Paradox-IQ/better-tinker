# Better Tinker (Umbrella Dota 2)

Better Tinker (Патч 7.42) для Umbrella (Dota 2): умный автофарм, 4 боевых стиля + Конструктор комбо, Осада (Марши + Турели), предикт Starforge, Смарт-Эскейп, Автододжер Турелями и автообновление.

Better Tinker (Patch 7.42) for Umbrella Dota 2: smart Auto-Farm, 4 Combat styles + Combo Constructor, Siege (March + Turrets), predicted Starforge, Smart Escape, Turret Auto-Dodger, and built-in auto-updater.

Latest Version: **v1.2.19** (`1258746` bytes, SHA-256 `A4B5E536DE77`)

## Download / Скачать

- **Direct Download (Latest):** [`tinker_pro.lua`](https://github.com/Paradox-IQ/better-tinker/releases/latest/download/tinker_pro.lua)
- **Changelog / История обновлений:** [`CHANGELOG.md` (RU + EN)](CHANGELOG.md)
- **Feature Guide / Описание функций:** [English (`FEATURES_EN.md`)](FEATURES_EN.md) | [Русский (`FEATURES.md`)](FEATURES.md)
- **Raw Mirror Fallback:** [`tinker_pro.lua` (raw)](https://raw.githubusercontent.com/Paradox-IQ/better-tinker/main/tinker_pro.lua)

---

## What's New in v1.2.19 / Что нового в v1.2.19

### Русский
- Усилена безопасность автообновления: нормализация путей исключает удаление собственной копии при смешении относительного и абсолютного пути, старые дубликаты безопасно переносятся в .bak, а после очистки обязательно перепроверяется целостность установленного файла.
- Исправлены простои автофарма и маршрутизация: в конце минуты при нехватке времени на пару выбирается быстрая одиночная половина, недостижимый по времени стак больше не блокирует фарм живых кемпов, добавлена проверка опасности на середине маршрута при любом ТП, пропуск мертвых вышек и захваченных аванпостов, учет таланта 20 уровня на скорость Keen Teleport и повторные попытки для Алтаря мудрости.
- Улучшен Смарт-Эскейп и защита от сбоев: обнаружение опасных зон работает даже в руте, стане и Kinetic Field, соблюдаются выключенные предметы и прыжок турелями, игнорируются уже задодженные снаряды, убран лишний поиск Блинка после отправки из циклона, а подсчет GPM устойчив к кратковременной недоступности данных игрока.
- Исправлены тайминги комбо и добавлена подсказка решений автофарма: расчет летального прокаста учитывает ману на Hex и реальное снижение HP от Аганима, убрано ожидание полета Ethereal Blade при выключенном Dagon, ожидание после Hex привязано к конкретной цели, а при наведении на плашку статуса отображается причина текущего решения.

### English
- Hardened auto-updater safety: normalized path comparison prevents deleting the active copy when relative and absolute paths mix, old duplicates are safely quarantined to .bak, and the installed file is verified after cleanup.
- Fixed Auto-Farm idle gaps and routing: when a double camp misses the :00 respawn a fast solo half is taken instead, unreachable stack pulls no longer block live camps, midpoint danger is checked on all TP routes, dead towers and lost outposts are skipped, the level 20 Keen Teleport channel talent is accounted for, and Wisdom Shrine retries instead of giving up for 7 minutes.
- Improved Smart Escape and stability: urgent danger zones are detected even while rooted, stunned, or trapped in Kinetic Field, disabled items and turret-jump toggles are respected, evaded projectiles are ignored, redundant post-cyclone Blink searches stop after sending, and GPM tracking ignores transient missing player stats.
- Fixed combo math and added status decision tooltip: lethal burst calc deducts ready Hex mana and reads live Scepter HP reduction, Rearm no longer waits for Ethereal Blade flight without Dagon, Hex micro-wait is scoped to the cast target, and hovering the Status Pill explains the current Auto-Farm or Escape decision.
