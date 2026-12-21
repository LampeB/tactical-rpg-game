extends Control
## Mission Board — lists the missions; clicking one opens its briefing, which
## starts the mission's dungeon. Rewards are paid by dungeon_world when the
## party leaves after the boss (MissionLauncher.finish_mission).
## No unlock conditions yet (alpha Phase 3), all missions shown.
## Not reachable from the menu hub: the 3D hub will open it
## (docs/decisions/2026-12-21-3d-hub-in-alpha.md).

const MISSIONS_DIR := "res://data/missions/"

@onready var _mission_list: VBoxContainer = $VBox/Scroll/MissionList
@onready var _back_button: Button = $VBox/BackButton


func _ready() -> void:
	_back_button.pressed.connect(_on_back_pressed)
	# Opened alone with F6 (no hub button until the 3D hub): start a game so
	# the mission dungeon has a party.
	if GameManager.party == null or GameManager.party.roster.is_empty():
		GameManager.new_game()
	_populate_missions()


func receive_data(_data: Dictionary) -> void:
	## Back from a mission dungeon: refresh the completed marks.
	_populate_missions()


func _populate_missions() -> void:
	for child in _mission_list.get_children():
		child.queue_free()

	var missions: Array[MissionData] = _load_all_missions()
	missions.sort_custom(func(a: MissionData, b: MissionData) -> bool: return a.recommended_level < b.recommended_level)

	if missions.is_empty():
		var label := Label.new()
		label.text = "No missions available."
		_mission_list.add_child(label)
		return

	for mission in missions:
		_mission_list.add_child(_build_mission_button(mission))


func _build_mission_button(mission: MissionData) -> Button:
	var button := Button.new()
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(0, 96)
	button.add_theme_font_size_override("font_size", 16)
	var completed: bool = GameManager.is_mission_complete(mission.id)
	# Rewards are paid once (MissionLauncher.compute_outcome).
	var reward: String = "already claimed" if completed \
		else "%d gold, %d xp" % [mission.gold_reward, mission.xp_reward]
	button.text = "%s%s    [Lv %d  %d-%d enemies]\n  Reward: %s\n  %s" % [
		mission.display_name,
		"    [Done]" if completed else "",
		mission.recommended_level,
		mission.enemy_count_min,
		mission.enemy_count_max,
		reward,
		mission.summary,
	]
	button.pressed.connect(_on_mission_selected.bind(mission))
	return button


func _on_mission_selected(mission: MissionData) -> void:
	## Selecting a mission opens the briefing screen; its Start button
	## launches the mission's dungeon.
	SceneManager.push_scene("res://scenes/hub/mission_briefing.tscn", {"mission": mission})


func _on_back_pressed() -> void:
	SceneManager.pop_scene()


func _load_all_missions() -> Array[MissionData]:
	var result: Array[MissionData] = []
	var dir := DirAccess.open(MISSIONS_DIR)
	if not dir:
		push_error("[MissionBoard] Cannot open %s" % MISSIONS_DIR)
		return result
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and file_name.ends_with(".tres"):
			var resource: Resource = load(MISSIONS_DIR + file_name)
			if resource is MissionData:
				result.append(resource)
		file_name = dir.get_next()
	dir.list_dir_end()
	return result
