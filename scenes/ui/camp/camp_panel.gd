class_name CampPanel
extends ColorRect
## A zone of the camp menus: a sheet of night coming from one side of the screen. Its
## other side follows the curve of the texts and breaks up into cubes, some in
## the colour of the act, that drift towards the scene. Covers its parent; slide_to() opens and shuts it.

const SHUT := -600.0  ## the curve and the loose cubes are out of the screen too
const SLIDE_TIME := 0.45
const _SHADER: Shader = preload("res://scenes/ui/camp/camp_panel.gdshader")
const _NIGHT_ALPHA := 0.88

## From its side of the screen to the top and bottom of its edge.
var width: float = SHUT:
	set(value):
		width = value
		visible = value > SHUT
		_material.set_shader_parameter("width", value)

var _material := ShaderMaterial.new()
var _tween: Tween = null


func _init(from_left: bool = true) -> void:
	_material.shader = _SHADER
	_material.set_shader_parameter("from_left", from_left)
	_material.set_shader_parameter("curve", CampKit.CURVE)
	_material.set_shader_parameter("night", Color(DesignTokens.INK, _NIGHT_ALPHA))
	_material.set_shader_parameter("flame", DesignTokens.act_brush)
	material = _material
	width = SHUT
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(func() -> void: _material.set_shader_parameter("area", size))


func slide_to(to: float, time: float = SLIDE_TIME) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "width", to, time)
