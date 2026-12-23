extends Node3D
## The departure table on the village square: a wooden table with the relief map
## of the departure screen on it. The table is a stand-in made of blocks until
## VoxelGen has one.

const _MapModel := preload("res://scenes/hub/departure/map_model.gd")
const _WOOD := Color("5a3a22")
const _TOP := Vector3(2.3, 0.08, 1.45)
const _HEIGHT := 0.86
const _LEG := 0.12
const _MAP_SCALE := 0.145
const _MAP_LIFT := 0.07


func _ready() -> void:
	_add_block(Vector3(0, _HEIGHT - _TOP.y / 2.0, 0), _TOP, _WOOD)
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			_add_block(Vector3(x * (_TOP.x / 2.0 - _LEG), (_HEIGHT - _TOP.y) / 2.0, z * (_TOP.z / 2.0 - _LEG)),
				Vector3(_LEG, _HEIGHT - _TOP.y, _LEG), _WOOD.darkened(0.2))
	var map: MultiMeshInstance3D = _MapModel.new()
	map.build(Departures.get_places().values())
	map.scale = Vector3.ONE * _MAP_SCALE
	map.position.y = _HEIGHT + _MAP_LIFT
	add_child(map)


func _add_block(at: Vector3, size: Vector3, color: Color) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	var box := BoxMesh.new()
	box.size = size
	box.material = material
	var block := MeshInstance3D.new()
	block.mesh = box
	block.position = at
	add_child(block)
