extends Control
## Quest/objective tracker shown top-left during dungeon exploration.
## Built in code (project pattern for dungeon HUD elements). Lives inside the
## minimap CanvasLayer, so it hides during combat together with the minimap.
## Call setup(quest_id) after the dungeon loads; refreshes itself on quest
## progress signals from EventBus.

const PANEL_W := 300.0
const COLOR_BG    := Color(0.08, 0.07, 0.12, 0.85)
const COLOR_TITLE := Color(0.95, 0.87, 0.55)
const COLOR_OBJ   := Color(0.88, 0.88, 0.85)
const COLOR_DONE  := Color(0.55, 0.75, 0.50)

var _quest_id: String = ""
var _panel:    PanelContainer = null
var _title:    Label          = null
var _obj_box:  VBoxContainer  = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_frame()
	visible = false
	EventBus.quest_progressed.connect(_on_quest_signal_4)
	EventBus.quest_completed.connect(_on_quest_signal_1)
	EventBus.quest_phase_advanced.connect(_on_quest_signal_2)


## Binds the tracker to a quest. Empty id hides the tracker (free-roam runs).
func setup(quest_id: String) -> void:
	_quest_id = quest_id
	refresh()


func refresh() -> void:
	if _quest_id.is_empty():
		visible = false
		return
	var quest: QuestData = QuestManager.get_quest(_quest_id)
	if not quest:
		visible = false
		return
	visible = true
	_title.text = quest.display_name
	for child in _obj_box.get_children():
		child.queue_free()
	var objectives: Array = QuestManager.get_active_objectives(_quest_id)
	for i in range(objectives.size()):
		var obj: QuestObjective = objectives[i]
		var current: int = QuestManager.get_objective_progress(_quest_id, i)
		var line := Label.new()
		line.text = format_objective(obj.description, current, obj.target_count)
		line.add_theme_font_size_override("font_size", 14)
		line.add_theme_color_override("font_color",
			COLOR_DONE if current >= obj.target_count else COLOR_OBJ)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_obj_box.add_child(line)


## "✓ desc" when complete; "desc — cur/target" while in progress; counterless
## objectives (target 1) show no numbers.
static func format_objective(desc: String, current: int, target: int) -> String:
	if current >= target:
		return "✓ %s" % desc
	if target > 1:
		return "%s — %d/%d" % [desc, current, target]
	return desc


# --- signal relays (varying arities from EventBus) ---

func _on_quest_signal_1(_a: Variant) -> void:
	refresh()


func _on_quest_signal_2(_a: Variant, _b: Variant) -> void:
	refresh()


func _on_quest_signal_4(_a: Variant, _b: Variant, _c: Variant, _d: Variant) -> void:
	refresh()


# --- UI construction ---

func _build_frame() -> void:
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	position = Vector2(12, 12)
	_panel = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = COLOR_BG
	style.set_corner_radius_all(4)
	style.set_content_margin_all(10)
	_panel.add_theme_stylebox_override("panel", style)
	_panel.custom_minimum_size = Vector2(PANEL_W, 0)
	add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	_panel.add_child(vbox)

	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 16)
	_title.add_theme_color_override("font_color", COLOR_TITLE)
	vbox.add_child(_title)

	_obj_box = VBoxContainer.new()
	_obj_box.add_theme_constant_override("separation", 2)
	vbox.add_child(_obj_box)
