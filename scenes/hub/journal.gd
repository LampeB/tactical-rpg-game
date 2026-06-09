extends Control
## Journal — upgraded quest log showing multi-phase quests as single entries
## with per-phase progress, dungeon exploration state, and investigation findings.
## Active and Completed tabs; quests are accepted from the Guild Board.

var _tab_active: Button
var _tab_completed: Button
var _content_scroll: ScrollContainer
var _content_list: VBoxContainer
var _current_tab: String = "active"

const _DungeonData = preload("res://scripts/resources/dungeon/dungeon_data.gd")


func _ready() -> void:
	_build_ui()
	_refresh()
	EventBus.quest_accepted.connect(func(_id: String) -> void: _refresh())
	EventBus.quest_progressed.connect(func(_id: String, _oi: int, _p: int, _t: int) -> void: _refresh())
	EventBus.quest_completed.connect(func(_id: String) -> void: _refresh())
	EventBus.quest_phase_advanced.connect(func(_id: String, _p: int) -> void: _refresh())


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("escape"):
		SceneManager.pop_scene()
		get_viewport().set_input_as_handled()


# === Build UI ===

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.10, 0.08, 0.18, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var root_margin := MarginContainer.new()
	root_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	UIThemes.set_margins(root_margin, 28, 28, 20, 20)
	add_child(root_margin)

	var root_vbox := VBoxContainer.new()
	UIThemes.set_separation(root_vbox, 14)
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
	title.text = "Journal"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIThemes.style_label(title, Constants.FONT_SIZE_TITLE, Constants.COLOR_TEXT_HEADER)
	title_bar.add_child(title)

	# Tab row
	var tab_row := HBoxContainer.new()
	UIThemes.set_separation(tab_row, 8)
	root_vbox.add_child(tab_row)

	_tab_active = _build_tab_button("Active", "active")
	_tab_completed = _build_tab_button("Completed", "completed")
	tab_row.add_child(_tab_active)
	tab_row.add_child(_tab_completed)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_row.add_child(spacer)

	# Scrollable content area
	_content_scroll = ScrollContainer.new()
	_content_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_vbox.add_child(_content_scroll)

	_content_list = VBoxContainer.new()
	_content_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIThemes.set_separation(_content_list, 14)
	_content_scroll.add_child(_content_list)

	_set_active_tab("active")


func _build_tab_button(label: String, tab_id: String) -> Button:
	var btn := Button.new()
	btn.text = label
	btn.toggle_mode = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.pressed.connect(func() -> void: _set_active_tab(tab_id))
	return btn


func _set_active_tab(tab_id: String) -> void:
	_current_tab = tab_id
	_tab_active.button_pressed = (tab_id == "active")
	_tab_completed.button_pressed = (tab_id == "completed")
	_refresh()


# === Refresh ===

func _refresh() -> void:
	for child in _content_list.get_children():
		child.queue_free()

	if _current_tab == "active":
		_populate_active()
	else:
		_populate_completed()


func _populate_active() -> void:
	var quests: Array = QuestManager.get_active_quests()
	if quests.is_empty():
		_content_list.add_child(_empty_label("No active quests. Visit the Guild Board to accept one."))
		return
	for i in range(quests.size()):
		_content_list.add_child(_build_active_entry(quests[i]))


func _populate_completed() -> void:
	var quests: Array = QuestManager.get_completed_quests()
	if quests.is_empty():
		_content_list.add_child(_empty_label("No completed quests yet."))
		return
	for i in range(quests.size()):
		_content_list.add_child(_build_completed_entry(quests[i]))


# === Entry Builders ===

