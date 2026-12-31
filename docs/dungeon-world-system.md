# Dungeon World System — Design Spec

> Migrated from Notion on 2026-12-19. Earlier history is in the Notion page and in Git.
> The isometric navigation design (June 2026) was replaced by first-person
> navigation on 2026-10-26; the superseded parts are summarised, not kept in full.
> **Third person since 2026-12-22**
> ([decision](decisions/2026-12-19-third-person-everywhere.md)): the camera
> follows the party from behind; see
> [Third-person navigation](#third-person-navigation-2026-12-22). The
> first-person navigation (2026-10-26) is gone.

## Overview

The Dungeon World replaces both `dungeon.tscn` (2D grid room selection, see
[dungeon-exploration-system.md](dungeon-exploration-system.md)) and the
separately pushed `battle.tscn` with a single persistent 3D scene. The player
walks through rooms, combat triggers on room entry with no scene change, and
the battle arena is the room itself. Room structure inspired by The Binding of
Isaac, with the existing turn-based combat.

**Status:** milestones 1–3 shipped; navigation switched to first person on
2026-10-26 (commit `0d516f4`), then to third person on 2026-12-22.

## Core architecture

### Single persistent scene

One Node3D scene stays alive for the whole dungeon run. No push/pop for
combat. Two subsystems toggle:

- **Navigation mode**: PlayerController active
- **Combat mode**: PlayerController disabled, the combat camera director takes the camera, BattleOverlay fades in

The departure table launches it with
`SceneManager.replace_scene("res://scenes/dungeon_world/dungeon_world.tscn", {dungeon_id, quest_id})`,
the same data contract as the old `dungeon.tscn`. The hub reopens a saved run
with `{resume_run}` ([save system](save-system.md#dungeon-run)). For a mission,
`mission_id` is added; leaving at the exit then calls
`MissionLauncher.finish_mission` ([mission loop](hub-and-missions.md#mission-loop)).

### Input freeze on transition

When `room_entered` fires, the **very first action** is setting the state
machine to `TRANSITION` and zeroing the player's velocity, before any camera
tween or UI fade. Otherwise the player can walk deep into the room (or out of
bounds) during the 0.6 s transition.

### Node structure

```text
DungeonWorld (Node3D)
├── RoomGrid (Node3D)         — all rooms instantiated at grid positions
│   ├── RoomInstance_0, dungeon_door.gd per connection
│   └── ...
├── DungeonPlayer             — CharacterBody3D, party leader
├── DungeonCamera             — Camera3D, perspective since 2026-10-26
├── BattleOverlay             — CanvasLayer, battle UI (fades in/out)
├── Minimap                   — CanvasLayer (corner HUD)
└── DungeonWorldController    — state machine
```

### State machine

| State | Description |
| --- | --- |
| `NAVIGATING` | Player moves freely |
| `COMBAT` | Player controller disabled, battle UI visible |
| `EVENT` | Player controller disabled, dialogue/interaction UI visible |
| `TRANSITION` | Brief camera tween between states (not interruptible) |

## Rooms

### Grid layout

`world_pos = Vector3(grid_x * ROOM_SIZE, 0, grid_y * ROOM_SIZE)`

All rooms exist in the scene at once; visibility is per room (fog of war).
Dimensions: `ROOM_SIZE` = **16×16** m per grid cell
([decision](decisions/2026-12-24-closed-rooms.md); 24 m before), walls 6 m high. A room
with a `footprint` of several cells is that many times larger.

### Room visuals (VoxelGen kit)

Since 2026-12-20 `RoomInstance` draws its rooms with VoxelGen kit pieces from
`assets/voxelgen/kit/` (2 m modules): `floor_tile` over the whole footprint,
`wall_segment` along each edge with `wall_upper` above it (two 3 m storeys), drawn 0.25 m inside the edge so two rooms
sharing an edge put their walls back to back (the doorway, 4 m wide and
3 m high, is framed by two `pillar`s; the upper storey runs over it), a `pillar` and its
`pillar_top` at each outer corner, a `ceiling_tile` ceiling with a `chandelier` and its
light in each cell, and two
`torch`es, each with its warm light, on the inner face of each edge. Each kit file is one
`MultiMeshInstance3D` per group: the floor, each wall side, each corner and the ceiling,
so that a fight can hide a side ([cutaway](#cutaway)). A room costs about ninety draw calls, twenty to
thirty of them for its furniture, where each piece is drawn on its own.

The stones are irregular ([decision](decisions/2026-12-31-stones-and-darker-rooms.md)):
`floor_tile`, `ceiling_tile`, `wall_segment` and `wall_upper` are cut from one seamless
pattern (VoxelGen `library/stonework.py`), into 3 x 3 files on the ground
(`floor_tile_<a>_<b>`) and 4 along a wall (`wall_segment_<a>`). `StonePattern`
(`scripts/utils/stone_pattern.gd`) picks the file from the place of the piece in the
dungeon, so stones run on from a piece to the next: never turn a floor or ceiling piece.
The surface of the floor and the lower walls swells by one voxel up or down over several stones:
neighbours stand at nearly the same height and have related colours. A few stones are worn by
one voxel (edge, middle, crack). The party walks at the height of
the level stones (`StonePattern.RELIEF`); the colours are in a texture,
which keeps the meshes small. To change them, rebuild in VoxelGen and copy all the files of the pattern together.

Collision stays as plain boxes under the room's `StaticBody3D`; each wall box
runs from the edge to `WALL_COLLISION_DEPTH` (0.7 m) inside, deeper than the
deepest kit piece (torch tip, about 0.64 m), so the camera, pulled in front of the
collision, never enters a wall mesh. Door and corner pillars get small per-side offsets so the
pillars of two neighbouring rooms never share a face (no z-fighting). Every
special room shows a VoxelGen prop from the same folder, placed at the room
centre: event `lectern`, shop `counter`, rest `bedroll`, cure `basin`, shrine
`altar`, vault `chest_v2`, item deal `item_table`, challenge `banner`, cache
`chest_open` + `chest_v2` + two `barrel`s, passage `rune_disc`, NPC `campfire`
(with a warm `OmniLight3D`). No room mesh is code-built any more. The old `.vox` kit is in
[history](history/voxel-kit-and-mesh-pipeline.md).

### Dressing

`room_dressing.gd` (`RoomDressing.layout()`) puts furniture along the walls so that a room looks
lived in. The layout is drawn from the room's id: the same room each time, nothing to save.

| Theme | Rooms | Pieces |
| --- | --- | --- |
| Study | event, NPC, shop, rest, item deal | bookshelves, crates, urns, a rug |
| Armoury | challenge, vault, cache, half of the others | weapon racks, crates, barrels, statues, a rug |
| Crypt | shrine, cure, passage, boss, the other half | tombs, statues, rubble, bones, urns, candles |

- Places on a wall: two in its middle (none when it has a door), one towards each corner, small
  things under the torches, a banner above. In the middle of a wall only flat pieces stand: the back row of
  a fight is 1.8 m from the edge there. `test_room_dressing.gd` checks the slots and the doors.
- Each piece is a scene under its wall's group, so the [cutaway](#cutaway) hides it with the wall. The
  big ones are solid (`Dressing` body), for the party and the follow camera.
- What moves is a node of its own in the file: `cloth` (wall banner), `flame` (candles, which burn).

### Doors

`dungeon_door.gd`: one wooden double door (`door_leaf`, two leaves of 2 m) per pair of
connected rooms, owned by `dungeon_world` (`_doors`, key `room_a|room_b`) and standing on
the edge the rooms share. It shows as soon as one of its rooms does.

- Shut at the start: it blocks the party and the follow camera (layer 1).
- Within `DOOR_REACH` (2.8 m) the prompt says "Open the door". The Interact key opens it
  for the whole run; the leaves swing away from the party and stop blocking.
- Opening shows the room behind. The room is *entered* (map, fight, events) only when the
  party crosses the line.
- A door to a secret room whose condition is not met says "Sealed door" and stays shut.
- Open doors are saved with the run ([save system](save-system.md#dungeon-run)).

### Room shapes

Corridors are rooms with different geometry, not separate hallway nodes; all
appear on the minimap. `DungeonRoomData.room_shape`: STANDARD, LONG,
L_SHAPED, T_SHAPED, CROSS. `RoomInstance` builds geometry procedurally from it.

### Room state during a run

| State | Description |
| --- | --- |
| `UNVISITED` | Never entered. Invisible in 3D until its door is open. Not on the minimap |
| `ACTIVE` | Entered, combat room with enemies alive. Visible |
| `FLED` | Player fled combat. Visible |
| `CLEARED` | Combat won, event resolved or chest opened. Visible |

### Fog of war

Applies to the 3D world and the minimap. `UNVISITED` rooms are invisible
(`room.visible = false`, not shader-based); entered rooms are visible.
A shut door hides an unvisited room; opening it reveals the room in 3D, and entering
puts it on the map.

### Lighting

The torches light a room: each has a warm `FireLight`, an `OmniLight3D` that flickers (`TORCH_ENERGY`), without shadows. The
chandelier of each cell is weaker than their sum (`CHANDELIER_ENERGY`) and keeps the middle of the
room readable. The ambient light is low (`ambient_energy` of each entry of `DUNGEON_THEMES`,
0.75 to 1.25) ([decision](decisions/2026-12-31-stones-and-darker-rooms.md)).

`VoxelFlame` makes the torches, chandeliers, candles, lamps and campfires burn, here, in the hall
of the other battles and in the towns: it replaces the glowing surface of the model by a grid of
cubes, which `voxel_flame.gdshader` lights and puts out twelve times a second. The pieces stay in
their MultiMeshes and no script runs per flame. Other glows (orb, runes, embers) and the candles of the
lectern and the altar stay still.

Three effects on top, in the dungeons only: corners and joints darken (SSAO), what shines by
itself (flames, crystals, spells) has a halo (glow), and `body_rim_light.gd` draws a warm edge
around the heroes and the monsters. It is a light that stays behind them as seen from the
camera, in navigation and in a fight, and touches only `VoxelSurfaces.BODY_LAYER`, which
`VoxelSurfaces.apply()` and `HeroGear` put on the bodies.

## Player & movement

### Party

The whole squad is present during navigation: the leader rides the
`CharacterBody3D`, up to two followers trail via a position-history buffer
(`FOLLOW_DELAY_STEP = 0.3 s` per slot, `HISTORY_MAX_TIME = 1.2 s`). All use
the same `CSGCharacterFactory` models as `BattleSprite`.
`get_party_world_positions()` returns live positions (leader first); the
combat bridge passes them to `CombatOrchestrator.party_start_world_positions`
so BattleSprites spawn where each member stood and walk to their slots.
`refresh_visuals()` rebuilds the models; a gold capsule is the fallback.

### Third-person navigation (2026-12-22)

| | |
| --- | --- |
| Projection | `PROJECTION_PERSPECTIVE`, fov 75, near 0.05 |
| Pivot | `PIVOT_HEIGHT = 1.6` above the leader's feet (capsule `CAP_H = 1.8`) |
| Distance | `DISTANCE = 5.0` behind the pivot, along the view's yaw and pitch; `sync()` takes a shorter `max_distance` (the hub uses 2.5 m inside a house) |
| Driven by | `scenes/dungeon_world/follow_camera.gd` (`sync()`), called every frame by `_sync_follow_camera()`; the 3D hub uses it too |
| Parenting | **Sibling** of the player, not a child |
| Smoothing | None: the leader stays at the same place on screen |

- The leader slides along walls with `move_and_slide()`. It can hold the body still in the corner of a wall and a
  piece of furniture: `_slip_out_of_corner()` (`dungeon_player.gd`) then takes the step if a slightly thinner body has room ahead.
- The camera is a sibling because `dungeon_combat_bridge.gd` holds it and tweens it for the combat transition.
- `follow_camera.gd` `offset(yaw, pitch, distance)` (static) gives the camera's offset from the pivot.
- Walls: a ray from the pivot to the camera (layer 1 "world", the player
  excluded) pulls the camera in front of the first hit, `WALL_MARGIN =
  0.3` short of it, and never past it: with the party flat against a wall
  the camera comes to the leader's head. The ceiling has a collision too, so
  the camera never looks at a room from above.
- Party models the camera is inside of (within `HIDE_MODEL_RADIUS = 1.0`
  on the ground plane and below the model's top) are hidden, so a wall
  behind the party never puts the camera inside a model
  (`dungeon_player.hide_models_near`). A camera high above the party hides
  no one.
- `_setup_camera()` captures the mouse; `_process()` keeps it as `get_wanted_cursor()` says: held while walking, free in a fight, in a room's panel and while another screen opens; ESC releases it before opening the menu.
- Yaw on the body (`rotate_y`), pitch on `dungeon_player.look_pitch`,
  starting at `PITCH_DEFAULT = -0.35` (looking a little down) and clamped to
  `[PITCH_MIN = -1.2, PITCH_MAX = 0.2]` rad. `MOUSE_SENS = 0.0022` rad/px.
- Movement derives from the body basis, so forward is where the camera looks:

```gdscript
var fwd: Vector3 = -global_transform.basis.z
var rgt: Vector3 = global_transform.basis.x
fwd.y = 0.0
rgt.y = 0.0
var dir := fwd.normalized() * (-raw.y) + rgt.normalized() * raw.x
```

- Party models are shown. Character models face +Z, so the player turns each
  one by PI to show its back to the camera, and hides its name label.
- Followers trail the leader's path and step `FOLLOWER_SIDE_OFFSET = 0.9` m
  to its right (slot 1) or left (slot 2), so the camera sees all three. A
  ray shortens the step in front of a wall (`_step_short_of_wall`), so followers and
  the BattleSprites spawned where they stand stay out of walls. Turning in
  place swings them around without a walk cycle. After a jump
  (`teleport_party`) they line up behind the leader, closer together when a wall is near.
  `_place_party()` lines them up behind the leader after a spawn, a passage
  jump or a resumed save.
- Combat still hides the whole player body while BattleSprites stand in.
- Actions `move_up/down/left/right`, moderate walking speed, no sprint.

### Door threshold detection

Entering is read from the party's position on the grid (`room_cell_at()`), so it happens
on the line of the door. The room is visible
as soon as its door is open. On entry: `UNVISITED` → combat/event triggers; `FLED` → combat re-triggers; `CLEARED` → walk through.

## Combat integration

### First entry

1. The player crosses into an `UNVISITED` combat room, already visible through its open door
2. Controller → `TRANSITION`, camera tweens to combat framing (~0.6 s), BattleOverlay fades in, PlayerController disabled
3. Combat starts with the encounter from `DungeonRoomData.encounter_id`,
   arena centre = room centre (a `Marker3D` per room; party on −X, enemies on
   +X, shape modifier for L/T/Cross rooms)
4. Room state → `ACTIVE`

### Re-entry after fleeing

The fight starts again, with the same transition, when the party comes back into
the room. The room stays `FLED` until cleared.

### Flee

Existing flee action → camera back to navigation, overlay fades out,
controller re-enabled, room → `FLED`. The party stays where the fight ended.

### Defeat

The party is back in the village as it was before it left
([decision](decisions/2026-12-26-defeat-undoes-the-dungeon.md)).

- When a dungeon opens, `dungeon_world` keeps `SaveManager.snapshot_game()` in `_game_before`;
  it is saved with the run (`game_before`), so a dungeon reopened from a save still has it.
- When a fight is lost (not fled), or won with no hero of the squad standing,
  `_go_back_before_the_dungeon()` gives it to `SaveManager.restore_game()`, then returns to the
  village with `{party_fell: true}`.
- Everything a save holds goes back: gold, items, potions drunk, health and mana, learned
  recipes, quest progress, what was explored. Only the time played and the tutorials read stay.

### Room clear

Particle burst, doors drawn as the party left them, overlay fades out, camera back to navigation,
controller re-enabled, room → `CLEARED`, minimap border turns white.

### Combat camera

The bridge hands the dungeon camera to a `BattleCameraDirector`, the same
one as the classic battle scene
([combat-system.md](combat-system.md#dynamic-combat-camera)): orbit from the
follow camera to the home shot during the walk-in, then the menu, target and
action shots, all rotated with the room's entry side. The fight is drawn through
an 85 mm lens that follows this camera from further back
([the long lens](combat-system.md#the-long-lens)). When the fight ends the
bridge gives back the exploration fov and clears the shake offsets;
`dungeon_world` puts the camera back behind the party. The cinematic
melee rush ([combat-system.md](combat-system.md#cinematic-melee-rush)) uses
the same camera when the model supports it.

### Cutaway

The lens stands further out and higher than a 16 m room. During a fight
`dungeon_world` draws only the room of the fight, its doors shut, and each time the lens
moves (`view_moved` of the bridge)
`RoomInstance.update_cutaway()` hides the walls and the ceiling it is past or
within `CUTAWAY_MARGIN` of. All is shown again when the fight ends.

## Enemy behavior

- Unvisited rooms: enemies don't exist until combat triggers
- First entry: enemies spawn at combat positions (walk-in animation)
- Fled rooms: the enemies come back with the fight

## Interaction system (event and special rooms)

Interactables (NPC, chest, lectern…) show a `!` billboard and an `Area3D`
proximity zone: grey out of range, white in range with
"Press [key] to interact" (key from `InputManager.get_action_key_name("interact")`),
hidden once used. NPCs push the dialogue system; objects are handled inline.

Special rooms (all but COMBAT/BOSS/ENTRANCE/EXIT/JUNCTION) need the player to
approach the room prop and press the Interact key (E):

- `INTERACT_RADIUS = 5.0` world units
- `WorldHud` (layer 10) shows the key and the name of the room at the bottom centre, and the short messages
- `_check_interact_prompt()` — each frame, distance to `room_node.interactable_world_position()`
- `_try_interact()` — dispatches to the matching `_open_*_panel()`; a shut door comes first, then the sack of the room, then its prop
- Each `RoomInstance` builds a prop per room type and registers it with `_register_interactable(local_pos)`

## Special room types (`Enums.RoomType`, 16 entries)

| Type | Value | Behaviour |
| --- | --- | --- |
| ENTRANCE | 0 | Starting room. Always revealed. No enemies |
| EXIT | 1 | Sealed ("the dungeon's master still lives") until every BOSS room is cleared (`is_boss_defeated()`); then Leave/Stay (also offered [once everything is explored](#way-out)), Leave pays the mission rewards (mission runs) and goes back to the village |
| COMBAT | 2 | Auto-triggers battle on entry. Its doors are drawn shut during the fight |
| BOSS | 3 | Auto-triggers the boss battle on entry |
| EVENT | 4 | Lectern prop, narrative only |
| JUNCTION | 5 | Routing room |
| SHOP | 6 | Routes to the NPC panel, opens the shop via NPC role |
| REST | 7 | One-time. Heals the party for `heal_percent` (from RoomData) of max HP |
| CURE | 8 | One-time. Lifts curse-type `_dungeon_modifiers` (`remove_curse_modifiers()`), keeps blessings; not consumed when nothing to cleanse |
| SHRINE | 9 | One-time. 70% blessing / 30% curse on `_dungeon_modifiers` |
| VAULT | 10 | Persistent chest, loot generated once from `loot_dungeon_vault.tres` |
| ITEM_DEAL | 11 | "Deviled Bargain": items for gold, an item sacrifice (the cheapest carried one of its kind, named on the deal), or a permanent stat cut (character picker); unpayable deals disabled |
| CHALLENGE | 12 | One-time. Tougher combat for bonus loot |
| CACHE | 13 | Persistent cache, loot generated once from `loot_dungeon_cache.tres` |
| PASSAGE | 14 | Teleport to `passage_target_room_id` |
| NPC | 15 | NPC camp; routes to shop/dialogue by `NpcData.role` |

One-time rooms are tracked in `_cleared_rooms`; VAULT, CACHE, NPC, SHOP,
ITEM_DEAL and PASSAGE are never blocked.

### Room panel

`DungeonRoomPanel` (`scenes/dungeon_world/dungeon_room_panel.gd`), a
CanvasLayer (layer 20) in the style of the camp: name of the room, a few words, the
answers in a `BrushList`. `Esc` leaves or goes back; an event choice
(`show_choice()`) has no way out. `show_rest()`, `show_cure()`,
`show_shrine()`, `show_vault(has_key, is_empty)`,
`show_item_deal(deals, squad_names)` (dark red title; a deal
paid with a stat then asks which hero pays), `show_npc(npcs)`, `show_challenge(desc)`,
`show_cache(is_empty)`, `show_passage(target_name)`, `show_exit(can_leave, left_count)`,
`show_explored(left_count)`,
`show_info(title, desc)`. Emits `closed(action: String, payload: Variant)`
then frees itself. Player input is disabled while it is open.

### Way out

When every room that is not `is_secret` has been entered and every fight is won
(`is_dungeon_fully_cleared()`), `_check_exit_offer()` opens `show_explored()`: leave now,
or stay. It waits until the party walks freely and is done with the prop of the room it
is in (used, or left behind), and is asked once per run. Leaving does the same as at the exit.
Rooms behind a secret one count: the offer waits until they are entered too. A declined
challenge fight does not hold it back once the party has left its room. Both panels tell how
many items [left in the rooms](loot-and-economy.md#in-a-dungeon) would be lost.

### Vault / cache loot caching

`_room_loot: Dictionary` (room_id → Array[ItemData]) in `dungeon_world.gd`, what the
shut chest holds:
generated once with `LootGenerator.roll_table()`; opening it pushes the loot
screen, which lays it [on the ground](loot-and-economy.md#in-a-dungeon), and sets the entry to `[]`; leaving without taking keeps it; an emptied
room shows a Leave-only panel. `_clear_rooms()` also clears `_room_loot`.

### Dungeon modifiers (shrine)

`_dungeon_modifiers` (keys `atk_mult`, `def_mult`, `gold_mult`,
`hp_regen_pct`, `mp_regen_pct`) is passed to every `DungeonCombatBridge` and
the `CombatOrchestrator`. `_apply_dungeon_modifiers()` stores it on each
player `CombatEntity.dungeon_modifiers`: attack/defense multiply in
`get_effective_stat()`, regen restores HP/MP at combat start, `gold_mult`
scales `gold_earned`.

## Minimap

CanvasLayer in the top-right corner (`dungeon_minimap.gd`).

| Room state | Border | Fill |
| --- | --- | --- |
| Unvisited | Hidden | Hidden |
| Active / Fled | Red | Dark |
| Cleared | White | Dark |
| Current room | Bright blue (overrides) | Slightly lighter |
| Quest objective (unvisited) | — | `?` icon only |

- Unvisited rooms are hidden, except the current quest phase's `target_room_id`, shown as `?` (no path hint)
- Door connections are thin lines between revealed rooms
- Procedural room icons (`_draw_icon()`): skull BOSS, crossed swords COMBAT,
  `!` CHALLENGE, `?` EVENT, up-arrow EXIT, down-triangle ENTRANCE, coin SHOP,
  crescent REST, plus CURE, monolith SHRINE, keyhole VAULT, gem ITEM_DEAL,
  chest CACHE, double chevron PASSAGE, head-and-shoulders NPC; none for junctions
- `set_room_used(room_id)` greys spent rooms (combat/boss/challenge victory,
  rest/shrine use, successful cure, emptied vault/cache). SHOP, NPC, PASSAGE
  and ITEM_DEAL never grey. `setup()` resets per run

## Data format

Existing `DungeonData` / `DungeonRoomData` `.tres` files (e.g.
`data/dungeons/atalake_manor.tres`) are read directly. Fields added for the
3D world: `room_shape`, `grid_position`, `light_type`, `light_color`. All
other fields (id, room_type, connections, events, encounter_id,
unlock_conditions) are unchanged.

## Art direction (as specified in June 2026)

The June 2026 placeholders (Quaternius low-poly GLBs) are gone. Since
2026-12-20 every character and enemy model comes from VoxelGen
([decision](decisions/2026-12-20-voxelgen-only.md)); all 13 enemies have their
own model (the grey silhouette stays as a fallback for a future enemy).

## Known gaps (2026-10-26)

1. ~~**No ceilings.**~~ Closed since 2026-12-24.
2. **Wall proximity shader** (`assets/shaders/dungeon_wall.gdshader`, fades walls near the player so they don't block an overhead camera) is no longer applied since the walls became VoxelGen kit pieces (2026-12-20). The third-person camera (2026-12-22) pulls in front of walls instead; keep the file in case a fade is wanted later.
3. **ZQSD does not work on AZERTY.** The `move_*` actions are bound by `keycode`, not `physical_keycode`. Arrow keys work.
4. **Minimap carries no heading.** It is a room graph, not a spatial map.
5. **Room tints.** The per-dungeon wall colour (`wall_color`) and per-room floor tints are not shown on the kit pieces.

## Milestones

1. **Navigation shell** — shipped 2026-06-10 (dungeon_world, room_instance, dungeon_player, dungeon_minimap, wall shader)
2. **Combat integration** — shipped (state machine, overlay, orchestrator decoupled from battle.tscn, followers, enemy walk-in, the same `CombatHud` as the battle scene)
3. **Quest & event integration** — shipped (special rooms, interaction, quest marker, exit flow)
4. **Polish** — open: room entry reveal, final lighting, final art

## Changelog

- **2026-12-31** — Each theme of room has its distant sounds, a campfire is heard, a rug muffles the steps ([decision](decisions/2026-12-31-layered-fight-sounds.md)).
- **2026-12-26** — A lost fight brings the party back to the village as it was before it left ([decision](decisions/2026-12-26-defeat-undoes-the-dungeon.md)).
- **2026-12-24** — The stash is closed; what the party leaves stays in its room, in a sack; deals are paid from the backpacks.
- **2026-12-24** — Rooms of 16 m with 6 m walls and a ceiling; doors the party opens; walls hidden in front of the fight's camera; a way out offered once all is explored.
- **2026-12-24** — The dungeon replaces the departure table and is left for the village.
- **2026-12-23** — Room panels, map, quest and prompt in the style of the camp; Esc leaves a room panel; the prompt names the room.
- **2026-12-23** — Everything opens with the Interact key (E unless changed); the prompt shows it.
- **2026-12-23** — The cursor is free in fights, room panels and on the way out; it stayed captured before.
- **2026-12-20** — Special-room props are VoxelGen models (lectern, counter, bedroll, basin, altar, item table, banner, rune disc, campfire); every enemy has its own VoxelGen model.

- **2026-12-20** — Dungeon combat uses the dynamic combat camera (`BattleCameraDirector`).
- **2026-12-20** — Quaternius placeholders gone: models come from VoxelGen, grey silhouette for enemies not generated yet.
- **2026-12-20** — Rooms drawn with VoxelGen kit pieces (floor, walls, pillars, torches, chests, barrels) in MultiMeshes; softer ceiling light.
- **2026-12-21** — Mission runs: `mission_id` in the scene data; leaving at the exit after the boss pays the mission rewards.
- **2026-12-22** — Save and resume: `snapshot_run()` / `{resume_run}`; procedural dungeons keep their generator recipe (template, seed, boss).
- **2026-12-22** — Third-person navigation: follow camera behind the party leader, pulled in front of walls; party models shown, followers spread sideways.
- **2026-12-23** — `follow_camera.gd` `sync()` takes an optional `max_distance` (the hub brings the camera to 2.5 m inside a house).
- **2026-12-24** — A dungeon is heard: ambience, distant sounds, very low music, echoing steps; they stop for a fight and come back after it, won, lost or fled ([decision](decisions/2026-12-24-steps-and-ambience.md)).
- **2026-12-31** — Fights are drawn through a long lens; the cutaway follows it ([decision](decisions/2026-12-31-long-lens-in-fights.md)).
- **2026-12-31** — Irregular stones cut from one pattern (`StonePattern`); darker rooms, one light per torch ([decision](decisions/2026-12-31-stones-and-darker-rooms.md)).
- **2026-12-31** — Stones with one voxel of relief, painted in a texture; halo of the flames, darker corners and an edge of light around the bodies ([decision](decisions/2026-12-31-stones-and-darker-rooms.md)).
- **2026-12-31** — Dressing: furniture along the walls of the rooms, in three themes.
- **2026-12-31** — The fires burn (`VoxelFlame`) and their lights flicker (`FireLight`) ([decision](decisions/2026-12-31-a-world-that-moves.md)).
- **2026-12-31** — Stones on three levels, worn by one voxel in places ([decision](decisions/2026-12-31-stones-and-darker-rooms.md)).
- **2026-12-31** — The stones swell gently, neighbours alike in height and colour, less wear ([decision](decisions/2026-12-31-stones-and-darker-rooms.md)).
