# Combat System

> Migrated from Notion on 2026-12-19. Earlier history is in the Notion page and in Git.

## Overview

Turn-based combat using an **Active Time Battle (ATB)** system where turn
order is driven by each entity's speed stat. Fights start in dungeon
rooms, for quests and missions alike (departure table → dungeon world, see
[hub-and-missions.md](hub-and-missions.md#departure-table)).

**Key files:**

- `scripts/systems/combat/combat_entity.gd` — runtime entity state
- `scripts/systems/combat/combat_manager.gd` — turn logic & action resolution
- `scripts/systems/combat/damage_calculator.gd` — damage formulas
- `scripts/systems/combat/enemy_ai.gd` — enemy decision-making
- `scenes/battle/battle.gd` — battle scene orchestrator

## Turn order (ATB)

Each entity has `time_until_turn: float`. Lower value = acts sooner.

```text
time_increment = TURN_TIME_BASE / speed
  where TURN_TIME_BASE = 100.0
```

- **Initial offset**: random 0–50% of first turn time for variety
- **First Strike** passive: grants +50 speed in round 1 for immediate action
- **Chilled** status: reduces speed, increasing time between turns
- **Shocked** status: random chance to skip the turn entirely

A **round** ends when every living fighter has played at least once (`round_number`,
0 during the first one; the turn strip shows it from 1).

The entity with the lowest `time_until_turn` acts next. After acting, its
timer is reset by its speed-based increment.

## CombatEntity

Wraps either a `CharacterData` (player) or `EnemyData` (enemy) with runtime combat state.

### Properties

| Property | Type | Description |
| --- | --- | --- |
| `current_hp` / `max_hp` | int | Health points |
| `current_mp` / `max_mp` | int | Mana points |
| `physical_armor` / `base_armor` | int | Absorbs physical damage. Resets to equipment base each turn (Slay the Spire style) |
| `spirit_shield` / `base_spirit_shield` | int | Absorbs magical damage. Resets to equipment base each turn |
| `shield_hp` | int | Absorbs all damage before HP (from START_SHIELD passive) |
| `is_defending` | bool | 50% damage reduction + block bonus, lasts one turn |
| `status_effects` | Array | `{data, remaining_turns, stacks}` |
| `active_gem_status_effects` | Array | Burn, Poison, Chilled, Shocked (gem procs) |
| `cooldowns` | Dictionary | skill_id → turns remaining |
| `passive_stat_modifiers` | Array | Bonuses from passive skill tree |
| `passive_special_effects` | Array | IDs like "lifesteal_10", "counter_attack" |
| `tool_modifier_states` | Dictionary | Cached gem bonuses per equipped weapon |

### Creation

- `from_character(char_data, grid_inventory, passives)` — computes max HP/MP
  from base + equipment + passive flat + passive percent. Equipment bonuses via
  `grid_inventory.get_computed_stats()`. Also merges `granted_effects` from all
  equipped items into `passive_special_effects`.
- `from_enemy(enemy_data)` — loads from EnemyData including
  `granted_armor`/`granted_spirit_shield` for innate block, and `max_mp`: the mana of
  the whole fight, enough for two to five spells for the enemies that have some.

### Legendary item helpers

`CombatEntity` exposes helpers for legendary item fields (scan equipped ACTIVE_TOOLs):

- `has_innate_force_aoe() -> bool`
- `get_item_lifesteal_percent() -> float`
- `get_extra_hit_count() -> int` / `get_extra_hit_damage_fraction() -> float`
- `get_on_kill_heal_percent() -> float`

### Effective stat calculation

```text
get_effective_stat(stat) =
  base_stat
  + equipment_bonuses (flat)
  + passive_flat_mods
  × (1 + passive_pct_mods / 100)
  + status_effect_mods
  × speed_multiplier (for SPEED only)
  + gem_status_effect_mods
```

## CombatManager flow

### Signals

- `turn_ready(entity)` — entity's turn to act
- `action_resolved(results)` — action completed
- `combat_finished(victory)` — battle over
- `entity_died(entity)` — death event
- `counter_attacked(defender, attacker, result)` — counter-attack, before the `entity_died` it may cause
- `status_ticked(entity, damage, status_name)` — DoT tick
- `log_message(text, color)` — battle log entry

### Combat loop

```mermaid
graph TD
    A["start_combat(encounter)"] --> B["Build turn order"]
    B --> C["advance_turn()"]
    C --> D{"Find next entity<br>(min time_until_turn)"}
    D --> E{"Entity dead?"}
    E -->|Yes| D
    E -->|No| F["Tick status effects"]
    F --> G["Tick gem effects<br>(Burn/Poison damage)"]
    G --> H{"Died from DoT?"}
    H -->|Yes| I["Check combat end"]
    H -->|No| J{"Can act?<br>(stunned check)"}
    J -->|No| C
    J -->|Yes| K{"Shocked skip?"}
    K -->|Skip| C
    K -->|No| L["Emit turn_ready"]
    L --> M{"Player or Enemy?"}
    M -->|Player| N["Wait for player input"]
    M -->|Enemy| O["EnemyAI.choose_action()"]
    N --> P["Execute action"]
    O --> P
    P --> I
    I -->|Continue| C
    I -->|Victory/Defeat| Q["Emit combat_finished"]
```

## Actions

### Basic attack

1. **First-hit evasion** — if the target has FIRST_HIT_EVASION passive (unused), guaranteed dodge (once per battle)
2. **Evasion check** — 10% dodge if the target has EVASION passive
3. **Execute threshold** — +50% damage if the source has EXECUTE_THRESHOLD and the target is below 25% HP
4. **Damage** via `DamageCalculator.calculate_basic_attack()`
5. **Auto-revive** — if the target would die and has AUTO_REVIVE (unused), survive at 30% HP once
6. **AOE splash** — if the attacker has `force_aoe` (gem) or `innate_force_aoe` (legendary weapon), hits all other enemies
7. **Status procs** — from gem modifiers or innate weapon effects
8. **Multi-hit** — if the weapon has `extra_hit_count > 0`, deal N extra hits at `extra_hit_damage_fraction` damage
9. **HP cost** — MeGummy gem costs HP per attack
10. **Lifesteal** — from passive tree (5%/10%) or item `innate_lifesteal_percent` (highest wins)
11. **Thorns** — 5 damage reflected if the target has the passive
12. **On-kill effects** — if the target dies: `on_kill_heal_percent` (heal % max HP), DAMAGE_SHIELD_ON_KILL (+20 shield), MP_ON_KILL (+10 MP)
13. **Counter-attack** — 15% chance if the target is alive and has the passive

### Skill use

A hero can use the spells assembled in their backpack when the fight starts
([spell-recipes.md](spell-recipes.md)).

1. **MP cost** deducted (or all MP if `use_all_mp`)
2. **Cooldown** set if `cooldown_turns > 0`
3. **Damage phase** — `physical_scaling + magical_scaling` applied
4. **Special**: `use_all_mp` skills use `mp_damage_ratio` instead
5. **Status effects** applied to each target
6. **Healing phase** — `heal_amount + heal_percent × max_hp`

### Defend

- Sets `is_defending = true` (50% damage reduction via `Constants.DEFEND_DAMAGE_REDUCTION`)
- Grants block: if base armor < 10% max HP → armor + 10% floor; else → armor × 2. Same for spirit shield vs 10% max MP
- Lasts until the entity's next turn start (cleared in `_on_turn_ready`)
- **Visual feedback**: guard animation (arms cross for humanoids, squash for non-humanoids) + persistent blue emission glow (`show_defend_indicator()`)
- **"Blocked!" popup**: when a defending entity takes damage, a blue `PopupType.BLOCKED` popup shows the reduced amount (e.g. "42 Blocked")
- `DamageCalculator.calculate_damage()` returns a `defended: bool` flag in the result dict for popup detection

### Flee

- Fails if `encounter.can_flee = false`
- Sets `player_fled = true`, emits `combat_finished(false)`

## Damage formula

```text
physical_raw = (weapon_physical_power + physical_attack) × (physical_scaling + passive_phys_scaling)
magical_raw  = (weapon_magical_power + magical_attack) × (magical_scaling + passive_mag_scaling)

physical_raw ×= (1 - physical_defense / 100)
magical_raw  ×= (1 - magical_defense / 100)

total = max(physical_raw + magical_raw, 1)    # Minimum 1

Critical:
  crit_rate = 5% + luck × 0.1% + crit_rate_stat / 100
  if crit: total ×= (1.5 + crit_damage_stat / 100)

if defending: total ×= 0.5
total ×= damage_taken_multiplier                # Status effects

# Dominant damage type (for block resolution)
damage_type = MAGICAL if mag_raw > phys_raw else PHYSICAL
```

### Block (armor / spirit shield)

Damage is absorbed by type-specific block before hitting HP:

1. **Physical armor** absorbs physical-type damage
2. **Spirit shield** absorbs magical-type damage
3. **shield_hp** (passive) absorbs remaining damage of any type
4. The remainder reduces HP

Block resets to equipment base values at the start of each turn. Players get
block from `granted_armor`/`granted_spirit_shield` on equipped items. Enemies
can have innate block via `EnemyData.granted_armor`/`granted_spirit_shield`.

## Status effects

Two parallel systems.

### Buff/debuff status effects (StatusEffectData)

Applied by skills. Properties: `duration`, `tick_damage`, `tick_heal`,
`stat_modifiers`, `speed_multiplier`, `damage_taken_multiplier`,
`prevents_action`, `prevents_skills`, `stackable`, `max_stacks`.

#### Tier override system

Effects have `effect_group` (e.g. "phys_atk_up") and `tier` (0=minor, 1=major):

- **Higher tier replaces lower** regardless of duration
- **Same tier** keeps the one with the longer remaining duration
- **Lower tier is ignored**
- Buffs and debuffs coexist: "phys_atk_up" and "phys_atk_down" are different groups

#### Effect library (22 effects: 11 groups × 2 tiers)

| Group | Minor (tier 0) | Major (tier 1) |
| --- | --- | --- |
| phys_atk_up | +8 Phys ATK | +20 Phys ATK |
| phys_atk_down | -8 Phys ATK | -20 Phys ATK |
| mag_atk_up | +8 Mag ATK | +20 Mag ATK |
| mag_atk_down | -8 Mag ATK | -20 Mag ATK |
| phys_def_up | +8 Phys DEF | +20 Phys DEF |
| phys_def_down | -8 Phys DEF | -20 Phys DEF |
| mag_def_up | +8 Mag DEF | +20 Mag DEF |
| mag_def_down | -8 Mag DEF | -20 Mag DEF |
| speed_up | +15% Speed | +30% Speed |
| speed_down | -15% Speed | -30% Speed |
| regen | 5 HP/turn | 12 HP/turn |

All effects default to 3 turns. Skills can override the duration via the
`status_duration_overrides` parallel array on SkillData.

#### Skills with status effects

- **Warcry** → phys_atk_up_minor (all allies)
- **Shield Bash** → phys_def_down_minor (single enemy)
- **Ice Shard** → speed_down_minor (all enemies)
- **Soul Rend** → mag_def_down_minor (single enemy)

The plate of the fighter names each effect with the turns left.

### Gem status effects (StatusEffect)

Applied by gem procs on weapon hits. Four types:

| Type | Effect | Scaling |
| --- | --- | --- |
| Burn | DoT damage per stack | `stacks × tick_damage`, capped at `max_tick_damage` |
| Poisoned | DoT damage per stack | Same as Burn |
| Chilled | Speed reduction | Via `stat_modifier` on speed |
| Shocked | Skip turn chance | `skip_turn_chance` (0.0–1.0) |

Gem procs roll against chance on each hit. Critical hits apply `crit_stacks`
instead of normal `stacks`.

## Passive effects

Unlocked via the [passive skill tree](passive-skill-tree.md). Stored as string
IDs in `CombatEntity.passive_special_effects`.

| Effect | Value |
| --- | --- |
| COUNTER_ATTACK | 15% chance to counter when hit (`counter_attacked`, heard 0.4 s after the blow) |
| LIFESTEAL_5 / LIFESTEAL_10 | Heal 5% or 10% of damage dealt |
| START_SHIELD | 15 HP shield at battle start |
| THORNS | Reflect 5 damage when hit |
| MANA_REGEN | Restore 3 MP each turn |
| EVASION | 10% dodge chance |
| FIRST_STRIKE | +50 speed in round 1 |
| DOUBLE_GOLD | 2× gold from battles |
| AUTO_REVIVE | Survive a lethal blow at 30% HP (once per battle) |
| FIRST_HIT_EVASION | Guaranteed dodge on the first hit received |
| DAMAGE_SHIELD_ON_KILL | +20 HP shield on kill |
| EXECUTE_THRESHOLD | +50% damage to targets below 25% HP |
| MP_ON_KILL | Restore 10 MP on kill |

## Enemy AI

`scripts/systems/combat/enemy_ai.gd` — simple decision tree:

1. Get alive targets
2. **Defend at low HP** — if HP < 30%, 40% chance to defend instead of acting offensively
3. Check available skills (MP + cooldown)
4. **60% chance** to use a skill (random from available)
5. Otherwise: basic attack on a random target

Target selection adapts to the skill's `TargetType` (SINGLE_ENEMY → random
player, ALL_ENEMIES → all players, SELF → self).

## Difficulty of the missions

Gentle, and harder from one mission to the next
([decision](decisions/2026-12-25-gentle-difficulty.md)). Measured on 200 missions each with
the party and gear of a new game, health carried from fight to fight, rested before leaving:

| Mission | Rooms | Boss fight | Random blows: won, health left | Aimed blows, spells, potions |
| --- | --- | --- | --- | --- |
| Wolves at the Edge | 3 slimes, 2 wolves | 3 wolves | 100 %, 80 % | 100 %, 81 % |
| Bandit Camp Raid | 2 bandits | 3 bandits | 100 %, 57 % | 100 %, 69 % |
| The Beast in the Woods | 3 goblins, sometimes 3 wolves in a large side room | the minotaur | 96 %, 44 % | 100 %, 65 % |

- No blow takes down a rested hero, critical hits included. The minotaur plays rarely
  (speed 4) and hits hard (about 50, 75 on a critical hit).
- The levers are the enemies (`data/enemies/`), then the number of enemies of an encounter
  (`data/encounters/`, four at most: the arena has four places). An enemy or a
  dungeon template also serves the contracts that use it.
- Rest rooms, shrines, gear, spells and passives bought on the way are not counted: the
  real game is a little easier.

To measure again, about ten seconds per mission with 100 runs:

```text
godot --headless --path . res://tools/balance/balance_report.tscn -- --runs=100 [--mission=<id>]
```

`tools/balance/fight_sim.gd` plays the real `CombatManager`, `EnemyAI` and dungeon generator.
`tests/integration/test_mission_difficulty.gd` fails when a mission is lost too often, is not
harder than the one before, or when a blow can take down a rested hero.

## Victory & defeat

**Victory** (all enemies dead):

- Gold = `encounter.bonus_gold + sum(enemy.gold_reward)`
- DOUBLE_GOLD passive applied once if any alive player has it
- Dead players remain dead (no auto-revive)
- The loot screen shows what was found ([loot](loot-and-economy.md#the-loot-screen))

**Defeat** (all players dead): `combat_finished(false)` emitted. In a dungeon the party is then
back in the village, as it was before it left ([defeat](dungeon-world-system.md#defeat)).

## The HUD

`CombatHud` (`scenes/battle/ui/combat_hud.gd`) is built in code and is the same in the
dungeon and in the battle scene. The host adds it to the tree and gives it to the
orchestrator (`hud`), which works without one in the tests.

| Part | What it does |
| --- | --- |
| `CommandMenu` | beside the hero who plays: Attack, Spells, Items, Defend, Flee, then the list of weapons, spells or potions; an unusable spell says why; Flee asks for a second press |
| `FighterPlate` | portrait, name, health, mana (heroes), blocks and status effects; a stroke marks who plays and who is aimed at |
| `TurnStrip` | the next eight turns; pointing at one lights the fighter |
| `FaceBooth` | takes one portrait per model with a small viewport |
| `fight_log.gd` | what happened, shown with L; lines starting with `[` only go to the log file |
| `DefeatScreen` | saves, main menu, desktop; only in the battle scene |

`announce()` writes the name of the fight, Victory or Defeat across the arena;
`show_deed()` names the enemy who plays and its spell, bottom left. The menu stands on the
left of the hero, whom the camera shows at `BattleCameraConfig.menu_hero_at`; while a target
is chosen it only tells what is aimed, in the bottom left corner.

**Keys.** Arrows and Enter choose an action, then a line, then the target: the first
arrow (or Enter) aims at the first valid target, Enter strikes the one that is aimed at.
The arrows hold the aim until the mouse moves.
Esc or a right click goes back. The mouse does the same with one click. A target
can be aimed at while the camera is still on its way behind the party, and the models move
in place, so one may slide under the cursor: the target stays aimed at until the mouse goes to another fighter (at least `AIM_SLACK` pixels further), and a
click beside the models strikes it. The models glow only while a target is chosen, and
only if they can be one.

"Victory!" or "Defeat" is written once the last blow and its number are over
(`LAST_BLOW_TIME`), and the fight closes when the attacker is back in place.
Damage and heal numbers follow the fighter on screen while the camera moves.

## Battle animations

`scenes/battle/ui/battle_sprite.gd` — procedural tween-based attack
animations using articulated limb rotation. They are the fallback: models with the
`pose_rig` meta play [clips](#keyframed-pose-clips-poseanimplayer), except for shooting.

### Attack animation types

Determined by `_determine_attack_anim()` based on the equipped weapon category
(players) or `damage_type` (enemies). Non-humanoid models (no limbs) always
fall back to LUNGE. The table is for actions played from one's place; blows that need
contact use the [melee rush](#cinematic-melee-rush).

| Weapon category | Animation | Description |
| --- | --- | --- |
| SWORD, AXE, DAGGER | SLASH | Right arm winds back → swings forward + slight body lunge |
| MACE, SHIELD | BASH | Both arms raise + hop → slam down + lunge |
| BOW | SHOOT | Draw back → snap release forward |
| STAFF | CAST | Arms raise → blue emission glow → release |
| No weapon / enemy PHYSICAL | LUNGE | Quick forward-back on X axis (default) |
| Enemy MAGICAL | CAST | Same as staff cast animation |

### Animation flow

1. `_pause_animator()` — stops idle breathing, resets pose via `ModelAnimator.reset_pose()`
2. Tween sequence with parallel/sequential phases (~0.3–0.4 s total)
3. `_resume_animator()` — re-enables idle breathing
4. `animation_finished` signal emitted for combat sequencing

### Keyframed pose clips (PoseAnimPlayer)

Models flagged with the `pose_rig` meta (VoxelGen rigid-part bodies) play
keyframed clips from `data/animations/*.json` instead of the tweens. Format
and conventions: [animation_format.md](animation_format.md).

- `scripts/utils/pose_anim_player.gd` — `PoseAnimPlayer`: key poses per body
  part (Euler degrees from rest), ease per segment, `root` offset, named
  `events` (e.g. `hit`), `loop`, blend between clips. Arm and leg angles are
  measured from the limb hanging straight down, whatever the rest pose
  (VoxelGen A-pose is corrected automatically).
- Clips: the blows, `run`, `cast`, `defend`, `hurt`, `death`, `stand_up` and the stances,
  most of them from a free library
  ([list](animation_format.md#clips-of-the-library)); `calibrate` checks a new model.
- `tools/anim_preview/` — renders a clip on any .glb as a pose sheet (side +
  three-quarter view) or a video (Movie Maker).
- Weapons attach on `RightHandAttach`, placed on the VoxelGen hand's `grip`
  socket (glTF node extras). `HeroGear` puts the weapons of the backpack there, on
  `LeftHandAttach` and in the hand of the Plant Arm. Clips need not care for two-handed
  weapons: `TwoHandGrip` keeps the other hand on them
  ([characters-and-party.md](characters-and-party.md#items-on-the-model)).

### Cinematic melee rush

Heroes and enemies go to their target for every blow that needs contact: basic
attacks and physical skills on one enemy. Enemies whose `damage_type` is magical keep
their place and fire a dark projectile, like the skills with a projectile. Multi-strike
skills give all their blows in one rush.

1. `BattleSprite.rush_attack(target, strikes)` — turns and runs to the target
   (6.5 m/s, stops 1.55 m away), plays the clip of the first weapon of its backpack, emits `attack_hit` on
   the clip's `hit` event, then turns, runs back and emits `animation_finished`.
   Creatures without clips (bat, spider, slime) use their walk cycle and throw their
   body forward. For the sounds, it also emits `stepped` at each foot down and
   `strike_started(lead)`, `lead` seconds before the blow lands
   ([decision](decisions/2026-12-31-layered-fight-sounds.md)).
2. The orchestrator applies damage, popups, VFX and the hurt reaction on
   `attack_hit` (when the blade lands), not after the animation.
3. `scenes/battle/attack_cinematic.gd` — `AttackCinematic` drives the camera:
   over-the-shoulder chase, impact shot chosen among several angles so no
   other combatant blocks it (the chase and the way back stay on that side), hitstop (0.09 s at time scale 0.05) and shake
   on the hit, then follows the attacker back.

Spells and Defend play their clip too; only shooting, and the models without clips, keep the tweens.

### Models, floor and effects

- Each `BattleSprite` owns a copy of its model's materials: a red flash or the fade of
  a dead fighter shows on that fighter only.
- In the dungeon the arena lies on the top of the room floor
  (`DungeonCombatBridge.FLOOR_TOP`).
- `BattleVFX` takes world positions, whatever the position of the room.

### Dynamic combat camera

`BattleCameraDirector` (`scripts/systems/combat/battle_camera_director.gd`)
moves a camera between the presets of `BattleCameraConfig`
(`scripts/resources/battle_camera_config.gd`, values in
`data/battle/default_camera_config.tres`). The orchestrator only emits
signals; the director picks the preset and moves the camera. Both combat
hosts use it:

- the classic battle scene (`scenes/battle/battle.gd`) on its own
  `BattleCamera`;
- the dungeon combat (`scenes/dungeon_world/dungeon_combat_bridge.gd`) on the
  dungeon camera: it orbits the short way from the follow camera behind the party (rising
  above the heads first, 2.2 s) to the home shot during the walk-in. The bridge retunes a
  copy of the config for the deeper dungeon slots: a higher home shot
  (`DUNGEON_HOME_OFFSET`). The menu shots are the same as in the battle scene.
  The director then follows the same shots during the fight and gives the camera
  back (fov, offsets) when the fight ends. Exploration is unchanged. The walls and the
  ceiling in front of the camera are hidden
  ([cutaway](dungeon-world-system.md#cutaway)).

Presets are offsets in arena space, rotated by the arena rotation, so they
follow the room's entry side in the dungeon.

- **Menu browsing.** `CommandMenu` emits `category_hovered`,
  `category_unhovered`, `skill_hovered`, `weapon_hovered`,
  `submenu_unhovered` and `returned_to_root`. The orchestrator relays them as
  `action_category_hovered`, `action_category_unhovered` and
  `action_menu_returned`. The menu shots (`player_turn`, `attack`, `skill`, `item`,
  `defend`, `flee`) show the acting hero from the front, each from its angle; with
  `preview_on_hover` the shot changes before the click, and an open list brings the camera
  closer (`menu_list_closeness`).
- **The hero does not move on the screen.** Every menu shot shows them at `menu_hero_at`,
  and `swing_to()` turns the camera around them between two shots, so the menu beside them
  stays where it is under the mouse. If the hero is out of the picture when the swing
  starts (after a blow at the other end), the view turns the short way. When another fighter stands before the lens, the
  angle is reduced, then taken on the other side (`_find_clear_pose()`).
- **Target choice.** `target_selection_started(entity, target_type)` swings from the hero
  to the `home` shot, which shows the whole battlefield, in `target_swing_time`: the
  camera turns and rises first, and steps back once behind the hero, so it stays inside the
  walls. Self-target actions keep the hero's shot; actions for allies show the party from
  the front, the mirrored `action_impact_area` shot. The camera then keeps still: pointing
  at a fighter only lights them
  ([decision](decisions/2026-12-24-combat-menu-beside-the-hero.md)).
- **Action shots.** When `action_sequence_enabled` is on (and
  `enemy_turns_use_sequence` for enemies), the orchestrator emits
  `action_shot_requested(kind, anchor, mirror, cut)` with `kind` in
  `windup`, `travel`, `impact`, `impact_area`: windup on the attacker,
  travel for projectiles, impact on the target (skipped for dead targets),
  then a hold (`impact_hold`). Enemy turns use a held side shot
  (`enemy_windup_hold`). Actions that use the melee rush, enemies included, keep the
  `AttackCinematic` camera instead.
- An enemy that defends gets its side shot too, so the camera never stays on
  the previous impact.
- Esc or a right click cancels the target choice.
- Camera shake (crits, `screen_shake` skills) moves `h_offset`/`v_offset`, on top of the current shot.
- A duration of 0 is a hard cut; the director caches the last preset so the same
  shot is not applied twice.

### The long lens

A dungeon fight is not drawn from the camera above but through `BattleLens`
(`scripts/systems/combat/battle_lens.gd`), an 85 mm lens that follows it
([decision](decisions/2026-12-31-long-lens-in-fights.md)). The presets keep their own
`fov`: it tells how big the fighters are on the screen. Every frame the lens:

- finds how far the fighters in the middle of the picture are, and moves its focus there
  (at once after a cut). The hero of a menu shot may shift a little on the screen, by a
  few hundredths of its height, when others stand near;
- steps back along the view until they have the same size (from 3.4 to about 12 m for a
  menu shot, from 12 to about 75 m for the battlefield);
- tips `TILT` further down around them, between `LOWEST` (it would pass under the floor)
  and `HIGHEST`;
- blurs what is nearer and further. In a shot of the whole battlefield behind the party every
  fighter stays sharp and the lens stands a little further back.

The exploration lens turns into the long one during the walk-in. After a victory the last
picture stays until the loot screen hides the change. `CombatOrchestrator.view_camera` is
the lens (damage numbers), `popup_camera` the camera the melee rush moves. MSAA must stay
off on a viewport that uses this blur: in tests it blurred the whole picture.


### Ready stances while browsing actions

`BattleSprite.set_stance(Stance)` (`NEUTRAL`, `MELEE`, `SPELL`, `BOW`,
`GUARD`) shows what the active hero is about to do while the player browses
the menu: hands on the weapon for melee attacks, casting hands for spells,
bow drawn, shield raised for Defend. The orchestrator picks the stance from
the hovered category, skill or weapon and from the target choice, and goes
back to the menu stance when the pointer leaves.

- Pose-rig models play the looping clips `stance_melee`, `stance_spell`,
  `stance_bow`, `stance_guard` (`data/animations/`) through `PoseAnimPlayer`,
  blended in over 0.25 s.
- Every attack, cast, defend or rush clears the stance; its clip starts from the pose
  the body is in.

### Video capture of a battle

`tools/capture/battle_capture.tscn` plays a battle on its own (hovers the
menu, the skills and two targets, then clicks) so it can be recorded with
Movie Maker (`--write-movie out.avi --fixed-fps 30`). Arguments after `--`:
`--mission=`, `--seed=`, `--max-seconds=`, `--no-background`, and
`--dungeon=<id>` to fight in that dungeon's first combat room instead. The VoxelGen
test scene takes `--autoplay` to run the same driver on its own battle.

### Damage popups

`_spawn_popup_at_entity()` projects the 3D model position into screen space
using `Camera3D.unproject_position()`. Falls back to the plate of the fighter
if the sprite is unavailable.

## Battle background

Battles outside the dungeon render the VoxelGen hall as background scenery: a
pillared stone hall with arches, torches, chandeliers, chests and barrels,
built from the kit pieces in `assets/voxelgen/kit/` (the stones placed by `StonePattern`). There is one shared
background for all missions. It replaced the forest clearing on 2026-12-20
([decision](decisions/2026-12-20-voxelgen-only.md)).

**Key files:**

- `scripts/utils/voxelgen_hall.gd` — `VoxelGenHall.build()` and
  `preload_as_battle_background()`
- `scenes/battle/battle.gd` — reads `GameManager.preloaded_battle_bg`, parents it under the SubViewport

### Pre-load flow

1. The VoxelGen combat test scene and the capture tool call
   `VoxelGenHall.preload_as_battle_background()`
2. It builds the hall and stashes it on `GameManager.preloaded_battle_bg`,
   with the arena centre and rotation
3. `battle.gd` parents it under the SubViewport during `_sync_viewport_size`

The hall has no colliders, so nothing intercepts clicks meant for the enemy
sprite Area3Ds.

### Arena anchoring

- Camera target = `MissionLauncher.BATTLE_ARENA_CENTER = Vector3(128, 3, 145)`
- Player and enemy sprite positions are anchored around that center
- Per-mission custom backgrounds are a planned task ("Encounter battle map variants")

### Planned: contextual combat environments

For dungeon encounters, the battle scene must visually reflect the dungeon
environment rather than using the shared VoxelGen hall for all fights. A
fight in a house dungeon should look like a house interior; a cave dungeon
should look like a cave.

Planned approach:

- `environment_type: Enums.DungeonType` passed in the SceneManager data dict
  when launching battle from a dungeon room
- The battle scene selects and loads the appropriate background based on `environment_type`
- One background scene (or variant) per dungeon type: HOUSE, CAVE, FOREST, RUINS, MINE, SEWER
- Non-dungeon encounters would pass their own environment tag

Not designed or implemented yet. In the alpha plan this is "combat background
by room type" (Phase 3).

## Related pages

- [Inventory & Grid System](inventory-and-grid-system.md) — equipment stats fed into CombatEntity
- [Items & Equipment](items-and-equipment.md) — weapon power, granted skills, gem effects
- [Passive Skill Tree](passive-skill-tree.md) — stat modifiers and special effects
- [Loot & Economy](loot-and-economy.md) — post-battle rewards
- [Constants & Enums Reference](constants-and-enums.md) — combat constants (crit rates, defend reduction, etc.)

## Changelog

- **2026-12-31** — A counter-attack is heard; a skill that strikes nothing no longer swings a weapon ([decision](decisions/2026-12-31-layered-fight-sounds.md)).
- **2026-12-31** — A blow is heard in layers, with the voice of the one hit, for heroes and enemies ([decision](decisions/2026-12-31-layered-fight-sounds.md)).
- **2026-12-31** — Dungeon fights are seen through an 85 mm lens with blur, tipped 15° further down ([decision](decisions/2026-12-31-long-lens-in-fights.md)).
- **2026-12-26** — A defeat in a dungeon brings back the game from before the departure ([decision](decisions/2026-12-26-defeat-undoes-the-dungeon.md)).
- **2026-12-25** — Gentle difficulty that rises from one mission to the next, and a simulator to measure it ([decision](decisions/2026-12-25-gentle-difficulty.md)).
- **2026-12-24** — Fight animations from a free library; dead enemies fall before they fade ([decision](decisions/2026-12-24-library-animations.md)).
- **2026-12-24** — The menu stands beside the hero, the camera turns around them, targets are chosen on the whole battlefield with a still camera ([decision](decisions/2026-12-24-combat-menu-beside-the-hero.md)).
- **2026-12-24** — Enemies have mana (`EnemyData.max_mp`) and cast their spells.
- **2026-12-24** — Fights fixed after a filmed review: enemies, creatures and physical skills go to their target, fighters stand on the floor, effects appear on their target, the aim holds, heals show the party, rounds count real rounds, "Victory!" waits for the last blow.
- **2026-12-23** — `CombatHud` for every fight, targets with the keyboard ([decision](decisions/2026-12-23-combat-hud.md)).
- **2026-12-23** — Heroes cast the spells assembled in their backpack ([spell-recipes.md](spell-recipes.md)); element points are gone.
- **2026-12-20** — Dynamic combat camera (menu, target choice, action shots), ready stances and the battle capture tool.
- **2026-12-20** — The dynamic camera moves to `BattleCameraDirector` and also runs in dungeon combat; wider impact and target-focus shots.
- **2026-12-20** — Dungeon shots raised over the party, wider dungeon home shot (fov 68); fainter hover outline (0.12) and target-choice highlight (0.1) so close shots do not burn the model (all combats); target-focus shot frames the whole head (all combats).
- **2026-12-20** — Battle background is the VoxelGen hall (forest clearing removed); melee weapons show `PlaceholderSword`, bows and staves nothing.
- **2026-12-21** — Mission fights happen in the mission dungeon (board → briefing → dungeon world), no longer as a standalone battle.
- **2026-12-24** — The glow and the fade of the fighters go through `VoxelSurfaces`.
- **2026-12-24** — Heroes hold the weapons of their backpack (`HeroGear`); `PlaceholderSword` removed.
