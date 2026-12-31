class_name VoxelSurfaces
extends RefCounted
## Gives VoxelGen models their surfaces: metal shines, leather is worn, cloth is woven.
##
## Each voxel knows what it is made of (vertex colour alpha); the shader turns it into gloss,
## metal and grain with the table of the VoxelGen palette (surfaces.json, a copy of VoxelGen's
## godot/assets/surfaces.json). Glowing parts (flames, eyes) keep their own material.

const _SHADER: Shader = preload("res://assets/shaders/voxel_surface.gdshader")
const _FADE_SHADER: Shader = preload("res://assets/shaders/voxel_surface_fade.gdshader")
const _LOOSE_SHADER: Shader = preload("res://assets/shaders/voxel_loose.gdshader")
const _LOOSE_FADE_SHADER: Shader = preload("res://assets/shaders/voxel_loose_fade.gdshader")
const _TABLE: JSON = preload("res://assets/voxelgen/surfaces.json")
const _MAX_SURFACES := 32
## Same numbers as GRAIN_* in the shader.
const _GRAINS: Dictionary = {"brushed": 1, "woven": 2, "hide": 3, "fibre": 4, "pitted": 5}

## Render layer of the bodies (heroes, monsters, what they wear and hold), on top of the
## usual one: a light can then touch them alone (body_rim_light.gd).
const BODY_LAYER := 1 << 10

## Meta of an imported material: the surface material made from it, shared by every model
## that uses it, and forgotten with it.
const _SURFACED := &"surfaced"


## Puts the surface shader and the layer of the bodies on every mesh of a VoxelGen model.
static func apply(model: Node) -> void:
	var meshes: Array[Node] = model.find_children("*", "MeshInstance3D", true, false)
	if model is MeshInstance3D:
		meshes.append(model)
	for mesh: MeshInstance3D in meshes:
		mesh.layers |= BODY_LAYER
		for i in range(mesh.mesh.get_surface_count()):
			mesh.set_surface_override_material(i, get_material(mesh.mesh.surface_get_material(i)))


## The surface material that replaces an imported one (or the same one if it glows).
static func get_material(imported: Material) -> Material:
	var standard: StandardMaterial3D = imported as StandardMaterial3D
	if standard == null or standard.emission_enabled:
		return imported
	if not imported.has_meta(_SURFACED):
		imported.set_meta(_SURFACED, _make_material(standard.albedo_texture))
	return imported.get_meta(_SURFACED)


## A material of its own for a piece that swings (LoosePieces): its shape is in it.
static func make_loose_material() -> ShaderMaterial:
	var material: ShaderMaterial = _make_material(null)
	material.shader = _LOOSE_SHADER
	return material


## Light added over the whole surface (outline, hit flash); energy 0 puts it out.
static func set_glow(material: Material, color: Color, energy: float) -> void:
	if material is ShaderMaterial:
		var linear: Color = color.srgb_to_linear()
		material.set_shader_parameter("glow_color", Vector3(linear.r, linear.g, linear.b))
		material.set_shader_parameter("glow_energy", energy)
	elif material is BaseMaterial3D:
		material.emission_enabled = energy > 0.0
		if energy > 0.0:
			material.emission = color
			material.emission_energy_multiplier = energy


## Fades the material out: 0 is solid, 1 is gone. Once it has started to fade it is drawn
## as a transparent one.
static func set_fade(material: Material, gone: float) -> void:
	if material is ShaderMaterial:
		if material.shader == _SHADER:
			material.shader = _FADE_SHADER
		elif material.shader == _LOOSE_SHADER:
			material.shader = _LOOSE_FADE_SHADER
		material.set_shader_parameter("fade", gone)
	elif material is BaseMaterial3D:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.albedo_color.a = 1.0 - gone


static func _make_material(albedo: Texture2D) -> ShaderMaterial:
	var roughness := PackedFloat32Array()
	var metallic := PackedFloat32Array()
	var porous := PackedFloat32Array()
	var grain := PackedInt32Array()
	for list in [roughness, metallic, porous, grain]:
		list.resize(_MAX_SURFACES)
	var surfaces: Array = _TABLE.data["surfaces"]
	assert(surfaces.size() <= _MAX_SURFACES, "the shader has no room for so many surfaces")
	for i in range(surfaces.size()):
		var surface: Dictionary = surfaces[i]
		roughness[i] = surface["roughness"]
		metallic[i] = surface["metallic"]
		porous[i] = 1.0 if surface["porous"] else 0.0
		grain[i] = _GRAINS.get(surface.get("grain", ""), 0)
	var material := ShaderMaterial.new()
	material.shader = _SHADER
	material.set_shader_parameter("surf_roughness", roughness)
	material.set_shader_parameter("surf_metallic", metallic)
	material.set_shader_parameter("surf_porous", porous)
	material.set_shader_parameter("surf_grain", grain)
	material.set_shader_parameter("grained", albedo != null)
	if albedo != null:
		material.set_shader_parameter("albedo_tex", albedo)
	return material
