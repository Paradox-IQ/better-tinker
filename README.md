# Better Tinker (Umbrella Dota 2)

Better Tinker (Патч 7.42) для Umbrella (Dota 2): умный автофарм, 4 боевых стиля + Конструктор комбо, Осада (Марши + Турели), предикт Starforge, Смарт-Эскейп, Автододжер Турелями и автообновление.

Better Tinker (Patch 7.42) for Umbrella Dota 2: smart Auto-Farm, 4 Combat styles + Combo Constructor, Siege (March + Turrets), predicted Starforge, Smart Escape, Turret Auto-Dodger, and built-in auto-updater.

Latest Version: **v1.1.1** (`1049575` bytes, SHA-256 `5C1FD937B179`)

## Download / Скачать

- **Direct Download (Latest):** [`tinker_pro.lua`](https://github.com/Paradox-IQ/better-tinker/releases/latest/download/tinker_pro.lua)
- **Changelog / История обновлений:** [`CHANGELOG.md` (RU + EN)](CHANGELOG.md)
- **Feature Guide / Описание функций:** [English (`FEATURES_EN.md`)](FEATURES_EN.md) | [Русский (`FEATURES.md`)](FEATURES.md)
- **Raw Mirror Fallback:** [`tinker_pro.lua` (raw)](https://raw.githubusercontent.com/Paradox-IQ/better-tinker/main/tinker_pro.lua)

---

## What's New in v1.1.1 / Что нового в v1.1.1

### Русский
- Починен пропуск двойных кемпов после 1 Марша в тумане (14+23, 3+16, 4+26): скрипт больше не бросает неразведанную пару через 1.6с после первого каста и дочищает оба кемпа до конца; также улучшено добивание последнего мелкого крипа с руки перед возвратом на базу
- Устранен обрыв Rearm в автофарме и спаме Маршей: Mana Draught во время каста теперь применяется безопасно на себя (как Bottle), для Glimmer Cape убрано отключение защиты каста, введены задержка старта Rearm и защита H.move_to от сбития канала
- Починен Алтарь мудрости и фарм линий: скрипт проверяет реальные заряды/КД алтаря и не застревает в деревьях (добавлена точка подхода и антизалипание); исправлена логика безопасной защиты вышек (Рошан больше не блокирует деф линии) и бесконечный цикл PRE-WAVE
- Переработан боевой режим Авто: убран ложный уход в Осаду в рендже Лазера/Шарда с Аганимом, комбо сначала сокращает дистанцию Блинком или шагом до Лазера/Шарда/предметов вместо спама Турелей издалека, добавлен отход от БКБ в упор без холостого Rearm, Шард в Осаде и уведомление при клике по Блинку в панели

### English
- Fixed skipping fog double camps after 1 March (14+23, 3+16, 4+26): unseen pairs are no longer aborted 1.6s after the first cast and now finish clearing cleanly; also improved right-click finishing of lone low-HP survivors before returning to Fountain
- Fixed Rearm cancellations in Auto-Farm and March Spam: Mana Draught now self-targets safely during channels (like Bottle), native IGNORE_CHANNEL items (Glimmer Cape) no longer toggle halt flags, Rearm startup grace and H.move_to channel guard prevent accidental interrupts
- Fixed Wisdom Shrine & lane wave farming: live charge/CD inspection prevents chasing already-taken shrines, walkable ring stand + stuck timeout stop tree stalls, allied tower defense is no longer blocked by distant fights (e.g. Roshan), and PRE-WAVE reset loop is fixed
- Overhauled Auto Combat mode: removed false Siege hijack inside Laser/Shard range with Aghanim's, Burst now closes distance via Blink/Step for Laser + Shard + items before long-range Turret Pull, added melee BKB disengage (no more Rearming in melee range), Warp Grenade in Siege, and Blink badge toggle toast
