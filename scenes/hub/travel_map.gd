extends Control
## Travel Map — shows clickable location pins driven by MapLocationData resources.
## Active pins launch dungeons or navigate to towns.
## Inactive pins (wrong quest phase) are visible but disabled.

const _MapLocationData = preload("res://scripts/resources/map_location_data.gd")
const _DungeonGenerator = preload("res://scripts/systems/dungeon/dungeon_generator.gd")
const MAP_LOCATION_DIR := "res://data/map_locations/"

## Fixed map spots for procedural task templates (normalized coordinates).
const TEMPLATE_PIN_POS: Dictionary = {
	"basement":       Vector2(0.32, 0.62),
	"forest":         Vector2(0.68, 0.30),
	"garden":         Vector2(0.56, 0.74),
	"bandit_toll":     Vector2(0.22, 0.30),
	"hermit_warning":  Vector2(0.78, 0.58),
	"salvage_run":     Vector2(0.42, 0.18),
}

var _locations: Array = []
var _pin_buttons: Dictionary = {}  # location_id (String) -> Button
var _map_canvas: Control
var _modal_overlay: Control   # full-screen, blocks map input while dialog is open
var _confirm_panel: PanelContainer
var _confirm_title: Label
var _confirm_desc: Label
var _pending_location: Resource = null


func _ready() -> void:
	_build_ui()
	_rebuild_locations()
	EventBus.quest_accepted.connect(_on_quest_state_changed.bind())
	EventBus.quest_phase_advanced.connect(_on_quest_state_changed.bind())
	EventBus.quest_completed.connect(_on_quest_state_changed.bind())


## Reloads authored locations + synthesizes pins for active repeatable tasks,
## then rebuilds the pin buttons. Called on open and whenever quests change.
func _rebuild_locations() -> void:
	var ids: Array = _pin_buttons.keys()
	for i in range(ids.size()):
		var btn: Node = _pin_buttons[ids[i]]
		if is_instance_valid(btn):
			btn.queue_free()
	_pin_buttons.clear()
	_locations.clear()
	_load_locations()
	var task_locs: Array = build_task_locations(QuestManager.get_active_quests())
	for i in range(task_locs.size()):
		_locations.append(task_locs[i])
	_create_pins()
	_refresh_pins()


## Synthesizes MapLocationData for active repeatable tasks — they have no
## authored pin resources. Static for unit testing.
static func build_task_locations(active_quests: Array) -> Array:
	var result: Array = []
	for i in range(active_quests.size()):
		var quest: QuestData = active_quests[i]
		if not quest.is_repeatable or quest.dungeon_template.is_empty():
			continue
		var loc := _MapLocationData.new()
		loc.id = "task_%s" % quest.id
		loc.display_name = quest.display_name
		loc.dungeon_id = quest.dungeon_template
		loc.activating_quest_id = quest.id
		loc.map_position = TEMPLATE_PIN_POS.get(quest.dungeon_template, Vector2(0.45, 0.50))
		result.append(loc)
	return result


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("escape"):
		if _modal_overlay.visible:
			_modal_overlay.visible = false
		else:
			SceneManager.pop_scene()
		get_viewport().set_input_as_handled()


