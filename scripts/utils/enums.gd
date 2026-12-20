class_name Enums
## Central enum definitions for the entire game.
## Usage: Enums.ItemType.ACTIVE_TOOL, Enums.Rarity.COMMON, etc.

# === ITEMS ===

enum ItemType {
	ACTIVE_TOOL,    ## Weapons/tools that can be modified by gems
	PASSIVE_GEAR,   ## Armor/accessories providing passive effects
	MODIFIER,       ## Gems that enhance adjacent active tools
	CONSUMABLE,     ## Single-use items (potions, scrolls)
	MATERIAL,       ## Crafting materials
	BLUEPRINT,      ## Unlocks a crafting recipe when used; id must match the recipe's unlock_flag
}

enum Rarity {
	COMMON    = 0,  ## Green - T1
	UNCOMMON  = 1,  ## Blue - T2
	RARE      = 2,  ## Purple - T3
	ELITE     = 3,  ## Orange - T4
	SUPERIOR  = 4,  ## Amber - T5
	EPIC      = 5,  ## Crimson - T6
	LEGENDARY = 6,  ## Dark red - T7
	ASCENDED  = 7,  ## Deep purple - T8
	UNIQUE    = 8,  ## Gold - T9
}

enum EquipmentCategory {
	## Active (modifiable)
	SWORD,
	MACE,
	BOW,
	STAFF,
	DAGGER,
	SHIELD,
	AXE,
	## Passive (unmodifiable)
	HELMET,
	CHESTPLATE,
	GLOVES,
	LEGS,
	BOOTS,
	NECKLACE,
	RING,
}

enum WeaponType {
	MELEE,   ## Sword, Mace, Dagger, Axe, Shield
	RANGED,  ## Bow
	MAGIC,   ## Staff
}

# === STATS ===

enum Stat {
	MAX_HP,
	MAX_MP,
	SPEED,
	LUCK,
	PHYSICAL_ATTACK,
	PHYSICAL_DEFENSE,
	MAGICAL_ATTACK,
	MAGICAL_DEFENSE,
	CRITICAL_RATE,
	CRITICAL_DAMAGE,
	PHYSICAL_SCALING,
	MAGICAL_SCALING,
}

enum ModifierType {
	FLAT,           ## Added directly to stat
	PERCENT,        ## Multiplied after flat bonuses
}

# === ELEMENTS & DAMAGE ===

enum DamageType {
	PHYSICAL,
	MAGICAL,
}

enum Element {
	FIRE,
	WATER,
	AIR,
	EARTH,
	PLANT,
	LIGHT,
	DARK,
}

# === COMBAT ===

enum CombatAction {
	ATTACK,
	DEFEND,
	SKILL,
	ITEM,
	FLEE,
}

enum TargetType {
	SELF,
	SINGLE_ALLY,
	SINGLE_ENEMY,
	ALL_ALLIES,
	ALL_ENEMIES,
	ALL,
}

enum PopupType {
	DAMAGE,
	HEAL,
	CRIT,
	BLOCKED,
}

enum CombatState {
	INIT,
	TURN_START,
	ACTION_SELECT,
	ACTION_EXECUTE,
	TURN_END,
	VICTORY,
	DEFEAT,
}

# === STATUS EFFECTS ===

enum StatusEffectType {
	BURN,      ## Fire damage over time
	POISONED,  ## Poison damage over time
	CHILLED,   ## Ice: reduce speed
	SHOCKED,   ## Thunder: chance to skip turn
}

enum StatusCategory {
	DAMAGE_OVER_TIME,
	VULNERABILITY,
	STAT_MODIFICATION,
	ACTION_RESTRICTION,
	PROTECTION,
	IMMUNITY,
}

enum StatusInteraction {
	CANCEL,         ## One removes the other (freeze + burn)
	AMPLIFY,        ## One boosts damage (oil + fire)
	TRANSFORM,      ## Both become something new
	TRIGGER,        ## Immediate effect triggered
	IMMUNITY,       ## One prevents the other
}

# === SKILLS ===

enum SkillUsage {
	COMBAT,
	MENU,
	BOTH,
}

enum SkillVFX {
	NONE,          ## No visual effect
	SLASH,         ## White arc slash trail
	POWER_SLASH,   ## Large orange slash with sparks
	STAB,          ## Quick thrust trail
	BASH,          ## Ground impact with dust
	FIRE,          ## Fire burst / fireball impact
	ICE,           ## Ice crystal shatter
	LIGHTNING,     ## Electric sparks
	DARK,          ## Purple/black wisp swirl
	HEAL,          ## Green/white rising sparkles
	POISON,        ## Green bubbles
	BUFF,          ## Golden rising particles
	EXPLOSION,     ## Large radial burst
}

# === WORLD ===

enum InteractableType {
	CHEST,
	NPC,
	DOOR,
	ENEMY_ENCOUNTER,
	SHOP,
}

# === SHOP ===

