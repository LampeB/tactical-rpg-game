extends RefCounted
## One line of the settings: what it is called, what it can be, and what happens
## when it changes. Made by game_settings.gd, shown by setting_row.gd.

var name: String
## What it changes, in one sentence.
var about: String
## What it can be, in order. Empty for a key.
var values: Array[String] = []
var current: int = 0
## Called with the index of the new value.
var apply: Callable
## Shown as a row of cubes rather than as a word.
var is_bar: bool = false
## Input Map action, for a key.
var action: String = ""
## Returns whether it can be changed now. Always, when not set.
var usable: Callable


func can_change() -> bool:
	return not usable.is_valid() or usable.call()


## Moves by `step` values: a bar stops at its ends, a word goes round.
## Returns false when nothing changed.
func move(step: int) -> bool:
	if values.is_empty() or not can_change():
		return false
	var to: int = current + step
	return choose(clampi(to, 0, values.size() - 1) if is_bar else posmod(to, values.size()))


func choose(index: int) -> bool:
	if index == current or not can_change():
		return false
	current = index
	apply.call(index)
	return true
