extends GutTest
## Quests page of the game menu (scenes/menus/camp/quests_page.gd).

const Menu = preload("res://scenes/menus/game_menu.gd")
const _CONTRACT := "bandit_toll"
const _STORY := "atalake_investigation"

var _menu: CanvasLayer
var _page: Control


func before_each() -> void:
	_close_tutorials()
	GameManager.new_game()
	GameManager.set_flag("tutorial_first_quest", true)
	_menu = load("res://scenes/menus/game_menu.tscn").instantiate()
	add_child_autofree(_menu)
	_open()


func after_each() -> void:
	_menu._close()
	_close_tutorials()
	get_tree().paused = false


func test_lists_every_quest_of_the_party() -> void:
	var count: int = QuestManager.get_active_quests().size() \
		+ QuestManager.get_available_quests().size() + QuestManager.get_completed_quests().size()
	assert_gt(count, 0)
	assert_eq(_page._rows.size(), count)
	assert_eq(_page._selected, 0)


func test_accepting_moves_the_quest_under_way() -> void:
	_choose(_CONTRACT)
	assert_eq(_page._action.text, "Accept")
	_page._action.pressed.emit()
	assert_true(QuestManager.is_quest_active(_CONTRACT))
	assert_eq(_chosen().id, _CONTRACT, "it stays selected")
	assert_eq(_chosen().state, Departures.State.ACTIVE)
	assert_eq(_page._selected, 0, "what is under way comes first")
	assert_false(_page._action.visible)


func test_a_quest_told_in_parts_shows_the_current_one() -> void:
	QuestManager.accept_quest(_STORY)
	_open()
	_choose(_STORY)
	var phase: QuestPhaseData = QuestManager.get_quest(_STORY).phases[0]
	assert_eq(_chosen().part, phase.display_name)
	assert_eq(_chosen().goals.size(), phase.objectives.size())


func test_a_reached_goal_is_ticked() -> void:
	QuestManager.accept_quest(_STORY)
	assert_eq(Departures.list_group(Departures.Group.STORY)[0].goals_done[0], false)
	GameManager.set_flag("quest_%s_p0_obj_0" % _STORY,
		QuestManager.get_active_objectives(_STORY)[0].target_count)
	_open()
	_choose(_STORY)
	assert_true(_chosen().goals_done[0])


func test_enter_does_nothing_on_a_quest_under_way() -> void:
	QuestManager.accept_quest(_CONTRACT)
	_open()
	_choose(_CONTRACT)
	watch_signals(EventBus)
	_page._act()
	assert_signal_not_emitted(EventBus, "quest_accepted")
	assert_signal_not_emitted(EventBus, "quest_completed")


func test_a_quest_done_meanwhile_shows_when_the_page_comes_back() -> void:
	_choose(_STORY)
	_menu._go_back()
	GameManager.set_flag("quest_%s_accepted" % _STORY, true)
	GameManager.set_flag("quest_%s_completed" % _STORY, true)
	_open()
	assert_eq(_chosen().id, _STORY)
	assert_eq(_chosen().state, Departures.State.DONE)


func test_up_and_down_go_round_the_quests() -> void:
	_page._move_selection(-1)
	assert_eq(_page._selected, _page._rows.size() - 1)
	_page._move_selection(1)
	assert_eq(_page._selected, 0)


func _open() -> void:
	if _menu._current_tab == Menu.Tab.QUESTS:
		_menu._go_back()
	_menu.open_tab(Menu.Tab.QUESTS)
	_page = _menu._views[Menu.Tab.QUESTS]


func _choose(quest_id: String) -> void:
	for i in range(_page._rows.size()):
		if _page._rows[i].departure.id == quest_id:
			_page._select(i)
	assert_eq(_chosen().id, quest_id)


func _chosen() -> Departures.Departure:
	return _page._rows[_page._selected].departure


func _close_tutorials() -> void:
	while TutorialManager.is_showing():
		TutorialManager._dismiss()
