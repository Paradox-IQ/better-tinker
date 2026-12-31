# Better Tinker (`tinker_pro.lua`) - Full Feature Guide (Patch 7.42)

[Русский](FEATURES.md) | English | [README](README.md) | [Changelog](CHANGELOG.md)

---

## 1. Smart Auto-Farm (Jungle + Lanes + Stacking, updated in v1.2.20)

- **Unified Route Planner (Patch 7.42):** evaluates solo camps, double spots, the ancient triangle, lane waves, stacks, and Wisdom Shrines under a shared gold-per-second score factoring travel time, clear time, mana budget, creep HP regen, magic resistance, auras, and bulky ancients/centaurs/owls. Forced minute-end `:00` detours and mid-route target hijacks are gone.
- **Strict Map Filter & TP Anchor Enforcement:**
  - Farm Mode (`Balanced` / `Jungle Only` / `Lanes Only`) and individual camp/lane toggles on the interactive map are enforced at target selection, during travel, and for incidental Marches near lanes.
  - Lane classification projects onto real lane paths instead of diagonal approximations (so side-lane waves near bases are no longer misclassified as Mid).
  - With one or two lanes disabled, Auto-Farm skips their towers and creeps for TP. With all three lanes disabled, it can use an allied tower to reach an enabled single or double camp when a direct walk exceeds the limit. Lane farming stays off and lane creeps remain excluded as TP targets. The script checks the landing, the midpoint of the walk and the camp before casting.
  - To prevent TP through a triangle, disable both camps on the map or select Lanes Only. Auto-Farm skips the outpost, towers and creeps if either the anchor or the landing point is within 1500 units of the pair's midpoint. Auto-Stack has no effect on this filter. Walking routes may still cross the triangle.
  - Hover over the dot between the camps to see the enabled camp count. The tooltip shows `TP OFF` when the map or mode blocks landing. An amber dot means `1/2`. One camp is still enabled and TP remains available in modes that include jungle farming.
  - Once `Keen Conveyance` is learned, Auto-Farm allows up to 10 estimated seconds of walking to single and double camps, capped at 3000 units of travel (before level 6 without Keen Teleport, the cap is disabled so fountain exits never stall). This includes the walk after TP. A ready, enabled Blink can cover up to 1100 extra units with alternate clean-angle fallback around trees and cliffs. If the jump fails, Auto-Farm will not walk the extra distance.
  - An enabled camp stays eligible. When walking there would exceed the limit, Auto-Farm can take a safe TP even if the time saving is small. If no suitable route is available, the HUD shows `No short route` while scanning for alternatives. If the message persists, check whether you have enabled lanes or camps close to friendly TP destinations.
  - **Double-Camp Discipline (v1.2.18-v1.2.19):** when an enabled double camp is alive, Auto-Farm no longer takes a solo half on low leftover mana (returning to Fountain instead), allows `:50.5+` pair pre-respawn when either half is already cleared, and near minute end takes a fast solo half when the full pair cannot finish before `:00` instead of idling. Unreachable stack pulls no longer reserve the pair.
  - **Routing & Wisdom Shrine Resilience (v1.2.19):** midpoint danger checks now apply across all TP anchors (towers, outposts, creeps), dead cached towers and lost outposts are skipped, the level 20 `Keen Teleport` channel talent is accounted for, and Wisdom Shrine retries up to 3 times with a 20s backoff instead of giving up for 7 minutes.
  - **Economy, Confirmed March & Live Visibility (v1.2.20):** Auto-Farm reserves mana for `March of the Machines`, `Rearm`, and the return trip, validates range, barriers, immunity, and creep HP regen before waiting for a lethal `Shiva's Guard` wave (avoiding an extra `March`), commits only confirmed `March` casts (releasing cancelled casts early on Stop, stun, or dropped windup), and prioritizes visible live creeps over empty JCM cache entries (including invisible-creep groups). An experimental allied-projectile wave forecast runs strictly in debug mode (`Verbose Log`) and never alters route selection.
  - Changing menu filters mid-channel never aborts an active `TP` or `Rearm`; the new policy applies immediately once the channel finishes.
