class_name CommandMenu
extends Control
## What the hero can do, on the left of their model: big words on brush strokes, then the
## list of weapons, spells or potions. What is aimed at is told in the bottom left corner,
## out of the way of the battlefield. The host tells when to show it.

signal action_chosen(action_type: int, skill: SkillData, target_type: int, item: ItemData)
signal category_selected(action_type: int)  ## an action is opened
signal weapon_attack_chosen(weapon: ItemData)
signal category_hovered(action_type: int)  ## the cursor or the keys came to an action
signal category_unhovered(action_type: int)
signal returned_to_root()  ## back to the first list
signal skill_hovered(skill: SkillData)
signal weapon_hovered(weapon: ItemData)
signal submenu_unhovered()

enum Page { CLOSED, ROOT, LIST, AIM }

const _WORDS: Array[Array] = [
	[Enums.CombatAction.ATTACK, "Attack"], [Enums.CombatAction.SKILL, "Spells"],
	[Enums.CombatAction.ITEM, "Items"], [Enums.CombatAction.DEFEND, "Defend"],
	[Enums.CombatAction.FLEE, "Flee"],
]
const _WORD_ROOM := Vector2(330, 64)
const _WORD_SIZE := 52
const _WORD_STEP := 62.0
const _WORD_LEAN := 13.0  ## each word starts a little further right than the one above
const _LINE_ROOM := Vector2(510, 50)
const _LINE_SIZE := 34
const _LINES_SHOWN := 7
const _WORDS_GAP := 210.0  ## from the middle of the hero to the end of the words
const _LIST_GAP := 200.0  ## and to the end of a list
const _MIDDLE_RISE := 40.0  ## the menu stands a little over the middle of the hero
const _CORNER := Vector2(74, 66)  ## bottom left margins of what is aimed
const _EDGE := 40.0
const _NAME_HEIGHT := 78.0
const _NOTE_HEIGHT := 46.0  ## under the name of what is aimed
const _DETAIL_GAP := 14.0  ## under a list
const _DETAIL_WIDTH := 440.0
const _FLEE_ASK := "Once more to flee"
const _READING_MSEC := 400  ## a double click has not read the question


## One line of the weapons, spells or items.
class Choice:
	var name: String
	var note: String
	var about: String
	var usable: bool = true
	var weapon: ItemData
	var skill: SkillData
	var item: ItemData


## Where the camera shows the hero (share of the screen).
var hero_at := Vector2(0.64, 0.5)

var _entity: CombatEntity
var _page: Page = Page.CLOSED
var _can_flee: bool = true
var _rows: Array[BrushRow] = []
var _choices: Array[Choice] = []
var _selected: int = -1
var _hovered_action: int = -1
var _flee_asked_at: int = -1

var _sheet := Control.new()  ## its origin is the top left corner of the name
var _shade: TextureRect
var _name_brush := CubeBrush.new()
var _name: Label = CampKit.title("", 60)
var _words := Control.new()
var _scroll := ScrollContainer.new()
var _list: VBoxContainer = UiKit.vbox(0)
var _detail: Label = CampKit.label("", 25)
var _hints: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade = CampKit.side_shade(true)
	_shade.anchor_right = 0.55
	_shade.modulate.a = 0.6
	add_child(_shade)
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sheet)
	_name_brush.step = 12.0
	_sheet.add_child(_name_brush)
	_sheet.add_child(_name)
	_words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.add_child(_words)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_sheet.add_child(_scroll)
	var margin := MarginContainer.new()  # room for the brushes, which overrun their line
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 34)
	margin.add_theme_constant_override("margin_right", 34)
	_scroll.add_child(margin)
	margin.add_child(_list)
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.custom_minimum_size.x = _DETAIL_WIDTH
	_detail.size.x = _DETAIL_WIDTH
	_detail.add_theme_constant_override("outline_size", 8)
	_detail.add_theme_color_override("font_outline_color", DesignTokens.INK)
	_sheet.add_child(_detail)
	_hints = CampKit.hints_line()
	add_child(_hints)
	resized.connect(_place_sheet)
	visible = false


# ---------------------------------------------------------------------------
# Called by the fight
# ---------------------------------------------------------------------------

