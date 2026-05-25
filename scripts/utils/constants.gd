class_name Constants
## Central constants and magic numbers for the game.

# === GRID ===
const GRID_CELL_SIZE := 25          ## Pixel size of one inventory cell
const GRID_MAX_WIDTH := 12          ## Maximum grid width
const GRID_MAX_HEIGHT := 12         ## Maximum grid height

# === BACKPACK TIERS ===
const BACKPACK_TIER_COUNT := 6
const SPATIAL_RUNE_ITEM_ID := "spatial_rune"

# === COMBAT ===
const BASE_CRITICAL_RATE := 0.05    ## 5% base crit chance
const BASE_CRITICAL_DAMAGE := 1.5   ## 150% crit damage multiplier
const MAX_CRITICAL_RATE := 0.95     ## 95% cap (always 5% chance to not crit)
const LUCK_CRIT_SCALING := 0.001   ## Each luck point = +0.1% crit rate
const DEFEND_DAMAGE_REDUCTION := 0.5 ## 50% damage reduction when defending
const TURN_TIME_BASE := 100.0       ## ATB turn time divisor (time_increment = BASE / speed)
const ENEMY_SKILL_CHANCE := 0.6     ## 60% chance for enemy AI to use a skill vs basic attack

# === TIER SCALING ===
const TIER_BASE_POWER := [5, 8, 13, 21, 28, 35, 42, 50, 60]
const TIER_PRICE_MULTIPLIER := [1.0, 2.5, 6.0, 15.0, 25.0, 40.0, 65.0, 100.0, 150.0]

# === ECONOMY ===
const STARTING_GOLD := 100

# === PASSIVE SKILL TREE ===
const PASSIVE_BASE_COST := 50        ## Gold cost of the first passive node
const PASSIVE_COST_PER_UNLOCK := 10  ## Additional gold per already-unlocked node


## Returns the gold cost of the Nth passive unlock (0-indexed).
static func get_passive_cost(unlocked_count: int) -> int:
	return PASSIVE_BASE_COST + PASSIVE_COST_PER_UNLOCK * unlocked_count

# === PARTY ===
const MAX_SQUAD_SIZE := 4           ## Active party members in combat
const MAX_ROSTER_SIZE := 12         ## Total characters in roster
const MAX_STASH_SLOTS := 100        ## Items in shared stash

# === WORLD (3D) ===
const PIXEL_TO_WORLD := 32.0        ## 32 pixels = 1 world unit (for legacy position conversion)
const PLAYER_SPEED := 2.0           ## World units per second
const PLAYER_SPRINT_MULTIPLIER := 5.0  ## Speed multiplier when holding sprint
const PLAYER_GRAVITY := 72.0        ## Fall acceleration (world units/s²)
const UNITS_PER_STEP := 0.5         ## Distance per step for encounter checks
const INTERACTION_RANGE := 1.5      ## World units
const ENEMY_MOVE_SPEED := 1.5       ## World units per second
const ENEMY_PATROL_DISTANCE := 3.0  ## World units
const ENEMY_DETECTION_RADIUS := 1.5 ## World units (sphere)
const SAFE_DISTANCE := 2.5          ## Min distance from enemy after battle
const PUSH_DISTANCE := 3.0          ## How far to push player from enemy
const ENEMY_SAFE_ZONE_MARGIN := 1.0  ## Extra buffer around safe zones (world units)
## Rect2 zones enemies cannot enter (x, z, width, depth). Checked as 2D (x,z).
const ENEMY_SAFE_ZONES := [
	Rect2(2, 2, 19, 17),   # Town area (x:3-20, z:3-18) with 1-unit margin
]

# === 3D CAMERA ===
const CAMERA_ORBIT_SPEED := 0.3			## Degrees per pixel of mouse movement
const CAMERA_ZOOM_SPEED := 2.0			## Units per scroll tick
const CAMERA_MIN_DISTANCE := 8.0
const CAMERA_MAX_DISTANCE := 40.0
const CAMERA_DEFAULT_DISTANCE := 20.0
const CAMERA_DEFAULT_PITCH := -45.0		## Degrees (isometric-ish default)
const CAMERA_DEFAULT_YAW := 0.0
const CAMERA_SMOOTH_WEIGHT := 10.0
const CAMERA_PITCH_MIN := -80.0			## Prevent flipping under ground
const CAMERA_PITCH_MAX := -15.0			## Prevent camera from going through terrain

