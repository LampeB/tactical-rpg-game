extends CanvasLayer
## In-dungeon battle HUD — CanvasLayer overlay on the dungeon 3D world.
## Edit dungeon_combat_hud.tscn in the Godot 2D editor to reposition any panel.
## All major panels are direct CanvasLayer children so they are freely draggable.
## DungeonCombatBridge reads the exposed refs and injects them into CombatOrchestrator.
##
## EnemyList and PartyList hold editor-only placeholder bars (cleared on _ready).
## CombatOrchestrator populates them with real EntityStatusBar nodes at runtime.

@onready var title_label:    Label          = $TopBar/TitleLabel
@onready var round_label:    Label          = $TopBar/RoundLabel
@onready var turn_order_bar: Control        = $TurnOrderBar
@onready var enemy_list:     VBoxContainer  = $EnemyPanel/EnemyList
@onready var party_list:     HBoxContainer  = $PartyPanel/PartyMargin/PartyList
@onready var target_prompt:  HBoxContainer  = $ActionPanel/ActionMargin/Content/TargetPrompt
@onready var action_menu:    PanelContainer = $ActionPanel/ActionMargin/Content/ActionRow/ActionMenu
@onready var log_toggle:     Button         = $LogPanel/LogMargin/LogSection/LogToggle
@onready var battle_log:     PanelContainer = $LogPanel/LogMargin/LogSection/BattleLog
var popup_layer: CanvasLayer = null


func _ready() -> void:
	# Remove editor placeholder bars — orchestrator adds real ones via start().
	for child in enemy_list.get_children():
		child.queue_free()
	for child in party_list.get_children():
		child.queue_free()

	var pop_layer := CanvasLayer.new()
	pop_layer.layer = layer + 1
	add_child(pop_layer)
	popup_layer = pop_layer
