# Iron Tide (Железный прилив)

A 2D RTS / Tower Defense hybrid prototype built in **Godot 4.7** with strictly typed **GDScript** and procedural vector visuals (`_draw()`, `ColorRect`, and UI panels) — no external image assets required.

## Game concept

**Title:** Iron Tide (*Железный прилив*)  
**Genre:** 2D RTS / Tower Defense Hybrid  

The player commands a steel outpost on the left side of a 12×6 grid battlefield, constructing and upgrading farms, defensive towers, and barracks to hold back escalating enemy waves. The goal is to protect the player base from being destroyed while sending allied soldiers across the field to bring down the enemy citadel on the right.

## Current progress

- [x] **12×6 tactical grid with adaptive centering** — `64×64 px` cells centered inside a `1280×720` window; building is restricted to the player's left half (columns `0–5`).
- [x] **Economy and base-building loop** — Farm (`50` gold), Tower (`75` gold), Barracks (`90` gold), and Demolish (`+15` gold refund) with floating gold/status popups.
- [x] **Building upgrades up to Lv. 3** — Clicking an existing building upgrades it in place (Farm: `+15/+24/+36` gold; Tower: `22/34/48` damage, `230/265/300 px` range, faster fire rate; Barracks: faster spawns and stronger allies) with golden level pips and rim color changes.
- [x] **Tower range preview on hover** — Selecting the Tower tool (`2`) displays a translucent `230 px` range circle before placing it.
- [x] **Automated combat and homing projectiles** — Towers track and fire homing shots at the nearest enemy inside range; allied soldiers and enemy infantry/tanks seek targets, fight, and attack bases.
- [x] **Wave spawner with scaling difficulty** — Waves grow stronger each round; armored enemy tanks appear starting at wave `4` (Easy), `3` (Medium), or `2` (Hard).
- [x] **Three difficulty levels and persistent records** — Easy, Medium, and Hard presets adjust starting gold, base HP, enemy scaling, tank wave, and wave bonus; best wave per difficulty saves via `ConfigFile` (`user://iron_tide_save.cfg`).
- [x] **Main menu, pause menu, and `1x / 2x` speed toggle** — Start menu with difficulty selector and live stats preview, pause overlay (`Space`) with Resume / Restart / Menu buttons, end-of-match Victory/Defeat overlay, and `2x` speed button/hotkey (`F`).
- [ ] **Procedural sound effects and music** — No audio manager or sound effects are implemented yet.
- [ ] **Active player abilities** — Planned artillery strike or airstrike cooldown skill has not been built yet.
- [ ] **Early wave call button** — Wave countdown runs automatically; players cannot summon the next wave early for bonus gold yet.
- [ ] **Additional unit and enemy types** — Only one allied soldier type (with level scaling) and two enemy types (infantry and tank) exist so far.
- [ ] **Multiple maps and terrain modifiers** — Only a single flat 12×6 arena is implemented (no obstacles, high ground, or gold-vein bonus tiles).
- [ ] **Custom sprites, animations, and particle bursts** — Visuals are currently procedural geometric shapes via `_draw()` with hit-flash highlights only.

## Prototype screenshots

![Main menu showing difficulty selection and starting stats](screenshots/main-menu.png)
*Main menu of Iron Tide showing the Easy / Medium / Hard difficulty buttons, live parameter preview, saved record wave, control hints, and the Play button.*

![Active gameplay on the 12x6 battlefield with buildings and waves](screenshots/gameplay.png)
*Gameplay view on the 12×6 grid between waves: six farms generating income (`+15` popup), three upgraded Lv. 2 towers with double golden pips and overlapping range rings on the left, and the HUD showing gold, difficulty, countdown to wave 3, base HP, speed (`1x/2x`), and pause.*

## How one feature works

**Feature:** Tower Auto-Targeting and Fire Loop  
**File path:** `scripts/Building.gd`  
**Controlling functions:** `_process(delta: float)` and `_find_nearest_enemy() -> Node2D` (paired with `Main.gd._on_tower_fire()` and `scripts/Projectile.gd`).

- **What triggers it:** Every frame while the game is not paused, `_process(delta)` runs on every placed `Building` node whose `b_type` is `BuildingType.TOWER`. It decrements `_action_timer` and calls `_find_nearest_enemy()` to scan active enemy nodes inside `$BoardRoot/Units`.
- **How it works:** `_find_nearest_enemy()` iterates through every child of `_units_container`, skips invalid nodes, allies (`not is_enemy`), and dead units (`is_dead`), and keeps the closest enemy within `_tower_range` (starts at `TOWER_BASE_RANGE = 230.0` px at Lv. 1, expanding to `265.0` at Lv. 2 and `300.0` at Lv. 3). When a target is found, the tower rotates `_turret_angle` toward it. Once `_action_timer` reaches `0.0`, it resets to `_action_interval` (`0.92` / `0.78` / `0.62` s by level) and emits `fire_projectile_requested(muzzle, target, _tower_damage)`. `Main.gd` responds by spawning a `Projectile` (`speed = 410.0`) that homes in on the target until impact and calls `target.take_damage(damage)`.
- **What the player sees:** While placing a tower, a translucent blue (or red if unaffordable) preview circle shows its `230 px` reach. After placement, the turret smoothly aims at incoming enemies, displays a faint range arc, fires glowing yellow projectiles with trails, and triggers a white hit-flash and health bar drop on the enemy upon impact.
- **Predicted effect of one specific change:** Changing `TOWER_BASE_RANGE` in `scripts/Building.gd` from `230.0` to `320.0` would expand a Lv. 1 tower's reach from roughly `3.6` cells to `5.0` cells (since each cell is `64 px`). Towers placed in columns `3–5` would start shooting enemies far earlier across the right half of the arena, making early waves significantly easier and reducing the need for early Barracks units. It would also cause the placement preview circle in `Main.gd` (which reads `BuildingScript.TOWER_BASE_RANGE`) to automatically enlarge to match, while making Lv. 3 towers reach `390.0` px (over `6` cells).

## Semester 2 roadmap

| Feature | Description | Priority |
|---|---|---|
| Audio and combat juice | Add a procedural/SFX audio manager (build, fire, upgrade, explosion, win/lose) and `CPUParticles2D` hit/death bursts so combat feels responsive and impactful. | High |
| Active artillery ability | Add a cooldown-based airstrike or shell strike (`Q` key or HUD button) targeting any cell to help players counter heavy tank waves on Medium and Hard. | High |
| Early wave call & wave variety | Add a "Send Next Wave" button for bonus gold, plus a fast enemy raider that rushes farms so players must guard both the frontline and backline. | Medium |
| Terrain and map variety | Introduce 2–3 selectable arenas with bonus gold-vein tiles (extra Farm income), high-ground tiles (extended Tower range), and chokepoint obstacles. | Medium |
| Visual polish and sprites | Replace basic geometric `_draw()` shapes with custom pixel-art or vector sprites, firing/walking animations, and a brief tutorial tooltip on first launch. | Low |

## Controls

- **`1` / `2` / `3` / `4`** — Select Farm, Tower, Barracks, or Demolish tool
- **Left Click** — Build on an empty player cell (columns `0–5`), upgrade an existing building (up to Lv. 3), or demolish in mode `4`
- **`F`** — Toggle game speed (`1x` / `2x`)
- **`Space`** — Pause / resume game
