extends CanvasLayer
## What a special room offers, over the dungeon: its name, a few words and the
## answers. Add it to the tree, then call the show_*() of the room. Emits closed once
## answered.

signal closed(action: String, payload: Variant)

const _LEAVE := "leave"  ## also what Esc answers
const _PICK_PAYER := "pick_payer"
const _BACK := "back"
const _LEFT := 74.0
const _TITLE_TOP := 270.0
const _TITLE_ROOM := Vector2(900, 100)
const _TEXT_WIDTH := 800.0
const _ROW_ROOM := Vector2(760, 52)
const _NIGHT_WIDTH := 0.75  ## share of the screen

var _night: TextureRect = CampKit.side_shade(true)
var _brush := CubeBrush.new()
var _title: Label = null
var _text: Label = CampKit.label("", 26)
var _list := BrushList.new()
var _hints: Label = CampKit.hints_line()
var _deals: Array[BrushList.Answer] = []
var _payers: Array = []  ## names of the party, for a deal paid by one of them


func _ready() -> void:
	layer = 20
	var veil := ColorRect.new()  # also stops the clicks meant for the dungeon
	veil.color = Color(DesignTokens.INK, 0.45)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(veil)
	add_child(_night)
	_night.anchor_right = _NIGHT_WIDTH
	_brush.step = 15.0
	_brush.position = Vector2(-60, _TITLE_TOP + 6)
	add_child(_brush)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.position = Vector2(_LEFT, _TITLE_TOP + _TITLE_ROOM.y + DesignTokens.GAP_XXL)
	_text.size.x = _TEXT_WIDTH
	_text.custom_minimum_size.x = _TEXT_WIDTH
	add_child(_text)
	_list.row_room = _ROW_ROOM
	_list.name_room = 440.0
	_list.chosen.connect(_on_chosen)
	add_child(_list)
	add_child(_hints)


# =============================================================
# One call per kind of room
# =============================================================

func show_rest(room_name: String, heal_pct: float) -> void:
	_tell(room_name, "A place to rest weary bones.\nRestore %d%% of maximum HP." % int(heal_pct * 100))
	_offer([_answer("Rest", "rest"), _answer("Leave", _LEAVE)])


func show_cure(room_name: String) -> void:
	_tell(room_name, "A basin of clear, luminous water.\nAll curses afflicting the party will be lifted.")
	_offer([_answer("Cleanse", "cure"), _answer("Leave", _LEAVE)])


## can_leave: false while a BOSS room in the dungeon is still uncleared.
func show_exit(can_leave: bool, left_count: int = 0) -> void:
	if can_leave:
		_tell("Dungeon Exit", "The way out stands open.\nLeave the dungeon?" + _tell_left(left_count))
		_offer([_answer("Leave", "exit_leave"), _answer("Stay", _LEAVE)])
	else:
		_tell("Dungeon Exit", "A magical seal bars the way out.\nThe dungeon's master still lives.")
		_offer([_answer("Continue", _LEAVE)])


## Every room that is not hidden has been entered, and every fight won.
func show_explored(left_count: int = 0) -> void:
	_tell("Nothing left to explore",
		"The party has explored every room it found.\nLeave the dungeon now, or walk to its exit later."
		+ _tell_left(left_count))
	_offer([_answer("Leave", "exit_leave"), _answer("Stay", _LEAVE)])


## What lies in the rooms is lost once the party is out.
func _tell_left(count: int) -> String:
	if count == 0:
		return ""
	return "\n%d item%s left in the rooms will be lost." % [count, "" if count == 1 else "s"]


## Something to read (shrine results, cure results, deal feedback).
func show_info(title: String, desc: String) -> void:
	_tell(title, desc)
	_offer([_answer("Continue", _LEAVE)])


## Emits choice_selected with the picked index. No way out: event choices are commitments.
func show_choice(room_name: String, prompt: String, labels: Array) -> void:
	_tell(room_name, prompt)
	var answers: Array[BrushList.Answer] = []
	for i in range(labels.size()):
		answers.append(_answer(str(labels[i]), "choice_selected", i))
	_offer(answers)


func show_shrine(room_name: String) -> void:
	_tell(room_name, "An ancient shrine hums with power.\nPray and receive a blessing, or a curse.")
	_offer([_answer("Pray", "shrine"), _answer("Leave", _LEAVE)])


func show_vault(room_name: String, has_key: bool, is_empty: bool = false) -> void:
	var answers: Array[BrushList.Answer] = [_answer("Leave", _LEAVE)]
	if is_empty:
		_tell(room_name, "The vault has been emptied.")
	elif has_key:
		_tell(room_name, "The lock clicks open. Treasure awaits inside.")
		answers.push_front(_answer("Open the vault", "vault_open"))
	else:
		_tell(room_name, "A heavy door bars the way.\nYou need a key to open it.")
	_offer(answers)


