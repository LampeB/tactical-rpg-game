# NPC & Dialogue System

> Migrated from Notion on 2026-12-19. Earlier history is in the Notion page and in Git.

## Overview

NPCs are data-driven entities. Each NPC has a role and a dialogue tree with
condition-based branching. Dialogue can trigger actions like opening shops or
crafting stations.

**Hub usage today:** the hub does not spawn NPC entities. Its stations (used
with E) stand in for them: the market stall and the forge push the shop /
crafting scenes, the herb stall (doctor) restores HP/MP in place, the tailor
stall (weaver) pushes the dialogue scene. The dialogue system also serves future hub NPCs (tavern keeper, quest
giver, hunter), post-battle interjections and story handoffs.

**Dungeon usage:** `DungeonScene` (`dungeon_scene.gd`) has its own inline
dialogue overlay with iMessage-style chat bubbles. NPC_DIALOGUE room events
reference NpcData by id; the same `NpcData`/`DialogueConversation` resources
are used, but rendered by the dungeon overlay, not by `dialogue_ui.gd`.
Per-NPC dialogue history is kept for the session (earlier lines shown dimmed
with a separator on revisit).

**Key files:**

- `scripts/resources/npc_data.gd` — NPC definition
- `scripts/resources/dialogue_conversation.gd` — conversation branch
- `scripts/resources/dialogue_choice.gd` — player choice
- `scripts/resources/dialogue_line.gd` — dialogue line (speaker + text)
- `scripts/autoload/npc_database.gd` — NPC registry
- `scenes/dialogue/dialogue_ui.gd` — dialogue UI

## NpcData

```gdscript
@export var id: String
@export var display_name: String
@export var sprite: Texture2D             # 2D portrait / hub sprite
@export var portrait: Texture2D           # Dialogue portrait
@export var role: NpcRole                 # GENERIC, SHOPKEEPER, QUEST_GIVER, CRAFTSMAN, PARTY_MANAGER
@export var shop_id: String               # When role=SHOPKEEPER
@export var crafting_station_id: String   # When role=CRAFTSMAN
@export var conversations: Array[DialogueConversation]
```

| Role | Enum | Behavior |
| --- | --- | --- |
| Generic | GENERIC (0) | Dialogue only |
| Shopkeeper | SHOPKEEPER (1) | Opens a shop via `shop_id` |
| Quest giver | QUEST_GIVER (2) | Quest dialogue actions (`accept_quest:`, `complete_quest:`), quest markers above the NPC |
| Craftsman | CRAFTSMAN (3) | Opens crafting via `crafting_station_id` |
| Party manager | PARTY_MANAGER (4) | Opens the party management UI via the `open_party_management` action |

All NPCs live in `data/npcs/*.tres` and are indexed by `NpcDatabase`
(tavern keeper `tavern_keeper.tres`, Hunter Kael `hunter.tres`, …).

## Dialogue tree structure

### DialogueLine

```gdscript
@export var speaker_npc_id: String  # "player" or an NPC id
@export var text: String            # Spoken text
```

The dialogue screen shows every line under the name of the NPC.

### DialogueConversation

```gdscript
@export var id: String                    # Unique within the NPC
@export var condition_flag: String        # Story flag to check
@export var condition_value: Variant      # Compared via str() — bool true and string "true" both match
@export var lines: Array[DialogueLine]    # Lines in this conversation
@export var choices: Array[DialogueChoice]
@export var auto_next_id: String          # Jump to next if no choices
```

### DialogueChoice

```gdscript
@export var text: String                  # Player option text
@export var next_conversation_id: String  # Where to go after
@export var action: String                # Special action trigger
@export var set_flag: String              # Flag to set on selection
@export var set_flag_value: Variant       # Value to assign
```

## Conversation resolution

1. DialogueUI receives `{npc_id}` via `receive_data()`
2. Iterates through the NPC's conversations in order
3. The **first** conversation whose `condition_flag` matches the current game state is shown
4. Empty `condition_flag` = always matches (default fallback)
5. Lines are displayed with a typewriter effect (60 letters per second)
6. After all lines, choices appear (or auto-jump via `auto_next_id`)
7. A selection sets flags, then moves to the next conversation or exits

## Dialogue actions

