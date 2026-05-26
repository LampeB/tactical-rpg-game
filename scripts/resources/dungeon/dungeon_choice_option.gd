class_name DungeonChoiceOption
extends Resource
## One option inside a CHOICE dungeon event.
## label is shown on the button; actions fire when the player picks this option.

@export var label: String = ""
@export var actions: Array[DungeonAction] = []
