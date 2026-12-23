extends Node
## Builds the global UI theme from DesignTokens (docs/ui-style.md):
## nine-patch PNGs with stepped "voxel" corners in assets/ui/oak/, then
## assets/ui/default_theme.tres. Run from the repo root, in this order:
##   godot --headless --path . res://tools/ui_theme/build_ui_theme.tscn -- --textures
##   godot --headless --path . --import
##   godot --headless --path . res://tools/ui_theme/build_ui_theme.tscn

const T := preload("res://scripts/utils/design_tokens.gd")
const DIR := "res://assets/ui/oak/"
const THEME_PATH := "res://assets/ui/default_theme.tres"
const THEME_UID := "uid://cqcderhsuybjh"
const PNG_SIZE := 48
const PATCH_MARGIN := 16
const DEFAULT_FONT_SIZE := 16

## name: [fill, outline, corner steps, step px, outline px, bottom shade px]
var _boxes: Dictionary = {
	"window": [T.FRAME, T.FRAME_EDGE, 3, 4, 3, 0],
	"body": [T.BODY, T.BRASS, 2, 4, 2, 0],
	"panel": [T.SURFACE, T.LINE, 2, 4, 2, 0],
	"panel_selected": [T.SURFACE_SELECTED, T.BRASS, 2, 4, 2, 0],
	"panel_hover": [T.SURFACE_HOVER, T.EDGE, 2, 4, 2, 0],
	"panel_locked": [T.BODY, T.LINE, 2, 4, 2, 0],
	"inset": [T.INSET, T.LINE, 2, 4, 2, 0],
	"popup": [T.BODY, T.BRASS, 2, 4, 2, 0],
	"key": [T.FRAME.lightened(0.1), T.TEXT_FAINT, 1, 2, 1, 0],
	"button": [T.SURFACE_HOVER, T.EDGE, 1, 4, 2, 4],
	"button_hover": [T.SURFACE_HOVER.lightened(0.12), T.BRASS, 1, 4, 2, 4],
	"button_pressed": [T.BRASS, T.EDGE, 1, 4, 2, 0],
	"button_disabled": [T.BODY, T.LINE, 1, 4, 2, 0],
	"primary": [T.PRIMARY, T.FRAME_EDGE, 1, 4, 2, 4],
	"primary_hover": [T.PRIMARY.lightened(0.12), T.BRASS, 1, 4, 2, 4],
	"primary_pressed": [T.PRIMARY.darkened(0.2), T.FRAME_EDGE, 1, 4, 2, 0],
	"input": [T.INSET, T.EDGE, 1, 4, 2, 0],
	"input_focus": [T.INSET, T.BRASS, 1, 4, 2, 0],
	"focus": [Color.TRANSPARENT, T.BRASS_BRIGHT, 1, 4, 2, 0],
	"coin": [Color("e2ae3f"), Color("7a4d12"), 3, 5, 5, 0],
	"pip_on": [T.PRIMARY, T.EDGE, 1, 5, 5, 0],
	"pip_off": [T.INSET, T.EDGE, 1, 5, 5, 0],
	"slot_on": [T.BRASS, T.EDGE, 1, 5, 5, 0],
}


func _ready() -> void:
	if "--textures" in OS.get_cmdline_user_args():
		for box_name: String in _boxes:
			var b: Array = _boxes[box_name]
			_draw_box(b[0], b[1], b[2], b[3], b[4], b[5]).save_png(DIR + box_name + ".png")
	else:
		var theme: Theme = _build_theme()
		theme.set_meta("generated_by", "tools/ui_theme/build_ui_theme.gd")
		var err: int = ResourceSaver.save(theme, THEME_PATH)
		ResourceSaver.set_uid(THEME_PATH, ResourceUID.text_to_id(THEME_UID))
		print("Theme saved: ", error_string(err))
	get_tree().quit()


# --- Textures ---------------------------------------------------------------

func _inside(x: int, y: int, steps: int, unit: int) -> bool:
	if x < 0 or y < 0 or x >= PNG_SIZE or y >= PNG_SIZE:
		return false
	var cx: int = floori(float(mini(x, PNG_SIZE - 1 - x)) / unit)
	var cy: int = floori(float(mini(y, PNG_SIZE - 1 - y)) / unit)
	return cx + cy >= steps


func _draw_box(fill: Color, edge: Color, steps: int, unit: int, width: int, shade: int) -> Image:
	var img := Image.create(PNG_SIZE, PNG_SIZE, false, Image.FORMAT_RGBA8)
	for y in range(PNG_SIZE):
		for x in range(PNG_SIZE):
			if not _inside(x, y, steps, unit):
				continue
			var on_edge: bool = false
			for dy in [-width, 0, width]:
				for dx in [-width, 0, width]:
					if not _inside(x + dx, y + dy, steps, unit):
						on_edge = true
			var color: Color = edge if on_edge else fill
			if shade > 0 and not on_edge and not _inside(x, y + width + shade, steps, unit):
				color = fill.darkened(0.28)
			img.set_pixel(x, y, color)
	return img


