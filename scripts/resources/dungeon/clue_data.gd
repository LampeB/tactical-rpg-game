class_name ClueData
extends Resource
## A piece of information collected during dungeon exploration.
## Collected clues are stored in DungeonManager and shown in the clue notebook.

@export_group("Identity")
@export var id: String = ""
@export var title: String = ""
@export_multiline var description: String = ""
@export var icon: Texture2D

@export_group("Source")
## Dungeon where this clue is found (used to organise the notebook by dungeon).
@export var source_dungeon_id: String = ""

@export_group("Cross-Dungeon Reference")
## Another dungeon this clue hints at (optional — leave empty if no cross-dungeon link).
@export var referenced_dungeon_id: String = ""
## Vague hint shown in the notebook. Does NOT expose the exact room ID to the player.
@export_multiline var referenced_room_hint: String = ""

@export_group("Effects on Collection")
## Story flag set in GameManager.story_flags when this clue is collected. Leave empty for no flag.
@export var sets_story_flag: String = ""
## Interactable ID made active when this clue is collected. Leave empty for no unlock.
@export var unlocks_interactable_id: String = ""
