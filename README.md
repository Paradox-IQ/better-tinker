# Better Tinker (Umbrella Dota 2)

Better Tinker (Патч 7.42) для Umbrella (Dota 2): умный автофарм, 4 боевых стиля + Конструктор комбо, Осада (Марши + Турели), предикт Starforge, Смарт-Эскейп, Автододжер Турелями и автообновление.

Better Tinker (Patch 7.42) for Umbrella Dota 2: smart Auto-Farm, 4 Combat styles + Combo Constructor, Siege (March + Turrets), predicted Starforge, Smart Escape, Turret Auto-Dodger, and built-in auto-updater.

Latest Version: **v1.2.11** (`1170194` bytes, SHA-256 `F66F43A51DC1`)

## Download / Скачать

- **Direct Download (Latest):** [`tinker_pro.lua`](https://github.com/Paradox-IQ/better-tinker/releases/latest/download/tinker_pro.lua)
- **Changelog / История обновлений:** [`CHANGELOG.md` (RU + EN)](CHANGELOG.md)
- **Feature Guide / Описание функций:** [English (`FEATURES_EN.md`)](FEATURES_EN.md) | [Русский (`FEATURES.md`)](FEATURES.md)
- **Raw Mirror Fallback:** [`tinker_pro.lua` (raw)](https://raw.githubusercontent.com/Paradox-IQ/better-tinker/main/tinker_pro.lua)

---

## What's New in v1.2.11 / Что нового в v1.2.11

### Русский
- Фикс автоапдейтера: убрано залипание проверки обновлений на старом 12-часовом кэше jsDelivr (спасибо zivanov1 за репорт!):
- Добавлены свежие источники проверки версии с коротким кэшем (GitHub Raw, jsDelivr Data API и GitHub Releases API) с запасным переходом на теговые зеркала CDN
- Апдейтер больше не останавливается на первом зеркале со старой версией, а допроверяет остальные источники и берет самую свежую найденную версию
- Усилена проверка списка изменений при обновлении, чтобы устаревший кэш зеркал не отдавал пустую карточку Что нового

### English
- Auto-updater fix: eliminated stale 12-hour jsDelivr cache causing false up-to-date checks (thanks to zivanov1 for the report!):
- Added fresh low-TTL version check endpoints (GitHub Raw, jsDelivr Data API, and GitHub Releases API) with tagged CDN mirrors as fallback
- Updater no longer stops on the first mirror returning an older cached version; it continues probing remaining sources and picks the highest version found
- Hardened remote changelog validation so stale CDN cache cannot return an empty What's New card
