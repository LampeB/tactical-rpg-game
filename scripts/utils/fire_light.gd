class_name FireLight
extends OmniLight3D
## The light of a flame: it flickers around the energy it is given. It does not move, so the
## shadows of a fire are not drawn again at each frame.

const DEPTH := 0.22

## Energy in the middle of the flicker.
var strength: float = 1.0

var _time: float = randf() * 100.0


func _ready() -> void:
	light_energy = strength


func _process(delta: float) -> void:
	_time += delta
	var wave: float = 0.5 * sin(_time * 7.3) + 0.3 * sin(_time * 13.7 + 1.0)
	wave += 0.35 * sin(_time * 23.1) * sin(_time * 2.1)
	light_energy = strength * (1.0 + DEPTH * wave)
