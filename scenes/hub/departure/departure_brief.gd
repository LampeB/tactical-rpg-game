extends CurveBox
## What is known about the selected departure, on the right of the map, or about
## the selected quest in the game menu.

const _TITLE_SIZE := 64
const _TITLE_LEADING := -22  ## two lines are one title
const _CAPTION_SIZE := 21
const _BOSS_SIZE := 42
const _GOLD_SIZE := 104
const _TEXT_SIZE := 25
const _MAX_DIFFICULTY := 5
const _PIP := 20.0
const _REWARD_TILE := 48.0

## Set before the first show_departure().
var width: float = 440.0
## Height above the main action.
var room: float = 945.0:
	set(value):
		room = value
		_fit()


func _init() -> void:
	super()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", DesignTokens.GAP_S)
	minimum_size_changed.connect(_fit)


## A long text in the largest font size shrinks rather than reach the action.
func _fit() -> void:
	scale = Vector2.ONE * minf(1.0, room / maxf(1.0, get_combined_minimum_size().y))


func show_departure(departure: Departures.Departure) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	if departure == null:
		return
	custom_minimum_size.x = width
	if departure.town == null:  # a town is its own place
		var where: String = departure.place.display_name if departure.place else "Place unknown"
		add_child(CampKit.label(where, _TEXT_SIZE, DesignTokens.FLAME_PALE))
	var title: Label = _wrapped(CampKit.title(departure.title, _TITLE_SIZE))
	title.add_theme_constant_override("line_spacing", _TITLE_LEADING)
	add_child(title)
	if not departure.part.is_empty():
		add_child(_wrapped(CampKit.title(departure.part, 30, DesignTokens.FLAME_PALE)))
	add_child(_wrapped(CampKit.label(departure.text, _TEXT_SIZE)))
	if departure.state == Departures.State.LOCKED:
		_add_section("Locked", departure.lock_reason)
		return
	if departure.town:
		_add_section("Journey", _describe_journey(departure))
		return
	if departure.difficulty > 0:
		_add_caption("Difficulty")
		add_child(_make_pips(departure.difficulty))
	if departure.mission:
		_add_caption("Boss")
		add_child(_wrapped(CampKit.title(format_enemies(departure.enemies), _BOSS_SIZE)))
	else:
		_add_goals(departure)
	_add_reward(departure)


func _describe_journey(departure: Departures.Departure) -> String:
	if departure.state == Departures.State.HERE:
		return "You are here"
	if Towns.is_visited(departure.town):
		return "Teleport, at no cost"
	return "By road the first time. After that, you can teleport here."


## One line per kind of enemy: "Timber Wolf ×2".
static func format_enemies(enemies: Array[EnemyData]) -> String:
	var counts: Dictionary = {}  # keeps the first-seen order
	for enemy in enemies:
		counts[enemy.display_name] = counts.get(enemy.display_name, 0) + 1
	var lines: Array[String] = []
	for enemy_name in counts:
		var count: int = counts[enemy_name]
		lines.append("%s ×%d" % [enemy_name, count] if count > 1 else str(enemy_name))
	return "\n".join(lines) if not lines.is_empty() else "Unknown"


## A box for each goal, painted when it is reached, then who waits for the news.
func _add_goals(departure: Departures.Departure) -> void:
	if departure.goals.is_empty():
		return
	_add_heading("Goal" if departure.goals.size() == 1 else "Goals")
	for i in range(departure.goals.size()):
		var done: bool = departure.goals_done[i]
		var row: HBoxContainer = UiKit.hbox(DesignTokens.GAP_M)
		var box: ColorRect = _make_pip(DesignTokens.GAIN if done else Color(DesignTokens.BONE, 0.35))
		box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(_pad_top(box, 7))
		var goal: Label = _wrapped(CampKit.label(departure.goals[i], _TEXT_SIZE,
			DesignTokens.BONE_DIM if done else DesignTokens.BONE))
		goal.custom_minimum_size.x = width - _PIP - DesignTokens.GAP_M
		row.add_child(goal)
		add_child(row)
	var keeper_id: String = departure.quest.turn_in_npc_id
	var keeper: NpcData = null if keeper_id.is_empty() else NpcDatabase.get_npc(keeper_id)
	if keeper and departure.state != Departures.State.DONE:
		add_child(_wrapped(CampKit.label("Then go back to: %s" % keeper.display_name, _TEXT_SIZE,
			DesignTokens.FLAME_PALE)))


func _add_reward(departure: Departures.Departure) -> void:
	if departure.state == Departures.State.DONE:
		_add_section("Reward", "Already claimed")
		return
	if departure.gold == 0 and departure.items.is_empty():
		return
	_add_caption("Reward")
	if departure.gold > 0:
		var pay: HBoxContainer = UiKit.hbox(DesignTokens.GAP_M)
		pay.add_child(CampKit.label(str(departure.gold), _GOLD_SIZE, DesignTokens.FLAME_PALE))
		var unit: Label = CampKit.title("gold", 40, DesignTokens.FLAME_PALE)
		unit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pay.add_child(unit)
		add_child(pay)
	for item in departure.items:
		var row: HBoxContainer = UiKit.hbox(DesignTokens.GAP_M)
		row.add_child(RecipeTile.new(item, true, _REWARD_TILE))
		row.add_child(CampKit.label(item.display_name, _TEXT_SIZE))
		add_child(row)


func _add_section(heading: String, text: String) -> void:
	if text.is_empty():
		return
	_add_heading(heading)
	add_child(_wrapped(CampKit.label(text, _TEXT_SIZE)))


## A word in small letters over what is told in large ones.
func _add_caption(text: String) -> void:
	_add_gap()
	add_child(CampKit.label(text, _CAPTION_SIZE, DesignTokens.BONE_DIM))


func _add_heading(text: String) -> void:
	_add_gap()
	add_child(CampKit.title(text, 30, DesignTokens.FLAME_PALE))


func _add_gap() -> void:
	var gap := Control.new()
	gap.custom_minimum_size.y = DesignTokens.GAP_XS
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(gap)


func _wrapped(label: Label) -> Label:
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = width
	return label


func _make_pips(value: int) -> HBoxContainer:
	var row: HBoxContainer = UiKit.hbox(DesignTokens.GAP_S)
	for i in range(maxi(value, _MAX_DIFFICULTY)):
		row.add_child(_make_pip(DesignTokens.FLAME if i < value else Color(DesignTokens.BONE, 0.2)))
	return row


func _make_pip(color: Color) -> ColorRect:
	var pip := ColorRect.new()
	pip.color = color
	pip.custom_minimum_size = Vector2(_PIP, _PIP)
	pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return pip


## Lines a box up with the first line of the text beside it.
func _pad_top(control: Control, top: int) -> MarginContainer:
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_top", top)
	margin.add_child(control)
	return margin
