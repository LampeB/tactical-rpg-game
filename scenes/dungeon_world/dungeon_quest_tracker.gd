extends Control
## The quest of this run and its goals, top left while exploring. In the minimap
## CanvasLayer, so both hide during a fight.

const _AT := Vector2(40, 30)
const _TITLE_ROOM := Vector2(520, 48)
const _TEXT_WIDTH := 440.0
const _TEXT_SIZE := 24
const _MARK_SIDE := 14.0
const _OUTLINE := 8


## A cube before each goal: lit once it is reached.
class Mark:
	extends Control

	var is_done: bool = false

	func _init(done: bool) -> void:
		is_done = done
		custom_minimum_size = Vector2(_MARK_SIDE, _TEXT_SIZE * 1.4)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var cube := Rect2(0, (size.y - _MARK_SIDE) / 2.0, _MARK_SIDE, _MARK_SIDE)
		draw_rect(cube.grow(3), DesignTokens.INK)
		draw_rect(cube, DesignTokens.GAIN if is_done else DesignTokens.BONE_DIM, is_done, -1.0 if is_done else 2.0)


var _quest_id: String = ""
var _brush := CubeBrush.new()
var _title: Label = null
var _goals: VBoxContainer = UiKit.vbox(DesignTokens.GAP_XS)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position = _AT
	_brush.step = 8.0
	_brush.position = Vector2(-50, 0)
	add_child(_brush)
	_goals.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_goals.position.y = _TITLE_ROOM.y + DesignTokens.GAP_M
	add_child(_goals)
	visible = false
	EventBus.quest_progressed.connect(func(_quest: String, _goal: Variant, _now: Variant, _target: Variant) -> void: refresh())
	EventBus.quest_completed.connect(func(_quest: String) -> void: refresh())
	EventBus.quest_phase_advanced.connect(func(_quest: String, _phase: Variant) -> void: refresh())


## Binds the tracker to a quest. Empty id hides the tracker (free-roam runs).
func setup(quest_id: String) -> void:
	_quest_id = quest_id
	refresh()


func refresh() -> void:
	var quest: QuestData = QuestManager.get_quest(_quest_id) if not _quest_id.is_empty() else null
	visible = quest != null
	if quest == null:
		return
	_write_title(quest.display_name)
	for goal in _goals.get_children():
		_goals.remove_child(goal)
		goal.queue_free()
	var objectives: Array = QuestManager.get_active_objectives(_quest_id)
	for i in range(objectives.size()):
		var objective: QuestObjective = objectives[i]
		_add_goal(objective, QuestManager.get_objective_progress(_quest_id, i))


func _write_title(text: String) -> void:
	if _title and _title.text == text:
		return
	if _title:
		_title.queue_free()
	_title = CampKit.fitted_title(text, _TITLE_ROOM, 36)
	add_child(_title)
	_brush.size = Vector2(CampKit.TITLE.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		_title.get_theme_font_size("font_size")).x + 90.0, _TITLE_ROOM.y)
	_brush.paint()


func _add_goal(objective: QuestObjective, reached: int) -> void:
	var is_done: bool = reached >= objective.target_count
	var line: HBoxContainer = UiKit.hbox(DesignTokens.GAP_M)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(Mark.new(is_done))
	var words: Label = CampKit.label(
		format_objective(objective.description, reached, objective.target_count),
		_TEXT_SIZE, DesignTokens.GAIN if is_done else DesignTokens.BONE)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.custom_minimum_size.x = _TEXT_WIDTH
	words.add_theme_constant_override("outline_size", _OUTLINE)
	words.add_theme_color_override("font_outline_color", DesignTokens.INK)
	line.add_child(words)
	_goals.add_child(line)


## "desc, 2 of 5" on the way; no numbers for a goal of one or once it is reached.
static func format_objective(desc: String, current: int, target: int) -> String:
	if target > 1 and current < target:
		return "%s, %d of %d" % [desc, current, target]
	return desc
