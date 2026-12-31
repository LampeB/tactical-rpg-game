extends Node
## Global audio manager. Handles music playback with crossfading, SFX,
## and ambient loops. Connects to EventBus for automatic audio triggers.

# --- Music tracks ---
const MUSIC := {
	"main_menu": "res://assets/audio/music/Main Menu Theme.wav",
	"menu": "res://assets/audio/music/Menu Theme.wav",
	"overworld": "res://assets/audio/music/Overworld Exploration.wav",
	"battle": "res://assets/audio/music/Battle Theme.wav",
	"boss_battle": "res://assets/audio/music/boss battle theme.wav",
	"town_shop": "res://assets/audio/music/Town_Shop.wav",
	"inn": "res://assets/audio/music/Inn.wav",
	"victory": "res://assets/audio/music/Victory Fanfare.wav",
	"defeat": "res://assets/audio/music/Defeat Theme.wav",
}

# --- SFX paths ---
const SFX: Dictionary[String, String] = {
	# Combat
	"slash": "res://assets/audio/sfx/combat/slash.ogg",
	"heavy_slash": "res://assets/audio/sfx/combat/heavy_slash.wav",
	"stab": "res://assets/audio/sfx/combat/stab.wav",
	"bash_hit": "res://assets/audio/sfx/combat/bash_hit.wav",
	"fire_spell": "res://assets/audio/sfx/combat/fire_spell.wav",
	"ice_spell": "res://assets/audio/sfx/combat/ice_spell.wav",
	"lightning_spell": "res://assets/audio/sfx/combat/lightning_spell.wav",
	"dark_spell": "res://assets/audio/sfx/combat/dark_spell.wav",
	"poison_spell": "res://assets/audio/sfx/combat/poison_spell.wav",
	"heal_spell": "res://assets/audio/sfx/combat/heal_spell.wav",
	"buff_applied": "res://assets/audio/sfx/combat/buff_applied.wav",
	"explosion": "res://assets/audio/sfx/combat/explosion.wav",
	"critical_hit": "res://assets/audio/sfx/combat/critical_hit.wav",
	"miss_dodge": "res://assets/audio/sfx/combat/miss_dodge.wav",
	"death_ko": "res://assets/audio/sfx/combat/death_ko.wav",
	"defend_stance": "res://assets/audio/sfx/combat/defend_stance.wav",
	"projectile_launch": "res://assets/audio/sfx/combat/projectile_launch.wav",
	"projectile_impact": "res://assets/audio/sfx/combat/projectile_impact.wav",
	"flee_success": "res://assets/audio/sfx/combat/flee_success.wav",
	"flee_fail": "res://assets/audio/sfx/combat/flee_fail.wav",
	# UI
	"button_click": "res://assets/audio/sfx/ui/button_click.wav",
	"menu_open": "res://assets/audio/sfx/ui/menu_open.wav",
	"menu_close": "res://assets/audio/sfx/ui/menu_close.wav",
	"item_pickup": "res://assets/audio/sfx/ui/item_pickup.wav",
	"item_place": "res://assets/audio/sfx/ui/item_place.wav",
	"item_rotate": "res://assets/audio/sfx/ui/item_rotate.wav",
	"error_invalid": "res://assets/audio/sfx/ui/error_invalid.wav",
	"purchase_gold": "res://assets/audio/sfx/ui/purchase_gold.wav",
	"gold_earned": "res://assets/audio/sfx/ui/gold_earned.wav",
	"level_up": "res://assets/audio/sfx/ui/level_up.wav",
	# Overworld
	"chest_open": "res://assets/audio/sfx/overworld/chest_open.wav",
	"npc_interaction": "res://assets/audio/sfx/overworld/npc_interaction.wav",
	"enemy_encounter": "res://assets/audio/sfx/overworld/enemy_encounter.wav",
	"zone_transition": "res://assets/audio/sfx/overworld/zone_transition.wav",
	"quest_complete": "res://assets/audio/sfx/overworld/quest_complete.wav",
}

