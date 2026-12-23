extends Control
## Developer tool: plays every sound and music, and sets the volume of each sound.

const _VOLUME_MIN := -30.0
const _VOLUME_MAX := 10.0
const _NAME_WIDTH := 260.0

@onready var _background: ColorRect = $Background
@onready var _sounds: VBoxContainer = $VBox/ScrollContainer/Sounds
@onready var _close_button: Button = $VBox/TopBar/CloseButton


func _ready() -> void:
	_background.color = UIColors.BG_SCREEN
	_close_button.pressed.connect(_close)
	var sfx_keys: Array = AudioManager.SFX.keys()
	sfx_keys.sort()
	for key in sfx_keys:
		_add_sfx_row(key)
	_sounds.add_child(HSeparator.new())
	var music_keys: Array = AudioManager.MUSIC.keys()
	music_keys.sort()
	for key in music_keys:
		_add_button(_sounds, key, func() -> void: AudioManager.play_music(key, true))


func _add_sfx_row(key: String) -> void:
	var row := HBoxContainer.new()
	UIThemes.set_separation(row, 12)
	_add_button(row, key, func() -> void: AudioManager.play_sfx(key))
	var slider := HSlider.new()
	slider.custom_minimum_size.x = 300
	slider.min_value = _VOLUME_MIN
	slider.max_value = _VOLUME_MAX
	slider.step = 0.5
	slider.value = AudioManager.get_sfx_volume_db(key)
	row.add_child(slider)
	var value := Label.new()
	value.text = "%.1f dB" % slider.value
	row.add_child(value)
	slider.value_changed.connect(func(volume: float) -> void:
		value.text = "%.1f dB" % volume
		AudioManager.set_sfx_volume_db(key, volume)
		AudioManager.save_audio_settings())
	_sounds.add_child(row)


func _add_button(parent: Control, text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.x = _NAME_WIDTH
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.pressed.connect(action)
	parent.add_child(button)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("escape"):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	AudioManager.play_music("main_menu")
	SceneManager.pop_scene()
