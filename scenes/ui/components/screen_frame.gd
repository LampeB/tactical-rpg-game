extends Control
## The window every player screen sits in: the world blurred behind, a dark oak
## frame with the title, gold and key hints, and a body for the content.
## Usage: instantiate screen_frame.tscn, add_child() it, then set `title`,
## add the content to `body` and the keys with set_hints(). See docs/ui-style.md.

const KbdChipScene: PackedScene = preload("res://scenes/ui/components/kbd_chip.tscn")
const TITLE_SIZE := 36
const GOLD_SIZE := 24

@export var title: String = "":
	set(value):
		title = value
		if is_node_ready():
			_title_label.text = value

## True over a live scene (Esc menu): the world shows through, dimmed.
@export var overlay: bool = false

## Content goes here.
@onready var body: MarginContainer = $Window/VBox/BodyPanel/Body
## Optional controls next to the title (tabs).
@onready var header: HBoxContainer = $Window/VBox/Top/Row/Header

@onready var _background: ColorRect = $Background
@onready var _world: TextureRect = $World
@onready var _title_label: Label = $Window/VBox/Top/Row/Title
@onready var _gold_label: Label = $Window/VBox/Top/Row/Gold/Amount
@onready var _hints: HBoxContainer = $Window/VBox/Bottom/Hints


func _ready() -> void:
	_background.color = DesignTokens.SCREEN_BG
	_background.visible = not overlay
	_world.texture = null if overlay else SceneManager.world_backdrop
	$Dim.color = DesignTokens.BACKDROP_DIM
	_title_label.text = title
	UIThemes.set_font_size(_title_label, TITLE_SIZE)
	UIThemes.set_font_size(_gold_label, GOLD_SIZE)
	EventBus.gold_changed.connect(_on_gold_changed)
	_on_gold_changed(GameManager.gold)


## Replaces the keys shown at the bottom: [[key, what it does], ...].
func set_hints(hints: Array) -> void:
	for child in _hints.get_children():
		child.queue_free()
	for i in range(hints.size()):
		var chip: KbdChip = KbdChipScene.instantiate()
		chip.key = hints[i][0]
		chip.label = hints[i][1]
		_hints.add_child(chip)


func _on_gold_changed(_amount: int) -> void:
	_gold_label.text = str(GameManager.gold)
