# Better Tinker - Changelog / История обновлений

Русский | English - [README](README.md) | [Гайд (RU)](FEATURES.md) | [Feature Guide (EN)](FEATURES_EN.md) | [Direct Download](https://github.com/Paradox-IQ/better-tinker/releases/latest/download/tinker_pro.lua)

## v1.2.20

### Русский
- Автофарм сохраняет ману на March, Rearm и возврат. Учитывает время полета волны Shiva и не тратит лишний March, если ее урона хватает.
- Живые крипы важнее пустого кеша. При выборе стака учитываются ожидание, обратный путь и время зачистки. Отвод проверяет цель выстрела.
- Отмененный March больше не засчитывается. В подсказке статуса видны маршрут, запас маны и результат стака. Исправлен расчет GPM при пропаже статистики.
- В слотах 5-7 метка предмета временно отключает его только в выбранном комбо. Порядок сохраняется. Расчет урона учитывает ману по шагам до Rearm.
- Добавлен раздельный выбор боевых нейтралок. Blood Grenade и Essence Distiller доступны по желанию и изначально выключены.
- Уточнены проверки Auto Blind, Bottle и ожидания Dagon при смене цели. Инвентарь подтверждает клик при отпускании. Названия клавиш обновляются при смене языка.

### English
- Auto-Farm reserves mana for March, Rearm and the return trip. It waits for a lethal Shiva wave before spending another March.
- Visible creeps take priority over an empty cache. Stack planning accounts for waiting, walking back and clearing. Pulls check the actual attack target.
- Cancelled March casts no longer count. Hover over the status bar for the planned route, mana and stack results. Fixed GPM tracking across missing samples.
- Inventory badges in slots 5-7 temporarily mute items in the selected combo without editing the saved sequence. Damage estimates follow the action order up to Rearm.
- Added individual offensive neutral preferences. Blood Grenade and Essence Distiller are available as optional items, both off by default.
- Improved Auto Blind, Bottle and Dagon wait checks on target changes. Inventory clicks confirm on release. Bind names now follow the selected language.

## v1.2.19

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

## v1.2.18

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

## v1.2.17

### Русский
- Переработан Смарт-Эскейп по ручному бинду и в автофарме: теперь уважаются порядок побега (сначала сейв или Блинк) и все галочки инструментов побега, а Glimmer, Wind Waker и Eul срабатывают и без видимого врага поблизости.
- Умная синхронизация Eul и Wind Waker с откатом Блинка: герой поднимает себя в ветерок только когда Блинк успеет откатиться до приземления, заранее буферизирует мгновенный Блинк на выходе (а при близкой угрозе выбирает быстрый вектор без лишнего разворота), а когда Блинк далеко в откате при близком враге подкидывает одиночного преследователя.
- Сохранение инвиза Glimmer и усиленные сейвы: ручной побег больше не сбивает собственный нераскрытый Glimmer турелями или Реармом, добавлен безопасный каст Glimmer внутри каналов Rearm и Keen Teleport, а также добавлены Lotus Orb для снятия рута/отражения и Shiva's Guard для замедления погони.

### English
- Overhauled manual and Auto-Farm Smart Escape: respects your escape item sequence (save first or Blink first) and all escape tool toggles, and casts Glimmer, Wind Waker, and Eul even when no enemy is currently visible nearby.
- Smart Eul and Wind Waker Blink-CD sync: self-cyclones only when Blink will be ready before landing, buffers an instant post-cyclone Blink (picking a fast zero-turn cone when danger is close), and defensively cyclones a solo nearby chaser when Blink is on long cooldown.
- Glimmer invisibility hold and extra saves: manual escape no longer breaks unrevealed Glimmer with Turrets or Rearm, casts Glimmer safely inside Rearm and Keen Teleport channels, and adds Lotus Orb dispel/reflect plus Shiva's Guard slow against close chasers.

## v1.2.16

### Русский
- Комбо бережёт Ethereal Blade, если опасный физический керри успеет включить БКБ до попадания. Если контроля хватает на разворот и полёт, Тинкер применяет предмет по врагу.
- При удержании Ethereal комбо продолжается без ожидания снаряда. Опцию можно отключить в настройках предметов комбо.

### English
- Combos hold Ethereal Blade if a nearby physical threat can activate BKB before impact. Tinker can still cast it on the enemy if a disable covers the turn and projectile travel.
- While Ethereal is held, the combo continues without waiting for a projectile. You can turn this off in combo item settings.

## v1.2.15

### Русский
- Когда все три линии выключены и до выбранного кемпа слишком далеко пешком, автофарм может телепортироваться к безопасной союзной вышке рядом с ним. Фарм линий остаётся выключенным. Запрет на TP через отключённую тройку сохранён.
- После ручной отмены Rearm скрипт ждёт 0,45 секунды перед повторным автоматическим Rearm. Для мгновенной отмены одним нажатием выберите Одиночный Стоп в настройках анти-фейла.

### English
- With all lanes disabled, Auto-Farm can teleport to a safe allied tower near an enabled camp when walking there would take too long. Lane farming stays off. Disabled triangles still block TP.
- After you cancel Rearm, the script waits 0.45 seconds before automatically casting it again. Select Single Stop in Anti-Fail Settings to cancel with one press.

## v1.2.14

### Русский
- Автофарм больше не телепортируется через отключенную тройку к другой цели. Если оба кемпа выключены или выбран фарм только линий, скрипт пропустит аванпост, вышку и крипов в этой зоне.
- При выборе одиночных и двойных кемпов автофарм проверяет пеший путь, в том числе после TP. Если путь слишком длинный, он ищет другую цель. После сорванного TP на стак заново проверяет время подхода.
- На интерактивной карте добавлена индикация доступности тройки (цвет точки 2/2, 1/2, 0/2 и статус TP в подсказке), а пеший лимит и блинк в пути защищены от зависаний на деревьях и до получения телепорта на 6-м уровне.

### English
- Auto-Farm no longer teleports through a disabled triangle to reach another target. With both camps disabled or Lanes Only selected, it skips the outpost, towers and creeps in that area.
- Auto-Farm checks walking distance to single and double camps, including the walk after TP. It looks for another target if the route is too long and rechecks the timing after a failed TP for a stack.
- Added triangle availability indicators on the interactive map (2/2, 1/2, 0/2 dot colors and TP status in tooltip), plus obstacle-aware travel Blink fallback and pre-level-6 walk safety so Auto-Farm does not stall.

## v1.2.13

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

## v1.2.12

### Русский
- Обновлен список нейтральных артефактов строго под патч 7.42 (спасибо lordthecharlie за репорт!):
- Убраны 14 удаленных из игры нейтралок и пустышка Stonefeather Satchel; добавлена умная поддержка Brick, Metamorphic Mandible, Idol of Scree'Auk, Witchbane, Riftshadow Prism и Demonicon в бою, фарме и эскейпе
- Psychic Headband в бою больше не отталкивает цель за пределы Лазера на дистанции и работает только как сейв-отталкивание вблизи
- Фикс приоритета Шарда на дистанции при добивании (спасибо fazeee за репорт!): если лоу-ХП цель без контроля стоит дальше Лазера, но уже в ренже Шарда, Тинкер сначала дает Шард с места вместо подбега пешком, а сам каст Шарда защищен от срыва шагом на развороте

### English
- Updated neutral artifacts strictly for Patch 7.42 (thanks to lordthecharlie for the report!):
- Removed 14 deprecated neutral items and no-op Stonefeather Satchel; added smart support for Brick, Metamorphic Mandible, Idol of Scree'Auk, Witchbane, Riftshadow Prism, and Demonicon across combat, farm, and escape
- Psychic Headband in combat now only peels close divers instead of knocking targets out of Laser and Starforge range
- Fixed ranged Shard priority on lethal execute (thanks to fazeee for the report!): when an uncontrolled low-HP target is outside Laser range but inside Shard range, Tinker casts Warp Flare from place instead of walking in, with turn-aware cast locks on all Warp Flare casts

## v1.2.11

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

## v1.2.10

### Русский
- Фикс добивания Лазером и реальной дальности каста (спасибо zivanov1 и fazeee за репорты!):
- Учтена реальная сумма радиусов моделей (хитбоксов) для всех таргет-кнопок (Лазер, Шард, Дагон, Хекс, Етерил, Орчид, Алебарда, Нуллифаер, Форс, Еул): убрана мертвая зона на максимальной дистанции, где скрипт зря шел пешком вместо мгновенного каста
- Добавлено безопасное добивание в 1-2 шага для летального Лазера, Шарда, Дагона и Кадуцея в Прокасте и Локе (Осада всегда бьет только с места): отдает каст напрямую с защитой от толпы, опасных зон, отводящего курсора и мгновенной разблокировкой при Блинке врага
- Исправлен баг в Прокасте, когда Шард на перезарядке мешал сближению под летальный Лазер и тратил время на Турели и Марши до добивания цели с лоу HP

### English
- Fixed lethal Laser finishing and true cast range (thanks to zivanov1 and fazeee for the reports!):
- Added true hull-radius padding for all unit-target spells and items (Laser, Warp Flare, Dagon, Hex, EBlade, Orchid, Halberd, Nullifier, Force, Eul), eliminating the max-range dead zone that caused unnecessary walking instead of instant casts
- Added safe native 1-2 step walk-cast lethal execute for Laser, Warp Flare, Dagon, and Caduceus in Burst and Lock (Siege stays strictly in place), guarded against crowds, danger zones, retreating cursor, and instant unlock if target blinks away
- Fixed Burst range and priority bug where Warp Flare on cooldown blocked closing distance for lethal Laser and wasted time on Turrets or March before finishing low-HP targets

## v1.2.9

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

## v1.2.8

### Русский
- Поддержка Heaven's Halberd и Skypiercer в комбо (спасибо shivvykkol за идею!):
- Добавлены парой Heaven's Halberd и улучшенный Skypiercer в боевые предметы (включены по умолчанию, работают по любой цели в Авто, Прокасте, Локе и вблизи в Осаде)
- Умная цепочка дизарма: не наслаивается на Хекс, стан или уже активную Алебарду (продлевается под конец), не тратится в BKB, Lotus и Linken, но накидывается поверх Ethereal Blade
- Добавлены кликабельные бейджи ВКЛ/ВЫКЛ в инвентаре, иконка в Конструкторе (сама меняется на Skypiercer при апгрейде), учет в Ex Machina и опция сбития Линки (выключена по умолчанию)

### English
- Heaven's Halberd and Skypiercer combo support (thanks to shivvykkol for the suggestion!):
- Added paired Heaven's Halberd and upgraded Skypiercer to Combat Items (enabled by default, casts on any valid target in Auto, Burst, Lock, and close range in Siege)
- Smart disarm chaining: avoids stacking over Hex, stun, or active disarm (chains right before expiry), respects BKB, Lotus, and Linken, and still applies over Ethereal Blade
- Added inventory ON/OFF badges for both items, Combo Constructor icon (auto-switches to Skypiercer when upgraded), Ex Machina refresh check, and optional Linken breaker entry (OFF by default)

## v1.2.7

### Русский
- Анти-суицид боевого Блинка и умный приоритет Шарда (спасибо bonov2083 и fazeee за репорты!):
- Жесткий анти-суицид фильтр боевого Блинка: больше не прыгает в центр замеса под 2+ врагов без BKB, выбирает безопасный внешний край дальности каста или отменяет прыжок, а также честно считает врагов вокруг цели на всей дистанции
- Усилен Блинк к курсору: не залезает в клещи между 2+ врагами и учитывает Мишку, панды, Аганим Vengeful Spirit и Tempest Double как живые угрозы
- Умный приоритет Шарда (Warp Flare) в Burst и Lock: если цель чуть дальше Лазера, но достается Шардом, сразу кидает Шард первым для 100% замедления и добирает Турелями и Лазером; вблизи оставляет Шард последним, чтобы не выталкивать из-под Лазера

### English
- Anti-suicide Combat Blink and smart Warp Flare priority (thanks to bonov2083 and fazeee for the reports!):
- Hard anti-suicide filter for Combat Blink: no longer blinks into 2+ enemies without BKB, prefers outer cast-range positions or cancels unsafe blinks, and counts enemies around the target at full range
- Improved Cursor Blink safety: avoids blinking into a 2+ enemy sandwich and treats Spirit Bear, Brewlings, Venge Aghs, and Tempest Double as live blink-avoidance threats
- Smart Warp Flare (Shard) priority in Burst and Lock: opens with Shard when target is outside Laser range but inside Shard range for instant 100% slow, and keeps Shard after Laser at close range

## v1.2.6

### Русский
- Поддержка клонов, Аганим-копий и боевых саммонов (спасибо xakaer1007 за репорт по Arc Warden!):
- Комбо теперь работает по клону Arc Warden (Tempest Double), клонам Meepo, Аганим-копии Vengeful Spirit, Мишке Lone Druid и пандам Brewmaster, а также опционально по Голему Warlock, птицам Visage и обычным иллюзиям
- Добавлен мультиселект Доп. цели комбо в настройках боя (обычные герои всегда имеют приоритет при равной позиции у курсора)
- Те же боевые копии, Мишка и панды теперь учитываются в Auto-Blind, Smart Escape, прицеливании Маршей и Доджере Турелями

### English
- Support for clones, Aghs copies, and hero-like summons (thanks to xakaer1007 for the Arc Warden report!):
- Combo now works on Arc Warden Tempest Double, Meepo Clones, Vengeful Spirit Aghs Illusion, Lone Druid Spirit Bear, and Brewmaster Brewlings, plus optional Warlock Golem, Visage Familiars, and regular illusions
- Added Extra Combo Targets selector in Combat settings (real heroes always take priority over nearby copies and summons)
- Those combat copies, Spirit Bear, and Brewlings are now also recognized by Auto-Blind, Smart Escape, March aiming, and Turret Dodger

## v1.2.5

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

## v1.2.4

### Русский
- Крупный рефакторинг боевого движка и доджера (спасибо за разборы и репорты 666999dark и xakaer1007!):
- Исправлен провал Блинк-врыва и задержка 1.5-3с перед комбо: добавлены умный учет разворота, синхронизация с Humanizer, анти-спам и фолбэк Блинка в бой
- Переработана логика Starforge / Meteor Hammer и связка прокаста (Патч 7.42): больше не летит в свободно бегущую цель без контроля; сначала летят Hex/Atos и Ethereal Blade, и только потом Starforge с точным расчетом тайминга, за ним сразу Dagon до Rearm
- Починен затык Dagon после Rearm и спам Glimmer в Rearm: Dagon больше не откладывается за Rearm и не перебивается другими приказами за 1 тик
- Доджер Турелями пофиксил добег Бары (и других рывков): турели больше не тратятся впустую с другого конца карты, а ставятся на перехват прямо под Бару перед ударом для сбития разгона
- Автофарм: усилен приоритет стака и фарма своего Треугольника с Древними (споты 3 и 28 за Свет и зеркало за Тьму)

### English
- Major Combat & Turret Dodger overhaul (special thanks to 666999dark and xakaer1007 for reports!):
- Fixed 1.5-3s Blink engage freeze & dropped orders: unified turn-aware Blink casting, cooldown-sync unlock, camera-bounds scoring, and anti-spam fallback
- Overhauled Starforge / Meteor Hammer & Patch 7.42 combo sequence: never wastes Starforge on uncontrolled walking targets; casts Hex/Atos + Ethereal Blade before Starforge, followed immediately by Dagon before Rearm
- Fixed Dagon firing after Rearm and Glimmer-in-Rearm queue flooding: targeted items lock cleanly until server cooldown instead of overwriting each other in 1 tick
- Turret Auto-Dodger overhaul for Spirit Breaker Charge and dashes: stops wasting Turrets cross-map and drops them directly on Charge's predicted path to cancel it
- Auto-Farm: boosted proactive stacking and farming priority for own Ancient + Large Triangle double camp (spots 3 & 28)

## v1.2.3

### Русский
- Починен бесконечный цикл Rearm -> срыв -> Glimmer в Автофарме (спасибо 666999dark за репорт!): партиклы и звук собственного или союзного Глиммера/инвиза больше не принимаются за вражеского инвизника под ногами, а Smart Escape больше не сбивает Rearm ради Глиммера (жмет его прямо в канале) и не обрывает только что запущенный Rearm/Keen TP под Глиммером

### English
- Fixed infinite Rearm -> abort -> Glimmer loop during Auto-Farm (thanks 666999dark for reporting!): self and allied Glimmer/invis particles and sounds are no longer misclassified as an enemy invis hero at Tinker's feet, Smart Escape casts Glimmer channel-safely during Rearm instead of cancelling it, and escape Rearm/Keen TP start/keep conditions are now fully consistent under Glimmer

## v1.2.2

### Русский
- Починен Glimmer Cape в Конструкторе комбо и после Rearm: связка Глиммер -> Rearm теперь жмет Rearm сразу за 1 тик без паузы на 1.35с, а в кастомном слоте с ручным Глиммером авто-Глиммер в Rearm больше не перебивает порядок; также убрана задержка следующего цикла комбо после окончания Rearm с Глиммером
- Усилена защита канала Rearm и мгновенный выход из него: поправлен битовый флаг поведения предметов при касте во время канала (для Glimmer/Shiva/Shadow Blade больше никогда не отключается защита канала), закрыто микро-окно между тиками старта Rearm, а при завершении или сбитии Rearm кулдаун приказов и шага сбрасывается моментально без простоя
- Точный цикл прокаста и Конструктора: комбо больше не уходит в преждевременный Rearm во время полета Ethereal Blade (скорость снаряда обновлена под 7.42) или на тике шага к дистанции каста, защитный Блинк от БКБ/Осады всегда отходит безопасно даже в режиме Блинка к курсору, а в список эскейпов Авто -> Лок добавлены Kez, Slark, Dark Willow, Ringmaster и Ember

### English
- Fixed Glimmer Cape in Custom Combo Builder and post-Rearm cycles: placing Glimmer before Rearm now chains directly into Rearm with zero 1.35s invis stall, Custom slots with manual Glimmer before Rearm are no longer hijacked by auto Glimmer-in-Rearm, and normal combos no longer pause after finishing Rearm under Glimmer
- Hardened Rearm channel protection & instant recovery: fixed bitwise behavior checks for channel-safe item casting (native IGNORE_CHANNEL items like Glimmer/Shiva never toggle halt flags and now pass real target origin), unified Rearm pending guard across order/move/anti-fail, and cleared order/move locks immediately when Rearm finishes or gets interrupted
- Tighter burst & Custom Builder flow: blocked premature Rearm while Ethereal Blade is mid-flight (updated to Patch 7.42 projectile speed) or while stepping into cast range, forced defensive BKB/Siege Blinks to disengage safely even in Cursor Blink mode, and added Kez, Slark, Dark Willow, Ringmaster, and Ember escapes to Auto -> Lock

## v1.2.0

### Русский
- Прокаст в 1 тик без искусственных пауз: мгновенные предметы (BKB, Hex, Orchid, Atos/Gleipnir, Nullifier, EBlade, Shiva, Dagon и боевые нейтралки) теперь жмутся одной пачкой за 1 тик при развороте к цели с защитой от дабл-каста и полета EBlade; бэксвинг Лазера сразу обнуляется при уходе скилла в КД, а в Конструкторе заработала та же быстрая связка
- Мгновенное добивание (Instant Execute) и ротация 7.42: если цель умирает сразу от Дагона, Кадуцея, Шарда или Лазера, скрипт добивает ее моментально без лишних Турелей/Маршей; в полном прокасте Турели (0.10с) летят раньше Лазера (0.40с) с предиктом движения цели (+0.48с) и защитой от случайного самоотталкивания
- Живой Блинк Тинкера и анти-суицид Блинк к курсору: добавлен Блинк-репозишн перед Rearm (уход на безопасный угол/в деревья, если герой виден, вплотную к врагу или реармит в той же точке), приоритет деревьев и хайграунда теперь работает во всех стилях боя, а Блинк к курсору больше не прыгает в хитбокс врага и жмется только по делу (сближение, репоз после Rearm или далекий курсор)
- Живое движение в бою и четкая разница стилей: Тинкер плавно скользит к курсору между кастами, не тратит время на бесполезные тычки с руки в мид/лейте (11+ ур.), делает шаг-кайт перед Rearm в упор; Авто теперь сам переключается на Лок против мобильных героев с эскейпами, а Политика Маршей честно отрабатывает все режимы (Умно, Rearm 2+/контроль, Всегда, Выкл)

### English
- 1-tick instant item burst with zero artificial sleeps: 0-cast-point items (BKB, Hex, Orchid, Atos/Gleipnir, Nullifier, EBlade, Shiva, Dagon, offensive neutrals) now chain in a single tick when facing target with per-item debounce and EBlade flight sync; Laser backswing cancels the instant it enters cooldown, and Custom Builder chains instant items the same way
- Instant Lethal Execute & true Patch 7.42 spell order: lethal targets are executed immediately with Dagon, Caduceus, Warp Grenade, or Laser without wasting slow Turrets/March/Starforge; Deploy Turrets (0.10s) now fires before Laser (0.40s) with velocity prediction (+0.48s) and self-knockback safety clamp
- Live Tinker Blink-Repositioning & anti-suicide Cursor Blink: added pre-Rearm Reposition Blink when exposed, too close, or repeating the same Rearm spot; tree-edge & high-ground preference now works across all combat styles, and Cursor Blink clamps outside enemy hitboxes while triggering only when engaging, repositioning after Rearm, or aiming cursor far
- Fluid combat movement & sharper slot roles: continuous cursor gliding during Hit & Run and cast windows, no more useless late-game right-clicks (lvl 11+ with Rearm), pre-Rearm melee kite step, Auto now routes to Lock against escape-ready mobile heroes, and Combat March Policy cleanly honors Smart / Rearm Lv2+ / Always / Off

## v1.1.1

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

## v1.1.0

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

## v1.0.14

### Русский
- Починен честный релоад автоапдейтера: в режиме Спрашивать и при ручной установке через карточку скрипты больше не перезагружаются сами через 1.2с, а ждут нажатия кнопки Перезагрузить
- Кнопка Позже и закрытие карточки теперь отменяют отложенную перезагрузку, а в режиме Авто добавлена межскриптовая защита: авторелоад в главном меню ждет окончания загрузки других скриптов Better *

### English
- Fixed honest auto-updater reload behavior: in Ask mode or after manual Update click, scripts no longer auto-reload after 1.2s and wait until you explicitly click Reload
- Clicking Later or closing the card now cancels any pending auto-reload, and Auto mode now coordinates across Better * scripts so main-menu reload waits if another script is still downloading

## v1.0.12

### Русский
- Починен ложный побег и срыв ТП от глобальных способностей (ульта Зевса, Global Silence, Wrath of Nature, Rocket Flare, Thirst, Track, Amplify): глобальные партиклы, звуки и временный обзор больше не принимаются за врага/инвизника рядом и не сбивают Keen Teleport
- Устранены суицидальные прыжки и ТП на опасные линии: запрещены блинки и ТП за реку на темной карте и вблизи вражеских вышек, починен обход опции Беречь Blink в темноте на дальней дистанции, добавлена строгая проверка безопасности в перехвате волны
- Переработан точный расчет маны в Автофарме: единая формула с учетом активного тика Bottle, реального лимита глотков за время каста (60 маны/2.7с), Mana Draught и Arcane Ring; убран слив последней маны в Rearm без запаса на ТП домой
- Добавлено умное опциональное добивание нейтралов Лазером (в шестеренке Умное добивание, с настраиваемым мин. уровнем, по умолчанию с 12 ур.): добивает одиночных жирных крипов только когда Лазер убивает, экономит Rearm+March и сохраняет ману на ТП

### English
- Fixed false panic-escapes and TP cancels from global abilities (Zeus Thundergod's Wrath, Global Silence, Wrath of Nature, Rocket Flare, Thirst, Track, Amplify): global particles, sounds, and temporary reveals no longer spoof a nearby fog/invis enemy or abort Keen Teleport
- Eliminated suicidal lane jumps and TPs: blocked cross-river blinks and creep TPs on dark/cautious maps and near enemy towers, fixed dark-map Blink hold bypass at long distance, and gated lane wave hijack with full safety checks
- Reworked Auto-Farm mana math into one accurate source of truth: accounts for active Bottle buff, realistic sip rate (60 mana/2.7s), Mana Draught and Arcane Ring; fixed spending final mana on Rearm without leaving Keen TP reserve
- Added optional smart Laser neutral finisher (in Smart Finishers gear with configurable min hero level, default lvl 12): finishes lone tanky survivors only when Laser kills them, saves a full Rearm+March, and preserves home TP mana

## v1.0.11

### Русский
- Починен баг ручного отступления (Smart Escape): скрипт больше не сбивает собственный ультимейт Rearm на следующем тике после его запуска для отката турелей и блинка
- Умный анти-оверконтроль Шарда (Warp Grenade), Хекса и Атоса в 1: Авто, 2: Прокаст и 3: Лок: не тратит 0.2с на Шард поверх долгого стана/Хроно/Блэкхола/Хекса (выше ДПС), но автоматически продлевает контроль стык-в-стык за ~0.5с до окончания (Хекс за 0.35с, только поверх жесткого стана)
- Усилен Автододж Турелями через внутренний LinearProjectilesManager Umbrella: теперь ловит и уклоняется от партикловых снарядов вроде Bushwhack (Hoodwink), Blast Off (Techies) и Celestial Hammer (Dawnbreaker)

### English
- Fixed manual Smart Escape bug: no longer self-aborts its own Rearm on the next tick after starting Rearm to refresh Turrets and Blink
- Smart chain-CC anti-overcontrol for Shard (Warp Grenade), Hex, and Atos across 1: Auto, 2: Burst, and 3: Lock: skips wasting 0.2s cast point on Warp over long stuns/Chrono/Black Hole/Hex for higher DPS, then seamlessly chains it right before CC expires (~0.5s window; Hex at 0.35s over hard stuns only)
- Upgraded Turret Auto-Dodger with Umbrella's internal LinearProjectilesManager to catch particle-based projectiles like Hoodwink Bushwhack, Techies Blast Off, and Dawnbreaker Celestial Hammer

## v1.0.10

### Русский
- Крупная переработка Автофарма: убраны простои на фонтане (быстрый вылет с учетом 3с ауры, сброс кэша кемпов ровно в :00 и ранний пре-ТП к респавну), починен игнор 3x-4x стакнутой тройки (мульти-заходы с быстрым рефилом и реальная оценка голды стаков), ускорен ранний фарм на 6-11 ур. и кэширование спотов без фризов
- Добавлен Помощник фарма (клик по метке двойного спота в мире сам встает и кастует Марши + шахматная подсказка лучшего спота/стака при ручной игре), Анти-фейл Rearm и ТП + буфер следующей кнопки, тумблер Защита автофарма и отдельный бинд Спам Маршей
- Усилена защита от ганков и AoE: ловит инвизников по VBE (на себе, союзниках и крипах) и точкам ухода в инвиз на MapHack, обходит союзные и вражеские Хроносферы/Блэкхолы, активно вылезает из Static Storm, тучки Рики и опасных зон, отменяет опасный ТП и Rearm
- Починено Умное комбо (1: Авто / Прокаст / Лок): аккуратный подход на край дальности Лазера, Шарда и предметов вместо спама одних турелей; ручка перетаскивания панели комбо теперь работает без Ctrl; обновлены HUD пилюля и 3 стиля Карты фарма

### English
- Major Auto-Farm overhaul: eliminated Fountain idle stalls (faster departure using full linger aura, instant :00 camp cache reset, earlier pre-respawn TP), fixed ignored 3x-4x stacked Triangles (multi-trip clearing + true stack gold valuation), boosted early-game lvl 6-11 tempo, and cached pair building
- Added Farm Assistant (click double-camp world badges for instant auto-clear + best-spot/stack hints in manual play), Anti-Fail Rearm & TP with Next-Action Queue, Auto-Farm Input Lock, and dedicated March Spam keybind
- Upgraded threat & AoE defense: catches invisible enemies via VBE (self/allies/creeps) and MapHack invis-cast positions, avoids ally & enemy Chronosphere/Black Hole, actively escapes Static Storm, Riki Smoke Screen and lethal AoEs, and reliably aborts Rearm/TP
- Fixed Smart Combo (1: Auto / Burst / Lock): steps safely to outer edge of Laser, Shard, and item range instead of spamming only Turrets; Combo Bar top grip drags directly without Ctrl; added magnetic edge-dock Status Pill and 3 Farm Map styles

## v1.0.9

### Русский
- Починен дедлок в комбо 1: Авто и 2: Прокаст с Meteor Hammer / Starforge и Шардом: раньше Метеор ждал Warp Grenade, а Warp ждал Метеор, из-за чего Тинкер спамил только Лазер + Реарм; теперь Метеор кастуется сразу с защитой падения от сбития Warp
- Починены Турели в 1: Авто и 2: Прокаст: в режиме Авто турели теперь всегда ставятся в радиусе боя (а не только по оглушенной цели), добавлено умное боевое применение Caduceus (добивание и подтягивание идущего на тебя врага)

### English
- Fixed deadlock in 1: Auto and 2: Burst with Meteor Hammer / Starforge and Shard: previously Meteor waited for Warp Grenade while Warp waited for Meteor, leaving Tinker spamming only Laser + Rearm; Meteor now casts immediately while shielding its fall from Warp knockback
- Fixed Deploy Turrets in 1: Auto and 2: Burst: Auto turret mode now always deploys turrets in combat range (not only on stunned targets), plus added smart offensive Caduceus casts (lethal finish and pulling approaching enemies)

## v1.0.8

### Русский
- Починен критический баг расчета урона в тройке и на двойных кемпах: Тинкер больше не улетает на ТП после 1 Марша с полной маной и не оставляет недобитых эншентов, добавлен запас урона для жирных эншентов и запрещен ранний сброс Реарма в лесу
- Починен перекрестный каст Маршей на двойных кемпах (включая 7+21): убраны дублирующиеся углы в одном направлении, выбор точки стояния теперь требует перпендикулярную пару углов (влево + вверх под 90 градусов)
- Улучшено разбиение кемпов на пары (оптимальный подбор максимума пар вместо жадного) и авто-переключение соло-цели в пару при респавне соседа, чтобы скрипт не фармил кемп в соло рядом с живым парным кемпом

### English
- Fixed critical double-camp and Triangle damage calculation bug: Tinker no longer TPs out after 1 March with full mana or leaves tanky Ancients alive, added extra damage buffer for Ancients and disabled early Rearm skip on neutral camps
- Fixed cross-hatch March angles on double camps (including 7+21): removed near-duplicate angles and required genuinely non-parallel perpendicular cast directions (e.g. left + up at 90 degrees) when picking stand spots
- Upgraded double-camp pairing to maximum-cardinality matching plus automatic solo-to-pair upgrade on respawn so Tinker never farms a camp solo when its pair partner is alive nearby

## v1.0.7

### Русский
- Починен Лазер в режиме 1: Авто (и в Локе/Осаде/Конструкторе): снят запрет на каст Лазера с Шардом, Лазер в Локе дается до Warp Grenade, уточнена базовая дальность 600 и добавлена защита анимации каста 0.4с с учетом разворота и пинга
- Починен ТП на союзных крипов и перебежки в автофарме: Keen Conveyance 2+ ур. и тревел-Блинк теперь работают при врагах в тумане с проверкой риска, поправлена оценка времени ТП на крипов и убраны лишние пробежки пешком к далеким и умирающим пачкам
- Улучшено расположение карточек автообновления между скриптами серии Better, чтобы окна обновлений выстраивались аккуратно друг под другом без наложения

### English
- Fixed Laser in 1: Auto (and Lock/Siege/Constructor): removed the Shard restriction in Lock, cast Laser before Warp Grenade knockback, fixed base cast range to 600, and added turn/ping-aware 0.4s cast-point protection
- Fixed allied lane-creep Keen Conveyance TPs and pathing in Auto-Farm: lvl 2+ creep TP and lane travel Blink now work cleanly when enemies are in fog with risk checks, fixed creep TP ETA math, and stopped long on-foot walks or ping-ponging to dying waves
- Improved shared update card stacking across Better scripts so multiple update windows stack neatly without overlapping

## v1.0.6

### Русский
- Усилен запас урона Маршей в лейте и на двойных кемпах (минимум 2 Марша на живую пару и перекрестные направления каста), чтобы эншенты и кемпы не выживали при отводе во время ТП
- Умный выбор крипа для Keen Conveyance: не телепортируется на одиночного дальника под фокусом без милишников впереди и предпочитает свежую вторую пачку позади
- Фильтр ТП на линию: не тратит Keen Conveyance на умирающую пачку из 2 крипов

### English
- Increased late-game and double-camp March overkill margin (minimum 2 Marches on live pairs with cross-hatch cast angles) so Ancients and camps do not survive when chasing during TP
- Smarter Keen Conveyance creep anchor selection: avoids exposed lone ranged creeps without melee shields and prefers the fresh approaching wave right behind
- Tightened lane wave TP filter so Tinker does not waste Keen Conveyance on 2 dying lane creeps

## v1.0.5

### Русский
- Починен боевой Блинк и защита канала Rearm: убран штраф фермерского риска, добавлены тумблеры Блинк к курсору в комбо и Бежать к курсору в комбо, комбо больше не сбивает собственный Rearm
- Переработан полноценный Hit & Run (догоняет цель на точную ренжу с предиктом) + строгий порядок шагов в Конструкторе, режим Авто (слот 1) не залипает в Осаде, убраны дубли турелей (18 иконок)
- Исправлены фантомные ~TP WAVE и беготня у Т3/Фонтана: убран слепой TP WAVE, добавлены проверки линии фронта, базы и наличия крипов, снят лок старой точки линии и цикл PRE-WAVE
- Исправлен фарм в лейте и тройке: убраны тычки по кемпам в лейте (учтен уровень и LATE-фаза), убраны подвисания WAIT / CHECK / PEEK и лишний кайт при высоком ХП, согласованы точки тройки и прыжок турелями
- Исправлены зоны фарма нижнего леса (слияние Camps.GetAll и JungleCampsManager, правильное деление сторон у реки, пары до 2180, дефолты v4) и стак боковых кемпов рядом с тройкой

### English
- Fixed Combat Blink and Rearm channel shield: removed farm risk penalty, added Blink to Cursor and Move to Cursor in Combo toggles, and prevented Combo orders from canceling Rearm
- Rebuilt full Hit & Run chasing into exact cast range + strict sequential execution in Combo Constructor, fixed Auto mode (slot 1) falling into Siege, and merged duplicate Turret icons (18 clean icons)
- Fixed Auto-Farm phantom ~TP WAVE and T3/Fountain loops (removed blind TP WAVE, added frontline/base/creep checks, unlocked stale lane stand_pos, fixed PRE-WAVE loop)
- Fixed late-game Auto-Farm and Triangle routing: disabled camp auto-attacks in LATE/high-level phase, removed WAIT / CHECK / PEEK stalls and unnecessary high-HP camp kiting, and synced Triangle safe-stand + turret jump
- Fixed bottom jungle farm zones (merged Camps.GetAll + JungleCampsManager, fixed river team split, 2180u pair range, v4 defaults) and side-camp stacking next to the triangle

## v1.0.4

### Русский
- Авто-восстановление биндов Комбо, Эскейпа, Фарма, Карты и Доджа после переноса вкладок в v1.0.3 + индикатор НЕТ БИНДА на панели слотов, если клавиша комбо не назначена
- Переключатель Включить в Автофарме больше не отключает Комбо и Автододж Турелями: боевой движок, панель слотов и бейджи инвентаря работают независимо
- Исправлена панель слотов и бейджи: убрано перекрытие ручки с Status HUD, добавлен захват KEY_UP и Alt+Клик по слотам, кастомные слоты К1-К3 не сбрасываются на слот 1
- Добавлен Eul / Wind Waker в список боевых предметов и бейджей инвентаря, а также локализованы подсказки иконок MultiSelect
- Убран режим Кайт (слот 4) - в боевой панели остались 4 основных стиля (Авто, Прокаст, Лок, Осада) и 3 кастомных слота К1-К3 (5-7) с авто-миграцией сохраненных цепочек
- Исправлен баг в Прокасте (слот 2): Кадуцей и Форс больше не кидаются на себя лицом к врагу под Starforge/Meteor Hammer
- Добавлены Ethereal Blade и Dagon (с учетом полета Этериала и тумблеров предметов) в режим Лок (слот 3)

### English
- Auto-restored Combo, Escape, Farm, Map, and Dodger keybinds after the v1.0.3 tab move plus a NO KEY indicator on the Combat Bar when unbound
- Decoupled Auto Farm -> Enable from Combat and Turret Dodger so turning off Auto-Farm no longer disables Combo, Combat Bar, or Inventory Badges
- Fixed Combat Bar grip overlap with Status HUD, added KEY_UP swallow and Alt+Click slot toggling, and stopped custom slots C1-C3 from resetting to slot 1
- Added Eul / Wind Waker to combat items and inventory badges, and localized MultiSelect item tooltips
- Removed Kite mode (slot 4) - Combat Bar now features 4 core styles (Auto, Burst, Lock, Siege) plus 3 custom slots C1-C3 (5-7) with automatic migration of saved sequences
- Fixed Burst mode (slot 2): Caduceus and Force Staff no longer self-cast toward enemies during Starforge/Meteor Hammer combos
- Added Ethereal Blade and Dagon (with EBlade flight sync and item toggles) to Perma-Lock mode (slot 3)

## v1.0.3

### Русский
- Обновлен интерфейс, визуалы и карта фарма: вкладка Автофарм вынесена отдельно перед Конфигами, боевые и нейтральные предметы переведены на сетки иконок с перетаскиванием приоритета, исправлено размытие тем и работа бейджей ВКЛ/ВЫКЛ прямо в инвентаре
- Ускорен выход из стака на :58-:00: убрана лишняя задержка после спавна, добавлен мгновенный переход на ближнюю пачку крипов или ранний Rearm на позиции отвода
- Оптимизирован фарм линий и добавлен проактивный ТП на волну (TP WAVE): Тинкер не тратит лишних Маршей на стыке пачек, захватывает дальнего крипа на линии и заранее прилетает под столкновение волн

### English
- UI, visuals, and Farm Map overhaul: moved Auto Farm into its own tab before Configs, upgraded combat/neutral items to draggable icon grids, restored theme blur sync, and fixed inventory ON/OFF badges for MultiSelect item lists
- Faster stack-pull release at :58-:00: removed the post-spawn idle delay and added instant transition to nearby lane waves or proactive Rearm at the pull spot
- Smarter lane wave clearing and proactive TP WAVE: capped redundant Marches across consecutive waves, improved backline ranged creep aiming, and added timed Keen Conveyance TPs for incoming lane waves

## v1.0.2

### Русский
- Исправлен баг, из-за которого после ТП с фонтана на мид/лайн Тинкер сначала нажимал лишний Rearm вместо мгновенного каста March (3-секундная остаточная аура фонтана ошибочно считалась нахождением на базе)
- Также в первые 3 секунды после ТП с базы теперь корректно работают Автододжер Турелями, Смарт-Эскейп и абуз Bottle
- Убран лишний Rearm -> TP сразу после телепортации, когда до пачки крипов осталось пару шагов пешком

### English
- Fixed a bug where Tinker cast an unnecessary Rearm instead of instant March right after teleporting from Fountain to mid/lane (lingering 3s Fountain aura buff was falsely treated as still being in Fountain)
- Turret Auto-Dodger, Smart Escape, and Bottle linger logic now work immediately in the first 3 seconds after leaving Fountain
- Prevented redundant Rearm -> TP right after arriving when the wave is already within short walking distance

## v1.0.1

### Русский
- Убраны лишние иконки у вкладок меню (Додж турелями и Боевая логика) - теперь все 4 вкладки в едином чистом стиле
- Добавлен общий стек карточек автообновления (_G.__better_upd_cards): при одновременном апдейте нескольких скриптов линейки Better карточки выстраиваются столбиком друг под другом без наложения и закрываются по одной

### English
- Removed extra icons from menu tabs (Turret Dodger and Combat) so all 4 top tabs match Umbrella's clean style
- Added shared auto-updater card stack (_G.__better_upd_cards): simultaneous update cards from multiple Better scripts now stack vertically without overlapping and close one by one

## v1.0.0

### Русский
- Первый публичный релиз Better Tinker (патч 7.42): умный автофарм линий, двойных кемпов, автостаки :53-:55, прекаст пачек, Алтарь мудрости и деф вышек
- Боевой движок из 5 стилей + Конструктор: Авто-Динамик, Прокаст/Starforge (с предиктом бегущей свинки и кастом под контроль тимы), Перма-Лок Шард+Турели, Орбитальный Кайт и Осада (Марши + дальние Турели + Аганим-хил)
- Умный боевой Блинк с проверкой линии видимости и обходом Хроносферы, Блэкхола и других опасных AoE
- Рабочее сбитие Линки, Глиммер в канале Rearm, Смарт-Эскейп (к курсору, фонтану или башне), Автододжер Турелями с антифейл-синергией к Auto-Disabler и быстрые бейджи ВКЛ/ВЫКЛ на инвентаре
- Интерактивная карта спотов, живой трекер GPM, профили конфигов с кодами TNK1 и встроенное автообновление

### English
- First public release of Better Tinker (Patch 7.42): smart Auto-Farm for safe lanes, double camps, :53-:55 auto-stacking, wave precast, Wisdom Shrine, and tower defense
- 5 tactical combat styles + Constructor: Dynamic Auto, Burst/Starforge (with moving Hex prediction and allied CC follow-up), Perma-Lock (Shard+Turrets), Orbital Kite, and Siege (smart-aimed March + max-range Turrets + Aghs Heal)
- Line-of-sight safe Blink and automatic avoidance of Chronosphere, Black Hole, and enemy AoE danger zones
- Reliable Linken Breaker, Glimmer during Rearm channel, Smart Escape (Cursor/Fountain/Tower), Turret Auto-Dodger synced with Auto-Disabler, and inventory ON/OFF badges
- Interactive Farm Map HUD, live GPM tracker, TNK1 config profiles, and built-in auto-updater