## Volume of each sound in dB. The files are recorded at very different levels: these
## bring each kind to its own loudness (docs/decisions/2026-12-24-sound-levels.md).
## Every sound has a line here (tests/unit/test_audio_levels.gd).
const SFX_LEVEL_DB: Dictionary[String, float] = {
	"slash": -4.5,
	"heavy_slash": -6.5,
	"stab": 1.0,
	"bash_hit": -3.5,
	"fire_spell": -1.5,
	"ice_spell": -4.0,
	"lightning_spell": -9.0,
	"dark_spell": -7.0,
	"poison_spell": -3.0,
	"heal_spell": -2.5,
	"buff_applied": 1.5,
	"explosion": -1.0,
	"critical_hit": 1.5,
	"miss_dodge": 1.0,
	"death_ko": 3.5,
	"defend_stance": -9.0,
	"projectile_launch": 0.5,
	"projectile_impact": -1.0,
	"flee_success": -10.0,
	"flee_fail": 0.5,
	"button_click": 5.5,
	"menu_open": -6.5,
	"menu_close": -11.5,
	"item_pickup": -2.5,
	"item_place": -15.0,
	"item_rotate": -7.0,
	"error_invalid": -1.0,
	"purchase_gold": -6.0,
	"gold_earned": -6.0,
	"level_up": -5.5,
	"chest_open": 5.5,
	"npc_interaction": 8.0,
	"enemy_encounter": -8.0,
	"zone_transition": -5.5,
	"quest_complete": -4.5,
}

## Where the late sounds start, in seconds: their files begin with near silence.
const SFX_START: Dictionary[String, float] = {
	"fire_spell": 0.82,
	"ice_spell": 0.11,
	"lightning_spell": 0.12,
	"dark_spell": 0.95,
	"explosion": 0.69,
	"flee_success": 0.09,
	"enemy_encounter": 1.81,
	"zone_transition": 0.22,
	"quest_complete": 0.13,
}

## Sounds heard again and again: each has SFX_VERSION_COUNT versions, its file then
## `<file>_2.ogg` and on (docs/decisions/2026-12-25-varied-clicks-and-hits.md).
const SFX_VARIED: Array[String] = [
	"slash", "heavy_slash", "stab", "bash_hit", "critical_hit", "miss_dodge", "death_ko",
	"projectile_launch", "projectile_impact",
	"button_click", "item_pickup", "item_place", "item_rotate",
]
const SFX_VERSION_COUNT := 4
## Long spells: they rise over a random time. The others start at once, on the click or the hit.
const SFX_RISING: Array[String] = ["fire_spell", "ice_spell", "lightning_spell", "dark_spell"]

## Part of its pitch a sound changes by at each play, up or down.
const SFX_PITCH_SPREAD := 0.04
const SFX_VARIED_PITCH_SPREAD := 0.1
## Only downwards: SFX_LEVEL_DB leaves 1 dB before a sound saturates.
const SFX_VOLUME_DROP_DB := 4.0
const SFX_RISE_MIN := 0.1  ## Seconds
const SFX_RISE_MAX := 0.3
## The end falls over a random part of the sound, up to SFX_FALL_MAX seconds.
const SFX_FALL_PART_MIN := 0.15
const SFX_FALL_PART_MAX := 0.6
const SFX_FALL_MAX := 0.5
## Shorter sounds end as recorded: a fall, set once a frame, would erase them.
const SFX_FALL_LENGTH_MIN := 0.2

# --- Ambient paths ---
const AMBIENT := {
	"forest": "res://assets/audio/ambient/forest_ambient.mp3",
	"town": "res://assets/audio/ambient/town_ambient.mp3",
	"dungeon": "res://assets/audio/ambient/dungeon_ambient.mp3",
	"night": "res://assets/audio/ambient/night_ambient.mp3",
}