func show_for_entity(entity: CombatEntity, can_flee: bool = true) -> void:
	var is_new_turn: bool = _page == Page.CLOSED or entity != _entity
	_entity = entity
	_can_flee = can_flee
	visible = true
	if is_new_turn:
		_name_brush.color = FighterTile.color_of(entity)
		_name_brush.painted = 0.0
		_name_brush.paint()
	_open_root()
	if is_new_turn:
		CampKit.pop(_name, 1.3, 0.25)
		for i in range(_rows.size()):
			CampKit.slide_in(_rows[i], _rows[i].position.x, 160.0, i * 0.03)


func hide_menu() -> void:
	_page = Page.CLOSED
	_hovered_action = -1
	visible = false


## Tells what is being aimed, while the target is chosen in the arena.
func show_selection_info(selected_name: String) -> void:
	_page = Page.AIM
	_clear()
	_name.text = selected_name
	_shade.visible = false
	_place_name()
	_detail.text = "Choose a target"
	_detail.position = Vector2(0, _NAME_HEIGHT)
	_place_sheet()
	_hints.text = "Click or arrows  aim     Enter  strike     Esc  back"


## Back to the first list. The fight itself leaves the aim.
func go_back() -> void:
	if _page != Page.LIST:
		return
	AudioManager.play_sfx("button_click")
	_open_root()
	returned_to_root.emit()


func is_choosing() -> bool:
	return _page == Page.ROOT or _page == Page.LIST


# ---------------------------------------------------------------------------
# Lists
# ---------------------------------------------------------------------------

func _open_root() -> void:
	_page = Page.ROOT
	_clear()
	_name.text = _entity.entity_name
	for i in range(_WORDS.size()):
		var row: BrushRow = _make_row(_WORD_ROOM, _WORD_SIZE, i)
		row.name_room = _WORD_ROOM.x - 40.0
		row.fill(_WORDS[i][1], "", i, not _is_open(_WORDS[i][0]))
		row.position = Vector2(-24.0 + i * _WORD_LEAN, _NAME_HEIGHT + i * _WORD_STEP)
		row.mouse_exited.connect(_on_word_left.bind(i))
		_words.add_child(row)
	_place_name()
	_place_sheet()
	_hints.text = "Arrows  choose     Enter  confirm     L  what happened"
	_paint(0)


func _is_open(action: int) -> bool:
	match action:
		Enums.CombatAction.SKILL:
			return not _entity.get_available_skills().is_empty()
		Enums.CombatAction.ITEM:
			return not _list_items().is_empty()
		Enums.CombatAction.FLEE:
			return _can_flee
	return true


func _open_list(choices: Array[Choice]) -> void:
	_page = Page.LIST
	_clear()
	_choices = choices
	for i in range(choices.size()):
		var row: BrushRow = _make_row(_LINE_ROOM, _LINE_SIZE, i)
		row.name_room = 290.0
		row.note_size = 26
		row.fill(choices[i].name, choices[i].note, i, not choices[i].usable)
		row.mouse_filter = Control.MOUSE_FILTER_PASS  # the wheel scrolls the list
		row.mouse_exited.connect(func() -> void: submenu_unhovered.emit())
		_list.add_child(row)
	var height: float = mini(choices.size(), _LINES_SHOWN) * _LINE_ROOM.y
	_scroll.visible = true
	_scroll.size = Vector2(_LINE_ROOM.x + 80.0, height)
	_scroll.position = Vector2(-58.0, _NAME_HEIGHT)
	_scroll.scroll_vertical = 0
	_place_name()
	_detail.position = Vector2(0, _NAME_HEIGHT + height + _DETAIL_GAP)
	_place_sheet()
	_hints.text = "Arrows  choose     Enter  confirm     Esc  back"
	_select(0)


func _make_row(room: Vector2, font_size: int, index: int) -> BrushRow:
	var row := BrushRow.new(room)
	row.name_size = font_size
	row.on_axis = false
	row.is_curved = false  # it leans on its own, beside the hero
	row.mouse_entered.connect(_select.bind(index))
	row.pointed.connect(_activate.bind(index))
	_rows.append(row)
	return row


func _clear() -> void:
	for row in _rows:
		row.get_parent().remove_child(row)
		row.queue_free()
	_rows.clear()
	_choices.clear()
	_selected = -1
	_flee_asked_at = -1
	_scroll.visible = false
	_shade.visible = true
	_detail.text = ""


