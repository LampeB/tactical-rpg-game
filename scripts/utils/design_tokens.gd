class_name DesignTokens
extends RefCounted
## Single source of truth for the UI colours (docs/ui-style.md): the camp menus,
## and the dark oak theme of the screens that have not moved to the camp yet.
## Scripts and component scenes read these constants; the global theme
## `assets/ui/default_theme.tres` is generated from them by
## `tools/ui_theme/build_ui_theme.tscn`. Change a value here, then rerun it.

# === Surfaces, from the outside of a window to the inside ===
const FRAME := Color("1c1410")          ## Window frame: title bar, key hints
const FRAME_EDGE := Color("0c0806")
const BODY := Color("2a1f19")           ## Window body, behind the panels
const SURFACE := Color("362920")        ## Panels and cards
const SURFACE_HOVER := Color("433327")
const SURFACE_SELECTED := Color("4a382a")
const INSET := Color("1f1712")          ## Wells: bars, inputs, pictures
const EDGE := Color("80603c")           ## Strong outline (buttons, popups)
const LINE := Color("5a4431")           ## Quiet outline, separators

# === Text ===
const TEXT := Color("f1e4ca")
const TEXT_2 := Color("d8c7a6")
const TEXT_DIM := Color("bba686")
const TEXT_FAINT := Color("a8946f")
const TEXT_ON_ACCENT := Color("20150d")

# === Accents ===
const BRASS := Color("dca24a")          ## Selection, gold, focus
const BRASS_SOFT := Color("c9ad7a")
const BRASS_BRIGHT := Color("f0bd68")
const PRIMARY := Color("a34a2c")        ## The one main action of a screen
const PRIMARY_TEXT := Color("fff3dc")
const EMBER := Color("e8795a")          ## Danger, losses
const MOSS := Color("86bb73")           ## HP, gains
const INDIGO := Color("86a6de")         ## MP, magic

# === Behind the windows ===
const SCREEN_BG := Color("17110d")
const MODAL_DIM := Color(0.05, 0.03, 0.02, 0.7)

# === Camp menus: night, fire, and bone-white lettering ===
const INK := Color("0a0c14")            ## Night behind the menus
const BONE := Color("f6ead0")           ## Text over the camp
const BONE_DIM := Color("f6ead0bf")
const FLAME := Color("e8691f")          ## Brush under what is selected
const FLAME_SOFT := Color("ffb163")     ## Keys, links, selected names
const FLAME_PALE := Color("ffc98a")     ## Secondary text lit by the fire
const GAIN := Color("a8e07a")           ## A stat about to go up
const LOSS := Color("ff8f73")
## Brush colour of each hero; FLAME for the others.
const HERO_ACCENTS := {
	"warrior": Color("d9541a"),
	"mage": Color("2f5be0"),
	"rogue": Color("a3264a"),
}
const ENEMY := Color("5e1c1c")          ## Portrait and brush of every enemy
const STATUS_COLORS := {                ## Ailments put by gems
	Enums.StatusEffectType.BURN: Color("d9481a"),
	Enums.StatusEffectType.POISONED: Color("3f8f35"),
	Enums.StatusEffectType.CHILLED: Color("2f6fc4"),
	Enums.StatusEffectType.SHOCKED: Color("a8851a"),
}

# === Inventory grid ===
const GRID_BACKING := Color("090810db")
const CELL := Color("2e2224")
const CELL_LINE := Color("4a3630")
const CELL_LOCKED := Color("15121a")
const CELL_LOCKED_LINE := Color("2b2329")
## A cell of the backpack that is still to be bought: almost not there.
const CELL_CLOSED := Color("0d0f1899")
const CELL_CLOSED_LINE := Color("2b23294d")
const CELL_VALID := Color("5b9440")
const CELL_INVALID := Color("8c3428")
const CELL_REACH := Color("3d5590")
const CELL_GOLD := Color("8a6426")
const CELL_INGREDIENT := Color("2f7680")
## Tile behind an item, by what it is.
const ITEM_WEAPON := Color("a3471b")
const ITEM_ARMOR := Color("4d5d79")
const ITEM_JEWEL := Color("755a1c")
const ITEM_GEM := Color("46325f")
const ITEM_CONSUMABLE := Color("6d2630")
const ITEM_OTHER := Color("4a4f36")

# === Spacing scale (px) ===
const GAP_XS := 4
const GAP_S := 8
const GAP_M := 12
const GAP_L := 16
const GAP_XL := 24
const GAP_XXL := 32


## Flat panel with a square border, for cards built in code.
static func make_panel(content_margin: int = 16, border: int = 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = SURFACE
	sb.border_color = LINE
	sb.set_border_width_all(border)
	sb.set_content_margin_all(content_margin)
	return sb


## Lifts a dark hue so that it stays readable as text or an outline on SURFACE.
static func on_dark(color: Color) -> Color:
	const MIN_LUMINANCE := 0.3
	var result: Color = color
	for _i in range(8):
		if result.get_luminance() >= MIN_LUMINANCE:
			break
		result = result.lightened(0.15)
	return result


static func hero_accent(character_id: String) -> Color:
	return HERO_ACCENTS.get(character_id, FLAME)
