class_name VoxelGenModel
extends RefCounted
## Loads a model exported by VoxelGen (LampeB/voxelgen) as a game character.
##
## VoxelGen bodies are rigid-part glTF scenes (metres, Y up, front +Z, origin
## bottom-centre) whose parts use VoxelGen names (hips, torso, upper_arm_l...).
## This renames the parts to the battle names BattleSprite and ModelAnimator look
## for (Hip, Chest, LeftArm...), flags the model as a pose rig so attacks play the
## keyframed clips in data/animations/, and adds the RightHandAttach marker on the
## hand's grip socket for weapons.

## VoxelGen part name -> battle part name.
const PART_NAMES: Dictionary = {
	"hips": "Hip", "torso": "Chest", "neck": "Neck", "head": "Head",
	"upper_arm_l": "LeftArm", "lower_arm_l": "LeftForearm", "hand_l": "LeftHand",
	"upper_arm_r": "RightArm", "lower_arm_r": "RightForearm", "hand_r": "RightHand",
	"upper_leg_l": "LeftThigh", "lower_leg_l": "LeftLeg", "foot_l": "LeftFoot",
	"upper_leg_r": "RightThigh", "lower_leg_r": "RightLeg", "foot_r": "RightFoot",
}

## VoxelGen creature part name -> battle part name, for four-legged creatures
## (the wolf: body, head, tail and four one-piece legs).
const QUADRUPED_PART_NAMES: Dictionary = {
	"body": "Body", "tail": "Tail",
	"leg_fl": "FrontLeftLeg", "leg_fr": "FrontRightLeg",
	"leg_bl": "BackLeftLeg", "leg_br": "BackRightLeg",
}

## Rig kinds, stored in the "rig" meta. Clips are picked per rig kind
## (PoseAnimPlayer.rig_clip).
const RIG_HUMANOID := "humanoid"
const RIG_QUADRUPED := "quadruped"
## Neither a body nor four legs (bat, slime, spider): no clip fits, attacks use tweens.
const RIG_CREATURE := "creature"


## Meta: the file name of the model, without its extension ("hero_warrior").
const META_ASSET := &"asset"


## Instantiates the VoxelGen scene at `path` as a battle-ready rig, or returns
## null when the file is missing or is not a scene. META_ASSET keeps its name,
## to find what is made for this body (HeroGear).
static func instantiate(path: String) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var scene: PackedScene = load(path) as PackedScene
	if scene == null:
		return null
	var model: Node3D = scene.instantiate() as Node3D
	if model == null:
		return null
	prepare(model)
	bring_to_life(model)
	model.set_meta(META_ASSET, path.get_file().get_basename())
	return model


## Surfaces, swinging pieces (LoosePieces) and a living face (FaceMotion), for a character
## with or without the battle names.
static func bring_to_life(model: Node3D) -> void:
	VoxelSurfaces.apply(model)
	LoosePieces.add_to(model)
	FaceMotion.add_to(model)


## Renames the parts, sets the pose_rig flag and the rig kind, and adds the
## hand attach marker (does nothing on a model without a RightHand).
static func prepare(model: Node3D) -> void:
	for src in PART_NAMES:
		var part: Node = model.find_child(src, true, false)
		if part:
			part.name = PART_NAMES[src]
	for src in QUADRUPED_PART_NAMES:
		var part: Node = model.find_child(src, true, false)
		if part:
			part.name = QUADRUPED_PART_NAMES[src]
	StringHand.set_shown(model, false)
	model.name = "VoxelGenModel"
	model.set_meta("pose_rig", true)
	var rig: String = RIG_CREATURE
	if model.find_child("FrontLeftLeg", true, false) != null:
		rig = RIG_QUADRUPED
	elif model.find_child("Hip", true, false) != null:
		rig = RIG_HUMANOID
	model.set_meta("rig", rig)
	PoseAnimPlayer.add_hand_attach(model)