# --- SkillVFX to SFX mapping ---
const VFX_SFX_MAP := {
	1: "slash",         # SLASH
	2: "heavy_slash",   # POWER_SLASH
	3: "stab",          # STAB
	4: "bash_hit",      # BASH
	5: "fire_spell",    # FIRE
	6: "ice_spell",     # ICE
	7: "lightning_spell", # LIGHTNING
	8: "dark_spell",    # DARK
	9: "poison_spell",  # POISON
	10: "heal_spell",   # HEAL
	11: "buff_applied", # BUFF
	12: "explosion",    # EXPLOSION
}

## Volume of each ambience in dB: the recordings are 20 dB apart.
const AMBIENT_LEVEL_DB: Dictionary[String, float] = {
	"forest": 14.0,
	"town": 11.0,
	"dungeon": -5.0,
	"night": 2.0,
}

const _DETAIL := "res://assets/audio/ambient/details/%s.ogg"
## Distant sounds heard now and then over an ambience.
const AMBIENT_DETAILS: Dictionary[String, Array] = {
	"town": ["town_hammer_1", "town_hammer_2", "town_hammer_3", "town_wood_1", "town_wood_2",
		"town_wood_3"],
	"dungeon": ["dungeon_creak_1", "dungeon_creak_2", "dungeon_creak_3", "dungeon_stone_1",
		"dungeon_stone_2", "dungeon_stone_3"],
}
## What is heard as well where the party stands: a town by the sea, a kind of dungeon room
## (RoomDressing.THEMES).
const SURROUNDINGS: Dictionary[String, Array] = {
	"harbour": ["harbour_gull_1", "harbour_gull_2", "harbour_gull_3", "harbour_boat_1",
		"harbour_boat_2", "harbour_boat_3"],
	"study": ["study_page_1", "study_page_2", "study_page_3", "study_book_1", "study_book_2"],
	"armoury": ["armoury_metal_1", "armoury_metal_2", "armoury_metal_3", "armoury_metal_4"],
	"crypt": ["crypt_breath_1", "crypt_breath_2", "crypt_bones_1", "crypt_bones_2",
		"crypt_drip_1", "crypt_drip_2"],
}

## Volume of the music in dB, by track; 0 for the others. Low where the party walks
## (docs/decisions/2026-12-24-steps-and-ambience.md).
const MUSIC_LEVEL_DB: Dictionary[String, float] = {
	"overworld": -15.0,
	"town_shop": -6.0,
}

## Music of each place the party walks in, "" for none. The ambience has the name of the place.
const PLACE_MUSIC: Dictionary[String, String] = {
	"town": "overworld",
	"dungeon": "overworld",
}
## Seconds without music between two plays of a place's music.
const MUSIC_PAUSE_MIN := 60.0
const MUSIC_PAUSE_MAX := 120.0

const CROSSFADE_DURATION := 1.0  ## Seconds to crossfade between music tracks
const SFX_POOL_SIZE := 8  ## Max concurrent SFX players
const CEILING_DB := -0.5  ## Of everything together: the layers of a blow add up over the music

# --- Audio bus indices (set in _ready) ---
var _bus_music: int = -1
var _bus_sfx: int = -1
var _bus_ambient: int = -1
var _bus_steps: int = -1

# --- Players ---
var _music_a: AudioStreamPlayer  ## Currently playing music
var _music_b: AudioStreamPlayer  ## Crossfade target
var _music_fade: Tween  ## Fade playing: a new one replaces it
var _music_pause: Timer  ## Runs while the places are left without music
var _ambience: Ambience
var _footsteps: Footsteps
var _blows: BlowSounds
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_envelopes: Array[Tween] = []  ## Rise and fall playing on each player of the pool
var _sfx_next: int = 0  ## Round-robin index
var _sfx_last_version: Dictionary[String, int] = {}  ## sfx_key -> version played last

# --- State ---
var _current_music_key: String = ""
var _current_ambient_key: String = ""
var _place: String = ""  ## Where the party walks, a key of PLACE_MUSIC
var _surroundings: String = ""  ## Key of SURROUNDINGS, "" for none
var _place_music_at: float = 0.0  ## Where the music of the places goes on, in seconds
var _music_before_battle: String = ""  ## Track to resume after battle
var _ambient_before_battle: String = ""
var _is_fight_won: bool = false  ## From the victory until the music from before the fight is back
var _sfx_cache: Dictionary = {}  ## path -> AudioStream (loaded)
var _sfx_volume_db: Dictionary = {}  ## sfx_key -> float (volume in dB set in the sound editor)

