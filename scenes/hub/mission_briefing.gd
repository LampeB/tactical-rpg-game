extends Control
## Mission briefing — shown after selecting a mission on the Mission Board.
## Displays full description, recommended level, enemy roster, and rewards.
## "Start Mission" generates the mission's dungeon and enters it (this screen
## is replaced, so leaving the dungeon returns to the Mission Board); "Back"
## returns to the Mission Board.
##
## The mission resource is passed in via SceneManager push data, key "mission".


@onready var _title: Label = $Panel/VBox/Title
@onready var _level_label: Label = $Panel/VBox/Header/LevelLabel
@onready var _summary_label: Label = $Panel/VBox/SummaryLabel
@onready var _enemies_label: Label = $Panel/VBox/EnemiesBox/EnemiesLabel
@onready var _rewards_label: Label = $Panel/VBox/RewardsBox/RewardsLabel
@onready var _start_button: Button = $Panel/VBox/Buttons/StartButton
@onready var _back_button: Button = $Panel/VBox/Buttons/BackButton

var _mission: MissionData = null


func _ready() -> void:
	_start_button.pressed.connect(_on_start_pressed)
	_back_button.pressed.connect(_on_back_pressed)


func receive_data(data: Dictionary) -> void:
	_mission = data.get("mission", null)
	_refresh()


func _refresh() -> void:
	if _mission == null:
		_title.text = "(No mission selected)"
		_start_button.disabled = true
		return

	_title.text = _mission.display_name
	_level_label.text = "Recommended level: %d" % _mission.recommended_level
	_summary_label.text = _mission.summary if _mission.summary != "" else "(No briefing text)"

	# Enemy roster preview — counts duplicates so "wolf, wolf" reads "Wolf x2"
	_enemies_label.text = _format_enemy_roster(_mission)

	var reward_lines: Array[String] = []
	if _mission.gold_reward > 0:
		reward_lines.append("• %d gold" % _mission.gold_reward)
	if _mission.xp_reward > 0:
		reward_lines.append("• %d xp" % _mission.xp_reward)
	if reward_lines.is_empty():
		reward_lines.append("• (no rewards)")
	elif GameManager.is_mission_complete(_mission.id):
		# Rewards are paid once (MissionLauncher.compute_outcome).
		reward_lines = ["• Already claimed"]
	_rewards_label.text = "\n".join(reward_lines)

	_start_button.disabled = not MissionLauncher.can_launch(_mission)


func _format_enemy_roster(mission: MissionData) -> String:
	## Returns a multi-line "Enemy x N" preview of the mission's encounter.
	if mission.encounter_path == "" or not ResourceLoader.exists(mission.encounter_path):
		return "Random %d-%d enemies" % [mission.enemy_count_min, mission.enemy_count_max]
	var enc: Resource = load(mission.encounter_path)
	if not (enc is EncounterData):
		return "Unknown encounter"
	var encounter: EncounterData = enc
	var counts: Dictionary = {}
	var order: Array[String] = []  # preserve first-seen order
	for e in encounter.enemies:
		var name: String = e.display_name if e.display_name != "" else e.id
		if not counts.has(name):
			counts[name] = 0
			order.append(name)
		counts[name] = counts[name] + 1
	var lines: Array[String] = []
	for name in order:
		var count: int = counts[name]
		if count > 1:
			lines.append("• %s ×%d" % [name, count])
		else:
			lines.append("• %s" % name)
	return "\n".join(lines) if not lines.is_empty() else "(no enemies)"


func _on_start_pressed() -> void:
	if _mission == null:
		return
	_start_button.disabled = true  # one dungeon per press, even from the keyboard
	var run_id: String = MissionLauncher.make_run_id(_mission)
	var dungeon: DungeonData = MissionLauncher.build_dungeon(_mission, run_id)
	if dungeon == null:
		push_error("[MissionBriefing] Failed to build the dungeon of mission %s" % _mission.id)
		_start_button.disabled = false
		return
	DungeonManager.register_generated_dungeon(dungeon)
	SceneManager.replace_scene(MissionLauncher.DUNGEON_WORLD_SCENE,
		MissionLauncher.build_dungeon_scene_data(_mission, run_id))


func _on_back_pressed() -> void:
	SceneManager.pop_scene()