func _place_name() -> void:
	_name.reset_size()
	_name.position.y = -8.0
	_name_brush.position = _name.position + Vector2(-60, 8)
	_name_brush.size = Vector2(_name.size.x + 100.0, 60)


## Beside the hero, the name at the same height for the words and the lists; in the corner
## while a target is chosen.
func _place_sheet() -> void:
	if _page == Page.AIM:
		_sheet.position = Vector2(_CORNER.x, size.y - _CORNER.y - _NOTE_HEIGHT - _NAME_HEIGHT)
		return
	var width: float = _LINE_ROOM.x + _LIST_GAP
	if _page != Page.LIST:
		width = _WORD_ROOM.x + _WORDS.size() * _WORD_LEAN + _WORDS_GAP
	var height: float = _NAME_HEIGHT + _WORDS.size() * _WORD_STEP
	_sheet.position = Vector2(maxf(size.x * hero_at.x - width, _EDGE),
		size.y * hero_at.y - height / 2.0 - _MIDDLE_RISE)


# ---------------------------------------------------------------------------
# Choosing
# ---------------------------------------------------------------------------

func _paint(index: int) -> void:
	if _selected >= 0 and _selected < _rows.size():
		_rows[_selected].select(false)
	_selected = index
	_rows[index].select(true)


func _select(index: int) -> void:
	if index != _selected:
		AudioManager.play_sfx("button_click")
		_paint(index)
		_forget_flee()
	if _page == Page.ROOT:
		_hover_action(_WORDS[index][0])
		return
	var choice: Choice = _choices[index]
	_detail.text = choice.about
	if choice.weapon:
		weapon_hovered.emit(choice.weapon)
	elif choice.skill and choice.item == null:
		skill_hovered.emit(choice.skill)


func _hover_action(action: int) -> void:
	if action == _hovered_action:
		return
	_leave_action()
	if not _is_open(action):
		return
	_hovered_action = action
	category_hovered.emit(action)


## The arrows may have gone to another action meanwhile.
func _on_word_left(index: int) -> void:
	if index == _selected:
		_leave_action()


func _leave_action() -> void:
	if _hovered_action == -1:
		return
	var left: int = _hovered_action
	_hovered_action = -1
	category_unhovered.emit(left)


func _activate(index: int) -> void:
	if index != _selected:
		_select(index)
	if _page == Page.ROOT:
		if _is_open(_WORDS[index][0]):
			_open_action(_WORDS[index][0])
		return
	var choice: Choice = _choices[index]
	if not choice.usable:
		return
	if choice.weapon:
		weapon_attack_chosen.emit(choice.weapon)
	elif choice.item:
		action_chosen.emit(Enums.CombatAction.ITEM, choice.skill, choice.skill.target_type, choice.item)
	else:
		action_chosen.emit(Enums.CombatAction.SKILL, choice.skill, choice.skill.target_type, null)


func _open_action(action: int) -> void:
	if action == Enums.CombatAction.FLEE and not _is_flee_confirmed():
		return
	_hovered_action = -1
	category_selected.emit(action)
	match action:
		Enums.CombatAction.ATTACK:
			_open_attack()
		Enums.CombatAction.SKILL:
			_open_list(_list_skills())
		Enums.CombatAction.ITEM:
			_open_list(_list_items())
		_:
			action_chosen.emit(action, null, Enums.TargetType.SELF, null)


## One weapon, or bare fists: straight to the target.
func _open_attack() -> void:
	var weapons: Array = _entity.get_equipped_weapons()
	if weapons.size() > 1:
		_open_list(_list_weapons(weapons))
	else:
		weapon_attack_chosen.emit(weapons[0] if weapons.size() == 1 else null)


func _is_flee_confirmed() -> bool:
	if _flee_asked_at >= 0:
		return Time.get_ticks_msec() - _flee_asked_at >= _READING_MSEC
	_flee_asked_at = Time.get_ticks_msec()
	_detail.text = _FLEE_ASK
	_detail.position = Vector2(_rows[_selected].position.x + 24.0, _NAME_HEIGHT + _WORDS.size() * _WORD_STEP + _DETAIL_GAP)
	return false


