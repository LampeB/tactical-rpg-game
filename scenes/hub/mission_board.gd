extends Control
## Mission Board — lists the missions; clicking one opens its briefing, which
## starts the mission's dungeon. Rewards are paid by dungeon_world when the
## party leaves after the boss (MissionLauncher.finish_mission).
## Locked missions stay listed, greyed, with what unlocks them
## (MissionDatabase.is_unlocked).
## Not reachable from the menu hub: the 3D hub will open it
## (docs/decisions/2026-12-21-3d-hub-in-alpha.md).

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
	if not MissionDatabase.is_unlocked(mission):
		button.text = "%s    [Locked]\n  %s" % [mission.display_name, MissionDatabase.get_lock_reason(mission)]
		button.disabled = true
		return button
	# Rewards are paid once (MissionLauncher.compute_outcome).
	var reward: String = "already claimed" if completed \
		else "%d gold" % mission.gold_reward
	button.text = "%s%s    [Difficulty %d  %d-%d enemies]\n  Reward: %s\n  %s" % [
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
	## MissionDatabase indexes data/missions/ at startup.
	var result: Array[MissionData] = []
	var all_missions: Array = MissionDatabase.get_all()
	for i in range(all_missions.size()):
		var mission: MissionData = all_missions[i]
		result.append(mission)
	return result
