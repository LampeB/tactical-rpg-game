class_name WorldHud
extends CanvasLayer
## What the village and the dungeons write over the world: the key that opens what is
## in reach, and short messages.

const _PROMPT_BOTTOM := 200.0
const _KEY_SIDE := 54.0
const _HEIGHT := 52.0
const _GAP := 26.0

var _prompt := Control.new()
var _key_brush := CubeBrush.new()
var _key: Label = CampKit.label("", 26, DesignTokens.BONE, CampKit.small_font())
var _words: Label = CampKit.title("", 34)
var _toast := CampToast.new()


func _init() -> void:
	layer = 10


func _ready() -> void:
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt.visible = false
	add_child(_prompt)
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_key_brush.step = 9.0
	_prompt.add_child(_key_brush)
	var labels: Array[Label] = [_key, _words]
	for label in labels:
		label.add_theme_constant_override("outline_size", 8)
		label.add_theme_color_override("font_outline_color", DesignTokens.INK)
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_prompt.add_child(label)
	_key.add_theme_color_override("font_color", DesignTokens.on_brush(_key_brush.color))
	_key.add_theme_color_override("font_outline_color", DesignTokens.edge_on_brush(_key_brush.color))
	add_child(_toast)


## "E  Merchant", with the key the player chose for Interact.
func show_prompt(what: String) -> void:
	_key.text = InputManager.get_action_key_name("interact")
	_words.text = what
	var key_width: float = maxf(_KEY_SIDE, _key.get_minimum_size().x)
	var words_width: float = _words.get_minimum_size().x
	var left: float = -(key_width + _GAP + words_width) / 2.0
	_key.position = Vector2(left, -_PROMPT_BOTTOM)
	_key.size = Vector2(key_width, _HEIGHT)
	_key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.position = Vector2(left + key_width + _GAP, -_PROMPT_BOTTOM)
	_words.size = Vector2(words_width, _HEIGHT)
	_key_brush.position = Vector2(left - 18, -_PROMPT_BOTTOM + 4)
	_key_brush.size = Vector2(key_width + 18, _HEIGHT - 6)
	if not _prompt.visible:
		_key_brush.painted = 0.0
		_key_brush.paint()
	_prompt.visible = true


func hide_prompt() -> void:
	_prompt.visible = false


func is_prompting() -> bool:
	return _prompt.visible


func get_prompt() -> String:
	return "%s %s" % [_key.text, _words.text]


func say(message: String) -> void:
	_toast.say(message)
