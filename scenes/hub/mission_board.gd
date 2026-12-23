extends Control
## Mission Board: the missions on the left, the briefing of the selected one on
## the right (summary, boss, difficulty, reward, party) with "Start mission",
## which generates the mission's dungeon and enters it. This screen is stashed
## meanwhile, so leaving the dungeon comes back here. Rewards are paid by
## dungeon_world when the party leaves after the boss
## (MissionLauncher.finish_mission).
## Locked missions stay listed, greyed, with what unlocks them
## (MissionDatabase.is_unlocked).
## Opened from the hub's notice board station
## (docs/decisions/2026-12-21-3d-hub-in-alpha.md).

const _ScreenFrameScene: PackedScene = preload("res://scenes/ui/components/screen_frame.tscn")
const _ModelView = preload("res://scenes/ui/components/model_view.gd")
const LIST_WIDTH := 480
const CARD_HEIGHT := 92
const MAX_DIFFICULTY := 5

var _cards: Dictionary = {}  ## mission id -> Button
var _selected: MissionData = null
var _launching: bool = false  ## From Start until the return from the dungeon
var _list: VBoxContainer
var _title: Label
var _summary: Label
var _model_view: SubViewportContainer
var _facts: VBoxContainer
var _start_button: Button


func _ready() -> void:
	# Opened alone with F6: start a game so
	# the mission dungeon has a party.
	if GameManager.party == null or GameManager.party.roster.is_empty():
		GameManager.new_game()
	_build_ui()
	_refresh()


func receive_data(_data: Dictionary) -> void:
	## Back from a mission dungeon: refresh the completed marks.
	_launching = false
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("escape"):
		get_viewport().set_input_as_handled()
		_on_back_pressed()


# ---------------------------------------------------------------------------
# Layout
# ---------------------------------------------------------------------------

