# Constants & Enums Reference

> Migrated from Notion on 2026-12-19. Earlier history is in the Notion page and in Git.
> Where this page and `constants.gd` / `enums.gd` / `event_bus.gd` disagree, the code wins: fix this page.

**Key files:**

- `scripts/utils/constants.gd` — `class_name Constants` (not a node)
- `scripts/utils/enums.gd` — `class_name Enums`
- `scripts/autoload/event_bus.gd` — signal definitions

## Enums

- **ItemType**: `ACTIVE_TOOL`, `PASSIVE_GEAR`, `MODIFIER`, `CONSUMABLE`, `MATERIAL`, `BLUEPRINT`
- **EquipmentCategory**: weapons `SWORD`, `MACE`, `BOW`, `STAFF`, `DAGGER`, `AXE`, `SHIELD`;
  armor `HELMET`, `CHESTPLATE`, `GLOVES`, `LEGS`, `BOOTS`, `RING`, `NECKLACE`
- **Rarity** (9 tiers since 2026-05-24, explicit ints): `COMMON` (0), `UNCOMMON` (1), `RARE` (2),
  `ELITE` (3), `SUPERIOR` (4), `EPIC` (5), `LEGENDARY` (6), `ASCENDED` (7), `UNIQUE` (8).
  See [Items & Equipment](items-and-equipment.md).
- **Stat**: `MAX_HP`, `MAX_MP`, `SPEED`, `LUCK`, `PHYSICAL_ATTACK`, `PHYSICAL_DEFENSE`,
  `MAGICAL_ATTACK`, `MAGICAL_DEFENSE`, `CRIT_RATE`, `CRIT_DAMAGE`
- **ModifierType**: `FLAT`, `PERCENT`
- **CombatAction**: `ATTACK`, `DEFEND`, `SKILL`, `ITEM`, `FLEE`
- **TargetType**: `SELF`, `SINGLE_ALLY`, `SINGLE_ENEMY`, `ALL_ALLIES`, `ALL_ENEMIES`, `ALL`
- **SkillUsage**: `COMBAT`, `MENU`, `BOTH`
- **DamageType**: `PHYSICAL`, `MAGICAL`, `TRUE`
- **StatusEffectType** (gem): `BURN`, `POISONED`, `CHILLED`, `SHOCKED`
- **StatusCategory**: `DAMAGE_OVER_TIME`, `VULNERABILITY`, `STAT_MOD`, `STUN`, `HEAL_OVER_TIME`
- **ShopType**: `GENERAL_GOODS`, `WEAPONS`, `ARMOR`, `BLUEPRINTS`, `GRID_UPGRADES`, `SPECIAL`
- **PricingType**: `FIXED`, `SCALABLE`
- **NpcRole**: `GENERIC` (0), `SHOPKEEPER` (1), `QUEST_GIVER` (2), `CRAFTSMAN` (3), `PARTY_MANAGER` (4)
- **RoomType**: `ENTRANCE`, `EXIT`, `COMBAT`, `BOSS`, `EVENT`, `JUNCTION`, `SHOP`, `REST`

### DungeonEventType

Event types for EVENT rooms in dungeons. Only the relevant payload fields on
`DungeonEventData` need to be set.

| Value | Description |
| --- | --- |
| `NONE` | Room is empty — no event fires |
| `CLUE` | Clue auto-collected on entry |
| `TRAP` | Damage applied to the party on entry |
| `LOOT` | Chest — rolls from `loot_table: LootTable`, adds items to the stash |
| `AMBUSH` | Hidden enemies — combat starts immediately |
| `ENCOUNTER` | Standard combat |
| `UNIQUE_ENCOUNTER` | Boss/story fight — does not respawn |
| `NPC_DIALOGUE` | Character present, triggers dialogue |
| `REST_POINT` | Safe spot to heal |
| `INSPECTION` | Description panel |
| `ADD_ITEM` | Give specific item(s) to the stash (`add_item_id`, `add_item_quantity`) |
| `UNLOCK_RECIPE` | Sets a crafting unlock flag (`unlock_recipe_flag`, `unlock_recipe_name`) |
| `CHOICE` | Branching decision panel with 2–3 options (`choice_prompt`, `choice_options: Array[DungeonChoiceOption]`) |
| `BLESSING` | Sets a beneficial story flag (`blessing_flag`, `blessing_text`) |
| `HIDDEN_PASSAGE` | Reveals a secret path via flag (`passage_flag`, `passage_text`) |

### DungeonActionType

Actions executed by interactables or choice outcomes (`DungeonAction` resource):
`SET_STORY_FLAG`, `GIVE_CLUE`, `UNLOCK_PATH`, `SPAWN_ENCOUNTER`,
`START_DIALOGUE`, `GIVE_ITEM`, `GIVE_GOLD`, `SHOW_INSPECTION`.