# --- Theme ------------------------------------------------------------------

func _tex(box_name: String) -> Texture2D:
	return load(DIR + box_name + ".png")


func _box(box_name: String, h: float, v: float, bottom: float = -1.0) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = _tex(box_name)
	sb.set_texture_margin_all(PATCH_MARGIN)
	sb.content_margin_left = h
	sb.content_margin_right = h
	sb.content_margin_top = v
	sb.content_margin_bottom = v if bottom < 0.0 else bottom
	return sb


func _flat(color: Color, h: float = 0.0, v: float = 0.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.content_margin_left = h
	sb.content_margin_right = h
	sb.content_margin_top = v
	sb.content_margin_bottom = v
	return sb


func _font(path: String, weight: int) -> FontVariation:
	var f := FontVariation.new()
	f.base_font = load(path)
	f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	return f


func _build_theme() -> Theme:
	var serif: FontVariation = _font("res://assets/ui/fonts/newsreader.ttf", 600)
	var sans: FontVariation = _font("res://assets/ui/fonts/inter_tight.ttf", 500)
	var bold: FontVariation = _font("res://assets/ui/fonts/inter_tight.ttf", 700)
	var t := Theme.new()
	t.default_font = sans
	t.default_font_size = DEFAULT_FONT_SIZE

	# Labels
	t.set_color("font_color", "Label", T.TEXT)
	t.set_font("bold_font", "RichTextLabel", bold)
	t.set_color("default_color", "RichTextLabel", T.TEXT)
	_label_variation(t, "TitleLabel", serif, T.TEXT)
	_label_variation(t, "BoldLabel", bold, T.TEXT)
	_label_variation(t, "DimLabel", sans, T.TEXT_DIM)

	# Panels
	t.set_stylebox("panel", "PanelContainer", _box("panel", 16, 16))
	t.set_stylebox("panel", "Panel", _box("inset", 8, 8))
	for v in [["WindowPanel", "window", 12], ["BodyPanel", "body", 20],
			["SelectedPanel", "panel_selected", 16], ["LockedPanel", "panel_locked", 16],
			["InsetPanel", "inset", 6], ["PopupBox", "popup", 20]]:
		t.set_type_variation(v[0], "PanelContainer")
		t.set_stylebox("panel", v[0], _box(v[1], v[2], v[2]))
	t.set_type_variation("KeyPanel", "PanelContainer")
	t.set_stylebox("panel", "KeyPanel", _box("key", 8, 2))
	t.set_stylebox("panel", "PopupPanel", _box("popup", 12, 12))
	t.set_stylebox("panel", "AcceptDialog", _box("popup", 16, 16))
	t.set_stylebox("panel", "TabContainer", _box("panel", 16, 16))
	t.set_stylebox("panel", "TooltipPanel", _box("popup", 10, 8))
	t.set_color("font_color", "TooltipLabel", T.TEXT)
	t.set_stylebox("embedded_border", "Window", _window_border())
	t.set_stylebox("embedded_unfocused_border", "Window", _window_border())
	t.set_color("title_color", "Window", T.TEXT)
	t.set_font("title_font", "Window", serif)

	# Buttons
	_button(t, "Button", "button", T.TEXT, T.TEXT_ON_ACCENT)
	_button(t, "OptionButton", "button", T.TEXT, T.TEXT_ON_ACCENT)
	_button(t, "MenuButton", "button", T.TEXT, T.TEXT_ON_ACCENT)
	t.set_type_variation("PrimaryButton", "Button")
	_button(t, "PrimaryButton", "primary", T.PRIMARY_TEXT, T.PRIMARY_TEXT)
	t.set_font("font", "PrimaryButton", bold)
	# A whole card that is clicked: mission, hero.
	t.set_type_variation("CardButton", "Button")
	for st in [["normal", "panel"], ["hover", "panel_hover"], ["pressed", "panel_selected"],
			["hover_pressed", "panel_selected"], ["disabled", "panel_locked"]]:
		t.set_stylebox(st[0], "CardButton", _box(st[1], 12, 12))
	t.set_stylebox("focus", "CardButton", _box("focus", 12, 12))
	for ty in ["CheckBox", "CheckButton"]:
		for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			t.set_stylebox(st, ty, _flat(Color.TRANSPARENT, 4, 4))
		t.set_stylebox("focus", ty, _box("focus", 4, 4))
		t.set_color("font_color", ty, T.TEXT)
		t.set_color("font_hover_color", ty, T.BRASS_BRIGHT)
		t.set_color("font_pressed_color", ty, T.TEXT)
		t.set_color("font_hover_pressed_color", ty, T.BRASS_BRIGHT)
		t.set_color("font_disabled_color", ty, T.TEXT_FAINT)

	# Text fields
	for ty in ["LineEdit", "TextEdit"]:
		t.set_stylebox("normal", ty, _box("input", 10, 6))
		t.set_stylebox("read_only", ty, _box("inset", 10, 6))
		t.set_stylebox("focus", ty, _box("input_focus", 10, 6))
		t.set_color("font_color", ty, T.TEXT)
		t.set_color("font_placeholder_color", ty, T.TEXT_FAINT)
		t.set_color("caret_color", ty, T.BRASS)
		t.set_color("selection_color", ty, Color(T.EDGE, 0.7))

	# Tabs
	for ty in ["TabContainer", "TabBar"]:
		t.set_stylebox("tab_selected", ty, _box("button_pressed", 16, 8))
		t.set_stylebox("tab_unselected", ty, _box("button", 16, 8, 12))
		t.set_stylebox("tab_hovered", ty, _box("button_hover", 16, 8, 12))
		t.set_stylebox("tab_disabled", ty, _box("button_disabled", 16, 8))
		t.set_stylebox("tab_focus", ty, _box("focus", 16, 8))
		t.set_color("font_selected_color", ty, T.TEXT_ON_ACCENT)
		t.set_color("font_unselected_color", ty, T.TEXT)
		t.set_color("font_hovered_color", ty, T.TEXT)
		t.set_color("font_disabled_color", ty, T.TEXT_FAINT)

	# Lists and popups
	t.set_stylebox("panel", "PopupMenu", _box("popup", 10, 8))
	t.set_stylebox("hover", "PopupMenu", _flat(T.EDGE))
	t.set_color("font_color", "PopupMenu", T.TEXT)
	t.set_color("font_hover_color", "PopupMenu", T.PRIMARY_TEXT)
	t.set_color("font_disabled_color", "PopupMenu", T.TEXT_FAINT)
	t.set_color("font_separator_color", "PopupMenu", T.TEXT_DIM)
	t.set_stylebox("panel", "ItemList", _box("inset", 8, 8))
	t.set_stylebox("panel", "Tree", _box("inset", 8, 8))
	for ty in ["ItemList", "Tree"]:
		t.set_color("font_color", ty, T.TEXT)
		t.set_color("font_selected_color", ty, T.TEXT_ON_ACCENT)
		t.set_stylebox("selected", ty, _flat(T.BRASS))
		t.set_stylebox("selected_focus", ty, _flat(T.BRASS))

	# Bars, sliders, separators
	t.set_stylebox("background", "ProgressBar", _flat(T.INSET))
	t.set_stylebox("fill", "ProgressBar", _flat(T.BRASS))
	t.set_color("font_color", "ProgressBar", T.TEXT)
	for ty in ["HScrollBar", "VScrollBar"]:
		var h: float = 5.0 if ty == "VScrollBar" else 0.0
		var v: float = 0.0 if ty == "VScrollBar" else 5.0
		t.set_stylebox("scroll", ty, _flat(T.INSET, h, v))
		t.set_stylebox("scroll_focus", ty, _flat(T.INSET, h, v))
		t.set_stylebox("grabber", ty, _flat(T.LINE))
		t.set_stylebox("grabber_highlight", ty, _flat(T.EDGE))
		t.set_stylebox("grabber_pressed", ty, _flat(T.BRASS))
	t.set_stylebox("slider", "HSlider", _flat(T.INSET, 0, 4))
	t.set_stylebox("grabber_area", "HSlider", _flat(T.EDGE, 0, 4))
	t.set_stylebox("grabber_area_highlight", "HSlider", _flat(T.BRASS, 0, 4))
	t.set_stylebox("separator", "HSeparator", _flat(T.LINE, 0, 1))
	t.set_stylebox("separator", "VSeparator", _flat(T.LINE, 1, 0))
	return t


func _label_variation(t: Theme, type_name: String, font: Font, color: Color) -> void:
	t.set_type_variation(type_name, "Label")
	t.set_font("font", type_name, font)
	t.set_color("font_color", type_name, color)


func _button(t: Theme, type_name: String, box_name: String, color: Color, pressed: Color) -> void:
	t.set_stylebox("normal", type_name, _box(box_name, 14, 6, 10))
	t.set_stylebox("hover", type_name, _box(box_name + "_hover", 14, 6, 10))
	t.set_stylebox("pressed", type_name, _box(box_name + "_pressed", 14, 8, 8))
	t.set_stylebox("hover_pressed", type_name, _box(box_name + "_pressed", 14, 8, 8))
	t.set_stylebox("disabled", type_name, _box("button_disabled", 14, 8, 8))
	t.set_stylebox("focus", type_name, _box("focus", 14, 8, 8))
	t.set_color("font_color", type_name, color)
	t.set_color("font_hover_color", type_name, color)
	t.set_color("font_focus_color", type_name, color)
	t.set_color("font_pressed_color", type_name, pressed)
	t.set_color("font_hover_pressed_color", type_name, pressed)
	t.set_color("font_disabled_color", type_name, T.TEXT_FAINT)


## Dialog windows: the title bar sits above the content.
func _window_border() -> StyleBoxTexture:
	const TITLE_HEIGHT := 34.0
	var sb: StyleBoxTexture = _box("window", 10, 10)
	sb.expand_margin_left = 8
	sb.expand_margin_right = 8
	sb.expand_margin_top = TITLE_HEIGHT
	sb.expand_margin_bottom = 8
	return sb
