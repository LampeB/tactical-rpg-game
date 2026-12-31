extends Control
## A conversation at the camp: who speaks stands behind their counter, their words come
## at the bottom, the answers on brush strokes on the right.
## receive_data({npc_id}) picks the conversation of the moment.

const _LETTERS_PER_SECOND := 60.0
const _BURN_TIME := 0.6
const _NIGHT_TOP := 0.45  ## share of the screen
const _LEFT := 74.0
const _WORDS_TOP := -230.0  ## from the bottom, like the rest
const _WORDS_WIDTH := 980.0
const _WORDS_SIZE := 27
const _SMALLEST_WORDS := 20
const _NAME_ROOM := Vector2(760, 72)
const _LIST_LEFT := 1390.0
const _LIST_BOTTOM := -90.0
const _ROW_ROOM := Vector2(690, 52)
const _ANSWER_WIDTH := 600.0
const _HERO_WIDTH := 190.0  ## the rest of the line is for the price
const _RAISE_PRICE := 1  ## gold for each fallen hero

const _TAKE_LINE := "Come closer. Who is it for?"
const _RAISE := "raise"
const _UPGRADE := "upgrade"
const _DONE := "done"
const _GREET := "greet"

var _npc: NpcData = null
var _conversation: DialogueConversation = null
var _line_index: int = 0
var _is_typing: bool = false
var _letters: float = 0.0

var _stage := CampStage.new()
var _name_brush := CubeBrush.new()
var _name: Label = null
var _words := RichTextLabel.new()
var _list := BrushList.new()
var _hints: Label = CampKit.hints_line()
var _gold: Label = CampKit.gold_label()
var _toast := CampToast.new()
var _burn := CubeBurn.new()


func _ready() -> void:
	_add_layer(_stage)
	_add_night()
	var bottom := Control.new()  # everything below is placed from the bottom left corner
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bottom)
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_add_words(bottom)
	_list.row_room = _ROW_ROOM
	_list.chosen.connect(_on_chosen)
	bottom.add_child(_list)
	add_child(_hints)
	_gold.visible = false
	add_child(_gold)
	add_child(_toast)
	_add_layer(_burn)


## Who speaks, and what they say.
func _add_words(bottom: Control) -> void:
	_name_brush.step = 11.0
	_name_brush.position = Vector2(-60, _WORDS_TOP - _NAME_ROOM.y - 4)
	bottom.add_child(_name_brush)
	_name = CampKit.title("", 52, DesignTokens.on_brush(_name_brush.color))
	_name.position = Vector2(_LEFT, _WORDS_TOP - _NAME_ROOM.y - 16)
	bottom.add_child(_name)
	_words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_words.scroll_active = false
	_words.bbcode_enabled = true
	_words.position = Vector2(_LEFT, _WORDS_TOP + DesignTokens.GAP_M)
	_words.size = Vector2(_WORDS_WIDTH, -_WORDS_TOP - 70.0)
	_words.add_theme_font_override("normal_font", CampKit.READING)
	_words.add_theme_color_override("default_color", DesignTokens.BONE)
	bottom.add_child(_words)


func _add_layer(layer: Control) -> void:
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layer)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Night rises from the bottom, under the words.
func _add_night() -> void:
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color(DesignTokens.INK, 0.0), Color(DesignTokens.INK, 0.92)])
	ramp.set_offset(1, 0.6)
	var texture := GradientTexture2D.new()
	texture.gradient = ramp
	texture.fill_to = Vector2(0, 1)
	var night := TextureRect.new()
	night.texture = texture
	night.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_add_layer(night)
	night.anchor_top = _NIGHT_TOP


func receive_data(data: Dictionary) -> void:
	var npc_id: String = data.get("npc_id", "")
	_npc = NpcDatabase.get_npc(npc_id)
	if not _npc:
		DebugLogger.log_warn("DialogueUI: NPC not found: %s" % npc_id, "Dialogue")
		SceneManager.pop_scene()
		return
	var conv: DialogueConversation = _find_first_valid_conversation()
	if not conv:
		DebugLogger.log_warn("DialogueUI: No valid conversation for %s" % npc_id, "Dialogue")
		SceneManager.pop_scene()
		return
	_name.text = _npc.display_name
	_name.reset_size()
	_name_brush.size = Vector2(_name.size.x + 200.0, _NAME_ROOM.y - 6)
	_name_brush.paint()
	_set_stage(npc_id)
	_burn.reveal(_BURN_TIME)
	_show_conversation(conv)


