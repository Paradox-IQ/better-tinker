# Better Tinker (`tinker_pro.lua`) - Full Feature Guide (Patch 7.42)

[Русский](FEATURES.md) | English | [README](README.md) | [Changelog](CHANGELOG.md)

---

## 1. Smart Auto-Farm (Jungle + Lanes + Stacking)

- **Patch 7.42 Pattern Engine:** farms single camps, double spots, and the ancient triangle using exact `March of the Machines` damage simulation (accounting for creep HP regen, magic resistance, auras, and bulky ancients/centaurs/owls).
- **Auto-Stacking:** pulls and stacks the triangle and double spots on exact minute timings with directional March casts and safe step-out so spawns are never blocked. Starting at `:58-:00`, Tinker transitions directly toward nearby lane waves or channels `Rearm` at the pull spot without idle waiting. Includes max stack count and stop-level controls.
- **Incoming Wave Precast & TP WAVE:** predicts approaching lane waves, times `Keen Conveyance` teleports for incoming wave clashes (`TP WAVE`), avoids overspending Marches across consecutive waves, and aims toward the backline ranged creep.
- **Smart Fountain & Channel Items:** casts `Bottle` during `Rearm` / `Keen Conveyance` channeling (including fountain buff abuse), leaves fountain early using adaptive regen projection, and automatically utilizes helpful neutral items.
- **Tower Defense & Wisdom Runes:** teleports to defend allied towers under heavy creep pressure and picks up nearby Wisdom Runes.
- **Interactive Route Map & Real Farm Tracker (HUD):** toggle individual camps and lanes directly on the minimap HUD and track real GPM, XPM, CS/min, and stack count in a draggable widget.

---

## 2. Combat Engine (5 Core Styles + Custom Constructor Slots 6-8)

Switch styles on the fly from the draggable Combat Slot Bar (click, mouse wheel, or hotkeys). All 5 core styles adapt to your items, talents, Aghanim's Shard, and Aghanim's Scepter.

1. **`1: AUTO` (Adaptive Dynamic Brain):** reads the live fight every tick and switches automatically:
   - Enemy diving close (`< 430u`) -> switches to **`KITE`**.
   - Long range without safe Blink, 3+ enemy clusters, or wounded Aghs allies -> switches to **`SIEGE`**.
   - Target has an escape spell ready without instant Hex/Orchid -> safe poke without suicidal Blink.
   - Isolated target with Shard and no BKB -> **`LOCK`**.
   - Standard pickoff -> **`BURST`** (guards `Starforge` channeling against nearby interrupts).
2. **`2: BURST` (Burst / Starforge):** full rotation `Blink (clear sight)` -> `Auto Linken Breaker` -> `Hex` -> `Starforge / Meteor Hammer` (with moving Hex-pig velocity prediction) -> `EBlade` -> `Dagon` -> `Laser` -> `Rearm (+Glimmer)`.
   - **Allied CC Synergy:** when the target is already under an allied stun, root, Chrono, or Black Hole (`>= 1.05s`), Tinker casts `Starforge` immediately without wasting his own Hex first, saving Hex to chain-lock afterward.
   - **Eul / Astral / Disruption Pre-Cast:** automatically starts channeling `Starforge` onto airborne/banished enemies so it lands on the exact drop frame.
3. **`3: LOCK` (Perma-Lock Shard + Turrets):** chain-controls and drags targets with `Warp Flare` + `Deploy Turrets` + `Hex` + `Rearm`.
4. **`4: KITE` (Orbital Juke):** dances left and right around the target inside `Laser` / `Warp Flare` range, chaining `Blink`, `Deploy Turrets` orbital self-jumps (`400u`), `Force Staff / Hurricane Pike / Caduceus` orbital strafes (`600u`), and `Wind Waker / Eul` (self-float steering or peeling a 2nd diver). Every jump scores landing spots to stay clear of 2nd enemy heroes, enemy towers, vision-blocking trees, and AoE danger zones.
5. **`5: SIEGE` (March + Artillery / Heal):** holds the backline (`700-1450u`), disengages if approached (`< 600u`), aims `March of the Machines` via a 24-angle directional sweep through maximum enemies and wounded Aghs allies, drops max-range `Deploy Turrets` (`1150-1450u` missile reach), weaves `Shiva` / `Caduceus` ally heal, and cycles `Rearm (+Glimmer)` nonstop. Works blind toward cursor even with no visible target.
6. **`6-8: Combo Constructor (C1 / C2 / C3)`:** visual icon builder for custom sequences (up to 16 steps) with per-slot Blink, Linken, Hit & Run, and Rearm loop toggles.