# === Build UI ===

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.10, 0.18, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var root_margin := MarginContainer.new()
	root_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	UIThemes.set_margins(root_margin, 24, 24, 20, 20)
	add_child(root_margin)

	var root_vbox := VBoxContainer.new()
	UIThemes.set_separation(root_vbox, 12)
	root_margin.add_child(root_vbox)

	# Title bar
	var title_bar := HBoxContainer.new()
	UIThemes.set_separation(title_bar, 16)
	root_vbox.add_child(title_bar)

	var back_btn := Button.new()
	back_btn.text = "< Back"
	back_btn.focus_mode = Control.FOCUS_NONE
	back_btn.pressed.connect(func() -> void: SceneManager.pop_scene())
	title_bar.add_child(back_btn)

	var title := Label.new()
	title.text = "Travel Map"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIThemes.style_label(title, Constants.FONT_SIZE_TITLE, Constants.COLOR_TEXT_HEADER)
	title_bar.add_child(title)

	# Map canvas — pins are placed here using absolute positions
	_map_canvas = Control.new()
	_map_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map_canvas.clip_contents = true

	var map_bg := ColorRect.new()
	map_bg.color = Color(0.11, 0.14, 0.22, 1.0)
	map_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	map_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_canvas.add_child(map_bg)

	# Subtle grid lines for depth
	var grid := _build_grid()
	_map_canvas.add_child(grid)

	root_vbox.add_child(_map_canvas)

	# Modal overlay — full-screen, blocks input to map while dialog is open
	_modal_overlay = Control.new()
	_modal_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_overlay.visible = false
	_modal_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_modal_overlay)

	var overlay_bg := ColorRect.new()
	overlay_bg.color = Color(0, 0, 0, 0.45)
	overlay_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modal_overlay.add_child(overlay_bg)

	# CenterContainer auto-sizes _confirm_panel to its minimum size and centers it
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modal_overlay.add_child(center)

	_confirm_panel = PanelContainer.new()
	_confirm_panel.custom_minimum_size = Vector2(380, 0)

	var confirm_style := StyleBoxFlat.new()
	confirm_style.bg_color = Color(0.14, 0.12, 0.24, 1.0)
	confirm_style.border_color = Color(0.4, 0.6, 1.0)
	confirm_style.border_width_left = 2
	confirm_style.border_width_right = 2
	confirm_style.border_width_top = 2
	confirm_style.border_width_bottom = 2
	confirm_style.corner_radius_top_left = 6
	confirm_style.corner_radius_top_right = 6
	confirm_style.corner_radius_bottom_left = 6
	confirm_style.corner_radius_bottom_right = 6
	_confirm_panel.add_theme_stylebox_override("panel", confirm_style)

	var confirm_margin := MarginContainer.new()
	UIThemes.set_margins(confirm_margin, 20, 20, 16, 16)
	_confirm_panel.add_child(confirm_margin)

	var confirm_vbox := VBoxContainer.new()
	UIThemes.set_separation(confirm_vbox, 10)
	confirm_margin.add_child(confirm_vbox)

	_confirm_title = Label.new()
	UIThemes.style_label(_confirm_title, Constants.FONT_SIZE_HEADER, Constants.COLOR_TEXT_HEADER)
	confirm_vbox.add_child(_confirm_title)

	_confirm_desc = Label.new()
	_confirm_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UIThemes.style_label(_confirm_desc, Constants.FONT_SIZE_SMALL, Constants.COLOR_TEXT_SECONDARY)
	confirm_vbox.add_child(_confirm_desc)

	var btn_row := HBoxContainer.new()
	UIThemes.set_separation(btn_row, 10)
	confirm_vbox.add_child(btn_row)

	var cancel_btn := Button.new()
	cancel_btn.text = "Cancel"
	cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel_btn.focus_mode = Control.FOCUS_NONE
	cancel_btn.pressed.connect(func() -> void: _modal_overlay.visible = false)
	btn_row.add_child(cancel_btn)

	var go_btn := Button.new()
	go_btn.text = "Travel"
	go_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	go_btn.focus_mode = Control.FOCUS_NONE
	go_btn.pressed.connect(_on_confirm_travel)
	btn_row.add_child(go_btn)

	center.add_child(_confirm_panel)


func _build_grid() -> Control:
	var grid := Control.new()
	grid.set_anchors_preset(Control.PRESET_FULL_RECT)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Light horizontal lines
	for row in range(1, 6):
		var line := ColorRect.new()
		line.color = Color(1, 1, 1, 0.04)
		line.set_anchor_and_offset(SIDE_LEFT, 0, 0)
		line.set_anchor_and_offset(SIDE_RIGHT, 1, 0)
		line.set_anchor_and_offset(SIDE_TOP, float(row) / 6.0, -1)
		line.set_anchor_and_offset(SIDE_BOTTOM, float(row) / 6.0, 1)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		grid.add_child(line)
	for col in range(1, 8):
		var line := ColorRect.new()
		line.color = Color(1, 1, 1, 0.04)
		line.set_anchor_and_offset(SIDE_LEFT, float(col) / 8.0, -1)
		line.set_anchor_and_offset(SIDE_RIGHT, float(col) / 8.0, 1)
		line.set_anchor_and_offset(SIDE_TOP, 0, 0)
		line.set_anchor_and_offset(SIDE_BOTTOM, 1, 0)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		grid.add_child(line)
	return grid


# === Locations ===

func _load_locations() -> void:
	var dir := DirAccess.open(MAP_LOCATION_DIR)
	if not dir:
		DebugLogger.log_warn("Map locations directory not found: %s" % MAP_LOCATION_DIR, "TravelMap")
		return
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and file_name.ends_with(".tres"):
			var loc: Resource = load(MAP_LOCATION_DIR + file_name)
			if loc is _MapLocationData:
				_locations.append(loc)
		file_name = dir.get_next()
	dir.list_dir_end()
	DebugLogger.log_info("Loaded %d map locations" % _locations.size(), "TravelMap")


