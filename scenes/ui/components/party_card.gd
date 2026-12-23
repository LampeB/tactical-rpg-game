class_name PartyCard
extends Button
## A single party member's card: portrait + name + class + HP/MP bars.
## Use as a toggle button — the active card gets the brass outline.
##
## Build via `setup(char_id, char_data, hp_cur, mp_cur)` from a parent component.
## Stays a pure view; the owning rail handles selection and emits the actual
## "this character is now active" signal.

signal card_pressed(character_id: String)

const PORTRAIT_SIZE := 78
const CARD_HEIGHT := 108

var character_id: String = ""

var _portrait: TextureRect
var _mono_lbl: Label  ## Initial shown when the hero has no portrait
var _name_lbl: Label
var _role_lbl: Label
var _hp_fill: ColorRect
var _hp_value: Label
var _mp_fill: ColorRect
var _mp_value: Label

var _hp_max: int = 1
var _mp_max: int = 1


func _init() -> void:
	toggle_mode = true
	text = ""
	custom_minimum_size = Vector2(0, CARD_HEIGHT)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	theme_type_variation = &"CardButton"
	_build()
	pressed.connect(func(): card_pressed.emit(character_id))


func setup(char_id: String, char_data: CharacterData, hp_cur: int = -1, mp_cur: int = -1) -> void:
	character_id = char_id
	if not _mono_lbl:
		_build()
	var disp: String = char_data.display_name
	_portrait.texture = char_data.portrait
	_mono_lbl.visible = char_data.portrait == null
	_mono_lbl.text = (disp.substr(0, 1) if not disp.is_empty() else "?").to_upper()
	_name_lbl.text = disp
	var role: String = char_data.character_class
	if role.is_empty():
		role = "—"
	_role_lbl.text = role
	_hp_max = max(1, char_data.max_hp)
	_mp_max = max(1, char_data.max_mp)
	set_hp(hp_cur if hp_cur >= 0 else char_data.max_hp)
	set_mp(mp_cur if mp_cur >= 0 else char_data.max_mp)


func set_hp(value: int) -> void:
	_hp_fill.anchor_right = clampf(float(value) / float(_hp_max), 0.0, 1.0)
	_hp_value.text = str(value)


func set_mp(value: int) -> void:
	_mp_fill.anchor_right = clampf(float(value) / float(_mp_max), 0.0, 1.0)
	_mp_value.text = str(value)


func _build() -> void:
	if _mono_lbl:
		return
	var hbox := HBoxContainer.new()
	hbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	hbox.offset_left = 12
	hbox.offset_top = 12
	hbox.offset_right = -14
	hbox.offset_bottom = -12
	hbox.add_theme_constant_override("separation", 14)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hbox)

	var frame: PanelContainer = UiKit.portrait(null, PORTRAIT_SIZE)
	_portrait = frame.get_child(0)
	hbox.add_child(frame)

	_mono_lbl = UiKit.label("", 34, &"TitleLabel")
	_mono_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mono_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_mono_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(_mono_lbl)

	# Right side
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	right.add_theme_constant_override("separation", 3)
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(right)

	var title_row: HBoxContainer = UiKit.hbox()
	title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.add_child(title_row)
	_name_lbl = UiKit.label("", 24, &"TitleLabel")
	_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_lbl.clip_text = true
	_name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_row.add_child(_name_lbl)
	_role_lbl = UiKit.label("", 15, &"DimLabel")
	_role_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_row.add_child(_role_lbl)

	var hp_row := _build_bar_row("HP", DesignTokens.MOSS)
	right.add_child(hp_row)
	_hp_fill = hp_row.get_node("Bar/Fill")
	_hp_value = hp_row.get_node("Value")

	var mp_row := _build_bar_row("MP", DesignTokens.INDIGO)
	right.add_child(mp_row)
	_mp_fill = mp_row.get_node("Bar/Fill")
	_mp_value = mp_row.get_node("Value")


func _build_bar_row(label_text: String, fill_color: Color) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var lbl: Label = UiKit.label(label_text, 14, &"DimLabel")
	lbl.custom_minimum_size = Vector2(26, 0)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(lbl)

	var bar := Control.new()
	bar.name = "Bar"
	bar.custom_minimum_size = Vector2(0, 10)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var bar_bg := ColorRect.new()
	bar_bg.name = "Bg"
	bar_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bar_bg.color = DesignTokens.INSET
	bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(bar_bg)

	var bar_fill := ColorRect.new()
	bar_fill.name = "Fill"
	bar_fill.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	bar_fill.color = fill_color
	bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(bar_fill)

	row.add_child(bar)

	var num: Label = UiKit.label("", 15, &"BoldLabel")
	num.name = "Value"
	num.custom_minimum_size = Vector2(36, 0)
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	num.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(num)

	return row

