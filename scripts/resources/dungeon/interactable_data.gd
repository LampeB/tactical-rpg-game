class_name InteractableData
extends Resource
## A clickable object in a room scene that the player can interact with.
## The 3D node in the room scene must be named exactly as scene_node_name.

@export_group("Identity")
@export var id: String = ""
@export var display_name: String = ""
## Shown when the player hovers but the interactable has no active prompt yet.
@export_multiline var examine_text: String = ""
## Exact name of the Node3D in the room scene that this interactable is bound to.
@export var scene_node_name: String = ""

@export_group("Interaction")
@export var interaction_type: Enums.InteractionType = Enums.InteractionType.EXAMINE
## If true, can only be triggered once. Subsequent clicks show "Already examined".
@export var one_shot: bool = true

@export_group("Availability")
## All conditions must be true for the interactable to show its active prompt.
## If conditions list is empty, the interactable is always active.
## If conditions exist and are not met, the interactable is hidden (visible = false).
@export var availability_conditions: Array[UnlockCondition] = []

@export_group("Actions")
## Executed in order when the player triggers this interactable.
@export var actions: Array[DungeonAction] = []