# === 3D CHARACTER COLORS ===
const CHARACTER_CLASS_COLORS := {
	"Warrior": Color(0.2, 0.4, 0.8),		# Blue steel
	"Mage": Color(0.6, 0.2, 0.8),			# Purple
	"Rogue": Color(0.2, 0.6, 0.3),			# Green
}
const CHARACTER_DEFAULT_COLOR := Color(0.5, 0.5, 0.5)

# === COLORS (for rarity display — matches inventory color palette) ===
const RARITY_COLORS := {
	Enums.Rarity.COMMON:    Color(0.38, 0.65, 0.45),   # Green
	Enums.Rarity.UNCOMMON:  Color(0.35, 0.60, 0.75),   # Steel blue
	Enums.Rarity.RARE:      Color(0.45, 0.30, 0.60),   # Purple
	Enums.Rarity.ELITE:     Color(0.90, 0.55, 0.25),   # Orange
	Enums.Rarity.SUPERIOR:  Color(0.88, 0.42, 0.12),   # Deep amber
	Enums.Rarity.EPIC:      Color(0.82, 0.18, 0.22),   # Crimson
	Enums.Rarity.LEGENDARY: Color(0.70, 0.15, 0.15),   # Dark red
	Enums.Rarity.ASCENDED:  Color(0.55, 0.10, 0.65),   # Deep purple
	Enums.Rarity.UNIQUE:    Color(0.70, 0.70, 0.30),   # Gold/olive
}

## Colorblind-safe palette (Okabe-Ito inspired, distinguishable for all CVD types).
const RARITY_COLORS_COLORBLIND := {
	Enums.Rarity.COMMON:    Color(0.38, 0.65, 0.45),   # Green
	Enums.Rarity.UNCOMMON:  Color(0.0, 0.45, 0.70),    # Blue
	Enums.Rarity.RARE:      Color(0.45, 0.30, 0.60),   # Purple
	Enums.Rarity.ELITE:     Color(0.90, 0.55, 0.25),   # Orange
	Enums.Rarity.SUPERIOR:  Color(0.85, 0.35, 0.05),   # Dark orange
	Enums.Rarity.EPIC:      Color(0.80, 0.10, 0.10),   # Bright red
	Enums.Rarity.LEGENDARY: Color(0.80, 0.15, 0.55),   # Reddish purple
	Enums.Rarity.ASCENDED:  Color(0.60, 0.05, 0.70),   # Deep magenta
	Enums.Rarity.UNIQUE:    Color(0.95, 0.90, 0.25),   # Yellow
}

## Inventory slot colors — 4 states per rarity: bg_normal, border_normal, bg_unselected, border_unselected
const RARITY_SLOT_COLORS := {
	Enums.Rarity.COMMON:    [Color(0.35, 0.55, 0.40), Color(0.45, 0.72, 0.50), Color(0.18, 0.28, 0.20), Color(0.25, 0.40, 0.28)],
	Enums.Rarity.UNCOMMON:  [Color(0.32, 0.55, 0.68), Color(0.42, 0.68, 0.80), Color(0.18, 0.30, 0.38), Color(0.22, 0.35, 0.42)],
	Enums.Rarity.RARE:      [Color(0.40, 0.25, 0.55), Color(0.55, 0.38, 0.70), Color(0.15, 0.12, 0.28), Color(0.28, 0.20, 0.42)],
	Enums.Rarity.ELITE:     [Color(0.85, 0.50, 0.22), Color(0.92, 0.62, 0.35), Color(0.48, 0.30, 0.12), Color(0.55, 0.38, 0.18)],
	Enums.Rarity.SUPERIOR:  [Color(0.80, 0.38, 0.10), Color(0.90, 0.50, 0.18), Color(0.45, 0.22, 0.06), Color(0.55, 0.28, 0.10)],
	Enums.Rarity.EPIC:      [Color(0.70, 0.15, 0.18), Color(0.85, 0.22, 0.25), Color(0.35, 0.10, 0.10), Color(0.48, 0.14, 0.14)],
	Enums.Rarity.LEGENDARY: [Color(0.55, 0.12, 0.12), Color(0.72, 0.20, 0.20), Color(0.22, 0.10, 0.08), Color(0.35, 0.12, 0.10)],
	Enums.Rarity.ASCENDED:  [Color(0.45, 0.08, 0.55), Color(0.60, 0.12, 0.72), Color(0.22, 0.06, 0.28), Color(0.32, 0.08, 0.40)],
	Enums.Rarity.UNIQUE:    [Color(0.60, 0.62, 0.28), Color(0.80, 0.82, 0.35), Color(0.28, 0.32, 0.15), Color(0.40, 0.42, 0.25)],
}