**DungeonChoiceOption** (`scripts/resources/dungeon/dungeon_choice_option.gd`):
small resource used by `CHOICE` events, fields `label: String`, `actions: Array[DungeonAction]`.

## Constants

### Grid

| Constant | Value |
| --- | --- |
| CELL_SIZE | 48 px |
| GRID_MAX_WIDTH | 12 |
| GRID_MAX_HEIGHT | 12 |

### Combat

| Constant | Value |
| --- | --- |
| BASE_CRIT_RATE | 5% |
| BASE_CRIT_DMG | 150% |
| MAX_CRIT | 95% |
| DEFEND_REDUCTION | 50% |
| TURN_TIME_BASE | 100.0 |
| ENEMY_SKILL_CHANCE | 60% |

### Economy

| Constant | Value |
| --- | --- |
| STARTING_GOLD | 100 |
| TIER_BASE_POWER | `[5, 8, 13, 21, 28, 35, 42, 50, 60]` |
| TIER_PRICE_MULTIPLIER | `[1.0, 2.5, 6.0, 15.0, 25.0, 40.0, 65.0, 100.0, 150.0]` |

### Party

| Constant | Value |
| --- | --- |
| MAX_SQUAD | 4 |
| MAX_ROSTER | 12 |
| MAX_STASH | 100 |

The old World constants (PLAYER_SPEED, PLAYER_SPRINT_MULTIPLIER,
INTERACTION_RANGE) were retired with the overworld; if `constants.gd` still
defines them, they are dead code (alpha Phase 1).

### Font sizes

`FONT_SIZE_TINY` (12), `FONT_SIZE_SMALL` (16), `FONT_SIZE_MEDIUM` (20),
`FONT_SIZE_LARGE` (28), `FONT_SIZE_TITLE` (36), `FONT_SIZE_MENU_TITLE` (56)

### UI colors

`COLOR_ARMOR` (bronze) and `COLOR_SPIRIT` (purple) for block display, plus the
other `COLOR_*` constants. Element icons: `ELEMENT_ICONS` and
`ELEMENT_ICONS_FADED` (preloaded textures for the inventory element bar).

### Rarity colors

Two palettes: standard (`RARITY_COLORS`) and colorblind-safe Okabe-Ito
(`RARITY_COLORS_COLORBLIND`), selected by the static var
`Constants.colorblind_palette` (toggled by DisplayManager, persisted in the
display settings). Always use `Constants.get_rarity_color(rarity)` instead of
reading the dictionaries. The per-tier colors are listed in
[Items & Equipment](items-and-equipment.md#rarity-tiers).

`DisplayManager.debug_mode: bool` (persisted in `display_settings.json`)
controls the visibility of editor menus in the main menu.

## EventBus signals

- **Inventory**: `item_placed(char_id, item, grid_pos)`, `item_removed(char_id, item, grid_pos)`,
  `item_rotated(char_id, item)`, `inventory_changed(char_id)`, `stash_changed()`
- **Combat**: `combat_started(encounter)`, `combat_ended(victory, defeated_ids)` (the mission board listens to mark missions complete)
- **Passives**: `passive_unlocked(char_id, node_id)`
- **Economy**: `gold_changed(new_amount)`
- **UI**: `show_message(message)`, `loot_screen_closed()`
- **Save/Load**: `game_saved()`, `game_loaded()`
- **Dialogue**: `dialogue_started(npc_id)`, `dialogue_ended(npc_id)`
- **Backpack**: `inventory_expanded()`, `backpack_expanded(char_id, unlocked_cells)`, `backpack_tier_unlocked(char_id, new_tier)`
- **Quests**: `quest_accepted(quest_id)`, `quest_phase_advanced(quest_id, new_phase_idx)`,
  `quest_progressed(quest_id, objective_index, current, target)`, `quest_completed(quest_id)`,
  `quest_available(quest_id)`, `quest_item_collected(item_id)`
- **Dungeon**: `dungeon_entered(dungeon_id)`, `dungeon_exited(dungeon_id)`, `dungeon_completed(dungeon_id)`,
  `room_entered(dungeon_id, room_id)`, `clue_collected(clue_id)`, `story_flag_set(flag_key, flag_value)`
- **Database**: `item_database_reloaded()`

## Related pages

- [Combat System](combat-system.md) — combat constants
- [Items & Equipment](items-and-equipment.md) — rarity, item type enums
- [Inventory & Grid System](inventory-and-grid-system.md) — grid constants
- [Scene Management & UI](scene-management-and-ui.md) — font sizes and colors
