class_name DialogueLine
extends Resource
## One line of dialogue attributed to a specific speaker.
## speaker_npc_id = "player" is reserved for the player character.
## Empty speaker_npc_id = narrator (no name shown, white text).

@export var speaker_npc_id: String = ""
@export var text: String = ""