func _build_active_entry(quest: QuestData) -> PanelContainer:
	var card := _make_card()

	var vbox := VBoxContainer.new()
	UIThemes.set_separation(vbox, 8)
	var margin := MarginContainer.new()
	UIThemes.set_margins(margin, 14, 14, 12, 12)
	margin.add_child(vbox)
	card.add_child(margin)

	# Header row: quest name + phase indicator
	var header_row := HBoxContainer.new()
	UIThemes.set_separation(header_row, 8)
	vbox.add_child(header_row)

	if quest.is_main_quest:
		var badge := Label.new()
		badge.text = "[INVESTIGATION]"
		UIThemes.style_label(badge, Constants.FONT_SIZE_TINY, Constants.COLOR_TEXT_IMPORTANT)
		header_row.add_child(badge)

	var name_lbl := Label.new()
	name_lbl.text = quest.display_name
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIThemes.style_label(name_lbl, Constants.FONT_SIZE_HEADER, Color.WHITE)
	header_row.add_child(name_lbl)

	if not quest.phases.is_empty():
		var phase_idx: int = QuestManager.get_quest_phase_index(quest.id)
		var phase_lbl := Label.new()
		phase_lbl.text = "Part %d / %d" % [phase_idx + 1, quest.phases.size()]
		UIThemes.style_label(phase_lbl, Constants.FONT_SIZE_SMALL, Constants.COLOR_TEXT_FADED)
		header_row.add_child(phase_lbl)

	vbox.add_child(HSeparator.new())

	# Multi-phase: show phase chain
	if not quest.phases.is_empty():
		_build_phase_chain(vbox, quest)
	else:
		_build_single_phase_objectives(vbox, quest)

	return card


func _build_phase_chain(vbox: VBoxContainer, quest: QuestData) -> void:
	var current_idx: int = QuestManager.get_quest_phase_index(quest.id)

	for pi in range(quest.phases.size()):
		var phase: QuestPhaseData = quest.phases[pi]
		var is_current: bool = pi == current_idx
		var is_past: bool = pi < current_idx

		var phase_vbox := VBoxContainer.new()
		UIThemes.set_separation(phase_vbox, 4)
		vbox.add_child(phase_vbox)

		# Phase title row
		var title_row := HBoxContainer.new()
		UIThemes.set_separation(title_row, 8)
		phase_vbox.add_child(title_row)

		var marker := Label.new()
		if is_past:
			marker.text = "✓"
			UIThemes.style_label(marker, Constants.FONT_SIZE_NORMAL, Color(0.4, 0.8, 0.4))
		elif is_current:
			marker.text = "▶"
			UIThemes.style_label(marker, Constants.FONT_SIZE_NORMAL, Color(0.6, 0.85, 1.0))
		else:
			marker.text = "○"
			UIThemes.style_label(marker, Constants.FONT_SIZE_NORMAL, Constants.COLOR_TEXT_FADED)
		title_row.add_child(marker)

		var phase_title := Label.new()
		phase_title.text = phase.display_name
		var title_color: Color = Color.WHITE if is_current else (Color(0.5, 0.7, 0.5) if is_past else Constants.COLOR_TEXT_FADED)
		UIThemes.style_label(phase_title, Constants.FONT_SIZE_NORMAL, title_color)
		title_row.add_child(phase_title)

		# Current phase: show description, objectives, and dungeon progress
		if is_current:
			if not phase.description.is_empty():
				var desc := Label.new()
				desc.text = phase.description
				desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				UIThemes.style_label(desc, Constants.FONT_SIZE_SMALL, Constants.COLOR_TEXT_SECONDARY)
				var desc_margin := MarginContainer.new()
				UIThemes.set_margins(desc_margin, 24, 0, 0, 0)
				desc_margin.add_child(desc)
				phase_vbox.add_child(desc_margin)

			_build_objectives_block(phase_vbox, quest.id, phase.objectives, 24)
			_build_dungeon_progress(phase_vbox, phase.dungeon_template, 24)

		# Past phase: show objectives as all ticked
		elif is_past:
			_build_past_objectives(phase_vbox, phase.objectives, 24)

		# Future phase: no detail shown


func _build_single_phase_objectives(vbox: VBoxContainer, quest: QuestData) -> void:
	if not quest.description.is_empty():
		var desc := Label.new()
		desc.text = quest.description
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UIThemes.style_label(desc, Constants.FONT_SIZE_SMALL, Constants.COLOR_TEXT_SECONDARY)
		vbox.add_child(desc)

	_build_objectives_block(vbox, quest.id, quest.objectives, 0)
	_build_dungeon_progress(vbox, quest.dungeon_template, 0)


