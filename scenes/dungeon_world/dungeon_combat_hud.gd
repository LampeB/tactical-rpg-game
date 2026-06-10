extends CanvasLayer
## In-dungeon battle HUD — mirrors the UI structure that CombatOrchestrator expects
## but lives as a CanvasLayer overlay on the dungeon 3D world (no SubViewport).
## The bridge reads the exposed refs and injects them into the orchestrator.

const _TurnOrderBarScene: PackedScene = preload("res://scenes/battle/ui/turn_order_bar.tscn")
const _ActionMenuScene:   PackedScene = preload("res://scenes/battle/ui/action_menu.tscn")
const _BattleLogScene:    PackedScene = preload("res://scenes/battle/ui/battle_log.tscn")

# --- Exposed refs for DungeonCombatBridge ---
var title_label:    Label          = null
var round_label:    Label          = null
var turn_order_bar: Control        = null
var enemy_list:     VBoxContainer  = null
var party_list:     HBoxContainer  = null
var target_prompt:  HBoxContainer  = null
var action_menu:    PanelContainer = null
var log_toggle:     Button         = null
var battle_log:     PanelContainer = null
var popup_layer:    CanvasLayer    = null


func _ready() -> void:
	_build_ui()


func _build_ui() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size

	# --- Top bar: title + round label ---
	var top_bar := HBoxContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.custom_minimum_size = Vector2(0, 36)
	top_bar.add_theme_constant_override("separation", 16)
	add_child(top_bar)

	var title_lbl := Label.new()
	title_lbl.text                   = "Battle"
	title_lbl.horizontal_alignment   = HORIZONTAL_ALIGNMENT_LEFT
	title_lbl.size_flags_horizontal  = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.7))
	UIThemes.set_font_size(title_lbl, 16)
	top_bar.add_child(title_lbl)
	title_label = title_lbl

	var round_lbl := Label.new()
	round_lbl.text = "Round 1"
	round_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	round_lbl.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
	UIThemes.set_font_size(round_lbl, 14)
	top_bar.add_child(round_lbl)
	round_label = round_lbl

	# --- Turn order bar (below top bar) ---
	var turn_bar: Control = _TurnOrderBarScene.instantiate()
	turn_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	turn_bar.position = Vector2(0, 40)
	add_child(turn_bar)
	turn_order_bar = turn_bar

	# --- Enemy list (top-right, stacked vertically) ---
	var enemy_panel := PanelContainer.new()
	enemy_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	enemy_panel.position = Vector2(-220, 80)
	add_child(enemy_panel)

	var enemy_vbox := VBoxContainer.new()
	enemy_vbox.layout_mode = 2
	enemy_vbox.add_theme_constant_override("separation", 4)
	enemy_panel.add_child(enemy_vbox)
	enemy_list = enemy_vbox

	# --- Party list (bottom, horizontal row) ---
	var party_panel := PanelContainer.new()
	party_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	party_panel.position = Vector2(0, -120)
	party_panel.size     = Vector2(vp.x, 120)
	add_child(party_panel)

	var party_hbox := HBoxContainer.new()
	party_hbox.layout_mode = 2
	party_hbox.add_theme_constant_override("separation", 8)
	party_panel.add_child(party_hbox)
	party_list = party_hbox

	# --- Bottom section: target prompt + action menu + log ---
	var bottom_vbox := VBoxContainer.new()
	bottom_vbox.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	bottom_vbox.position = Vector2(8, -220)
	bottom_vbox.size     = Vector2(420, 210)
	add_child(bottom_vbox)

	var target_hbox := HBoxContainer.new()
	target_hbox.layout_mode = 2
	var target_label := Label.new()
	target_label.text = "Select a target"
	target_label.layout_mode = 2
	target_hbox.add_child(target_label)
	target_hbox.visible = false
	bottom_vbox.add_child(target_hbox)
	target_prompt = target_hbox

	var bottom_row := HBoxContainer.new()
	bottom_row.layout_mode = 2
	bottom_row.add_theme_constant_override("separation", 8)
	bottom_vbox.add_child(bottom_row)

	var action_mnu: PanelContainer = _ActionMenuScene.instantiate()
	action_mnu.layout_mode = 2
	bottom_row.add_child(action_mnu)
	action_menu = action_mnu

	var log_section := VBoxContainer.new()
	log_section.layout_mode = 2
	log_section.add_theme_constant_override("separation", 4)
	bottom_row.add_child(log_section)

	var log_btn := Button.new()
	log_btn.text        = "Log"
	log_btn.toggle_mode = true
	log_btn.layout_mode = 2
	log_section.add_child(log_btn)
	log_toggle = log_btn

	var battle_log_node: PanelContainer = _BattleLogScene.instantiate()
	battle_log_node.layout_mode = 2
	battle_log_node.visible     = false
	log_section.add_child(battle_log_node)
	battle_log = battle_log_node

	# --- Popup CanvasLayer (above this HUD) ---
	var pop_layer := CanvasLayer.new()
	pop_layer.layer = layer + 1
	add_child(pop_layer)
	popup_layer = pop_layer
