class_name CubeBurn
extends ColorRect
## Reveals what is under it: a sheet of night that burns away cube by cube.

const _SHADER: Shader = preload("res://scenes/ui/camp/cube_burn.gdshader")

var _material := ShaderMaterial.new()
var _tween: Tween = null


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_material.shader = _SHADER
	_material.set_shader_parameter("night", DesignTokens.INK)
	material = _material


## `center` is where the fire starts, from (0, 0) top left to (1, 1).
func reveal(time: float, center: Vector2 = Vector2(0.6, 0.6)) -> void:
	if _tween:
		_tween.kill()
	visible = true
	_material.set_shader_parameter("center", center)
	_material.set_shader_parameter("area", size)
	_set_progress(0.0)
	_tween = create_tween().set_trans(Tween.TRANS_SINE)
	_tween.tween_method(_set_progress, 0.0, 1.0, time)
	_tween.tween_callback(hide)


func _set_progress(value: float) -> void:
	_material.set_shader_parameter("progress", value)
