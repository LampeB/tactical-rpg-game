class_name StringHand
## The second right hand of the heroes (`hook_r` in their .glb, library/alive.py of VoxelGen):
## the index and the middle finger bent on the string of a bow, in place of the fist. And the
## quiver they take the arrows from.


## Shows the hand on a string, or the fist again. Nothing on a model without that hand.
static func set_shown(model: Node3D, shown: bool) -> void:
	var hook: MeshInstance3D = _find(model)
	if hook == null or hook.visible == shown:
		return
	var fist: MeshInstance3D = hook.get_parent() as MeshInstance3D
	hook.visible = shown
	# The fist carries the hook and the weapon: only its own voxels go. Without its mesh it would
	# lose its materials.
	if shown and fist.layers != 0:
		fist.set_meta("layers", fist.layers)
		fist.layers = 0
	elif not shown and fist.has_meta("layers"):
		fist.layers = fist.get_meta("layers")


## Where the string goes in that hand, in the space of the hand; null without that hand.
static func get_grip(model: Node3D) -> Variant:
	var hook: MeshInstance3D = _find(model)
	if hook == null:
		return null
	var grip: Variant = PoseAnimPlayer.get_socket(hook, "grip")
	return PoseAnimPlayer._vec((grip as Dictionary)["pos"]) if grip != null else null


## A marker there (`RightHookAttach`), made once.
static func add_marker(model: Node3D) -> Node3D:
	var grip: Variant = get_grip(model)
	if grip == null:
		return PoseAnimPlayer.add_hand_attach(model)
	var hand: Node3D = _find(model).get_parent() as Node3D
	var marker: Node3D = hand.get_node_or_null("RightHookAttach") as Node3D
	if marker == null:
		marker = Marker3D.new()
		marker.name = "RightHookAttach"
		marker.position = grip
		hand.add_child(marker)
	return marker


static func _find(model: Node3D) -> MeshInstance3D:
	return model.find_child("hook_r", true, false) as MeshInstance3D


## A quiver on the right hip, its mouth to the front.
static func add_quiver(model: Node3D) -> Node3D:
	var hip: Node3D = model.find_child("Hip", true, false) as Node3D
	var quiver: Node3D = HeroGear.make_weapon("quiver") if hip != null else null
	if quiver == null:
		return null
	quiver.name = "Quiver"
	hip.add_child(quiver)
	quiver.transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(30.0), 0.0, deg_to_rad(8.0))), Vector3(-0.245, -0.21, -0.09))
	return quiver
