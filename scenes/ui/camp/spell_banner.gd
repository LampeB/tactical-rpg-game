class_name SpellBanner
extends Control
## The brush stroke that tells a new spell was found in a backpack. Any screen
## where items are arranged adds one; it listens by itself and blocks nothing.

const _AT := Vector2(560, 110)
const _TILT := -0.05
const _BRUSH_SIZE := Vector2(1180, 270)
const _NAME_SIZE := 120
const _NAME_ROOM := Vector2(960, 130)
const _TILE := 70.0
const _STAY_TIME := 2.0
const _LEAVE_TIME := 0.25

var _waiting: Array[Dictionary] = []  ## {hero, recipe}
var _strip: Control = null
var _tween: Tween = null


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	EventBus.spells_discovered.connect(_on_spells_discovered)


func is_showing() -> bool:
	return _strip != null


## Drops what is shown and what waits (the screen closes).
func clear() -> void:
	_waiting.clear()
	_remove_strip()


## Of one line (Fire Bolt I and II found at once), only the strongest is told.
func _on_spells_discovered(character_id: String, recipes: Array[SpellRecipe]) -> void:
	if not is_visible_in_tree():
		return
	var by_line: Dictionary = {}
	for recipe in recipes:
		by_line[recipe.line] = recipe
	for line in by_line:
		_waiting.append({"hero": character_id, "recipe": by_line[line]})
	if _strip == null:
		_show_next()


func _show_next() -> void:
	_remove_strip()
	if _waiting.is_empty():
		return
	var next: Dictionary = _waiting.pop_front()
	_strip = _make_strip(next["hero"], next["recipe"])
	add_child(_strip)
	AudioManager.play_sfx("level_up")
	_tween = create_tween()
	_tween.tween_interval(_STAY_TIME)
	_tween.tween_property(_strip, "position:x", size.x + 200.0, _LEAVE_TIME) \
		.set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_IN)
	_tween.tween_callback(_show_next)


func _remove_strip() -> void:
	if _tween:
		_tween.kill()
		_tween = null
	if _strip:
		_strip.queue_free()
		_strip = null


func _make_strip(character_id: String, recipe: SpellRecipe) -> Control:
	var strip := Control.new()
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.position = _AT
	strip.rotation = _TILT
	var brush := CubeBrush.new()
	brush.step = 24.0
	brush.position = Vector2(-60, 0)
	brush.size = _BRUSH_SIZE
	brush.color = DesignTokens.hero_accent(character_id)
	strip.add_child(brush)
	brush.ready.connect(brush.paint)
	var kind: Label = CampKit.title("New spell", 42, DesignTokens.FLAME_PALE)
	kind.position = Vector2(84, 8)
	strip.add_child(kind)
	var spell: Label = CampKit.fitted_title(recipe.skill.display_name, _NAME_ROOM, _NAME_SIZE)
	spell.position = Vector2(76, 42)
	spell.ready.connect(CampKit.pop.bind(spell, 1.6))
	strip.add_child(spell)
	_add_ingredients(strip, recipe)
	var hero: CharacterData = GameManager.party.roster.get(character_id)
	var note: Label = CampKit.label("%s will remember it" % hero.display_name, 30)
	note.position = Vector2(100 + (recipe.get_gem_count() + 1) * (_TILE + 8), 190)
	strip.add_child(note)
	return strip


func _add_ingredients(strip: Control, recipe: SpellRecipe) -> void:
	var left: float = 84.0
	for item in SpellBook.get_ingredients(recipe):
		var tile := RecipeTile.new(item, true, _TILE)
		tile.position = Vector2(left, 176)
		strip.add_child(tile)
		left += _TILE + 8