## deals: Array of {item_name, cost_label, index, affordable, needs_char_pick}.
## squad_names: who can pay a deal that costs a stat.
func show_item_deal(room_name: String, deals: Array, squad_names: Array = []) -> void:
	_brush.color = DesignTokens.ENEMY
	_payers = squad_names
	_deals.clear()
	for i in range(deals.size()):
		var deal: Dictionary = deals[i]
		var index: int = deal.get("index", i)
		var is_personal: bool = deal.get("needs_char_pick", false) and not squad_names.is_empty()
		var answer: BrushList.Answer = _answer(deal.get("item_name", "???"), "deal_buy",
			{"index": index, "char_idx": 0})
		if is_personal:
			answer.action = _PICK_PAYER
		answer.note = deal.get("cost_label", "?")
		answer.is_open = deal.get("affordable", true)
		_deals.append(answer)
	_deals.append(_answer("Walk away", _LEAVE))
	_show_deals(room_name)


func _show_deals(room_name: String) -> void:
	_tell(room_name, "A hooded figure unrolls a contract written in red ink.\n\"Everything has a price. Will you pay it?\"\nThe prices you cannot pay are dim.")
	_offer(_deals)


func _ask_payer(deal: BrushList.Answer) -> void:
	_text.text = "%s, for %s.\nWho pays?" % [deal.text, deal.note]
	var answers: Array[BrushList.Answer] = []
	for i in range(_payers.size()):
		answers.append(_answer(str(_payers[i]), "deal_buy",
			{"index": deal.payload["index"], "char_idx": i}))
	answers.append(_answer("Back", _BACK))
	_offer(answers)


## npcs: Array of {id, display_name} Dictionaries.
func show_npc(room_name: String, npcs: Array) -> void:
	_tell(room_name, "A group of travellers has set up camp here.")
	var answers: Array[BrushList.Answer] = []
	for i in range(npcs.size()):
		var npc: Dictionary = npcs[i]
		var npc_id: String = npc.get("id", "")
		answers.append(_answer(npc.get("display_name", npc_id), "npc_select", npc_id))
	answers.append(_answer("Leave", _LEAVE))
	_offer(answers)


func show_challenge(room_name: String, desc: String) -> void:
	_tell(room_name, desc if not desc.is_empty() \
		else "A powerful enemy lurks here.\nFight for greater rewards, or walk away.")
	_offer([_answer("Fight", "challenge_fight"), _answer("Leave", _LEAVE)])


func show_cache(room_name: String, is_empty: bool = false) -> void:
	if is_empty:
		_tell(room_name, "The chests have already been looted.")
		_offer([_answer("Leave", _LEAVE)])
	else:
		_tell(room_name, "Several unlocked chests line the walls.")
		_offer([_answer("Loot", "cache_loot"), _answer("Leave", _LEAVE)])


func show_passage(room_name: String, target_name: String) -> void:
	_tell(room_name, "A magical sigil pulses on the floor.\nDestination: %s" % target_name)
	_offer([_answer("Step through", "passage_travel"), _answer("Leave", _LEAVE)])


# =============================================================
# Drawing and answering
# =============================================================

func _answer(text: String, action: String, payload: Variant = null) -> BrushList.Answer:
	return BrushList.Answer.new(text, action, payload)


func _tell(title: String, text: String) -> void:
	_text.text = text
	if _title and _title.text == title:
		return
	if _title:
		_title.queue_free()
	_title = CampKit.fitted_title(title, _TITLE_ROOM, 74)
	_title.add_theme_color_override("font_color", DesignTokens.on_brush(_brush.color))
	_title.position = Vector2(_LEFT, _TITLE_TOP)
	add_child(_title)
	var font_size: int = _title.get_theme_font_size("font_size")
	_brush.size = Vector2(CampKit.TITLE.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1,
		font_size).x + 230.0, _TITLE_ROOM.y - 14.0)
	_brush.visible = not title.is_empty()  # what is read after a choice has no title
	_brush.paint()
	CampKit.slide_in(_title, _LEFT, 240.0)


## The list comes under the text, whatever its length.
func _offer(answers: Array[BrushList.Answer]) -> void:
	_text.reset_size()
	var lines: int = _text.get_line_count()
	_list.position = Vector2(_LEFT - 24.0,
		_text.position.y + lines * _text.get_line_height() + DesignTokens.GAP_XXL)
	_list.offer(answers)
	_hints.text = "Arrows  choose     Enter  confirm"
	if _find_way_out() >= 0:
		_hints.text += "     Esc  %s" % answers[_find_way_out()].text.to_lower()


func _find_way_out() -> int:
	for i in range(_list.answers.size()):
		if _list.answers[i].action in [_LEAVE, _BACK]:
			return i
	return -1


func _on_chosen(index: int) -> void:
	var answer: BrushList.Answer = _list.answers[index]
	match answer.action:
		_PICK_PAYER:
			_ask_payer(answer)
		_BACK:
			_show_deals(_title.text)
		_:
			_list.clear()  # answered once
			closed.emit(answer.action, answer.payload)
			queue_free()


## Esc never opens the game menu over a room.
func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("escape"):
		return
	get_viewport().set_input_as_handled()
	if _find_way_out() >= 0:
		_on_chosen(_find_way_out())