enum ShopType {
	GENERAL_GOODS,
	EQUIPMENT,
	BLUEPRINTS,
	GRID_UPGRADES,
	SPECIAL,
}

enum PricingType {
	FIXED,
	TIER_BASED,
	DYNAMIC,
	NEGOTIABLE,
}


# === NPC ===

enum NpcRole {
	GENERIC,
	SHOPKEEPER,
	QUEST_GIVER,
	CRAFTSMAN,
	PARTY_MANAGER,
}

# === TERRAIN ===

enum Block {
	GRASS,
	DIRT,
	STONE,
	WATER,
	PATH,
	SAND,
	DARK_GRASS,
	SNOW,
}

# === PASSIVE TREE ===

enum PrerequisiteMode {
	ALL,   ## All prerequisites required (default)
	ANY,   ## Any one prerequisite suffices
}

# === DUNGEON ===

enum DungeonType {
	HOUSE,   ## Interior rooms, furniture, domestic atmosphere
	CAVE,    ## Stone walls, underground water, torch light
	FOREST,  ## Trees, roots, clearings, overgrown ruins
	RUINS,   ## Crumbling stone, collapsed arches, exposed sky
	MINE,    ## Wooden supports, ore veins, cart tracks
	SEWER,   ## Brick channels, grates, murky water
}

enum RoomType {
	ENTRANCE,   ## Starting point — always safe
	EXIT,       ## Returns party to hub
	COMBAT,     ## Enemy encounter — respawns on dungeon re-entry
	BOSS,       ## Unique fight — permanently cleared once defeated
	EVENT,      ## Scripted events: clues, interactables, loot, NPC
	JUNCTION,   ## Path split with no content — purely structural
	SHOP,       ## In-dungeon merchant or supply cache (legacy)
	REST,       ## Restore heal_percent of max HP — one use per visit
	CURE,       ## Remove all status effects — one use per visit
	SHRINE,     ## Pray for a random dungeon-run buff (70%) or curse (30%)
	VAULT,      ## Locked chest room — requires vault_key_flag to be set
	ITEM_DEAL,  ## Trade gold / an item / a permanent stat for powerful loot
	CHALLENGE,  ## Optional fight — skip or accept for better rewards
	CACHE,      ## Multiple unlocked chests — pure loot room
	PASSAGE,    ## Teleports party to passage_target_room_id
	NPC,        ## Dungeon-exclusive service NPCs
}

## Cost types for ITEM_DEAL rooms.
enum DealCostType {
	GOLD,       ## Pay with gold
	ITEM_TYPE,  ## Sacrifice an item of a given ItemType from the stash
	STAT,       ## Permanently reduce a chosen character's stat
}

## Per-entry placement rule for procedural dungeon generation manifests.
enum GenerationMode {
	ALWAYS,  ## Always placed (best-effort — skipped only if no slot fits)
	NEVER,   ## Never placed — disables an entry without deleting it
	RANDOM,  ## Placed if a roll against `chance` succeeds
}

enum DungeonEventType {
	NONE,              ## Room is empty — no event fires
	CLUE,              ## Clue auto-collected on room entry
	TRAP,              ## Damage or debuff applied on entry
	LOOT,              ## Supply cache or chest found
	AMBUSH,            ## Enemies hidden — combat starts immediately
	ENCOUNTER,         ## Standard combat — enemies visible before starting
	UNIQUE_ENCOUNTER,  ## Boss/story fight — does not respawn
	NPC_DIALOGUE,      ## Character present, triggers dialogue on entry
	REST_POINT,        ## Safe spot to heal or take a short rest
	INSPECTION,        ## Description panel explaining what the party observes
	ADD_ITEM,          ## Give specific item(s) directly to the party stash
	UNLOCK_RECIPE,     ## Party finds a recipe book — sets a crafting unlock flag
	CHOICE,            ## Branching decision: 2-3 options each with DungeonAction outcomes
	BLESSING,          ## Shrine or font that sets a beneficial story flag
	HIDDEN_PASSAGE,    ## Party discovers a concealed path — sets a flag to reveal it
}

enum InteractionType {
	EXAMINE,    ## Look at / read
	TAKE,       ## Pick up an item
	MOVE,       ## Push or reposition (e.g. a painting hiding a passage)
	USE_ITEM,   ## Requires an item in inventory to interact
	FORCE,      ## Break open / force through
	PICK_LOCK,  ## Requires lockpick skill or item
}

enum DungeonActionType {
	SET_STORY_FLAG,   ## Set a key in GameManager.story_flags
	GIVE_CLUE,        ## Add a clue to the player's notebook
	UNLOCK_PATH,      ## Make a locked hallway passable
	SPAWN_ENCOUNTER,  ## Start a combat encounter
	START_DIALOGUE,   ## Push the dialogue scene with an NPC
	GIVE_ITEM,        ## Add an item to the party inventory
	GIVE_GOLD,        ## Add gold to GameManager
	SHOW_INSPECTION,  ## Display a text panel (no persistent effect)
}

