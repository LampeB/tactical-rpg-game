class_name SoundEnvelope
extends RefCounted
## A volume that rises and falls over chosen times, for sounds that must not
## start or stop dead.


## Plays `player` up to `volume_db`, then down to nothing before its sound ends.
## Rises from `rise_from` (part of the volume, 0 = silence).
static func play(player: AudioStreamPlayer, volume_db: float, attack: float, release: float,
		rise_from: float = 0.0) -> Tween:
	var volume: float = db_to_linear(volume_db)
	var length: float = player.stream.get_length() / player.pitch_scale
	player.volume_linear = volume * rise_from
	player.play()
	var tween: Tween = player.create_tween()
	tween.tween_property(player, "volume_linear", volume, attack)
	tween.tween_interval(maxf(length - attack - release, 0.0))
	tween.tween_property(player, "volume_linear", 0.0, release)
	return tween


## One of `count` sounds, never the `last` one again.
static func pick_other(count: int, last: int) -> int:
	if last < 0 or count < 2:
		return randi() % count
	return (last + 1 + randi() % (count - 1)) % count
