@tool
class_name KbdChip
extends HBoxContainer
## Keycap pill + label (e.g. "[A] PICK"). Used in headers and footers.
## Set `key` and `label` in the inspector or via setters.

@export var key: String = "A":
	set(value):
		key = value
		_update()

@export var label: String = "ACTION":
	set(value):
		label = value
		_update()

@export var compact: bool = false:
	set(value):
		compact = value
		_update()

var _key_panel: PanelContainer
var _key_lbl: Label
var _label_lbl: Label


func _ready() -> void:
	_build()
	_update()


func _build() -> void:
	if _key_panel:
		return
	add_theme_constant_override("separation", 8)

	_key_panel = PanelContainer.new()
	_key_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_key_panel.theme_type_variation = &"KeyPanel"
	add_child(_key_panel)

	_key_lbl = Label.new()
	_key_lbl.add_theme_color_override("font_color", DesignTokens.TEXT)
	_key_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_key_panel.add_child(_key_lbl)

	_label_lbl = Label.new()
	_label_lbl.add_theme_color_override("font_color", DesignTokens.TEXT_DIM)
	_label_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label_lbl)


func _update() -> void:
	if not _key_panel:
		return
	_key_lbl.text = key
	UIThemes.set_font_size(_key_lbl, 12 if compact else 15)
	_label_lbl.text = label
	UIThemes.set_font_size(_label_lbl, 13 if compact else 16)