# --- Volume (linear, 0.0–1.0) ---
const AUDIO_SETTINGS_PATH := "user://audio_settings.json"

var master_volume_db: float = 0.0:
	set(v):
		master_volume_db = clampf(v, -40.0, 0.0)
		AudioServer.set_bus_mute(0, master_volume_db <= -40.0)
		AudioServer.set_bus_volume_db(0, master_volume_db)

var music_volume: float = 0.8:
	set(v):
		music_volume = clampf(v, 0.0, 1.0)
		if _bus_music >= 0:
			AudioServer.set_bus_volume_db(_bus_music, linear_to_db(music_volume))

var sfx_volume: float = 1.0:
	set(v):
		sfx_volume = clampf(v, 0.0, 1.0)
		if _bus_sfx >= 0:
			AudioServer.set_bus_volume_db(_bus_sfx, linear_to_db(sfx_volume))

var ambient_volume: float = 0.5:
	set(v):
		ambient_volume = clampf(v, 0.0, 1.0)
		if _bus_ambient >= 0:
			AudioServer.set_bus_volume_db(_bus_ambient, linear_to_db(ambient_volume))


func _ready() -> void:
	_setup_audio_buses()
	_create_players()
	_load_audio_settings()
	_connect_signals()
	# Listen for button clicks globally
	get_tree().node_added.connect(_on_node_added)
	DebugLogger.log_info("AudioManager ready", "Audio")


func _setup_audio_buses() -> void:
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = CEILING_DB
	AudioServer.add_bus_effect(0, limiter)

	# Create audio buses: Music, SFX, Ambient — all routed to Master
	_bus_music = AudioServer.bus_count
	AudioServer.add_bus(_bus_music)
	AudioServer.set_bus_name(_bus_music, "Music")
	AudioServer.set_bus_send(_bus_music, "Master")
	AudioServer.set_bus_volume_db(_bus_music, linear_to_db(music_volume))

	_bus_sfx = AudioServer.bus_count
	AudioServer.add_bus(_bus_sfx)
	AudioServer.set_bus_name(_bus_sfx, "SFX")
	AudioServer.set_bus_send(_bus_sfx, "Master")
	AudioServer.set_bus_volume_db(_bus_sfx, linear_to_db(sfx_volume))

	_bus_ambient = AudioServer.bus_count
	AudioServer.add_bus(_bus_ambient)
	AudioServer.set_bus_name(_bus_ambient, "Ambient")
	AudioServer.set_bus_send(_bus_ambient, "Master")
	AudioServer.set_bus_volume_db(_bus_ambient, linear_to_db(ambient_volume))

	# Steps follow the SFX volume; they echo in a dungeon
	_bus_steps = AudioServer.bus_count
	AudioServer.add_bus(_bus_steps)
	AudioServer.set_bus_name(_bus_steps, "Steps")
	AudioServer.set_bus_send(_bus_steps, "SFX")
	var echo := AudioEffectReverb.new()
	echo.room_size = 0.6
	echo.damping = 0.6
	echo.wet = 0.18
	AudioServer.add_bus_effect(_bus_steps, echo)
	AudioServer.set_bus_effect_enabled(_bus_steps, 0, false)