- **Intelligent Auto-Stacking from :40:**
  - Starting at `:40`, the planner weighs whether clearing now or stacking is better based on clear time, mana cost, ancient safety, pull-path risk, allied farmers, stack cap, and stop level.
  - During early waits before `:47.5`, Tinker can still divert to a safe profitable nearby target without teleporting; from `:50-:53`, live triangle and double-spot stacks compete fairly against empty `pre_respawn` camps.
  - Cleared camps stay protected from `:00` spawn body-blocking at all hero levels even when Auto-Stack is off (except in `Lanes Only` mode).
  - **Stack Valuation & Verification (v1.2.20):** stack quotes factor waiting time, walk-back distance, and clear duration; pull checks verify the actual projectile target, and stack results rely on the game's `camps_stacked` counter (reporting visible mixed old+new creeps separately while credit is pending).
  - On the interactive map, the Auto-Stack button now displays `ON` / `PAUSED` (when temporarily gated by stop level, late phase, or `Lanes Only`) / `OFF`.
- **Mana, HP, Rearm, and Fountain Discipline:**
  - Critically low HP overrides stacking and right-click finishing.
  - Teleport selection checks real `Rearm` channel time and skips unnecessary `Rearm` when `Keen Conveyance` cooldown is shorter.
  - `Bottle` casts automatically during `Rearm` / `Keen Conveyance` channeling and on fountain, while a Bottle holding a rune no longer breaks fountain readiness checks.
- **Incoming Wave Precast & TP WAVE:** predicts approaching lane waves, meets wave clashes on time, aims toward the backline ranged creep, and avoids overspending Marches across consecutive waves.
- **Tower Defense & Wisdom Runes:** teleports to defend allied towers under heavy creep pressure and picks up nearby Wisdom Runes.
- **Accurate Farm Tracker (GPM, CS/min, XPM, Stacks):** `Session` mode counts only active Auto-Farm time and excludes manual farming before activation, after stop, and during manual pauses (and stays consistent across transient missing player stats in `v1.2.20`). `Match` mode keeps overall game totals.

---

## 2. Combat Engine (4 Core Styles + Custom Constructor Slots 5-7)

Switch styles on the fly from the draggable Combat Slot Bar (click, mouse wheel, or hotkeys). All 4 core styles adapt to your items, talents, Aghanim's Shard, and Aghanim's Scepter.

1. **`1: AUTO` (Adaptive Dynamic Brain):** reads the live fight every tick and switches automatically:
   - Long range without safe Blink, close diver pressure, 3+ enemy clusters, or wounded Aghs allies: switches to **`SIEGE`**.
   - Target has an escape spell ready without instant Hex/Orchid: safe poke without suicidal Blink.
   - Isolated target with Shard and no BKB: **`LOCK`**.
   - Standard pickoff: **`BURST`** (guards `Starforge` channeling against nearby interrupts).
2. **`2: BURST` (Burst / Starforge):** full rotation `Blink (clear sight)` + `Auto Linken Breaker` + `Hex` + `Starforge / Meteor Hammer` (with moving target prediction) + `EBlade` + `Dagon` + `Laser` + `Rearm (+Glimmer)`.
   - **Allied CC Synergy:** when the target is already under an allied stun, root, Chrono, or Black Hole (`>= 1.05s`), Tinker casts `Starforge` immediately without wasting his own Hex first, saving Hex to chain-lock afterward.
   - **Eul / Astral / Disruption Pre-Cast:** starts channeling `Starforge` onto airborne/banished enemies so it lands on the exact drop frame.
3. **`3: LOCK` (Perma-Lock Shard + Turrets):** chain-controls and drags targets with `Warp Flare` + `Deploy Turrets` + `Hex` + `EBlade` + `Dagon` + `Rearm`.
4. **`4: SIEGE` (March + Artillery / Heal):** holds the backline (`700-1450u`), disengages if approached (`< 600u`), aims `March of the Machines` via a 24-angle directional sweep through maximum enemies and wounded Aghs allies, drops max-range `Deploy Turrets`, weaves `Shiva` / `Caduceus` ally heal, and cycles `Rearm (+Glimmer)` nonstop. Works blind toward cursor even with no visible target.
5. **`5-7: Combo Constructor (C1 / C2 / C3)`:** visual icon builder for custom sequences (up to 16 steps) with `Bloodstone` support plus per-slot Blink, Linken, Hit & Run, and Rearm loop toggles.

### Bloodstone Controls (v1.2.13)
- **`Bloodstone below HP`** slider:
  - `0%` keeps the automatic style thresholds (`55%` standard, `72%` in `SIEGE`).
  - `1-100%` sets a single HP threshold across all styles (never triggers at full HP).
