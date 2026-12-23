extends VBoxContainer
## What is known about the selected departure, on the right of the map.

const WIDTH := 440.0
const _ROOM := 810.0  ## height above the main action
const _TITLE_SIZE := 52
const _TEXT_SIZE := 25
const _MAX_DIFFICULTY := 5
const _PIP := 20.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size.x = WIDTH
	add_theme_constant_override("separation", DesignTokens.GAP_S)
	minimum_size_changed.connect(_fit)


## A long text in the largest font size shrinks rather than reach the action.
func _fit() -> void:
	scale = Vector2.ONE * minf(1.0, _ROOM / maxf(1.0, get_combined_minimum_size().y))


func show_departure(departure: Departures.Departure) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	if departure == null:
		return
	var where: String = departure.place.display_name if departure.place else "In the village"
	add_child(CampKit.label(where, _TEXT_SIZE, DesignTokens.FLAME_PALE))
	add_child(_wrapped(CampKit.title(departure.title, _TITLE_SIZE)))
	if not departure.part.is_empty():
		add_child(_wrapped(CampKit.title(departure.part, 30, DesignTokens.FLAME_PALE)))
	add_child(_wrapped(CampKit.label(departure.text, _TEXT_SIZE)))
	if departure.state == Departures.State.LOCKED:
		_add_section("Locked", departure.lock_reason)
		return
	if departure.difficulty > 0:
		_add_heading("Difficulty")
		add_child(_make_pips(departure.difficulty))
	if departure.mission:
		_add_section("Boss", format_enemies(departure.enemies))
	else:
		_add_section("Goal", "\n".join(departure.goals))
	_add_section("Reward", _format_reward(departure))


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


static func _format_reward(departure: Departures.Departure) -> String:
	if departure.state == Departures.State.DONE:
		return "Already claimed"
	var lines: Array[String] = []
	if departure.gold > 0:
		lines.append("%d gold" % departure.gold)
	for item in departure.items:
		lines.append(item.display_name)
	return "\n".join(lines)


func _add_section(heading: String, text: String) -> void:
	if text.is_empty():
		return
	_add_heading(heading)
	add_child(_wrapped(CampKit.label(text, _TEXT_SIZE)))


func _add_heading(text: String) -> void:
	var gap := Control.new()
	gap.custom_minimum_size.y = DesignTokens.GAP_XS
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(gap)
	add_child(CampKit.title(text, 30, DesignTokens.FLAME_PALE))


func _wrapped(label: Label) -> Label:
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = WIDTH
	return label


func _make_pips(value: int) -> HBoxContainer:
	var row: HBoxContainer = UiKit.hbox(DesignTokens.GAP_S)
	for i in range(maxi(value, _MAX_DIFFICULTY)):
		var pip := ColorRect.new()
		pip.color = DesignTokens.FLAME if i < value else Color(DesignTokens.BONE, 0.2)
		pip.custom_minimum_size = Vector2(_PIP, _PIP)
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(pip)
	return row
