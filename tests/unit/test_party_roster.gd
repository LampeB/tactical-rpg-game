extends GutTest
## Unit tests for roster CharacterData isolation.
## Roster entries must be save-local duplicates: permanently mutating a
## character's stats (Deviled Bargain costs, future level-ups) must never
## touch the shared CharacterDatabase resource, and a new game must always
## start from pristine database values.


func test_roster_stores_duplicate_not_database_instance() -> void:
	var party := Party.new()
	var db_char: CharacterData = CharacterDatabase.get_character("warrior")
	assert_not_null(db_char)
	assert_true(party.add_to_roster(db_char))
	var roster_char: CharacterData = party.roster["warrior"]
	assert_ne(roster_char, db_char, "roster must hold a duplicate, not the DB resource")
	assert_eq(roster_char.id, db_char.id)
	assert_eq(roster_char.max_hp, db_char.max_hp)


func test_mutating_roster_stat_leaves_database_untouched() -> void:
	var party := Party.new()
	var db_char: CharacterData = CharacterDatabase.get_character("warrior")
	var db_hp_before: int = db_char.max_hp
	party.add_to_roster(db_char)
	var roster_char: CharacterData = party.roster["warrior"]
	roster_char.max_hp -= 25
	assert_eq(db_char.max_hp, db_hp_before, "database resource must be untouched")
	assert_eq(roster_char.max_hp, db_hp_before - 25)


func test_new_game_starts_from_pristine_stats() -> void:
	GameManager.new_game()
	var first_run: CharacterData = GameManager.party.roster["warrior"]
	var pristine_hp: int = CharacterDatabase.get_character("warrior").max_hp
	first_run.max_hp -= 40  # simulate a Deviled Bargain stat cost
	GameManager.new_game()
	var second_run: CharacterData = GameManager.party.roster["warrior"]
	assert_eq(second_run.max_hp, pristine_hp,
		"a new game must not inherit stat mutations from a previous run")


func test_roster_duplicate_shares_nested_resources() -> void:
	# Shallow duplicate is intentional: skills/templates are never mutated
	# per character and should stay shared (memory + identity).
	var party := Party.new()
	var db_char: CharacterData = CharacterDatabase.get_character("warrior")
	party.add_to_roster(db_char)
	var roster_char: CharacterData = party.roster["warrior"]
	if db_char.grid_template:
		assert_eq(roster_char.grid_template, db_char.grid_template)
	assert_eq(roster_char.starting_passive_nodes, db_char.starting_passive_nodes)
