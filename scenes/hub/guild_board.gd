extends Control
## Mercenary Guild Board — Quests section (authored, non-repeatable) and
## Tasks section (repeatable, procedurally generated dungeons).
## Tasks auto-launch their dungeon when accepted.

const _DungeonGenerator = preload("res://scripts/systems/dungeon/dungeon_generator.gd")

var _quest_list: VBoxContainer
var _detail_panel: VBoxContainer
var _accept_btn: Button
var _selected_quest: QuestData = null


func _ready() -> void:
	_build_ui()
	_refresh_quest_list()
	EventBus.quest_accepted.connect(_on_quest_accepted)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("escape"):
		_on_back()
		get_viewport().set_input_as_handled()


# === Build ===

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.15, 0.12, 0.25, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var root_margin := MarginContainer.new()
	root_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	UIThemes.set_margins(root_margin, 24, 24, 20, 20)
	add_child(root_margin)

	var root_vbox := VBoxContainer.new()
	UIThemes.set_separation(root_vbox, 16)
	root_margin.add_child(root_vbox)

	# Title bar
	var title_bar := HBoxContainer.new()
	UIThemes.set_separation(title_bar, 16)
	root_vbox.add_child(title_bar)

	var back_btn := Button.new()
	back_btn.text = "< Back"
	back_btn.focus_mode = Control.FOCUS_NONE
	back_btn.pressed.connect(_on_back)
	title_bar.add_child(back_btn)

	var title := Label.new()
	title.text = "Guild Board"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIThemes.style_label(title, Constants.FONT_SIZE_TITLE, Constants.COLOR_TEXT_HEADER)
	title_bar.add_child(title)

	# Content row
	var content := HBoxContainer.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UIThemes.set_separation(content, 20)
	root_vbox.add_child(content)

	# Left panel — quest + task list
	var left_style := StyleBoxFlat.new()
	left_style.bg_color = Color(0.12, 0.10, 0.20, 1.0)
	left_style.corner_radius_top_left = 4
	left_style.corner_radius_top_right = 4
	left_style.corner_radius_bottom_left = 4
	left_style.corner_radius_bottom_right = 4

	var left := PanelContainer.new()
	left.custom_minimum_size = Vector2(320, 0)
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_theme_stylebox_override("panel", left_style)
	content.add_child(left)

	var left_scroll := ScrollContainer.new()
	left_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(left_scroll)

	var list_margin := MarginContainer.new()
	list_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIThemes.set_margins(list_margin, 10, 10, 10, 10)
	left_scroll.add_child(list_margin)

	_quest_list = VBoxContainer.new()
	_quest_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIThemes.set_separation(_quest_list, 6)
	list_margin.add_child(_quest_list)

	# Right panel — detail + accept
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UIThemes.set_separation(right, 10)
	content.add_child(right)

	var detail_scroll := ScrollContainer.new()
	detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(detail_scroll)

	_detail_panel = VBoxContainer.new()
	_detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIThemes.set_separation(_detail_panel, 8)
	detail_scroll.add_child(_detail_panel)

	_accept_btn = Button.new()
	_accept_btn.text = "Accept Quest"
	_accept_btn.custom_minimum_size = Vector2(0, 44)
	_accept_btn.visible = false
	_accept_btn.focus_mode = Control.FOCUS_NONE
	_accept_btn.pressed.connect(_on_accept_pressed)
	right.add_child(_accept_btn)


# === Quest List ===