func _create_pins() -> void:
	for i in range(_locations.size()):
		var loc: _MapLocationData = _locations[i]
		var btn := Button.new()
		btn.text = loc.display_name
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(140, 36)

		var pin_style := StyleBoxFlat.new()
		pin_style.corner_radius_top_left = 4
		pin_style.corner_radius_top_right = 4
		pin_style.corner_radius_bottom_left = 4
		pin_style.corner_radius_bottom_right = 4
		pin_style.bg_color = Color(0.2, 0.16, 0.35)
		pin_style.border_color = Color(0.55, 0.75, 1.0)
		pin_style.border_width_left = 2
		pin_style.border_width_right = 2
		pin_style.border_width_top = 2
		pin_style.border_width_bottom = 2
		btn.add_theme_stylebox_override("normal", pin_style)

		btn.pressed.connect(_on_pin_pressed.bind(loc))
		_map_canvas.add_child(btn)
		_pin_buttons[loc.id] = btn


func _refresh_pins() -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame  # wait one frame so _map_canvas has its final size
	var canvas_size: Vector2 = _map_canvas.size

	for i in range(_locations.size()):
		var loc: _MapLocationData = _locations[i]
		var btn: Button = _pin_buttons.get(loc.id)
		if not btn:
			continue

		var active: bool = _is_location_active(loc)
		var show: bool = _is_location_visible(loc)

		btn.visible = show
		btn.disabled = not active
		btn.modulate = Color.WHITE if active else Color(0.55, 0.55, 0.55, 0.85)

		# Centre the pin on its map_position
		var target: Vector2 = loc.map_position * canvas_size
		btn.position = target - btn.size * 0.5


func _is_location_active(loc: _MapLocationData) -> bool:
	if loc.always_active:
		return true
	if loc.activating_quest_id.is_empty():
		return false
	if not QuestManager.is_quest_active(loc.activating_quest_id):
		return false
	if loc.activating_phase_indices.is_empty():
		return true
	var phase_idx: int = QuestManager.get_quest_phase_index(loc.activating_quest_id)
	return phase_idx in loc.activating_phase_indices


func _is_location_visible(loc: _MapLocationData) -> bool:
	if loc.always_active:
		return true
	if loc.activating_quest_id.is_empty():
		return false
	return QuestManager.is_quest_active(loc.activating_quest_id) \
		or QuestManager.is_quest_completed(loc.activating_quest_id)


# === Actions ===

func _on_pin_pressed(loc: _MapLocationData) -> void:
	if not _is_location_active(loc):
		return
	_pending_location = loc
	_confirm_title.text = loc.display_name
	var active_quest_id: String = loc.activating_quest_id
	if not active_quest_id.is_empty() and QuestManager.is_quest_active(active_quest_id):
		var quest: QuestData = QuestManager.get_quest(active_quest_id)
		var phase_idx: int = QuestManager.get_quest_phase_index(active_quest_id)
		if quest and not quest.phases.is_empty() and phase_idx < quest.phases.size():
			_confirm_desc.text = quest.phases[phase_idx].description
		elif quest:
			_confirm_desc.text = quest.description
		else:
			_confirm_desc.text = ""
	else:
		_confirm_desc.text = ""
	_modal_overlay.visible = true


func _on_confirm_travel() -> void:
	_modal_overlay.visible = false
	if not _pending_location:
		return
	var loc: _MapLocationData = _pending_location as _MapLocationData
	_pending_location = null

	if not loc.dungeon_id.is_empty():
		_enter_dungeon(loc)
	elif not loc.town_scene_path.is_empty():
		SceneManager.push_scene(loc.town_scene_path)


func _enter_dungeon(loc: _MapLocationData) -> void:
	var dungeon_id: String = loc.dungeon_id
	var quest_id: String = loc.activating_quest_id
	var dungeon_path: String = "res://data/dungeons/" + dungeon_id + ".tres"
	if not ResourceLoader.exists(dungeon_path):
		# Procedural task template — generate a fresh run and register it.
		if _DungeonGenerator.has_template(dungeon_id):
			var run_id: String = "%s_%d" % [quest_id, Time.get_ticks_usec()]
			var dungeon_data: DungeonData = _DungeonGenerator.generate(dungeon_id, run_id)
			if not dungeon_data:
				DebugLogger.log_error("Failed to generate dungeon: %s" % dungeon_id, "TravelMap")
				return
			DungeonManager.register_generated_dungeon(dungeon_data)
			dungeon_id = run_id
		else:
			DebugLogger.log_error("Dungeon not found for map pin: %s" % dungeon_id, "TravelMap")
			return
	SceneManager.push_scene("res://scenes/dungeon_world/dungeon_world.tscn", {
		"dungeon_id": dungeon_id,
		"quest_id": quest_id,
	})


# === Signals ===

func _on_quest_state_changed(_ignored = null, _ignored2 = null) -> void:
	_rebuild_locations()


func receive_data(_data: Dictionary) -> void:
	_rebuild_locations()
