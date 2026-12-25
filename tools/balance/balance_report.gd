extends Node
## Prints how hard the missions are, played many times by FightSim with a new game's party.
##
## Usage (from the repo root):
##   godot --headless --path . res://tools/balance/balance_report.tscn -- [--runs=200] [--mission=<id>]

const FightSim := preload("res://tools/balance/fight_sim.gd")


func _ready() -> void:
	var runs: int = 200
	var only: String = ""
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--runs="):
			runs = int(argument.get_slice("=", 1))
		elif argument.begins_with("--mission="):
			only = argument.get_slice("=", 1)
	GameManager.new_game()
	for play in FightSim.Play.values():
		print("\n== %s" % FightSim.Play.find_key(play))
		for mission: MissionData in MissionDatabase.get_all():
			if only.is_empty() or mission.id == only:
				_report(mission, play, runs)
	get_tree().quit()


func _report(mission: MissionData, play: FightSim.Play, runs: int) -> void:
	var sim := FightSim.new()
	sim.play = play
	var names: Dictionary = {}
	var won: int = 0
	var health: float = 0.0
	var before_boss: float = 0.0
	var down: float = 0.0
	for i in range(runs):
		seed(i)
		for encounter in FightSim.list_encounters(mission, i):
			names[encounter] = true
		seed(i)
		var run: Dictionary = sim.play_mission(mission, i)
		won += int(run.won)
		health += run.health
		before_boss += run.before_boss
		down += run.down
	print("%s (difficulty %d): won %.0f%%, health at the boss %.0f%%, at the end %.0f%%, heroes down %.2f" % [
		mission.display_name, mission.recommended_level, 100.0 * won / runs,
		100.0 * before_boss / runs, 100.0 * health / runs, down / runs])
	for encounter: String in names:
		_report_encounter(sim, encounter, runs)


func _report_encounter(sim: FightSim, encounter_id: String, runs: int) -> void:
	var encounter: EncounterData = load(MissionLauncher.ENCOUNTERS_DIR + encounter_id + ".tres")
	var won: int = 0
	var health: float = 0.0
	var down: float = 0.0
	var turns: int = 0
	for i in range(runs):
		seed(i)
		sim.rest_party()
		sim.potions = 0
		var fight: Dictionary = sim.play_fight(encounter)
		won += int(fight.won)
		health += fight.health
		down += fight.down
		turns += fight.turns
	print("    %s alone, rested: won %.0f%%, health left %.0f%%, heroes down %.2f, hero turns %.1f" % [
		encounter_id, 100.0 * won / runs, 100.0 * health / runs, down / runs, float(turns) / runs])
