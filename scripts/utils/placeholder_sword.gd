class_name PlaceholderSword
extends RefCounted
## A plain box sword (grip, guard, blade), modelled blade-up (+Y) from the grip at the
## origin, like a weapon prop. The edge runs along z (attached with
## PoseAnimPlayer.add_hand_attach, the edge faces down when the arm hangs: it cuts). Stands in for weapon models that are not in the repo
## yet: VoxelGen does not generate weapons so far. Used in battle and previews.


static func build() -> Node3D:
	var sword := Node3D.new()
	sword.name = "PlaceholderSword"
	var parts: Array = [
		[Vector3(0.035, 0.16, 0.035), Vector3(0, 0.0, 0), Color(0.35, 0.22, 0.12), 0.0],  # grip
		[Vector3(0.03, 0.04, 0.2), Vector3(0, 0.08, 0), Color(0.6, 0.5, 0.25), 0.3],  # guard
		[Vector3(0.012, 0.75, 0.05), Vector3(0, 0.46, 0), Color(0.8, 0.82, 0.86), 0.6],   # blade
	]
	for p in parts:
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = p[0]
		mi.mesh = box
		mi.position = p[1]
		var m := StandardMaterial3D.new()
		m.albedo_color = p[2]
		m.metallic = p[3]
		m.roughness = 0.4
		mi.material_override = m
		sword.add_child(mi)
	return sword