func _set_stage(npc_id: String) -> void:
	if GameManager.party:
		_stage.set_squad(GameManager.party.squad)
	if CampStage.has_counter(npc_id):
		_stage.set_counter(npc_id)
		_stage.cut(CampStage.COUNTER)
	else:
		_stage.cut(CampStage.WIDE)


# === Conversation logic ===

func _find_first_valid_conversation() -> DialogueConversation:
	for conv in _npc.conversations:
		if conv.condition_flag.is_empty():
			return conv
		var flag_value: Variant = GameManager.get_flag(conv.condition_flag)
		# Type-safe comparison to avoid bool/int mismatch errors
		if typeof(flag_value) == typeof(conv.condition_value) and flag_value == conv.condition_value:
			return conv
	return null


func _find_conversation_by_id(conv_id: String) -> DialogueConversation:
	for conv in _npc.conversations:
		if conv.id == conv_id:
			return conv
	DebugLogger.log_warn("Conversation not found: %s" % conv_id, "Dialogue")
	return null


## An empty or unknown id ends the dialogue.
func _go_to(conv_id: String) -> void:
	var next: DialogueConversation = _find_conversation_by_id(conv_id) if not conv_id.is_empty() else null
	if next:
		_show_conversation(next)
	else:
		_end_dialogue()


func _show_conversation(conv: DialogueConversation) -> void:
	_conversation = conv
	_line_index = 0
	_clear_answers()
	_show_next_line()


func _show_next_line() -> void:
	if _line_index >= _conversation.lines.size():
		_on_all_lines_done()
		return
	_type(_conversation.lines[_line_index].text)
	_line_index += 1


# === Words, letter by letter ===

func _type(text: String) -> void:
	_write(text)
	_letters = 0.0
	_words.visible_characters = 0
	_is_typing = true
	_hints.text = "%s, Enter or click  go on     Esc  leave" % InputManager.get_action_key_name("interact")


## A long line gets smaller letters rather than being cut at the bottom.
func _write(text: String) -> void:
	_words.text = text
	var font_size: int = UIThemes.scaled_font_size(_WORDS_SIZE)
	_words.add_theme_font_size_override("normal_font_size", font_size)
	while _words.get_content_height() > _words.size.y and font_size > _SMALLEST_WORDS:
		font_size -= 1
		_words.add_theme_font_size_override("normal_font_size", font_size)


func _process(delta: float) -> void:
	if not _is_typing:
		return
	_letters += delta * _LETTERS_PER_SECOND
	_words.visible_characters = int(_letters)
	if _letters >= _words.get_total_character_count():
		_finish_line()


## The answers come with the last words.
func _finish_line() -> void:
	_is_typing = false
	_words.visible_characters = -1
	if _line_index >= _conversation.lines.size() and not _conversation.choices.is_empty():
		_show_choices()


# === Input ===

func _input(event: InputEvent) -> void:
	if SceneManager.is_transitioning():
		return
	if event.is_action_pressed("escape"):
		get_viewport().set_input_as_handled()
		_end_dialogue()
		return
	var click: InputEventMouseButton = event as InputEventMouseButton
	var is_click: bool = click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT
	if is_click and not _list.answers.is_empty():
		return  # for the answers
	var key: InputEventKey = event as InputEventKey
	var is_space: bool = key != null and key.pressed and not key.echo and key.keycode == KEY_SPACE
	if not (is_click or is_space or event.is_action_pressed("interact") or event.is_action_pressed("ui_accept")):
		return
	get_viewport().set_input_as_handled()
	if _is_typing:
		_finish_line()
	elif not _list.answers.is_empty():
		_list.choose()
	else:
		_show_next_line()


# === End of conversation ===

func _on_all_lines_done() -> void:
	if _conversation.choices.is_empty():
		_go_to(_conversation.auto_next_id)
	else:
		_show_choices()


func _end_dialogue() -> void:
	EventBus.dialogue_ended.emit(_npc.id)
	SceneManager.pop_scene()


# === Answers ===