| Action | Effect |
| --- | --- |
| `open_shop:shop_id` | `replace_scene` to ShopUI with `{shop_id}` |
| `open_crafting:station_id` | `replace_scene` to CraftingUI with `{station_id}` |
| `give_item:item_id` | Puts the item in the stash, and tells when it is full; in a dungeon, in a backpack or on the ground |
| `unlock_backpack_tier` | List of heroes and what their next pack costs |
| `accept_quest:quest_id` | `QuestManager.accept_quest(quest_id)` |
| `complete_quest:quest_id` | `QuestManager.complete_quest(quest_id)` — awards rewards |
| `heal_party` | Restores all party members to full HP |
| `resurrect_party` | Resurrects fallen party members (1 gold each) |
| `open_party_management` | `replace_scene` to PartyManagementUI — swap squad/reserve members |
| `respawn_enemies` | Clears all `defeated_enemy_*` flags from `GameManager.story_flags` |

`replace_scene` is used (not `push_scene`) to avoid a double fade when going from dialogue to shop/crafting.

## The dialogue screen

`dialogue_ui.gd` shows the camp (`CampStage`). When the one who speaks has a stall
(`CampStage.has_counter(npc_id)`), they stand behind it.

- A long line gets smaller letters rather than being cut. Words come letter by letter; a click, Enter, Space or the Interact key ends the line, then
  goes to the next one.
- The answers come with the last line, in a `BrushList`. Esc leaves.
- Nothing is chosen in the first 0.2 s of a list, nor while the screen goes away: a
  double press answers once.
- Raising the fallen (1 gold each) and the Weaver's packs are lists of heroes with their price, not
  windows: what cannot be paid is dim.
- An item that is given shows a toast, also when the stash is full.

## NPC editor

In-game dev tool at `scenes/npc_editor/npc_editor.tscn`: create/edit NPC data,
edit dialogue trees visually, set roles, shop IDs and crafting station IDs,
hot-reload via `NpcDatabase.reload()`. Hidden from the alpha build.

## EventBus signals

- `dialogue_started(npc_id)` — emitted on dialogue open
- `dialogue_ended(npc_id)` — emitted on dialogue close

## Quest system integration

When NPCs are spawned in a hub variant, quest icons will render above them
(planned `npc_marker_2d.tscn`):

- **Yellow `!`** — the NPC has an available quest
- **Yellow `?`** — a quest is ready to turn in at this NPC
- **Grey `?`** — the NPC has an active quest in progress

Icons update live via `quest_accepted`, `quest_completed`, `quest_progressed`
and `quest_available`. Quest dialogue uses `condition_flag` on conversations
(e.g. `quest_X_accepted`, `quest_X_obj_0`, `quest_X_completed`); order matters,
most specific conditions first.

## Dungeon NPC rooms

In the 3D dungeon world, NPC rooms are handled by `dungeon_world.gd`; the
dialogue UI is only pushed for non-shopkeeper roles. Routing after the player
selects an NPC from the room panel:

| Role | Action |
| --- | --- |
| SHOPKEEPER | `push_scene("shop_ui.tscn", {shop_id: npc_data.shop_id})` |
| CRAFTSMAN | `push_scene("crafting_ui.tscn", {station_id: "blacksmith"})` |
| GENERIC / QUEST_GIVER / PARTY_MANAGER | `push_scene("dialogue_ui.tscn", {npc_id, dialogue_tree: npc_data.conversations[0]})` |

NPC ids for dungeon rooms are set on `RoomData.npc_ids`.
`NpcDatabase.get_npc(id)` retrieves the `NpcData`.

**Dungeon-exclusive NPC:** `data/npcs/dungeon_merchant.tres` — "Renn the
Wandering Merchant", `role=SHOPKEEPER`, `shop_id="travelling_merchant"`.

## Related pages

- [Shop System](shop-system.md) — shopkeeper NPCs open shops
- [Crafting System](crafting-system.md) — craftsman NPCs open crafting stations
- [Hub & Missions](hub-and-missions.md) — hub stations that bypass the dialogue scene
- [Scene Management & UI](scene-management-and-ui.md) — the `replace_scene` pattern
- [Backpack Tier System](backpack-tier-system.md) — Weaver upgrades

## Changelog

- **2026-12-23** — Dialogues at the camp; hero lists instead of windows for raising and packs.
