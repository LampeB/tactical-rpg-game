extends GutTest
## What hangs from a character swings (LoosePieces): it moves, it stays near its place, and
## it starts again where the character is put.

const HEROES := "res://assets/voxelgen/characters/hero_%s.glb"
const PIECES: Dictionary = {"warrior": ["loose_cape", "loose_crest"], "mage": ["loose_hair", "loose_skirt"], "rogue": ["loose_hair"]}
const FRAME := 1.0 / 60.0


func _hero(hero: String) -> Node3D:
	var model: Node3D = VoxelGenModel.instantiate(HEROES % hero)
	add_child_autofree(model)
	# the test gives the time
	_pieces(model).set_process(false)
	return model


func _pieces(model: Node3D) -> LoosePieces:
	return model.get_node("LoosePieces") as LoosePieces


func _swing(model: Node3D, frames: int, moved: Vector3 = Vector3.ZERO) -> void:
	for i in range(frames):
		model.position += moved
		for piece in _pieces(model)._pieces:
			_pieces(model).advance(piece, FRAME)


## The furthest a point of a piece is from its rest place, in metres, or in lengths of what
## holds it.
func _get_offset(piece: LoosePieces.Piece, in_lengths: bool = false) -> float:
	var furthest: float = 0.0
	for i in range(piece.shown.size()):
		if i % piece.rows > 0:
			furthest = maxf(furthest, piece.shown[i].length() / (piece.reach[i] if in_lengths else 1.0))
	assert_true(is_finite(furthest), "%s stays finite" % piece.mesh.name)
	return furthest


func test_each_hero_has_its_pieces() -> void:
	for hero: String in PIECES:
		var names: Array[String] = []
		for piece in _pieces(_hero(hero))._pieces:
			names.append(String(piece.mesh.name))
			assert_lte(piece.rest.size(), LoosePieces.MAX_POINTS, "%s fits the shader" % piece.mesh.name)
			assert_eq(piece.rest.size(), piece.columns * piece.rows)
			assert_gt(piece.walls.size(), 0, "%s knows the body it must stay out of" % piece.mesh.name)
		names.sort()
		assert_eq(names, Array(PIECES[hero], TYPE_STRING, "", null))


func test_cloth_finds_the_legs() -> void:
	for piece in _pieces(_hero("mage"))._pieces:
		assert_eq(piece.legs.size(), 2 if piece.cloth else 0, String(piece.mesh.name))


func test_a_model_gets_one_set_and_a_bare_one_none() -> void:
	assert_null(LoosePieces.add_to(_hero("rogue")), "already there")
	var bare := Node3D.new()
	add_child_autofree(bare)
	assert_null(LoosePieces.add_to(bare))
	assert_eq(bare.get_child_count(), 0)


func test_the_pieces_trail_and_stay_within_reach() -> void:
	for hero: String in PIECES:
		var model: Node3D = _hero(hero)
		_swing(model, 60)
		var still: Array[PackedVector3Array] = []
		for piece in _pieces(model)._pieces:
			still.append(piece.shown)
		_swing(model, 60, Vector3(0.0, 0.0, 0.07))
		for i in range(still.size()):
			var piece: LoosePieces.Piece = _pieces(model)._pieces[i]
			var moved: float = 0.0
			for k in range(piece.shown.size()):
				moved = maxf(moved, piece.shown[k].distance_to(still[i][k]))
			assert_gt(moved, 0.01, "%s trails" % piece.mesh.name)
			assert_lt(_get_offset(piece, true), 1.0, "%s holds together" % piece.mesh.name)


func test_the_shader_knows_where_the_body_is() -> void:
	var model: Node3D = _hero("rogue")
	(model.find_child("Head", true, false) as Node3D).rotation.x = 0.4
	_swing(model, 2)
	for piece in _pieces(model)._pieces:
		var sent: Array = (piece.mesh.get_surface_override_material(0) as ShaderMaterial).get_shader_parameter("wall_from")
		for i in range(piece.walls.size()):
			var wanted := Projection(piece.walls[i].global_transform.affine_inverse() * piece.mesh.global_transform)
			assert_true((sent[i] as Projection).w.is_equal_approx(wanted.w), String(piece.walls[i].name))