func _show_choices() -> void:
	_list.name_room = _ANSWER_WIDTH
	var answers: Array[BrushList.Answer] = []
	for choice in _conversation.choices:
		answers.append(BrushList.Answer.new(choice.text, "", choice))
	_offer(answers)


func _offer(answers: Array[BrushList.Answer]) -> void:
	_list.offer(answers)
	_list.position = Vector2(_LIST_LEFT, _LIST_BOTTOM - _list.get_height())
	_hints.text = "Arrows  choose     Enter  confirm     Esc  leave"


func _clear_answers() -> void:
	_list.clear()
	_gold.visible = false


func _on_chosen(index: int) -> void:
	var answer: BrushList.Answer = _list.answers[index]
	match answer.action:
		_RAISE:
			_raise_hero(answer.payload)
		_UPGRADE:
			_upgrade_pack(answer.payload)
		_DONE:
			_end_dialogue()
		_GREET:
			_go_to("greeting")
		_:
			_on_choice_selected(answer.payload)


func _on_choice_selected(choice: DialogueChoice) -> void:
	if not choice.set_flag.is_empty():
		GameManager.set_flag(choice.set_flag, choice.set_flag_value)
	var parts: PackedStringArray = choice.action.split(":", true, 1)
	var target: String = parts[1] if parts.size() > 1 else ""
	match parts[0]:
		"heal_party":
			_heal_party()
		"resurrect_party":
			_offer_to_raise()
		"respawn_enemies":
			_respawn_enemies()
		"unlock_backpack_tier":
			_offer_packs()
		"give_item":
			_give_item(target)
			_go_to(choice.next_conversation_id)
		"accept_quest":
			QuestManager.accept_quest(target)
			_go_to(choice.next_conversation_id)
		"complete_quest":
			QuestManager.complete_quest(target)
			_go_to(choice.next_conversation_id)
		"open_shop":
			_leave_for("res://scenes/shop/shop_ui.tscn", {"shop_id": target})
		"open_crafting":
			_leave_for("res://scenes/crafting/crafting_ui.tscn", {"station_id": target})
		"open_party_management":
			_leave_for("res://scenes/party_management/party_management_ui.tscn", {})
		"end":
			_end_dialogue()
		_:
			_go_to(choice.next_conversation_id)


## Replaces the dialogue: leaving the next screen goes back to the world at once.
func _leave_for(scene: String, data: Dictionary) -> void:
	EventBus.dialogue_ended.emit(_npc.id)
	SceneManager.replace_scene(scene, data)


func _give_item(item_id: String) -> void:
	var item: ItemData = ItemDatabase.get_item(item_id)
	if item == null or GameManager.party == null:
		return
	var place: String = GameManager.receive_item(item)
	if not place.is_empty():
		_toast.say("%s: %s" % [item.display_name, place])
		DebugLogger.log_info("Dialogue gave item: %s" % item_id, "Dialogue")
	else:
		_toast.say("The stash is full")
		DebugLogger.log_warn("No room in the stash for: %s" % item_id, "Dialogue")


## One line of its own, after which the dialogue ends.
func _say_last(text: String) -> void:
	var line := DialogueLine.new()
	line.speaker_npc_id = _npc.id if _npc else ""
	line.text = text
	var conv := DialogueConversation.new()
	conv.lines.append(line)
	_show_conversation(conv)


## A list that spends gold, with what is left in the corner.
func _offer_trade(answers: Array[BrushList.Answer]) -> void:
	_write(_TAKE_LINE)
	_list.name_room = _HERO_WIDTH
	_gold.text = "%d gold" % GameManager.gold
	_gold.visible = true
	_offer(answers)


# === Doctor ===

func _heal_party() -> void:
	var tree: PassiveTreeData = PassiveTreeDatabase.get_passive_tree()
	var party: Party = GameManager.party
	var ids: Array = party.roster.keys()
	for i in range(ids.size()):
		var id: String = ids[i]
		if party.get_current_hp(id) > 0:  # healing does not raise the fallen
			party.set_current_hp(id, party.get_max_hp(id, tree), tree)
			party.set_current_mp(id, party.get_max_mp(id, tree), tree)
	_say_last("Your wounds have been tended. Go in peace.")


