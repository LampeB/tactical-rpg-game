extends GutTest
## Answering: the list on brush strokes, the panels of the dungeon rooms, the dialogues
## and what is written over the world.

const _RoomPanel := preload("res://scenes/dungeon_world/dungeon_room_panel.gd")
const _Dialogue := preload("res://scenes/dialogue/dialogue_ui.tscn")

var _panel: CanvasLayer
var _talk: Control


func before_each() -> void:
	GameManager.new_game()
	while TutorialManager.is_showing():
		TutorialManager._dismiss()
	_panel = null
	_talk = null


func after_each() -> void:
	if is_instance_valid(_panel):
		_panel.free()
	if is_instance_valid(_talk):
		_talk.free()


func _press(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	get_viewport().push_input(event)


## Lets the time to read a list pass.
func _read_and_accept(list: BrushList) -> void:
	list._offered_at -= BrushList._READING_MSEC
	_press("ui_accept")


func _open_panel() -> CanvasLayer:
	_panel = _RoomPanel.new()
	add_child(_panel)
	watch_signals(_panel)
	return _panel


func _talk_to(npc_id: String) -> Control:
	_talk = _Dialogue.instantiate()
	add_child(_talk)
	_talk.receive_data({"npc_id": npc_id})
	return _talk


func _texts(list: BrushList) -> Array:
	return list.answers.map(func(answer: BrushList.Answer) -> String: return answer.text)


# =============================================================
# Room panels
# =============================================================

func test_enter_answers_the_selected_line() -> void:
	_open_panel().show_rest("Quiet room", 0.5)
	_read_and_accept(_panel._list)
	assert_signal_emitted_with_parameters(_panel, "closed", ["rest", null])


func test_esc_leaves_a_room() -> void:
	_open_panel().show_shrine("Shrine")
	_press("escape")
	assert_signal_emitted_with_parameters(_panel, "closed", ["leave", null])


func test_an_event_must_be_answered() -> void:
	_open_panel().show_choice("Crossroads", "Which way?", ["Left", "Right"])
	_press("escape")
	assert_signal_not_emitted(_panel, "closed")
	_press("ui_down")
	_read_and_accept(_panel._list)
	assert_signal_emitted_with_parameters(_panel, "closed", ["choice_selected", 1])


func test_a_deal_paid_by_a_hero_asks_who() -> void:
	_open_panel().show_item_deal("Bargain", [
		{"item_name": "Axe", "cost_label": "-5 Max HP", "index": 2, "needs_char_pick": true}],
		["Kael", "Lyra"])
	_read_and_accept(_panel._list)
	assert_eq(_texts(_panel._list), ["Kael", "Lyra", "Back"])
	_press("escape")
	assert_eq(_texts(_panel._list), ["Axe", "Walk away"], "Esc goes back to the deals")
	_read_and_accept(_panel._list)
	_press("ui_down")
	_read_and_accept(_panel._list)
	assert_signal_emitted_with_parameters(_panel, "closed", ["deal_buy", {"index": 2, "char_idx": 1}])


func test_a_price_out_of_reach_cannot_be_signed() -> void:
	_open_panel().show_item_deal("Bargain", [
		{"item_name": "Axe", "cost_label": "150 G", "index": 0, "affordable": false}])
	_read_and_accept(_panel._list)
	assert_signal_not_emitted(_panel, "closed")


func test_a_locked_vault_only_lets_leave() -> void:
	_open_panel().show_vault("Vault", false)
	assert_eq(_texts(_panel._list), ["Leave"])


func test_the_second_click_of_a_double_click_is_no_answer() -> void:
	_open_panel().show_rest("Quiet room", 0.5)
	_panel._list._rows[0].pointed.emit()
	assert_signal_not_emitted(_panel, "closed")
	_panel._list._offered_at -= BrushList._READING_MSEC
	_panel._list._rows[1].pointed.emit()
	assert_signal_emitted_with_parameters(_panel, "closed", ["leave", null])


# =============================================================
# Dialogues
# =============================================================

func test_the_words_come_letter_by_letter_and_a_press_ends_them() -> void:
	_talk_to("weaver")
	assert_true(_talk._is_typing)
	_press("interact")
	assert_false(_talk._is_typing)
	assert_eq(_talk._words.visible_characters, -1)
	assert_true(_talk._list.answers.is_empty(), "another line comes first")


func test_the_answers_come_with_the_last_words() -> void:
	_talk_to("weaver")
	for i in range(3):
		_press("interact")
	assert_eq(_talk._list.answers.size(), 3)


func test_a_gift_goes_to_the_stash() -> void:
	_talk_to("weaver")
	var before: int = GameManager.party.stash.size()
	_talk._give_item("spatial_rune")
	assert_eq(GameManager.party.stash.size(), before + 1)
	assert_string_contains(_talk._toast.text, "in the stash")


func test_a_full_stash_is_told() -> void:
	_talk_to("weaver")
	while GameManager.party.add_to_stash(ItemDatabase.get_item("potion_common")):
		pass
	_talk._give_item("spatial_rune")
	assert_eq(_talk._toast.text, "The stash is full")


func test_the_weaver_tells_where_the_runes_are_and_gives_none() -> void:
	_talk_to("weaver")
	var ids: Array[String] = []
	for conversation in _talk._npc.conversations:
		ids.append(conversation.id)
		for choice in conversation.choices:
			assert_false(choice.action.begins_with("give_item"), choice.text)
	assert_has(ids, "about_runes")


func test_the_weaver_makes_a_pack_for_gold_and_runes() -> void:
	_talk_to("weaver")
	GameManager.gold = 100000
	for i in range(30):
		GameManager.party.add_to_stash(ItemDatabase.get_item("spatial_rune"))
	_talk._offer_packs()
	assert_eq(_talk._list.answers[-1].text, "Never mind")
	var answer: BrushList.Answer = _talk._list.answers[0]
	assert_true(answer.is_open)
	var hero: CharacterData = GameManager.party.roster[answer.payload]
	var before: int = GameManager.party.get_or_init_backpack_state(hero).get("tier", 0)
	_read_and_accept(_talk._list)
	assert_eq(GameManager.party.get_or_init_backpack_state(hero).get("tier", 0), before + 1)
	assert_lt(GameManager.gold, 100000)


func test_without_gold_no_pack() -> void:
	_talk_to("weaver")
	GameManager.gold = 0
	_talk._offer_packs()
	for i in range(_talk._list.answers.size() - 1):
		assert_false(_talk._list.answers[i].is_open)


func test_the_doctor_raises_the_fallen_one_by_one() -> void:
	_talk_to("doctor")
	GameManager.gold = 1
	var tree: PassiveTreeData = PassiveTreeDatabase.get_passive_tree()
	var squad: Array = GameManager.party.squad
	GameManager.party.set_current_hp(squad[0], 0, tree)
	GameManager.party.set_current_hp(squad[1], 0, tree)
	_talk._offer_to_raise()
	assert_eq(_talk._list.answers.size(), 3)
	_read_and_accept(_talk._list)
	assert_gt(GameManager.party.get_current_hp(squad[0]), 0)
	assert_eq(_talk._list.answers.size(), 2, "one left, and Done")
	assert_false(_talk._list.answers[0].is_open, "no gold left")


func test_healing_does_not_raise_the_fallen() -> void:
	_talk_to("doctor")
	var tree: PassiveTreeData = PassiveTreeDatabase.get_passive_tree()
	var party: Party = GameManager.party
	party.set_current_hp(party.squad[0], 0, tree)
	party.set_current_hp(party.squad[1], 1, tree)
	_talk._heal_party()
	assert_eq(party.get_current_hp(party.squad[0]), 0)
	assert_eq(party.get_current_hp(party.squad[1]), party.get_max_hp(party.squad[1], tree))


func test_an_answer_leads_to_its_conversation() -> void:
	_talk_to("weaver")
	var choice := DialogueChoice.new()
	choice.next_conversation_id = _talk._npc.conversations[-1].id
	_talk._on_choice_selected(choice)
	assert_eq(_talk._conversation, _talk._npc.conversations[-1])
	assert_true(_talk._is_typing)


func test_esc_ends_the_dialogue() -> void:
	_talk_to("weaver")
	watch_signals(EventBus)
	_press("escape")
	assert_signal_emitted_with_parameters(EventBus, "dialogue_ended", ["weaver"])


func test_nothing_is_answered_too_early_or_while_leaving() -> void:
	_open_panel().show_rest("Quiet room", 0.5)
	_press("ui_accept")
	assert_signal_not_emitted(_panel, "closed")
	SceneManager._is_transitioning = true
	_read_and_accept(_panel._list)
	SceneManager._is_transitioning = false
	assert_signal_not_emitted(_panel, "closed")
	_press("ui_accept")
	_press("ui_accept")
	assert_signal_emit_count(_panel, "closed", 1)


func test_every_line_fits_with_the_largest_text() -> void:
	var before: float = UIThemes.font_scale
	UIThemes.font_scale = 1.4
	_talk_to("weaver")
	var npcs: Array = NpcDatabase.get_all_npcs()
	for i in range(npcs.size()):
		var npc: NpcData = npcs[i]
		for conversation in npc.conversations:
			for line in conversation.lines:
				_talk._write(line.text)
				assert_lte(_talk._words.get_content_height(), int(_talk._words.size.y), line.text)
	UIThemes.font_scale = before


func test_what_is_read_after_a_choice_has_no_empty_title() -> void:
	_open_panel().show_info("", "The ledger is burnt.")
	assert_false(_panel._brush.visible)


func test_everyone_who_talks_can_be_shown() -> void:
	var npc_ids: Array[String] = ["weaver", "hermit", "doctor"]
	for npc_id in npc_ids:
		_talk_to(npc_id)
		assert_eq(_talk._name.text, NpcDatabase.get_npc(npc_id).display_name)
		assert_eq(_talk._stage._cart.visible, npc_id != "weaver", "a stall takes the place of the cart")
		_talk.free()


# =============================================================
# Over the world
# =============================================================

func test_the_prompt_tells_the_key_and_the_place() -> void:
	var hud := WorldHud.new()
	add_child_autofree(hud)
	assert_false(hud.is_prompting())
	hud.show_prompt("Merchant")
	assert_true(hud.is_prompting())
	assert_eq(hud.get_prompt(), "%s Merchant" % InputManager.get_action_key_name("interact"))
	hud.hide_prompt()
	assert_false(hud.is_prompting())
