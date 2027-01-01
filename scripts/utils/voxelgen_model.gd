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

## VoxelGen part name -> battle part name, for the beasts. A leg of the wolf has three pieces
## (leg, shin, foot), a wing too, a leg of the spider two (they are counted from the front).
const BEAST_PART_NAMES: Dictionary = {
	"body": "Body", "rump": "Rump", "jaw": "Jaw", "tail": "Tail", "tail_tip": "TailTip",
	"leg_fl": "FrontLeftLeg", "shin_fl": "FrontLeftShin", "foot_fl": "FrontLeftFoot",
	"leg_fr": "FrontRightLeg", "shin_fr": "FrontRightShin", "foot_fr": "FrontRightFoot",
	"leg_bl": "BackLeftLeg", "shin_bl": "BackLeftShin", "foot_bl": "BackLeftFoot",
	"leg_br": "BackRightLeg", "shin_br": "BackRightShin", "foot_br": "BackRightFoot",
	"wing_l": "LeftWing", "wing_mid_l": "LeftWingMid", "wing_tip_l": "LeftWingTip",
	"wing_r": "RightWing", "wing_mid_r": "RightWingMid", "wing_tip_r": "RightWingTip",
	"abdomen": "Abdomen", "fangs": "Fangs", "tip": "Tip",
	"leg_l1": "LeftLeg1", "shin_l1": "LeftShin1", "leg_r1": "RightLeg1", "shin_r1": "RightShin1",
	"leg_l2": "LeftLeg2", "shin_l2": "LeftShin2", "leg_r2": "RightLeg2", "shin_r2": "RightShin2",
	"leg_l3": "LeftLeg3", "shin_l3": "LeftShin3", "leg_r3": "RightLeg3", "shin_r3": "RightShin3",
	"leg_l4": "LeftLeg4", "shin_l4": "LeftShin4", "leg_r4": "RightLeg4", "shin_r4": "RightShin4",
}

## Rig kinds, stored in the "rig" meta. Clips are picked per rig kind
## (PoseAnimPlayer.rig_clip).
const RIG_HUMANOID := "humanoid"
const RIG_QUADRUPED := "quadruped"
const RIG_BAT := "bat"
const RIG_SPIDER := "spider"
const RIG_SLIME := "slime"
## None of them: no clip fits, attacks use tweens.
const RIG_CREATURE := "creature"
## A part that only this rig has.
const RIG_SIGNS: Dictionary[String, String] = {
	RIG_QUADRUPED: "FrontLeftShin", RIG_BAT: "LeftWingTip", RIG_SPIDER: "LeftShin1", RIG_SLIME: "Tip",
	RIG_HUMANOID: "Hip",
}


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
	for src in BEAST_PART_NAMES:
		var part: Node = model.find_child(src, true, false)
		if part:
			part.name = BEAST_PART_NAMES[src]
	StringHand.set_shown(model, false)
	model.name = "VoxelGenModel"
	model.set_meta("pose_rig", true)
	var rig: String = RIG_CREATURE
	for kind: String in RIG_SIGNS:
		if model.find_child(RIG_SIGNS[kind], true, false) != null:
			rig = kind
	model.set_meta("rig", rig)
	PoseAnimPlayer.add_hand_attach(model)