func _get_fallen() -> Array[String]:
	var fallen: Array[String] = []
	var ids: Array = GameManager.party.roster.keys()
	for i in range(ids.size()):
		var id: String = ids[i]
		if GameManager.party.get_current_hp(id) <= 0:
			fallen.append(id)
	return fallen


func _offer_to_raise() -> void:
	var fallen: Array[String] = _get_fallen()
	if fallen.is_empty():
		_say_last("All of your companions are alive and well. No resurrection needed.")
		return
	var answers: Array[BrushList.Answer] = []
	for id in fallen:
		var hero: CharacterData = GameManager.party.roster[id]
		var answer := BrushList.Answer.new(hero.display_name, _RAISE, id)
		answer.note = "%d gold" % _RAISE_PRICE
		answer.is_open = GameManager.gold >= _RAISE_PRICE
		answers.append(answer)
	answers.append(BrushList.Answer.new("Done", _DONE))
	_offer_trade(answers)


func _raise_hero(id: String) -> void:
	if not GameManager.spend_gold(_RAISE_PRICE):
		return
	var tree: PassiveTreeData = PassiveTreeDatabase.get_passive_tree()
	var party: Party = GameManager.party
	party.set_current_hp(id, party.get_max_hp(id, tree), tree)
	party.set_current_mp(id, party.get_max_mp(id, tree), tree)
	_toast.say("%s stands again" % party.roster[id].display_name)
	if _get_fallen().is_empty():
		_say_last("They are all on their feet. Go in peace.")
	else:
		_offer_to_raise()


# === Weaver ===

func _offer_packs() -> void:
	var heroes: Array = GameManager.party.get_full_roster() if GameManager.party else []
	if heroes.is_empty():
		_say_last("You have no companions to upgrade.")
		return
	var runes: int = GameManager.party.count_runes()
	var answers: Array[BrushList.Answer] = []
	for i in range(heroes.size()):
		var hero: CharacterData = heroes[i]
		if not hero.backpack_tiers.is_empty():
			answers.append(_make_pack_answer(hero, runes))
	answers.append(BrushList.Answer.new("Never mind", _GREET))
	_offer_trade(answers)
	_gold.text += ", %d spatial rune%s" % [runes, "" if runes == 1 else "s"]


func _make_pack_answer(hero: CharacterData, runes: int) -> BrushList.Answer:
	var tier: int = GameManager.party.get_or_init_backpack_state(hero).get("tier", 0)
	var answer := BrushList.Answer.new(hero.display_name, _UPGRADE, hero.id)
	if tier + 1 >= hero.backpack_tiers.size():
		answer.note = "tier %d, the finest pack" % (tier + 1)
		answer.is_open = false
		return answer
	var next: BackpackTierConfig = hero.backpack_tiers[tier + 1]
	answer.note = "to tier %d: %d gold, %d rune%s" % [tier + 2, next.unlock_gold_cost, next.unlock_rune_count,
		"" if next.unlock_rune_count == 1 else "s"]
	answer.is_open = GameManager.gold >= next.unlock_gold_cost and runes >= next.unlock_rune_count
	return answer


func _upgrade_pack(id: String) -> void:
	var result: Dictionary = GameManager.unlock_tier_for_character(id)
	if result.ok:
		var hero: CharacterData = GameManager.party.roster[id]
		_say_last("It is done. %s's pack has ascended to Tier %d." % [hero.display_name, result.new_tier])
	else:
		_say_last("I cannot forge a finer vessel. %s" % result.reason)


# === Hunter actions ===

func _respawn_enemies() -> void:
	var cleared: int = 0
	var keys_to_remove: Array[String] = []
	var flags: Array = GameManager.story_flags.keys()
	for i in range(flags.size()):
		var flag_key: String = flags[i]
		if flag_key.begins_with("defeated_enemy_"):
			keys_to_remove.append(flag_key)
	for key in keys_to_remove:
		GameManager.story_flags.erase(key)
		cleared += 1
	DebugLogger.log_info("Hunter respawned enemies — cleared %d flags" % cleared, "Dialogue")
	if cleared > 0:
		_say_last("The beasts stir once more. %d creatures will roam the wilds again when you return." % cleared)
	else:
		_say_last("The wilds are already teeming. There is nothing to drive out.")