func _build_objectives_block(parent: VBoxContainer, quest_id: String, objectives: Array, left_pad: int) -> void:
	if objectives.is_empty():
		return

	var phase_idx: int = QuestManager.get_quest_phase_index(quest_id)
	var quest: QuestData = QuestManager.get_quest(quest_id)
	var is_multi: bool = quest != null and not quest.phases.is_empty()

	var obj_header := Label.new()
	obj_header.text = "Objectives"
	UIThemes.style_label(obj_header, Constants.FONT_SIZE_SMALL, Constants.COLOR_TEXT_HEADER)
	var obj_margin := MarginContainer.new()
	UIThemes.set_margins(obj_margin, left_pad, 0, 0, 0)
	obj_margin.add_child(obj_header)
	parent.add_child(obj_margin)

	for oi in range(objectives.size()):
		var obj: QuestObjective = objectives[oi]
		var flag_key: String = "quest_%s_p%d_obj_%d" % [quest_id, phase_idx, oi] if is_multi else "quest_%s_obj_%d" % [quest_id, oi]
		var progress: int = GameManager.get_flag(flag_key, 0)
		var done: bool = progress >= obj.target_count

		var row := HBoxContainer.new()
		UIThemes.set_separation(row, 6)
		var row_margin := MarginContainer.new()
		UIThemes.set_margins(row_margin, left_pad + 8, 0, 0, 0)
		row_margin.add_child(row)
		parent.add_child(row_margin)

		var bullet := Label.new()
		bullet.text = "✓" if done else "•"
		UIThemes.style_label(bullet, Constants.FONT_SIZE_SMALL, Color(0.4, 0.8, 0.4) if done else Constants.COLOR_TEXT_FADED)
		row.add_child(bullet)

		var obj_text: String = obj.description if not obj.description.is_empty() else obj.target_id
		if obj.target_count > 1:
			obj_text += "  %d / %d" % [progress, obj.target_count]
		var obj_lbl := Label.new()
		obj_lbl.text = obj_text
		obj_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		obj_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UIThemes.style_label(obj_lbl, Constants.FONT_SIZE_SMALL,
			Color(0.5, 0.65, 0.5) if done else Constants.COLOR_TEXT_PRIMARY)
		row.add_child(obj_lbl)


func _build_past_objectives(parent: VBoxContainer, objectives: Array, left_pad: int) -> void:
	for i in range(objectives.size()):
		var obj: QuestObjective = objectives[i]
		var row := HBoxContainer.new()
		UIThemes.set_separation(row, 6)
		var row_margin := MarginContainer.new()
		UIThemes.set_margins(row_margin, left_pad + 8, 0, 0, 0)
		row_margin.add_child(row)
		parent.add_child(row_margin)

		var bullet := Label.new()
		bullet.text = "✓"
		UIThemes.style_label(bullet, Constants.FONT_SIZE_SMALL, Color(0.4, 0.7, 0.4))
		row.add_child(bullet)

		var obj_lbl := Label.new()
		obj_lbl.text = obj.description if not obj.description.is_empty() else obj.target_id
		obj_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UIThemes.style_label(obj_lbl, Constants.FONT_SIZE_SMALL, Color(0.45, 0.6, 0.45))
		row.add_child(obj_lbl)