### Combat Safety & Anti-Fail Protections
- **Clear-Sight Combat Blink:** in `BURST`, `LOCK`, and `KITE`, checks line of sight for trees and highground cliffs so Blink never drops vision behind a tree.
- **Enemy AoE Danger-Zone Avoidance:** never Blinks, Force-pushes, Turret-jumps, or walks into enemy `Chronosphere`, `Black Hole`, `Static Storm`, `Kinetic Field`, `Arena of Blood`, `Macropyre`, `Upheaval`, `Pit of Malice`, `Bramble Maze`, `Dream Coil`, `Freezing Field`, `Mystic Flare`, `Smoke Screen`, or `Phoenix` Supernova egg.
- **Auto Linken Breaker & Draggable Item Priority:** pops Linken's Sphere using only valid unit-targeted items/spells, while combat items, Linken breakers, and all 27 active neutral items are configured via draggable MultiSelect icon grids.
- **BKB / Lotus Orb / Blade Mail Awareness** + **Auto-Blind Laser** against enemy physical cores.
- **Clickable Inventory ON/OFF Badges:** rendered over your 6 bottom-right inventory slots for instant 1-click item toggling in Combat.
- **Non-Hero Bind Isolation:** hotkeys and HUD bars automatically disable when playing any hero other than Tinker.

---

## 3. Smart Escape & Turret Auto-Dodger

- **Smart Escape (Auto + Manual Bind):** when danger approaches during Auto-Farm (or anytime via your manual escape key, even from fountain), executes an escape chain in your chosen direction (Cursor, Fountain, or Nearest Tower): `Blink` -> `Deploy Turrets` -> `Force / Caduceus / Wind Waker / Glimmer / Laser / Warp Flare` -> `TP home`.
- **Turret Auto-Dodger:** instant `400u` recoil jump out of enemy Blinks, AoE ultimates, stuns, hooks, charges, and melee swings. Includes an interactive per-enemy visual threat matrix and anti-fail sync with built-in Auto-Disabler.

---

## 4. HUD, Config Sharing & Auto-Updater

- **Live Theme, Blur Sync & Compact HUD:** syncs with `Menu.Style` theme colors and blur factor, hides cleanly under the menu, and supports mouse dragging (`Ctrl+Drag` option). Features a dedicated **Auto Farm** tab and Umbrella-style compact controls.
- **Config Manager:** save, load, rename, and share configs using compact CRC16-verified codes.
- **Built-in Auto-Updater:** checks 4 mirrors (GitHub + jsDelivr). Defaults to **Ask me** mode (top-right What's New card with scrollable version history and Update / Skip controls).

---

## 5. How to Capture a Debug Log for Bug Reports

If you hit a bug in Auto-Farm or Combat, enable debug logging and attach the log along with a short clip:

1. Open **Main Settings -> Debug** and enable **`Verbose Log`**.
2. Reproduce the issue in a match or Demo Hero.
3. **Method A (persistent in-match dump):** click **`Save debug log`** in the menu -> saves `tinker_pro_debug.log` in your Umbrella `scripts` folder (hero telemetry, active combat/farm state, and up to 500 recent lines).
4. **Method B (full Umbrella log):** right after closing Dota 2 (before relaunching!), copy `debug.log` from your Umbrella folder - it gets overwritten on the next Dota 2 launch.