func _build_ui() -> void:
	var frame: Control = _ScreenFrameScene.instantiate()
	frame.title = "Mission Board"
	add_child(frame)
	frame.set_hints([["↑ ↓", "Choose a mission"], ["Esc", "Back to the village"]])
	var columns: HBoxContainer = UiKit.hbox(DesignTokens.GAP_L)
	frame.body.add_child(columns)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(LIST_WIDTH, 0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	columns.add_child(scroll)
	_list = UiKit.vbox(DesignTokens.GAP_M)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	columns.add_child(_build_sheet())


func _build_sheet() -> PanelContainer:
	var sheet: PanelContainer = UiKit.panel()
	sheet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var column: VBoxContainer = UiKit.vbox(DesignTokens.GAP_L)
	sheet.add_child(column)
	_title = UiKit.label("", 42, &"TitleLabel")
	column.add_child(_title)
	_summary = UiKit.paragraph("", 20)
	column.add_child(_summary)

	var middle: HBoxContainer = UiKit.hbox(DesignTokens.GAP_XL)
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(middle)
	var picture: PanelContainer = UiKit.panel(&"InsetPanel")
	picture.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picture.size_flags_stretch_ratio = 1.5
	middle.add_child(picture)
	_model_view = _ModelView.new()
	picture.add_child(_model_view)
	_facts = UiKit.vbox(DesignTokens.GAP_S)
	_facts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.add_child(_facts)
	column.add_child(_build_buttons())
	return sheet


func _build_buttons() -> HBoxContainer:
	var row: HBoxContainer = UiKit.hbox(DesignTokens.GAP_L)
	row.alignment = BoxContainer.ALIGNMENT_END
	var back := Button.new()
	back.text = "Back"
	back.custom_minimum_size = Vector2(160, 56)
	back.pressed.connect(_on_back_pressed)
	row.add_child(back)
	_start_button = Button.new()
	_start_button.text = "Start mission"
	_start_button.theme_type_variation = &"PrimaryButton"
	_start_button.custom_minimum_size = Vector2(260, 56)
	UIThemes.set_font_size(_start_button, 20)
	_start_button.pressed.connect(_on_start_pressed)
	row.add_child(_start_button)
	return row


# ---------------------------------------------------------------------------
# Mission list
# ---------------------------------------------------------------------------

func _refresh() -> void:
	for child in _list.get_children():
		child.queue_free()
	_cards.clear()
	var missions: Array[MissionData] = _load_all_missions()
	missions.sort_custom(func(a: MissionData, b: MissionData) -> bool: return a.recommended_level < b.recommended_level)
	var done: int = 0
	for mission in missions:
		if GameManager.is_mission_complete(mission.id):
			done += 1
	_list.add_child(UiKit.section("Missions", "%d / %d done" % [done, missions.size()]))
	for mission in missions:
		var card: Button = _build_card(mission)
		_list.add_child(card)
		_cards[mission.id] = card
	_show_mission(_pick_mission(missions))
	if _selected and _cards.has(_selected.id):
		_cards[_selected.id].grab_focus()  # the arrow keys start from it


## The mission shown first: the current one while it is still to do, else the
## next one to do, else the first of the list.
func _pick_mission(missions: Array[MissionData]) -> MissionData:
	if _selected and not GameManager.is_mission_complete(_selected.id):
		return _selected
	for mission in missions:
		if MissionDatabase.is_unlocked(mission) and not GameManager.is_mission_complete(mission.id):
			return mission
	return missions[0] if not missions.is_empty() else null


func _build_card(mission: MissionData) -> Button:
	var unlocked: bool = MissionDatabase.is_unlocked(mission)
	var card := Button.new()
	card.theme_type_variation = &"CardButton"
	card.custom_minimum_size = Vector2(0, CARD_HEIGHT * UIThemes.font_scale)
	card.toggle_mode = true
	card.disabled = not unlocked
	card.focus_mode = Control.FOCUS_ALL if unlocked else Control.FOCUS_NONE
	var margin := MarginContainer.new()
	UIThemes.set_margins(margin, 18, 18, 12, 12)
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(margin)
	var column: VBoxContainer = UiKit.vbox(6)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(column)
	column.add_child(_build_card_heading(mission, unlocked))
	if unlocked:
		var row: HBoxContainer = UiKit.pips(mission.recommended_level, MAX_DIFFICULTY)
		row.add_child(UiKit.label("  %d to %d enemies" % [
			mission.enemy_count_min, mission.enemy_count_max], 16, &"DimLabel"))
		column.add_child(row)
	else:
		column.add_child(UiKit.label(MissionDatabase.get_lock_reason(mission), 16, &"DimLabel"))
	card.pressed.connect(select_mission.bind(mission))
	card.focus_entered.connect(select_mission.bind(mission))
	return card


func _build_card_heading(mission: MissionData, unlocked: bool) -> HBoxContainer:
	var row: HBoxContainer = UiKit.hbox()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var heading: Label = UiKit.label(mission.display_name, 25, &"TitleLabel")
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.clip_text = true
	row.add_child(heading)
	var state: Label = UiKit.label("Locked", 17, &"BoldLabel")
	var color: Color = DesignTokens.TEXT_DIM
	if GameManager.is_mission_complete(mission.id):
		state.text = "Done"
		color = DesignTokens.MOSS
	elif unlocked:
		state.text = "%d gold" % mission.gold_reward
		color = DesignTokens.BRASS
	else:
		heading.add_theme_color_override("font_color", DesignTokens.TEXT_DIM)
	state.add_theme_color_override("font_color", color)
	row.add_child(state)
	return row


# ---------------------------------------------------------------------------
# Briefing
# ---------------------------------------------------------------------------

## A click both focuses and presses a card: the briefing is built once.
func select_mission(mission: MissionData) -> void:
	if mission == _selected:
		_light_selected_card()
	else:
		_show_mission(mission)


func _light_selected_card() -> void:
	for id in _cards:
		_cards[id].set_pressed_no_signal(_selected != null and id == _selected.id)


func _show_mission(mission: MissionData) -> void:
	_selected = mission
	_light_selected_card()
	for child in _facts.get_children():
		child.queue_free()
	if mission == null:
		_title.text = "No missions available"
		_summary.text = ""
		_model_view.show_model(null)
		_start_button.disabled = true
		return
	_title.text = mission.display_name
	_summary.text = mission.summary
	_show_facts(mission)
	# Locked missions cannot be clicked; this guards other callers.
	_start_button.disabled = _launching or not MissionLauncher.can_launch(mission) \
		or not MissionDatabase.is_unlocked(mission)


func _show_facts(mission: MissionData) -> void:
	var enemies: Array[EnemyData] = _get_boss_enemies(mission)
	_model_view.show_model(null if enemies.is_empty()
		else CSGCharacterFactory.create_from_enemy(enemies[0]))
	_facts.add_child(UiKit.section("Boss"))
	_facts.add_child(UiKit.label(_format_roster(enemies), 20))
	_add_fact_section("Difficulty")
	_facts.add_child(UiKit.pips(mission.recommended_level, MAX_DIFFICULTY))
	_add_fact_section("Reward")
	# Rewards are paid once (MissionLauncher.compute_outcome).
	var claimed: bool = GameManager.is_mission_complete(mission.id)
	var reward: Label = UiKit.label("Already claimed" if claimed else "%d gold" % mission.gold_reward,
		20, &"DimLabel" if claimed else &"BoldLabel")
	if not claimed:
		reward.add_theme_color_override("font_color", DesignTokens.BRASS)
	_facts.add_child(reward)
	_add_fact_section("Party")
	var portraits: HBoxContainer = UiKit.hbox()
	_facts.add_child(portraits)
	for id in GameManager.party.squad:
		var hero: CharacterData = GameManager.party.roster.get(id)
		if hero:
			portraits.add_child(UiKit.portrait(hero.portrait, 78))


func _add_fact_section(text: String) -> void:
	_facts.add_child(UiKit.section(text, "", DesignTokens.GAP_M))


## Enemies of the mission's boss fight, in the order of its encounter.
func _get_boss_enemies(mission: MissionData) -> Array[EnemyData]:
	var result: Array[EnemyData] = []
	if mission.encounter_path.is_empty() or not ResourceLoader.exists(mission.encounter_path):
		return result
	var encounter: EncounterData = load(mission.encounter_path) as EncounterData
	if encounter:
		for enemy in encounter.enemies:
			result.append(enemy)
	return result


## One line per kind of enemy: "Timber Wolf ×2".
func _format_roster(enemies: Array[EnemyData]) -> String:
	var counts: Dictionary = {}  # keeps the first-seen order
	for enemy in enemies:
		var enemy_name: String = enemy.display_name if not enemy.display_name.is_empty() else enemy.id
		counts[enemy_name] = counts.get(enemy_name, 0) + 1
	var lines: Array[String] = []
	for enemy_name in counts:
		var count: int = counts[enemy_name]
		lines.append("%s ×%d" % [enemy_name, count] if count > 1 else str(enemy_name))
	return "\n".join(lines) if not lines.is_empty() else "Unknown"


func _on_start_pressed() -> void:
	if _selected == null or _launching:
		return
	_launching = true  # one dungeon at a time, even from the keyboard
	_start_button.disabled = true
	var run_id: String = MissionLauncher.make_run_id(_selected)
	var dungeon: DungeonData = MissionLauncher.build_dungeon(_selected, run_id)
	if dungeon == null:
		push_error("[MissionBoard] Failed to build the dungeon of mission %s" % _selected.id)
		_launching = false
		_start_button.disabled = false
		return
	DungeonManager.register_generated_dungeon(dungeon)
	SceneManager.push_scene(MissionLauncher.DUNGEON_WORLD_SCENE,
		MissionLauncher.build_dungeon_scene_data(_selected, run_id))


func _on_back_pressed() -> void:
	if SceneManager._is_transitioning:
		return  # a pop queued while the dungeon opens would leave it at once
	SceneManager.pop_scene()


func _load_all_missions() -> Array[MissionData]:
	## MissionDatabase indexes data/missions/ at startup.
	var result: Array[MissionData] = []
	var all_missions: Array = MissionDatabase.get_all()
	for i in range(all_missions.size()):
		var mission: MissionData = all_missions[i]
		result.append(mission)
	return result
