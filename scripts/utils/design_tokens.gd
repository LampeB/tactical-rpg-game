class_name DesignTokens
extends RefCounted
## Single source of truth for the dark oak UI style (docs/ui-style.md).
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
const BACKDROP_DIM := Color(0.05, 0.03, 0.02, 0.55)
const MODAL_DIM := Color(0.05, 0.03, 0.02, 0.7)

# === Inventory grid ===
const CELL := Color("5b4838")
const CELL_LINE := Color("806449")
const CELL_LOCKED := Color("2b211a")
const CELL_LOCKED_LINE := Color("4d3b2b")
const CELL_VALID := Color("4f7a45")
const CELL_INVALID := Color("8c4434")
const CELL_REACH := Color("4c638f")
const CELL_GOLD := Color("8a6a30")
const CELL_INGREDIENT := Color("3f7680")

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


## Fill and outline of an item of the given rarity colour on the grid.
static func item_fill(rarity_color: Color) -> Color:
	return CELL.lerp(rarity_color, 0.4)