func test_the_weaver_has_her_hair() -> void:
	var model: Node3D = autofree(VoxelGenModel.instantiate("res://assets/voxelgen/village/keeper_weaver.glb"))
	assert_eq(_pieces(model)._pieces.size(), 1)
	assert_gt(_pieces(model)._pieces[0].walls.size(), 0)


func test_the_top_of_a_piece_never_leaves_the_body() -> void:
	var model: Node3D = _hero("warrior")
	_swing(model, 40, Vector3(0.05, 0.0, 0.05))
	for piece in _pieces(model)._pieces:
		for i in range(0, piece.rest.size(), piece.rows):
			assert_almost_eq(piece.shown[i].length(), 0.0, 0.0001)


func test_a_character_put_elsewhere_does_not_drag_its_hair() -> void:
	var model: Node3D = _hero("rogue")
	_swing(model, 60)
	var piece: LoosePieces.Piece = _pieces(model)._pieces[0]
	var still: float = _get_offset(piece)
	_swing(model, 1, Vector3(20.0, 0.0, 0.0))
	_swing(model, 2)
	assert_lte(_get_offset(piece), still + 0.005)


func test_a_skirt_goes_over_the_knees_of_who_sits() -> void:
	var model: Node3D = _hero("mage")
	for piece in _pieces(model)._pieces:
		if not piece.wrap:
			continue
		for i in range(piece.legs.size()):
			(piece.legs[i][0] as Node3D).rotation_degrees.x = -80.0
			(piece.legs[i][1] as Node3D).rotation_degrees.x = 80.0
		_swing(model, 60)
		var knee: Vector3 = piece.mesh.to_local((piece.legs[0][1] as Node3D).global_position)
		var front: float = -INF
		for i in range(piece.rest.size()):
			var at: Vector3 = piece.rest[i] + piece.shown[i]
			if absf(at.y - knee.y) < LoosePieces.KNEE:
				front = maxf(front, at.z)
		assert_gt(front, knee.z + 0.08, "the cloth is in front of the knee")


func test_a_character_that_shrinks_and_grows_keeps_its_clothes() -> void:
	var model: Node3D = _hero("mage")
	model.position = Vector3(12.0, 0.0, 7.0)
	_swing(model, 30)
	for size: float in [0.98, 0.96, 0.94, 0.92, 0.9, 0.0, 0.9, 0.93, 0.96, 1.0]:
		model.scale = Vector3.ONE * size
		_swing(model, 1)
		for piece in _pieces(model)._pieces:
			assert_lt(_get_offset(piece, true), 0.3, "%s at size %s" % [piece.mesh.name, size])


func test_the_wind_pushes() -> void:
	var calm: Node3D = _hero("mage")
	_swing(calm, 60)
	LoosePieces.wind = Vector3(6.0, 0.0, 0.0)
	var blown: Node3D = _hero("mage")
	_swing(blown, 60)
	LoosePieces.wind = Vector3.ZERO
	for i in range(_pieces(calm)._pieces.size()):
		var last: int = _pieces(calm)._pieces[i].rows - 1
		assert_gt(_pieces(blown)._pieces[i].shown[last].distance_to(_pieces(calm)._pieces[i].shown[last]), 0.002)


func test_each_piece_has_its_own_material_and_fades() -> void:
	var one: ShaderMaterial = _pieces(_hero("rogue"))._pieces[0].mesh.get_surface_override_material(0)
	var other: ShaderMaterial = _pieces(_hero("rogue"))._pieces[0].mesh.get_surface_override_material(0)
	assert_ne(one, other, "two characters do not share a swing")
	assert_eq(one.get_shader_parameter("body_field"), other.get_shader_parameter("body_field"), "but share the body")
	VoxelSurfaces.set_fade(one, 0.5)
	assert_eq(one.shader, VoxelSurfaces._LOOSE_FADE_SHADER)