func _refresh_quest_list() -> void:
	for child in _quest_list.get_children():
		child.queue_free()

	var all_quests: Array = QuestManager.get_available_quests()
	var story_quests: Array = all_quests.filter(func(q: QuestData) -> bool: return not q.is_repeatable)
	var tasks: Array = all_quests.filter(func(q: QuestData) -> bool: return q.is_repeatable)

	_quest_list.add_child(_section_label("Quests"))
	if story_quests.is_empty():
		_quest_list.add_child(_empty_label("No quests available."))
	else:
		for i in range(story_quests.size()):
			_quest_list.add_child(_build_quest_row(story_quests[i]))

	var sep := HSeparator.new()
	sep.custom_minimum_size = Vector2(0, 8)
	_quest_list.add_child(sep)

	_quest_list.add_child(_section_label("Tasks"))
	if tasks.is_empty():
		_quest_list.add_child(_empty_label("No tasks available."))
	else:
		for i in range(tasks.size()):
			_quest_list.add_child(_build_quest_row(tasks[i]))

	if _selected_quest == null or not QuestManager.is_quest_available(_selected_quest.id):
		if not all_quests.is_empty():
			_select_quest(all_quests[0])
		else:
			_clear_detail()


func _section_label(text: String) -> Label:
	var lbl := Label.new()
	lbl.text = text
	UIThemes.style_label(lbl, Constants.FONT_SIZE_NORMAL, Constants.COLOR_TEXT_HEADER)
	return lbl


func _empty_label(text: String) -> Label:
	var lbl := Label.new()
	lbl.text = text
	UIThemes.style_label(lbl, Constants.FONT_SIZE_SMALL, Constants.COLOR_TEXT_FADED)
	return lbl


func _build_quest_row(quest: QuestData) -> PanelContainer:
	var is_selected: bool = _selected_quest != null and _selected_quest.id == quest.id

	var card := PanelContainer.new()
	card.set_meta("quest_id", quest.id)
	card.custom_minimum_size = Vector2(0, 52)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_STOP

	var style := StyleBoxFlat.new()
	style.corner_radius_top_left = 4
	style.corner_radius_top_right = 4
	style.corner_radius_bottom_left = 4
	style.corner_radius_bottom_right = 4
	if is_selected:
		style.bg_color = Color(0.22, 0.18, 0.38)
		style.border_color = Color(0.5, 0.7, 1.0)
		style.border_width_left = 2
		style.border_width_right = 2
		style.border_width_top = 2
		style.border_width_bottom = 2
	else:
		style.bg_color = Color(0.16, 0.14, 0.26)
		style.border_color = Color(0.28, 0.24, 0.38)
		style.border_width_left = 1
		style.border_width_right = 1
		style.border_width_top = 1
		style.border_width_bottom = 1
	card.add_theme_stylebox_override("panel", style)

	var margin := MarginContainer.new()
	UIThemes.set_margins(margin, 10, 10, 8, 8)
	card.add_child(margin)

	var vbox := VBoxContainer.new()
	UIThemes.set_separation(vbox, 2)
	margin.add_child(vbox)

	var name_row := HBoxContainer.new()
	UIThemes.set_separation(name_row, 6)
	vbox.add_child(name_row)

	if quest.is_main_quest:
		var badge := Label.new()
		badge.text = "[M]"
		UIThemes.style_label(badge, Constants.FONT_SIZE_SMALL, Constants.COLOR_TEXT_IMPORTANT)
		name_row.add_child(badge)

	if quest.is_repeatable:
		var badge := Label.new()
		badge.text = "[T]"
		UIThemes.style_label(badge, Constants.FONT_SIZE_SMALL, Constants.COLOR_TEXT_EMPHASIS)
		name_row.add_child(badge)

	var name_lbl := Label.new()
	name_lbl.text = quest.display_name
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIThemes.style_label(name_lbl, Constants.FONT_SIZE_SMALL, Color.WHITE)
	name_row.add_child(name_lbl)

	if quest.reward_gold > 0:
		var gold_lbl := Label.new()
		gold_lbl.text = "%d g" % quest.reward_gold
		UIThemes.style_label(gold_lbl, Constants.FONT_SIZE_SMALL, Constants.COLOR_TEXT_IMPORTANT)
		name_row.add_child(gold_lbl)

	if not quest.description.is_empty():
		var desc_lbl := Label.new()
		desc_lbl.text = quest.description
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UIThemes.style_label(desc_lbl, Constants.FONT_SIZE_TINY, Constants.COLOR_TEXT_SECONDARY)
		vbox.add_child(desc_lbl)

	card.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_select_quest(quest)
	)
	return card