## Inventory backdrop color
const INVENTORY_BACKDROP_COLOR := Color(0.20, 0.15, 0.12)

static var colorblind_palette: bool = false

static func get_rarity_color(rarity: int) -> Color:
	if colorblind_palette:
		return RARITY_COLORS_COLORBLIND.get(rarity, Color.WHITE)
	return RARITY_COLORS.get(rarity, Color.WHITE)

const ELEMENT_COLORS := {
	Enums.Element.FIRE: Color(1.0, 0.3, 0.1),
	Enums.Element.WATER: Color(0.2, 0.5, 1.0),
	Enums.Element.AIR: Color(1.0, 1.0, 1.0),
	Enums.Element.EARTH: Color(0.7, 0.5, 0.2),
	Enums.Element.PLANT: Color(0.2, 0.8, 0.3),
	Enums.Element.LIGHT: Color(1.0, 0.95, 0.5),
	Enums.Element.DARK: Color(0.5, 0.2, 0.7),
}

const ELEMENT_ICONS := {
	Enums.Element.FIRE: preload("res://assets/sprites/ui/icons/elements/fireElement.png"),
	Enums.Element.WATER: preload("res://assets/sprites/ui/icons/elements/waterElement.png"),
	Enums.Element.AIR: preload("res://assets/sprites/ui/icons/elements/airElement.png"),
	Enums.Element.EARTH: preload("res://assets/sprites/ui/icons/elements/earthElement.png"),
	Enums.Element.PLANT: preload("res://assets/sprites/ui/icons/elements/plantElement.png"),
	Enums.Element.LIGHT: preload("res://assets/sprites/ui/icons/elements/lightElement.png"),
	Enums.Element.DARK: preload("res://assets/sprites/ui/icons/elements/darkElement.png"),
}

const ELEMENT_ICONS_FADED := {
	Enums.Element.FIRE: preload("res://assets/sprites/ui/icons/elements/fireElement_faded.png"),
	Enums.Element.WATER: preload("res://assets/sprites/ui/icons/elements/waterElement_faded.png"),
	Enums.Element.AIR: preload("res://assets/sprites/ui/icons/elements/airElement_faded.png"),
	Enums.Element.EARTH: preload("res://assets/sprites/ui/icons/elements/earthElement_faded.png"),
	Enums.Element.PLANT: preload("res://assets/sprites/ui/icons/elements/plantElement_faded.png"),
	Enums.Element.LIGHT: preload("res://assets/sprites/ui/icons/elements/lightElement_faded.png"),
	Enums.Element.DARK: preload("res://assets/sprites/ui/icons/elements/darkElement_faded.png"),
}

const ELEMENT_NAMES := {
	Enums.Element.FIRE: "Fire",
	Enums.Element.WATER: "Water",
	Enums.Element.AIR: "Air",
	Enums.Element.EARTH: "Earth",
	Enums.Element.PLANT: "Plant",
	Enums.Element.LIGHT: "Light",
	Enums.Element.DARK: "Dark",
}

const RARITY_NAMES := {
	Enums.Rarity.COMMON:    "Common",
	Enums.Rarity.UNCOMMON:  "Uncommon",
	Enums.Rarity.RARE:      "Rare",
	Enums.Rarity.ELITE:     "Elite",
	Enums.Rarity.SUPERIOR:  "Superior",
	Enums.Rarity.EPIC:      "Epic",
	Enums.Rarity.LEGENDARY: "Legendary",
	Enums.Rarity.ASCENDED:  "Ascended",
	Enums.Rarity.UNIQUE:    "Unique",
}

# === UI COLORS ===
## Text colors for labels and UI elements
const COLOR_TEXT_PRIMARY := Color(0.8, 0.8, 0.8)      ## Primary text (light grey)
const COLOR_TEXT_SECONDARY := Color(0.7, 0.7, 0.7)    ## Secondary text (grey)
const COLOR_TEXT_HEADER := Color(0.9, 0.9, 1.0)       ## Header text (blue-white)
const COLOR_TEXT_FADED := Color(0.5, 0.5, 0.5)        ## Disabled/faded text
const COLOR_TEXT_EMPHASIS := Color(0.4, 0.8, 1.0)     ## Emphasis/link (blue)
const COLOR_TEXT_SUCCESS := Color(0.2, 0.8, 0.3)      ## Success/positive (green)
const COLOR_TEXT_IMPORTANT := Color(1.0, 0.9, 0.5)    ## Important/gold
const COLOR_TEXT_SKILL := Color(0.8, 1.0, 0.8)        ## Skill text (light green)
const COLOR_TEXT_MODIFIER := Color(1.0, 0.8, 0.5)     ## Modifier text (orange)