enum ConditionType {
	STORY_FLAG,   ## GameManager.story_flags[key] matches value
	HAS_CLUE,     ## A specific clue ID has been collected
	ROOM_VISITED, ## A specific room has been visited N or more times
	NEGATION,     ## Inverts any of the above conditions
}


# === DISPLAY NAME HELPERS ===

static func get_item_type_name(itype: ItemType) -> String:
	match itype:
		ItemType.ACTIVE_TOOL: return "Active Tool"
		ItemType.PASSIVE_GEAR: return "Passive Gear"
		ItemType.MODIFIER: return "Modifier"
		ItemType.CONSUMABLE: return "Consumable"
		ItemType.MATERIAL: return "Material"
		ItemType.BLUEPRINT: return "Blueprint"
	return ""


static func get_item_type_short_name(itype: ItemType) -> String:
	match itype:
		ItemType.ACTIVE_TOOL: return "Tool"
		ItemType.PASSIVE_GEAR: return "Gear"
		ItemType.MODIFIER: return "Gem"
		ItemType.CONSUMABLE: return "Consumable"
		ItemType.MATERIAL: return "Material"
		ItemType.BLUEPRINT: return "Blueprint"
	return ""


static func get_equipment_category_name(category: EquipmentCategory) -> String:
	match category:
		EquipmentCategory.SWORD: return "Sword"
		EquipmentCategory.MACE: return "Mace"
		EquipmentCategory.BOW: return "Bow"
		EquipmentCategory.STAFF: return "Staff"
		EquipmentCategory.DAGGER: return "Dagger"
		EquipmentCategory.SHIELD: return "Shield"
		EquipmentCategory.AXE: return "Axe"
		EquipmentCategory.HELMET: return "Helmet"
		EquipmentCategory.CHESTPLATE: return "Chestplate"
		EquipmentCategory.GLOVES: return "Gloves"
		EquipmentCategory.LEGS: return "Legs"
		EquipmentCategory.BOOTS: return "Boots"
		EquipmentCategory.NECKLACE: return "Necklace"
		EquipmentCategory.RING: return "Ring"
	return "Unknown"


static func get_damage_type_name(dtype: DamageType) -> String:
	match dtype:
		DamageType.PHYSICAL: return "Physical"
		DamageType.MAGICAL: return "Magical"
	return "Unknown"


static func get_stat_name(stat: Stat) -> String:
	match stat:
		Stat.MAX_HP: return "Max HP"
		Stat.MAX_MP: return "Max MP"
		Stat.PHYSICAL_ATTACK: return "Phys Atk"
		Stat.PHYSICAL_DEFENSE: return "Phys Def"
		Stat.MAGICAL_ATTACK: return "Mag Atk"
		Stat.MAGICAL_DEFENSE: return "Magical Def"
		Stat.SPEED: return "Speed"
		Stat.LUCK: return "Luck"
		Stat.CRITICAL_RATE: return "Crit Rate"
		Stat.CRITICAL_DAMAGE: return "Crit Dmg"
		Stat.PHYSICAL_SCALING: return "Phys Scaling"
		Stat.MAGICAL_SCALING: return "Mag Scaling"
	return "Unknown"


static func get_status_effect_name(effect_type: StatusEffectType) -> String:
	match effect_type:
		StatusEffectType.BURN: return "Burn"
		StatusEffectType.POISONED: return "Poisoned"
		StatusEffectType.CHILLED: return "Chilled"
		StatusEffectType.SHOCKED: return "Shocked"
	return "Unknown"


static func get_weapon_type_name(wtype: WeaponType) -> String:
	match wtype:
		WeaponType.MELEE: return "Melee Weapons"
		WeaponType.RANGED: return "Ranged Weapons"
		WeaponType.MAGIC: return "Magic Weapons"
	return "Unknown"


static func get_element_name(element: Element) -> String:
	match element:
		Element.FIRE: return "Fire"
		Element.WATER: return "Water"
		Element.AIR: return "Air"
		Element.EARTH: return "Earth"
		Element.PLANT: return "Plant"
		Element.LIGHT: return "Light"
		Element.DARK: return "Dark"
	return "Unknown"


static func get_target_type_name(target: TargetType) -> String:
	match target:
		TargetType.SELF: return "Self"
		TargetType.SINGLE_ALLY: return "Single Ally"
		TargetType.SINGLE_ENEMY: return "Single Enemy"
		TargetType.ALL_ALLIES: return "All Allies"
		TargetType.ALL_ENEMIES: return "All Enemies"
		TargetType.ALL: return "Everyone"
	return "Unknown"


static func get_skill_usage_name(skill_usage: SkillUsage) -> String:
	match skill_usage:
		SkillUsage.COMBAT: return "Combat"
		SkillUsage.MENU: return "Overworld"
		SkillUsage.BOTH: return "Combat & Overworld"
	return "Unknown"