# === Detail Panel ===

func _select_quest(quest: QuestData) -> void:
	_selected_quest = quest
	_refresh_detail()
	_refresh_list_styles()


func _refresh_list_styles() -> void:
	for child in _quest_list.get_children():
		if not child is PanelContainer:
			continue
		var quest_id: String = child.get_meta("quest_id", "")
		var is_selected: bool = _selected_quest != null and _selected_quest.id == quest_id
		var style: StyleBoxFlat = child.get_theme_stylebox("panel") as StyleBoxFlat
		if not style:
			continue
		if is_selected:
			style.bg_color = Color(0.22, 0.18, 0.38)
			style.border_color = Color(0.5, 0.7, 1.0)
			style.border_width_left = 2
			style.border_width_right = 2
			style.border_width_top = 2
			style.border_width_bottom = 2
		else:
			style.bg_color = Color(0.16, 0.14, 0.26)
			style.border_color = Color(0.28, 0.24, 0.38)
			style.border_width_left = 1
			style.border_width_right = 1
			style.border_width_top = 1
			style.border_width_bottom = 1


func _refresh_detail() -> void:
	_clear_detail()
	if not _selected_quest:
		return

	var quest: QuestData = _selected_quest

	var title := Label.new()
	title.text = quest.display_name
	UIThemes.style_label(title, Constants.FONT_SIZE_HEADER, Constants.COLOR_TEXT_HEADER)
	_detail_panel.add_child(title)

	if quest.is_main_quest:
		var badge := Label.new()
		badge.text = "Main Quest"
		UIThemes.style_label(badge, Constants.FONT_SIZE_TINY, Constants.COLOR_TEXT_IMPORTANT)
		_detail_panel.add_child(badge)
	elif quest.is_repeatable:
		var badge := Label.new()
		badge.text = "Repeatable Task"
		UIThemes.style_label(badge, Constants.FONT_SIZE_TINY, Constants.COLOR_TEXT_EMPHASIS)
		_detail_panel.add_child(badge)

	if not quest.description.is_empty():
		var desc := Label.new()
		desc.text = quest.description
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UIThemes.style_label(desc, Constants.FONT_SIZE_SMALL, Constants.COLOR_TEXT_SECONDARY)
		_detail_panel.add_child(desc)

	_detail_panel.add_child(HSeparator.new())

	var obj_header := Label.new()
	obj_header.text = "Objectives"
	UIThemes.style_label(obj_header, Constants.FONT_SIZE_NORMAL, Constants.COLOR_TEXT_HEADER)
	_detail_panel.add_child(obj_header)

	for i in range(quest.objectives.size()):
		var obj: QuestObjective = quest.objectives[i]
		var row := HBoxContainer.new()
		UIThemes.set_separation(row, 6)
		_detail_panel.add_child(row)

		var bullet := Label.new()
		bullet.text = "•"
		UIThemes.style_label(bullet, Constants.FONT_SIZE_SMALL, Constants.COLOR_TEXT_FADED)
		row.add_child(bullet)

		var obj_lbl := Label.new()
		var text: String = obj.description if not obj.description.is_empty() else _default_objective_text(obj)
		if obj.target_count > 1:
			text += " (0/%d)" % obj.target_count
		obj_lbl.text = text
		obj_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		obj_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UIThemes.style_label(obj_lbl, Constants.FONT_SIZE_SMALL, Constants.COLOR_TEXT_PRIMARY)
		row.add_child(obj_lbl)

	if quest.reward_gold > 0 or quest.reward_xp > 0 or not quest.reward_items.is_empty():
		_detail_panel.add_child(HSeparator.new())
		var rew_header := Label.new()
		rew_header.text = "Rewards"
		UIThemes.style_label(rew_header, Constants.FONT_SIZE_NORMAL, Constants.COLOR_TEXT_HEADER)
		_detail_panel.add_child(rew_header)

		if quest.reward_gold > 0:
			var gold_lbl := Label.new()
			gold_lbl.text = "%d Gold" % quest.reward_gold
			UIThemes.style_label(gold_lbl, Constants.FONT_SIZE_SMALL, Constants.COLOR_TEXT_IMPORTANT)
			_detail_panel.add_child(gold_lbl)

		if quest.reward_xp > 0:
			var xp_lbl := Label.new()
			xp_lbl.text = "%d XP" % quest.reward_xp
			UIThemes.style_label(xp_lbl, Constants.FONT_SIZE_SMALL, Constants.COLOR_TEXT_EMPHASIS)
			_detail_panel.add_child(xp_lbl)

		for i in range(quest.reward_items.size()):
			var item: ItemData = quest.reward_items[i]
			var item_row := HBoxContainer.new()
			UIThemes.set_separation(item_row, 6)
			_detail_panel.add_child(item_row)
			if item.icon:
				var icon := TextureRect.new()
				icon.texture = item.icon
				icon.custom_minimum_size = Vector2(24, 24)
				icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				item_row.add_child(icon)
			var item_name := Label.new()
			item_name.text = item.display_name
			UIThemes.style_label(item_name, Constants.FONT_SIZE_SMALL, Constants.get_rarity_color(item.rarity))
			item_row.add_child(item_name)

	_accept_btn.text = "Accept Task" if quest.is_repeatable else "Accept Quest"
	_accept_btn.visible = true