- Requires **`Sustain`** enabled, no active `Bloodstone` buff already running, and real combat contact: active `March of the Machines` on target, ready `Laser` / `Warp Flare` / `Deploy Turrets` / `Dagon` / `EBlade` / `Shiva` in reach, or a non-immune enemy hero (including Arc Warden's Tempest Double, excluding regular illusions) within `780u`.
- Supported in both standard styles and as an explicit step inside **`Combo Constructor`**, with `SKIP` / `ORDER` / `CD` / `UNCONFIRMED` lifecycle logging in **`Combat Trace`**.

### Combat Safety & Anti-Fail Protections
- **Cancelling Rearm.** Open `Main Settings -> Auto Helpers -> Anti-Fail Rearm & TP -> Settings -> Manual Stop Behavior`. Select `Single Stop (S)` to cancel with one press. The default requires two Stop or Hold orders within 0.45 seconds. After accepting a manual cancellation of a protected Rearm (or cancelling Rearm directly while Anti-Fail Rearm is off), the script pauses automatic recasts for 0.45 seconds. Manual casts and emergency escape remain available.
- **Clear-Sight Combat Blink & True Cast Range:** checks line of sight for trees and highground cliffs, adds true unit hull-radius padding for all unit-targeted spells/items, and finishes out-of-Laser low-HP targets with `Warp Flare` from place using turn-aware cast locks.
- **Enemy AoE Danger-Zone Avoidance:** never Blinks, Force-pushes, Turret-jumps, or walks into enemy `Chronosphere`, `Black Hole`, `Static Storm`, `Kinetic Field`, `Arena of Blood`, `Macropyre`, `Upheaval`, `Pit of Malice`, `Bramble Maze`, `Dream Coil`, `Freezing Field`, `Mystic Flare`, `Smoke Screen`, or `Phoenix` Supernova egg.
- **Extra Targets & Items:** supports `Tempest Double`, `Spirit Bear`, `Meepo` clones, `Vengeful Spirit Aghs`, and `Brewlings`, plus `Heaven's Halberd` and `Skypiercer`.
- **Patch 7.42 Neutral Artifacts (updated in v1.2.20):** pruned strictly to the 18 active neutral items in Patch 7.42 (including `Brick`, `Metamorphic Mandible`, `Idol of Scree'Auk`, `Witchbane`, `Riftshadow Prism`, and `Demonicon`) across combat, farm, and escape. **`Neutral items in combos`** lets you toggle each offensive neutral individually (gated by the master `Offensive Neutrals` switch in `Combat Items`).
- **Optional Charge Items (v1.2.20):** **`Optional charge items`** adds `Essence Distiller` and `Blood Grenade`, both off by default. Used in `AUTO`, `BURST`, and `LOCK` on real enemies after main spells; `Essence Distiller` targets enemies directly (respecting Linken/Lotus), while `Blood Grenade` casts on the ground with velocity prediction (bypassing Linken/Lotus) only when HP remains above 55% after health cost and last-charge bonus HP loss.
- **Inventory ON/OFF Badges (v1.2.20):** clickable badges (including `Blink Dagger` and active offensive neutrals when enabled) appear only while viewing your own Tinker HUD via native `override_selection_entity` with optional `LIB_HEROES_DATA` fallback and confirm clicks on mouse release (preventing accidental drags and recovering from missed `KEY_UP` events). In Custom slots `5-7`, clicking temporarily mutes the action in that slot only (including Linken breakers and pre-Rearm burst estimates) without modifying the saved sequence. `Alt-click` always passes through to Dota 2 for item pings without resetting panel caches. Optional `Ctrl+Click` mode; `Bloodstone`, `Lotus Orb`, and `Eternal Shroud` share the `Sustain` toggle.
- **Combo Speed & Dagon / Ethereal Blade Ordering (v1.2.18):** removed artificial pauses after instant items when already facing the target and tightened `Deploy Turrets`, `Warp Flare`, and `Blink` cast windows (keeping ping-safe movement and Blink guards). In `AUTO`, `BURST`, and `LOCK`, non-lethal `Dagon` now fires after core spells (`Deploy Turrets`, `Laser`, `Warp Flare`) and before `Rearm`, re-checks `Ethereal Blade` if the BKB reserve cleared mid-combo, and casts `Laser` and `Deploy Turrets` during `Ethereal Blade` flight instead of stalling.
- **BKB / Lotus Orb / Blade Mail Awareness** + **Auto-Blind Laser** against enemy physical cores (with refined attack-target checks in `v1.2.20`) + **non-hero bind isolation** (hotkeys and HUD bars hide automatically on other heroes; bind names refresh on language changes).
- **Save Ethereal Blade vs ready BKB (v1.2.16)** is on by default in Items & Protections. It works while the combo key is held. Custom slots require Ethereal Blade in the sequence.
  - Tinker saves E-Blade if a nearby physical threat can activate BKB before impact. The check accounts for active inventory slots, mana and cooldown. Dagon and the rest of the combo continue. Linken's Sphere uses the next permitted breaker if available.
  - E-Blade is available for offense when BKB is unavailable or a stun, Hex, taunt or mute covers the turn and projectile travel with a safety margin. Silence and roots alone are insufficient. An immediate Dagon kill retains priority in AUTO, BURST and LOCK.
  - Auto and custom combos only cast Ethereal Blade on enemies. Smart Escape can still cast it on Tinker.

---

## 3. Smart Escape & Turret Auto-Dodger

- **Smart Escape (Auto + Manual Bind):** when danger approaches during Auto-Farm (or anytime via your manual escape key, even from fountain), executes an escape chain in your chosen direction (Cursor, Fountain, or Nearest Tower) while respecting your escape item sequence and all tool toggles. Syncs `Eul` and `Wind Waker` with `Blink` cooldown (buffering an instant post-cyclone `Blink` and preferring a zero-turn cone when danger is close), defensively cyclones a solo chaser when `Blink` is on long cooldown, preserves unrevealed `Glimmer` invisibility without breaking it via Turrets or `Rearm`, casts `Glimmer` safely inside `Rearm` and `Keen Teleport` channels, and uses `Lotus Orb`, `Shiva's Guard`, `Force / Caduceus`, `Deploy Turrets`, `Laser`, `Warp Flare`, and `TP home`.
- **Turret Auto-Dodger:** instant `400u` recoil jump out of enemy Blinks, AoE ultimates, stuns, hooks, charges, and melee swings. Includes an interactive per-enemy visual threat matrix and anti-fail sync with built-in Auto-Disabler.

---

## 4. HUD, Config Sharing & Auto-Updater

- **Live Theme, FPS Optimization & Compact HUD (v1.2.18):** syncs with `Menu.Style` theme colors, hides cleanly under the menu, and supports mouse dragging (`Ctrl+Drag` option). GPU blur behind HUD panels is now a separate toggle (off by default) for higher FPS alongside hero-gated danger zone scans and lighter farm-map and circle rendering. Features a dedicated **Auto Farm** tab and Umbrella-style compact controls.
- **Config Manager:** save, load, rename, and share configs using compact CRC16-verified codes (persisting `Bloodstone` HP threshold, individual offensive neutral picks, optional charge items, and `Combo Constructor` sequences with backwards compatibility for legacy profiles).
- **Status Pill Decision Tooltip (v1.2.20):** hovering the Auto-Farm Status Pill explains the current decision and adds live rows for route (`TP` or ground), mana budget vs return reserve, temporarily held items, pending `March` or `Shiva` confirmation, stack timer/result, and the debug-only wave forecast when `Verbose Log` is active.
- **Built-in Auto-Updater (updated in v1.2.19):** checks 6 fresh/fallback version sources (GitHub Raw, jsDelivr Data API, GitHub Releases API, and tagged CDN endpoints) and downloads from 4 mirrors, picking the highest version found. Defaults to **Ask me** mode (top-right What's New card with scrollable version history and Update / Skip controls). Path normalization prevents removing the active copy, old duplicates are safely quarantined to `.bak`, and the installed file is verified after cleanup.

---

## 5. How to Capture a Debug Log for Bug Reports

If you hit a bug in Auto-Farm or Combat, enable debug logging and attach the log along with a short clip:

1. Open **Main Settings -> Debug** and enable **`Verbose Log`** (plus **`Combat Trace`** for combo and `Bloodstone` diagnostics).
2. Reproduce the issue in a match or Demo Hero.
3. **Method A (persistent in-match dump):** click **`Save debug log`** in the menu to save `tinker_pro_debug.log` in your Umbrella `scripts` folder (hero telemetry, active combat/farm state, and recent log lines).
4. **Method B (full Umbrella log):** right after closing Dota 2 (before relaunching!), copy `debug.log` from your Umbrella folder because it gets overwritten on the next Dota 2 launch.