func _create_players() -> void:
	_music_a = AudioStreamPlayer.new()
	_music_a.bus = "Music"
	_music_a.finished.connect(_on_music_finished.bind(_music_a))
	add_child(_music_a)

	_music_b = AudioStreamPlayer.new()
	_music_b.bus = "Music"
	_music_b.volume_db = -80.0
	_music_b.finished.connect(_on_music_finished.bind(_music_b))
	add_child(_music_b)

	_music_pause = Timer.new()
	_music_pause.one_shot = true
	_music_pause.timeout.connect(_on_music_pause_ended)
	add_child(_music_pause)

	_ambience = Ambience.new()
	add_child(_ambience)
	_ambience.setup(&"Ambient")
	_footsteps = Footsteps.new()
	add_child(_footsteps)
	_footsteps.setup(&"Steps")
	_blows = BlowSounds.new()
	add_child(_blows)
	_blows.setup(&"SFX")

	for i in range(SFX_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_sfx_pool.append(p)
		_sfx_envelopes.append(null)


func _connect_signals() -> void:
	EventBus.combat_started.connect(_on_combat_started)
	EventBus.combat_ended.connect(_on_combat_ended)
	EventBus.loot_screen_shown.connect(_on_loot_screen_shown)
	EventBus.loot_screen_closed.connect(_on_loot_screen_closed)
	EventBus.gold_changed.connect(_on_gold_changed)
	EventBus.quest_completed.connect(_on_quest_completed)
	EventBus.passive_unlocked.connect(_on_passive_unlocked)
	EventBus.dialogue_started.connect(_on_dialogue_started)
	EventBus.dialogue_ended.connect(_on_dialogue_ended)
	EventBus.item_placed.connect(_on_item_placed)
	EventBus.item_removed.connect(_on_item_removed)
	EventBus.item_rotated.connect(_on_item_rotated)


# ========== Public API ==========

func play_music(key: String, force_restart: bool = false) -> void:
	## Crossfade to a music track by key. No-op if already playing the same track.
	if key == _current_music_key and not force_restart:
		return
	if not MUSIC.has(key):
		DebugLogger.log_warn("Unknown music key: %s" % key, "Audio")
		return
	if _is_place_music(key) and not force_restart and not _music_pause.is_stopped():
		stop_music(CROSSFADE_DURATION)
		_current_music_key = key  # heard when the pause ends
		return

	var stream: AudioStream = load(MUSIC[key])
	if not stream:
		DebugLogger.log_warn("Failed to load music: %s" % MUSIC[key], "Audio")
		return

	_keep_place_music()
	_current_music_key = key
	_crossfade_music(stream, _place_music_at if _is_place_music(key) and not force_restart else 0.0)
	DebugLogger.log_info("Playing music: %s" % key, "Audio")


func stop_music(fade_out: float = 0.5) -> void:
	## Fade out current music.
	_keep_place_music()
	_current_music_key = ""
	var tween: Tween = _new_music_fade()
	tween.set_parallel(true)
	tween.tween_property(_music_a, "volume_db", -80.0, fade_out)
	tween.tween_property(_music_b, "volume_db", -80.0, fade_out)
	tween.set_parallel(false)
	tween.tween_callback(_music_a.stop)
	tween.tween_callback(_music_b.stop)


func play_sfx(key: String) -> void:
	## Play a sound effect by key, never twice quite the same. Uses round-robin pool.
	if not SFX.has(key):
		DebugLogger.log_warn("Unknown SFX key: %s" % key, "Audio")
		return
	var stream: AudioStream = _get_sfx_stream(_pick_sfx_path(key))
	if not stream:
		return
	var slot: int = _sfx_next
	_sfx_next = (_sfx_next + 1) % SFX_POOL_SIZE
	if _sfx_envelopes[slot]:
		_sfx_envelopes[slot].kill()
	var player: AudioStreamPlayer = _sfx_pool[slot]
	player.stop()
	player.stream = stream
	var spread: float = SFX_VARIED_PITCH_SPREAD if key in SFX_VARIED else SFX_PITCH_SPREAD
	player.pitch_scale = randf_range(1.0 - spread, 1.0 + spread)
	var volume_db: float = get_sfx_volume_db(key) - randf_range(0.0, SFX_VOLUME_DROP_DB)
	var from: float = SFX_START.get(key, 0.0)
	var length: float = (stream.get_length() - from) / player.pitch_scale
	if length < SFX_FALL_LENGTH_MIN:
		player.volume_db = volume_db
		player.play(from)
		return
	var fall: float = minf(length * randf_range(SFX_FALL_PART_MIN, SFX_FALL_PART_MAX), SFX_FALL_MAX)
	var rises: bool = key in SFX_RISING
	var rise: float = randf_range(SFX_RISE_MIN, SFX_RISE_MAX) if rises else 0.0
	_sfx_envelopes[slot] = SoundEnvelope.play(player, volume_db, rise, fall,
		0.0 if rises else 1.0, from)
	# A menu pauses the game, but the sounds started there are heard: they fall too
	if get_tree().paused:
		_sfx_envelopes[slot].set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)


