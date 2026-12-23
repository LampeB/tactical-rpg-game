extends RefCounted
## Stand-in clothes for the heroes at the camp, over the bare VoxelGen bodies:
## coloured shells and boxes on the body parts. To delete once VoxelGen
## delivers dressed heroes (PROJECT_STATUS.md, "Known gaps").

const _CLOTH: Shader = preload("res://scenes/ui/camp/voxel_cloth.gdshader")
const _HAIR: Shader = preload("res://scenes/ui/camp/hair_tint.gdshader")

## Shells per hero: [parts, colour, thickness, metal].
const _SHELLS := {
	"warrior": [
		[["Chest"], "8f2a1f", 1.12, 0.4],
		[["Hip", "LeftThigh", "RightThigh"], "4a3527", 1.1, 0.0],
		[["LeftLeg", "RightLeg", "LeftFoot", "RightFoot"], "2c211b", 1.16, 0.0],
		[["LeftForearm", "RightForearm"], "6d6a70", 1.16, 0.8],
		[["LeftArm", "RightArm"], "5a3a2a", 1.08, 0.0],
	],
	"mage": [
		[["Chest", "Hip"], "2b56c8", 1.14, 0.0],
		[["LeftThigh", "RightThigh"], "234aae", 1.22, 0.0],
		[["LeftLeg", "RightLeg"], "203f92", 1.2, 0.0],
		[["LeftArm", "RightArm"], "3365d0", 1.18, 0.0],
		[["LeftForearm", "RightForearm", "LeftFoot", "RightFoot"], "c9cfdc", 1.2, 0.7],
	],
	"rogue": [
		[["Chest", "Hip"], "4b2230", 1.13, 0.0],
		[["LeftThigh", "RightThigh"], "2e2428", 1.1, 0.0],
		[["LeftLeg", "RightLeg", "LeftFoot", "RightFoot"], "1d1719", 1.18, 0.0],
		[["LeftForearm", "RightForearm"], "5a3422", 1.2, 0.0],
	],
}
## Boxes per hero: [part, size, position, colour, metal].
const _BOXES := {
	"warrior": [
		["RightArm", Vector3(0.21, 0.07, 0.24), Vector3(-0.03, 0.04, 0), "b8862f", 0.8],
		["RightArm", Vector3(0.23, 0.10, 0.22), Vector3(-0.04, -0.045, 0), "9b2f22", 0.5],
		["LeftArm", Vector3(0.21, 0.07, 0.24), Vector3(0.03, 0.04, 0), "b8862f", 0.8],
		["LeftArm", Vector3(0.23, 0.10, 0.22), Vector3(0.04, -0.045, 0), "9b2f22", 0.5],
		["Hip", Vector3(0.40, 0.07, 0.27), Vector3(0, 0.12, 0), "b8862f", 0.6],
	],
	"mage": [
		["Head", Vector3(0.19, 0.022, 0.215), Vector3(0, 0.17, 0), "e2b84d", 0.8],
	],
	"rogue": [
		["Hip", Vector3(0.33, 0.05, 0.24), Vector3(0, 0.11, 0), "a5713a", 0.0],
		["Chest", Vector3(0.30, 0.08, 0.24), Vector3(0, 0.335, -0.01), "6e2c36", 0.0],
	],
}
const _HAIR_COLORS := {"mage": "3e63c4", "rogue": "8e1f1a"}
const _MOHAWK_COLOR := "a8341c"
const _MOHAWK_TUFTS := 6
## The warrior's sword, planted beside them: [size, position, colour, metal].
const _SWORD := [
	[Vector3(0.10, 0.92, 0.03), Vector3(0, 0.40, 0), "c8ced8", 0.9],
	[Vector3(0.36, 0.06, 0.07), Vector3(0, 0.88, 0), "b8862f", 0.8],
	[Vector3(0.05, 0.24, 0.05), Vector3(0, 1.02, 0), "4a2a1a", 0.0],
	[Vector3(0.09, 0.08, 0.09), Vector3(0, 1.17, 0), "b8862f", 0.8],
]


## Dresses the body whose parts are given by name.
static func dress(hero_id: String, parts: Dictionary) -> void:
	var shells: Array = _SHELLS.get(hero_id, [])
	for i in range(shells.size()):
		for part in shells[i][0]:
			_add_shell(parts[part], shells[i][1], shells[i][2], shells[i][3])
	var boxes: Array = _BOXES.get(hero_id, [])
	for i in range(boxes.size()):
		_add_box(parts[boxes[i][0]], boxes[i].slice(1))
	if hero_id == "warrior":
		_add_mohawk(parts["Head"])
	if _HAIR_COLORS.has(hero_id):
		_tint_hair(parts["Head"], Color(_HAIR_COLORS[hero_id]))


static func make_sword() -> Node3D:
	var sword := Node3D.new()
	for i in range(_SWORD.size()):
		_add_box(sword, _SWORD[i])
	return sword


static func _cloth(color: String, metal: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = _CLOTH
	material.set_shader_parameter("tint", Color(color))
	material.set_shader_parameter("metal", metal)
	return material


static func _mesh_of(part: Node3D) -> MeshInstance3D:
	if part is MeshInstance3D:
		return part
	for child in part.get_children():
		if child is MeshInstance3D:
			return child
	return null


## A copy of the part's own mesh, slightly larger, in one colour.
static func _add_shell(part: Node3D, color: String, thickness: float, metal: float) -> void:
	var body: MeshInstance3D = _mesh_of(part)
	if body == null:
		return
	var shell := MeshInstance3D.new()
	shell.mesh = body.mesh
	shell.material_override = _cloth(color, metal)
	shell.scale = Vector3(thickness, 1.02, thickness)
	var center: Vector3 = body.mesh.get_aabb().get_center()
	shell.position = center - center * shell.scale
	body.add_child(shell)


static func _add_box(parent: Node3D, spec: Array) -> void:
	var box := BoxMesh.new()
	box.size = spec[0]
	var node := MeshInstance3D.new()
	node.mesh = box
	node.position = spec[1]
	node.material_override = _cloth(spec[2], spec[3])
	parent.add_child(node)


static func _add_mohawk(head: Node3D) -> void:
	for i in range(_MOHAWK_TUFTS):
		var from_top: int = i - 2
		_add_box(head, [Vector3(0.05, 0.10 - absi(from_top) * 0.012, 0.045),
			Vector3(0, 0.315 - from_top * from_top * 0.008, 0.085 - i * 0.045),
			_MOHAWK_COLOR, 0.0])


static func _tint_hair(head: Node3D, color: Color) -> void:
	for node in [head] + head.get_children():
		var mesh: MeshInstance3D = node as MeshInstance3D
		if mesh == null or mesh.name == &"face" or mesh.mesh == null or mesh.material_override:
			continue
		var base: BaseMaterial3D = mesh.get_active_material(0) as BaseMaterial3D
		if base == null or base.albedo_texture == null:
			continue
		var material := ShaderMaterial.new()
		material.shader = _HAIR
		material.set_shader_parameter("skin", base.albedo_texture)
		material.set_shader_parameter("hair", color)
		mesh.material_override = material
