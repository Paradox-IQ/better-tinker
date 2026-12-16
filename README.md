# Better Tinker (Umbrella Dota 2)

Better Tinker (Патч 7.42) для Umbrella (Dota 2): умный автофарм, 4 боевых стиля + Конструктор комбо, Осада (Марши + Турели), предикт Starforge, Смарт-Эскейп, Автододжер Турелями и автообновление.

Better Tinker (Patch 7.42) for Umbrella Dota 2: smart Auto-Farm, 4 Combat styles + Combo Constructor, Siege (March + Turrets), predicted Starforge, Smart Escape, Turret Auto-Dodger, and built-in auto-updater.

Latest Version: **v1.0.13** (`998676` bytes, SHA-256 `DAEA88B17CFC`)

## Download / Скачать

- **Direct Download (Latest):** [`tinker_pro.lua`](https://github.com/Paradox-IQ/better-tinker/releases/latest/download/tinker_pro.lua)
- **Changelog / История обновлений:** [`CHANGELOG.md` (RU + EN)](CHANGELOG.md)
- **Feature Guide / Описание функций:** [English (`FEATURES_EN.md`)](FEATURES_EN.md) | [Русский (`FEATURES.md`)](FEATURES.md)
- **Raw Mirror Fallback:** [`tinker_pro.lua` (raw)](https://raw.githubusercontent.com/Paradox-IQ/better-tinker/main/tinker_pro.lua)

---

## What's New in v1.0.13 / Что нового в v1.0.13

### Русский
- Починен честный релоад автоапдейтера: в режиме Спрашивать и при ручной установке через карточку скрипты больше не перезагружаются сами через 1.2с, а ждут нажатия кнопки Перезагрузить
- Кнопка Позже и закрытие карточки теперь отменяют отложенную перезагрузку, а в режиме Авто добавлена межскриптовая защита: авторелоад в главном меню ждет окончания загрузки других скриптов Better *

### English
- Fixed honest auto-updater reload behavior: in Ask mode or after manual Update click, scripts no longer auto-reload after 1.2s and wait until you explicitly click Reload
- Clicking Later or closing the card now cancels any pending auto-reload, and Auto mode now coordinates across Better * scripts so main-menu reload waits if another script is still downloading