func _forget_flee() -> void:
	if _flee_asked_at >= 0:
		_flee_asked_at = -1
		_detail.text = ""


# ---------------------------------------------------------------------------
# What there is to choose
# ---------------------------------------------------------------------------

func _list_weapons(weapons: Array) -> Array[Choice]:
	var choices: Array[Choice] = []
	for i in range(weapons.size()):
		var weapon: ItemData = weapons[i]
		var choice := Choice.new()
		choice.name = weapon.display_name
		choice.weapon = weapon
		choice.about = "Power %d" % weapon.base_power
		if weapon.magical_power > 0:
			choice.about += ", magic power %d" % weapon.magical_power
		choices.append(choice)
	return choices


func _list_skills() -> Array[Choice]:
	var choices: Array[Choice] = []
	var skills: Array = _entity.get_available_skills()
	for i in range(skills.size()):
		var skill: SkillData = skills[i]
		var choice := Choice.new()
		choice.name = skill.display_name
		choice.skill = skill
		choice.usable = _entity.can_use_skill(skill)
		if skill.use_all_mp:
			choice.note = "all MP"
		elif skill.mp_cost > 0:
			choice.note = "%d MP" % skill.mp_cost
		choice.about = _describe(skill)
		if not choice.usable:
			choice.about += "\n" + _why_not(skill)
		choices.append(choice)
	return choices


func _why_not(skill: SkillData) -> String:
	var wait: int = _entity.cooldowns.get(skill.id, 0)
	if wait > 0:
		return "Ready in %d turn%s." % [wait, "" if wait == 1 else "s"]
	if _entity.current_mp < maxi(skill.mp_cost, 1):
		return "Not enough mana."
	return "Cannot be cast now."


## The same potion several times is one line.
func _list_items() -> Array[Choice]:
	var choices: Array[Choice] = []
	var counts: Dictionary = {}  ## item id -> how many
	if _entity.grid_inventory == null:
		return choices
	for placed in _entity.grid_inventory.get_all_placed_items():
		var item: ItemData = placed.item_data
		if not _is_for_fights(item):
			continue
		counts[item.id] = counts.get(item.id, 0) + 1
		if counts[item.id] > 1:
			continue
		var choice := Choice.new()
		choice.name = item.display_name
		choice.item = item
		choice.skill = item.use_skill
		choice.about = item.description
		choices.append(choice)
	for choice in choices:
		choice.note = "x%d" % counts[choice.item.id]
		if choice.skill.heal_amount > 0:  # potions of every rarity have the same name
			choice.note = "%d HP  %s" % [choice.skill.heal_amount, choice.note]
	return choices


func _is_for_fights(item: ItemData) -> bool:
	return item.item_type == Enums.ItemType.CONSUMABLE and item.use_skill != null \
		and item.use_skill.usage in [Enums.SkillUsage.COMBAT, Enums.SkillUsage.BOTH]


func _describe(skill: SkillData) -> String:
	var parts: PackedStringArray = []
	if skill.physical_scaling > 0.0:
		parts.append("%d%% of the physical damage" % roundi(skill.physical_scaling * 100.0))
	if skill.magical_scaling > 0.0:
		parts.append("%d%% of the magical damage" % roundi(skill.magical_scaling * 100.0))
	if skill.cooldown_turns > 0:
		parts.append("%d turn%s of rest" % [skill.cooldown_turns, "" if skill.cooldown_turns == 1 else "s"])
	return skill.description if parts.is_empty() else "%s\n%s." % [skill.description, ", ".join(parts)]


# ---------------------------------------------------------------------------
# Keys
# ---------------------------------------------------------------------------

## Esc and the right click come through the fight, which also uses them to stop aiming.
func _input(event: InputEvent) -> void:
	if not is_choosing() or not is_visible_in_tree() or not event.is_pressed():
		return
	if event.is_action("ui_down"):
		_move_selection(1)
	elif event.is_action("ui_up"):
		_move_selection(-1)
	elif event.is_action_pressed("ui_accept"):
		_activate(_selected)
	else:
		return
	get_viewport().set_input_as_handled()


func _move_selection(step: int) -> void:
	_select(posmod(_selected + step, _rows.size()))
	if _page == Page.LIST:
		_scroll.ensure_control_visible(_rows[_selected])