func _pick_sfx_path(key: String) -> String:
	## File of a sound: for a varied one, another version than last time.
	if not key in SFX_VARIED:
		return SFX[key]
	var version: int = SoundEnvelope.pick_other(SFX_VERSION_COUNT, _sfx_last_version.get(key, -1))
	_sfx_last_version[key] = version
	return get_sfx_version_path(key, version)


func get_sfx_version_path(key: String, version: int) -> String:
	## File of a version of a varied sound, from 0 (the sound itself).
	if version == 0:
		return SFX[key]
	return "%s_%d.ogg" % [SFX[key].get_basename(), version + 1]


func get_sfx_volume_db(key: String) -> float:
	## Volume of a sound in dB: the one set in the sound editor, else its level in SFX_LEVEL_DB.
	return _sfx_volume_db.get(key, SFX_LEVEL_DB.get(key, 0.0))


func set_sfx_volume_db(key: String, db: float) -> void:
	## Set the volume of a sound in dB, instead of its level in SFX_LEVEL_DB.
	_sfx_volume_db[key] = db


func save_audio_settings() -> void:
	## Persist all volume settings to disk.
	var data: Dictionary = {
		"master_db": master_volume_db,
		"music": music_volume,
		"sfx": sfx_volume,
		"ambient": ambient_volume,
		"sfx_offsets": _sfx_volume_db,
	}
	var file := FileAccess.open(AUDIO_SETTINGS_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data))
		file.close()


func _load_audio_settings() -> void:
	## Load volume settings from disk. Called once on _ready after buses exist.
	if not FileAccess.file_exists(AUDIO_SETTINGS_PATH):
		return
	var file := FileAccess.open(AUDIO_SETTINGS_PATH, FileAccess.READ)
	if not file:
		return
	var text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		var data: Dictionary = parsed
		master_volume_db = data.get("master_db", 0.0)
		music_volume = data.get("music", 0.8)
		sfx_volume = data.get("sfx", 1.0)
		ambient_volume = data.get("ambient", 0.5)
		var offsets: Variant = data.get("sfx_offsets", {})
		if offsets is Dictionary:
			_sfx_volume_db = offsets


func play_sfx_for_vfx(vfx_type: int) -> void:
	## Play the SFX associated with a SkillVFX enum value.
	var sfx_key: String = VFX_SFX_MAP.get(vfx_type, "")
	if not sfx_key.is_empty():
		play_sfx(sfx_key)


## `fighter` swings, `lead` seconds before its blow lands. `weapon`: null for its first one.
func play_swing(fighter: CombatEntity, weapon: ItemData, lead: float) -> void:
	_blows.play_swing(FighterSounds.blow_of(fighter, weapon)[0], lead)


## A blow of `fighter` lands on `target`.
func play_blow(fighter: CombatEntity, weapon: ItemData, target: CombatEntity) -> void:
	_blows.play_blow(FighterSounds.blow_of(fighter, weapon)[1], FighterSounds.made_of(target))


## The cry of a fighter that is hit, or falls.
func play_voice(fighter: CombatEntity, is_death: bool = false) -> void:
	var voice: StringName = FighterSounds.voice_of(fighter)
	if not voice.is_empty():
		_blows.play_voice(voice, is_death)


## The party walks in `place` (a key of PLACE_MUSIC): its ambience, and its music very low.
## The surroundings stay when the place is the same.
func enter_place(place: String) -> void:
	if not PLACE_MUSIC.has(place):
		DebugLogger.log_warn("Unknown place: %s" % place, "Audio")
		return
	AudioServer.set_bus_effect_enabled(_bus_steps, 0, place == "dungeon")
	if place != _place:
		_place = place
		set_surroundings("")
	play_ambient(place)
	if PLACE_MUSIC[place].is_empty():
		stop_music(CROSSFADE_DURATION)
	else:
		play_music(PLACE_MUSIC[place])