func _build_dungeon_progress(parent: VBoxContainer, dungeon_template: String, left_pad: int) -> void:
	if dungeon_template.is_empty():
		return
	var dungeon_path: String = "res://data/dungeons/" + dungeon_template + ".tres"
	if not ResourceLoader.exists(dungeon_path):
		return

	var state: DungeonManager.DungeonState = DungeonManager.get_or_create_state(dungeon_template)
	if state.explored_room_ids.is_empty():
		return

	var dungeon_data: Resource = load(dungeon_path)
	var dd: _DungeonData = dungeon_data as _DungeonData
	var total_rooms: int = dd.rooms.size() if dd else 0
	var explored: int = state.explored_room_ids.size()

	var prog_margin := MarginContainer.new()
	UIThemes.set_margins(prog_margin, left_pad, 4, 0, 0)
	parent.add_child(prog_margin)

	var prog_vbox := VBoxContainer.new()
	UIThemes.set_separation(prog_vbox, 2)
	prog_margin.add_child(prog_vbox)

	var prog_header := Label.new()
	prog_header.text = "Exploration"
	UIThemes.style_label(prog_header, Constants.FONT_SIZE_SMALL, Constants.COLOR_TEXT_HEADER)
	prog_vbox.add_child(prog_header)

	var rooms_lbl := Label.new()
	rooms_lbl.text = "  Rooms explored: %d / %d" % [explored, total_rooms]
	UIThemes.style_label(rooms_lbl, Constants.FONT_SIZE_SMALL, Constants.COLOR_TEXT_SECONDARY)
	prog_vbox.add_child(rooms_lbl)

	if not state.current_room_id.is_empty():
		var last_lbl := Label.new()
		last_lbl.text = "  Last seen: %s" % state.current_room_id.replace("room_", "").replace("_", " ").capitalize()
		UIThemes.style_label(last_lbl, Constants.FONT_SIZE_SMALL, Constants.COLOR_TEXT_SECONDARY)
		prog_vbox.add_child(last_lbl)

	var clue_count: int = DungeonManager.collected_clue_ids.size()
	if clue_count > 0:
		var clue_lbl := Label.new()
		clue_lbl.text = "  Clues collected: %d" % clue_count
		UIThemes.style_label(clue_lbl, Constants.FONT_SIZE_SMALL, Constants.COLOR_TEXT_SECONDARY)
		prog_vbox.add_child(clue_lbl)


func _build_completed_entry(quest: QuestData) -> PanelContainer:
	var card := _make_card(true)

	var vbox := VBoxContainer.new()
	UIThemes.set_separation(vbox, 6)
	var margin := MarginContainer.new()
	UIThemes.set_margins(margin, 14, 14, 12, 12)
	margin.add_child(vbox)
	card.add_child(margin)

	var header_row := HBoxContainer.new()
	UIThemes.set_separation(header_row, 8)
	vbox.add_child(header_row)

	var done_lbl := Label.new()
	done_lbl.text = "✓"
	UIThemes.style_label(done_lbl, Constants.FONT_SIZE_NORMAL, Color(0.4, 0.8, 0.4))
	header_row.add_child(done_lbl)

	var name_lbl := Label.new()
	name_lbl.text = quest.display_name
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIThemes.style_label(name_lbl, Constants.FONT_SIZE_HEADER, Color(0.6, 0.75, 0.6))
	header_row.add_child(name_lbl)

	if not quest.description.is_empty():
		var desc := Label.new()
		desc.text = quest.description
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UIThemes.style_label(desc, Constants.FONT_SIZE_SMALL, Constants.COLOR_TEXT_FADED)
		vbox.add_child(desc)

	return card


# === Helpers ===

func _make_card(faded: bool = false) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.16, 0.13, 0.26) if not faded else Color(0.12, 0.10, 0.18)
	style.border_color = Color(0.35, 0.28, 0.50) if not faded else Color(0.22, 0.20, 0.30)
	style.border_width_left = 2
	style.border_width_right = 2
	style.border_width_top = 2
	style.border_width_bottom = 2
	style.corner_radius_top_left = 5
	style.corner_radius_top_right = 5
	style.corner_radius_bottom_left = 5
	style.corner_radius_bottom_right = 5
	card.add_theme_stylebox_override("panel", style)
	return card


func _empty_label(text: String) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UIThemes.style_label(lbl, Constants.FONT_SIZE_SMALL, Constants.COLOR_TEXT_FADED)
	return lbl


func receive_data(_data: Dictionary) -> void:
	_refresh()
