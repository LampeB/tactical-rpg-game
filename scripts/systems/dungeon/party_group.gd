extends Node3D
## Phase 3 placeholder: single capsule representing the party.
## Walk/idle animations and multi-character layout added in Phase 4.

func _ready() -> void:
	var mesh_inst: MeshInstance3D = MeshInstance3D.new()
	var capsule: CapsuleMesh = CapsuleMesh.new()
	capsule.radius = 0.3
	capsule.height = 1.8
	mesh_inst.mesh = capsule
	mesh_inst.position.y = 0.9
	add_child(mesh_inst)