## Changes the distant sounds of the place, its recording goes on ("" for its own alone).
func set_surroundings(key: String) -> void:
	if key == _surroundings:
		return
	if not key.is_empty() and not SURROUNDINGS.has(key):
		DebugLogger.log_warn("Unknown surroundings: %s" % key, "Audio")
		return
	_surroundings = key
	if not _current_ambient_key.is_empty():
		_ambience.set_details(_load_details(_current_ambient_key))


## Back to the main menu: the next game starts with the music of its place.
func leave_places() -> void:
	_place = ""
	set_surroundings("")
	stop_ambient()
	_music_pause.stop()
	_place_music_at = 0.0


## A hero puts a foot down on `floor_kind` (Footsteps.STONE...).
func play_step(floor_kind: StringName, is_leader: bool) -> void:
	_footsteps.play(floor_kind, is_leader)


func play_ambient(key: String) -> void:
	## Start an ambient loop. Crossfades if already playing a different one.
	if key == _current_ambient_key:
		return
	if not AMBIENT.has(key):
		DebugLogger.log_warn("Unknown ambient key: %s" % key, "Audio")
		return
	var stream: AudioStream = load(AMBIENT[key])
	if not stream:
		return
	_current_ambient_key = key
	_ambience.play(stream, AMBIENT_LEVEL_DB[key], _load_details(key))


func _load_details(ambient_key: String) -> Array[AudioStream]:
	var details: Array[AudioStream] = []
	var names: Array = AMBIENT_DETAILS.get(ambient_key, []) + SURROUNDINGS.get(_surroundings, [])
	for i in range(names.size()):
		details.append(load(_DETAIL % names[i]))
	return details


func stop_ambient(fade_out: float = 0.5) -> void:
	_current_ambient_key = ""
	_ambience.stop(fade_out)


# ========== Music for scenes ==========

func play_music_for_scene(scene_name: String) -> void:
	## Auto-select and play music based on scene name.
	match scene_name:
		"MainMenu":
			play_music("main_menu")
		"Overworld":
			play_music("overworld")
		"Battle":
			pass  # Handled by combat_started signal
		"ShopUI":
			play_music("town_shop")
		"PassiveTree", "CraftingUI":
			play_music("menu")
		"Squad", "CharacterSkills", "BackpackEditor":
			play_music("menu")
		"Loot":
			pass  # Keep current music (victory or battle)
		_:
			pass  # Keep current music


# ========== Internal ==========

func _crossfade_music(new_stream: AudioStream, from: float) -> void:
	# Swap A and B so B becomes the new track. During a crossfade, the quieter one gives way
	var old: AudioStreamPlayer = _music_a
	var fresh: AudioStreamPlayer = _music_b
	if _music_b.playing and _music_b.volume_db > _music_a.volume_db:
		old = _music_b
		fresh = _music_a
	_music_a = fresh
	_music_b = old

	fresh.stream = new_stream
	fresh.volume_db = -80.0
	fresh.play(from)

	var tween: Tween = _new_music_fade()
	tween.set_parallel(true)
	tween.tween_property(fresh, "volume_db", _get_music_level_db(), CROSSFADE_DURATION)
	tween.tween_property(old, "volume_db", -80.0, CROSSFADE_DURATION)
	tween.set_parallel(false)
	tween.tween_callback(old.stop)


## After a fight or a shop, the music of a place goes on instead of starting again.
func _keep_place_music() -> void:
	# In a pause, the place's music is not the one in _music_a
	if _is_place_music(_current_music_key) and _music_pause.is_stopped():
		_place_music_at = _music_a.get_playback_position()


func _is_place_music(key: String) -> bool:
	return not key.is_empty() and key in PLACE_MUSIC.values()


