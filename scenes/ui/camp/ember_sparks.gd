class_name EmberSparks
extends Control
## Square sparks thrown over a camp menu when something happens.

const GRAVITY := -60.0
const DRAG := 1.8

## One spark: position, velocity, lifetime, size, life left (1 to 0).
class Spark:
	var at: Vector2
	var velocity: Vector2
	var lifetime: float
	var side: float
	var left: float = 1.0


var _sparks: Array[Spark] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


func spray(from: Vector2, count: int, velocity: Vector2) -> void:
	for _i in range(count):
		var spark := Spark.new()
		spark.at = from + Vector2(randf_range(-40, 40), randf_range(-36, 36))
		spark.velocity = velocity * randf_range(0.15, 1.1) \
			+ Vector2(randf_range(-190, 190), randf_range(-240, 90))
		spark.lifetime = randf_range(0.35, 0.95)
		spark.side = randf_range(4, 13)
		_sparks.append(spark)
	set_process(true)


func _process(delta: float) -> void:
	for spark in _sparks:
		spark.at += spark.velocity * delta
		spark.velocity *= 1.0 - DRAG * delta
		spark.velocity.y += GRAVITY * delta
		spark.left -= delta / spark.lifetime
	_sparks = _sparks.filter(func(s: Spark) -> bool: return s.left > 0.0)
	set_process(not _sparks.is_empty())
	queue_redraw()


func _draw() -> void:
	for spark in _sparks:
		var side: float = spark.side * minf(1.0, spark.left * 1.6)
		draw_rect(Rect2(spark.at - Vector2(side, side) / 2.0, Vector2(side, side)),
			DesignTokens.act_pale.lerp(DesignTokens.act_brush, 1.0 - spark.left))