## HP/MP bar colors
const COLOR_HP_HIGH := Color(0.4, 1.0, 0.4)           ## High HP (green)
const COLOR_HP_MID := Color(1.0, 0.8, 0.2)            ## Medium HP (yellow)
const COLOR_HP_LOW := Color(1.0, 0.3, 0.3)            ## Low HP (red)
const COLOR_MP := Color(0.4, 0.6, 1.0)                ## MP bar (blue)
const COLOR_ARMOR := Color(0.6, 0.5, 0.3)             ## Physical armor (bronze)
const COLOR_SPIRIT := Color(0.5, 0.3, 0.8)            ## Spirit shield (purple)
const COLOR_DEAD := Color(0.5, 0.5, 0.5, 0.6)         ## Dead entity (grey)

## Combat feedback colors
const COLOR_DAMAGE := Color(1.0, 0.3, 0.3)            ## Damage (red)
const COLOR_HEAL := Color(0.3, 1.0, 0.3)              ## Healing (green)
const COLOR_CRIT := Color(1.0, 0.84, 0.0)             ## Critical/gold
const COLOR_BLOCKED := Color(0.4, 0.7, 1.0)           ## Blocked/defend (blue)
const COLOR_DEATH_MSG := Color(1.0, 0.5, 0.5)         ## Death message (light red)

## Combat log colors
const COLOR_LOG_DEBUG := Color(0.6, 0.6, 0.6)         ## Debug/system messages
const COLOR_LOG_BUFF := Color(0.4, 0.8, 1.0)          ## Buffs/shield (cyan-blue)
const COLOR_LOG_STATUS := Color(1.0, 0.6, 0.2)        ## Status effects (orange)
const COLOR_LOG_DODGE := Color(0.4, 0.9, 1.0)         ## Dodge (bright cyan)
const COLOR_LOG_LIFESTEAL := Color(0.6, 1.0, 0.6)     ## Lifesteal (light green)
const COLOR_LOG_THORNS := Color(0.8, 0.5, 0.2)        ## Thorns (brown-orange)
const COLOR_LOG_COUNTER := Color(1.0, 0.7, 0.3)       ## Counter-attack (orange-gold)
const COLOR_LOG_DEFENSE := Color(0.5, 0.8, 1.0)       ## Defense stance (light blue)
const COLOR_LOG_SKILL := Color(1.0, 0.9, 0.3)         ## Skill damage (gold)
const COLOR_LOG_FLEE := Color(0.8, 0.8, 0.8)          ## Flee (light grey)
const COLOR_LOG_MANA := Color(0.4, 0.6, 1.0)          ## Mana regen (blue)
const COLOR_LOG_STATUS_DMG := Color(0.8, 0.4, 0.8)    ## Status damage (purple)
const COLOR_LOG_STATUS_MSG := Color(0.7, 0.7, 0.7)    ## Status message (grey)
const COLOR_LOG_DEFEAT := Color(1.0, 0.2, 0.2)        ## Defeat (bright red)

## Drag & drop colors
const COLOR_DRAG_VALID := Color(0.2, 1.0, 0.2, 0.6)   ## Valid drag target (green)
const COLOR_DRAG_INVALID := Color(1.0, 0.2, 0.2, 0.6) ## Invalid drag target (red)

## Status bar highlights
const COLOR_HIGHLIGHT_ACTIVE := Color(1.3, 1.3, 0.9)  ## Active turn (bright yellow)
const COLOR_HIGHLIGHT_HOVER := Color(1.15, 1.15, 1.0) ## Hovered (subtle)
const COLOR_HIGHLIGHT_TARGET := Color(1.2, 0.8, 0.8)  ## Targeted (red tint)

# === FONT SIZES ===
const FONT_SIZE_TINY := 12          ## Status icons, very small text
const FONT_SIZE_SMALL := 14         ## Descriptions, footnotes
const FONT_SIZE_DETAIL := 16        ## Detail text, tooltips
const FONT_SIZE_BODY := 17          ## Standard body text
const FONT_SIZE_NORMAL := 18        ## Normal UI text
const FONT_SIZE_HEADER := 20        ## Section headers, item names
const FONT_SIZE_TITLE := 24         ## Screen titles
const FONT_SIZE_POPUP := 26         ## Damage popups
const FONT_SIZE_POPUP_CRIT := 32    ## Critical damage popups
const FONT_SIZE_MENU_TITLE := 56    ## Main menu title