func _get_music_level_db() -> float:
	return MUSIC_LEVEL_DB.get(_current_music_key, 0.0)


## A place is left without music for a while before it plays again.
func _on_music_finished(player: AudioStreamPlayer) -> void:
	if player != _music_a or not _is_place_music(_current_music_key) \
			or not _music_pause.is_stopped():
		return
	_place_music_at = 0.0
	_music_pause.start(randf_range(MUSIC_PAUSE_MIN, MUSIC_PAUSE_MAX))


func _on_music_pause_ended() -> void:
	if _is_place_music(_current_music_key):
		play_music(_current_music_key, true)


func _new_music_fade() -> Tween:
	if _music_fade:
		_music_fade.kill()  # else its end would stop a player that is used again
	_music_fade = create_tween()
	return _music_fade


func _get_sfx_stream(path: String) -> AudioStream:
	if _sfx_cache.has(path):
		return _sfx_cache[path]
	var stream: AudioStream = load(path)
	if stream:
		_sfx_cache[path] = stream
	else:
		DebugLogger.log_warn("Failed to load SFX: %s" % path, "Audio")
	return stream


# ========== Signal handlers ==========

func _on_combat_started(_encounter: Resource) -> void:
	_music_before_battle = _current_music_key
	_ambient_before_battle = _current_ambient_key
	_is_fight_won = false
	play_sfx("enemy_encounter")
	stop_ambient(0.3)
	# Small delay so encounter SFX plays before music switch
	await get_tree().create_timer(0.3).timeout
	play_music("battle")


func _on_combat_ended(victory: bool, _defeated: Array) -> void:
	_is_fight_won = victory
	if not victory:
		play_music("defeat")
		return
	play_music("victory")
	# Without a loot screen, the music comes back after the fanfare
	await get_tree().create_timer(8.0).timeout
	if _current_music_key == "victory":
		_resume_after_fight()


## The spoils of a fight are sorted in silence; a chest opened while exploring keeps the music.
func _on_loot_screen_shown() -> void:
	if _is_fight_won:
		stop_music()


func _on_loot_screen_closed() -> void:
	if _is_fight_won:
		_resume_after_fight()


func _resume_after_fight() -> void:
	_is_fight_won = false
	if _music_before_battle.is_empty():
		stop_music()
	else:
		play_music(_music_before_battle)
	if not _ambient_before_battle.is_empty():
		play_ambient(_ambient_before_battle)


var _last_gold: int = -1

func _on_gold_changed(new_amount: int) -> void:
	if _last_gold < 0:
		_last_gold = new_amount
		return
	if new_amount > _last_gold:
		play_sfx("gold_earned")
	else:
		play_sfx("purchase_gold")
	_last_gold = new_amount


func _on_quest_completed(_quest_id: String) -> void:
	play_sfx("quest_complete")


func _on_passive_unlocked(_character_id: String, _node_id: String) -> void:
	play_sfx("level_up")


func _on_dialogue_started(_npc_id: String) -> void:
	play_sfx("npc_interaction")
	# Duck music during dialogue — lower the active music player's volume
	if _music_a and _music_a.playing:
		var tween := create_tween()
		tween.tween_property(_music_a, "volume_db", _get_music_level_db() + linear_to_db(0.4), 0.3)


func _on_dialogue_ended(_npc_id: String) -> void:
	# Restore music volume
	if _music_a and _music_a.playing:
		var tween := create_tween()
		tween.tween_property(_music_a, "volume_db", _get_music_level_db(), 0.5)


func _on_item_placed(_character_id: String, _item: Resource, _grid_pos: Vector2i) -> void:
	play_sfx("item_place")


func _on_item_removed(_character_id: String, _item: Resource, _grid_pos: Vector2i) -> void:
	play_sfx("item_pickup")


func _on_item_rotated(_character_id: String, _item: Resource) -> void:
	play_sfx("item_rotate")


func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		if not node.pressed.is_connected(_on_button_pressed):
			node.pressed.connect(_on_button_pressed, CONNECT_DEFERRED)


func _on_button_pressed() -> void:
	play_sfx("button_click")
