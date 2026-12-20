extends Node
## Video capture harness: starts a mission battle and plays it automatically so the
## camera, poses and animations can be recorded with Godot's Movie Maker.
##
## Usage (from the repo root):
##   godot --path . res://tools/capture/battle_capture.tscn --write-movie build/videos/battle.avi --fixed-fps 30
##       -- [--mission=<id>] [--seed=<int>] [--max-seconds=<float>] [--no-background]
##          [--dungeon=<id>]  (fight in that dungeon's first combat room instead of a mission)
##
## The driver node is attached to the tree root so it survives SceneManager scene swaps.

const _DriverScript: GDScript = preload("res://tools/capture/battle_capture_driver.gd")


func _ready() -> void:
	var driver: Node = _DriverScript.new()
	driver.name = "BattleCaptureDriver"
	get_tree().root.add_child.call_deferred(driver)