func _clear_detail() -> void:
	for child in _detail_panel.get_children():
		child.queue_free()
	_accept_btn.visible = false


func _default_objective_text(obj: QuestObjective) -> String:
	match obj.objective_type:
		QuestObjective.ObjectiveType.KILL:         return "Defeat %s" % obj.target_id
		QuestObjective.ObjectiveType.KILL_ALL:     return "Clear all enemies"
		QuestObjective.ObjectiveType.COLLECT:      return "Collect %s" % obj.target_id
		QuestObjective.ObjectiveType.TALK_TO:      return "Talk to %s" % obj.target_id
		QuestObjective.ObjectiveType.REACH_LOCATION: return "Reach %s" % obj.target_id
		QuestObjective.ObjectiveType.DEFEAT_BOSS:  return "Defeat %s" % obj.target_id
		QuestObjective.ObjectiveType.SET_FLAG:     return "Complete task"
	return obj.target_id


# === Actions ===

func _on_accept_pressed() -> void:
	if not _selected_quest:
		return
	var quest: QuestData = _selected_quest
	QuestManager.accept_quest(quest.id)
	# Repeatable tasks auto-launch their dungeon from here.
	# Story quests (non-repeatable) are launched from the Travel Map instead.
	if quest.is_repeatable and not quest.dungeon_template.is_empty():
		_launch_task_dungeon(quest)


func _launch_task_dungeon(quest: QuestData) -> void:
	var template: String = quest.dungeon_template
	var authored_path: String = "res://data/dungeons/" + template + ".tres"
	if ResourceLoader.exists(authored_path):
		# Authored dungeon — ID is the template name; state persists across visits
		SceneManager.push_scene("res://scenes/dungeon/dungeon.tscn", {
			"dungeon_id": template,
			"quest_id": quest.id,
		})
		return
	# Procedural dungeon — generate fresh each run
	var dungeon_id: String = quest.id + "_" + str(Time.get_ticks_usec())
	var dungeon_data: DungeonData = _DungeonGenerator.generate(template, dungeon_id)
	if not dungeon_data:
		DebugLogger.log_error("Failed to generate dungeon for template: %s" % template, "GuildBoard")
		return
	DungeonManager.register_generated_dungeon(dungeon_data)
	SceneManager.push_scene("res://scenes/dungeon/dungeon.tscn", {
		"dungeon_id": dungeon_id,
		"quest_id": quest.id,
	})


func _on_quest_accepted(_quest_id: String) -> void:
	_selected_quest = null
	_refresh_quest_list()
	_clear_detail()


func receive_data(_data: Dictionary) -> void:
	_refresh_quest_list()


func _on_back() -> void:
	SceneManager.pop_scene()
