extends GutTest
## Integration tests for QuestManager.
##
## QuestManager is an autoload that scans data/quests/ on _ready and tracks
## quest state in GameManager.party / GameManager.story_flags. Tests start
## fresh via new_game() so quest state is clean.


func before_each() -> void:
	GameManager.new_game()


# === Catalog ===

func test_quest_database_loads_all_files() -> void:
	# QuestManager should have at least one quest after _ready scan.
	# (Project ships with doctors_supplies.tres at minimum.)
	var all_quests: Array = QuestManager.get_all_quests()
	assert_gt(all_quests.size(), 0,
		"Expected at least one quest registered (doctors_supplies)")


func test_get_quest_returns_resource_for_known_id() -> void:
	# doctors_supplies is a known quest in data/quests/
	var quest: QuestData = QuestManager.get_quest("doctors_supplies")
	if quest == null:
		pending("doctors_supplies quest not in QuestManager; skipping")
		return
	assert_not_null(quest)
	assert_eq(quest.id, "doctors_supplies")


func test_get_quest_returns_null_for_unknown_id() -> void:
	var quest: QuestData = QuestManager.get_quest("does_not_exist_xyz")
	assert_null(quest, "Unknown quest id should return null")


func test_has_quest_matches_get_quest() -> void:
	var all_quests: Array = QuestManager.get_all_quests()
	if all_quests.is_empty():
		pending("No quests registered; skipping")
		return
	var first: QuestData = all_quests[0]
	assert_true(QuestManager.has_quest(first.id),
		"has_quest should be true for a registered quest")
	assert_false(QuestManager.has_quest("does_not_exist_xyz"),
		"has_quest should be false for an unknown quest")


# === Acceptance state ===

func test_quest_not_active_or_completed_on_fresh_game() -> void:
	var all_quests: Array = QuestManager.get_all_quests()
	if all_quests.is_empty():
		pending("No quests registered")
		return
	var quest: QuestData = all_quests[0]
	assert_false(QuestManager.is_quest_active(quest.id),
		"Fresh game should have no active quests")
	assert_false(QuestManager.is_quest_completed(quest.id),
		"Fresh game should have no completed quests")


func test_active_quests_starts_empty() -> void:
	assert_eq(QuestManager.get_active_quests().size(), 0,
		"Fresh game should have zero active quests")


func test_completed_quests_starts_empty() -> void:
	assert_eq(QuestManager.get_completed_quests().size(), 0,
		"Fresh game should have zero completed quests")


# === KILL_ALL objectives (via EventBus.dungeon_completed) ===

func test_dungeon_completed_progresses_kill_all_objective() -> void:
	# task_clean_basement has a single KILL_ALL objective (target_count=1) and
	# no turn-in NPC, so it auto-completes AND immediately resets (repeatable
	# quests cycle back to available — accepted/completed flags both clear,
	# see complete_quest()) the instant the objective finishes. That reset is
	# itself proof the fix worked: nothing reachable before this session ever
	# emitted dungeon_completed or listened for KILL_ALL, so this quest could
	# never complete at all. Watch EventBus.quest_completed for durable proof.
	# dungeon_id mirrors the real run-id scheme of Departures.prepare: "<quest_id>_<ticks>".
	QuestManager.accept_quest("task_clean_basement")
	assert_true(QuestManager.is_quest_active("task_clean_basement"))
	watch_signals(EventBus)
	EventBus.dungeon_completed.emit("task_clean_basement_123456")
	assert_signal_emitted_with_parameters(EventBus, "quest_completed", ["task_clean_basement"])
	assert_false(QuestManager.is_quest_active("task_clean_basement"),
		"a repeatable quest resets to available immediately after completing")


func test_dungeon_completed_ignores_quests_without_kill_all() -> void:
	QuestManager.accept_quest("gather_moonberries")
	watch_signals(EventBus)
	EventBus.dungeon_completed.emit("gather_moonberries_999")
	assert_signal_not_emitted(EventBus, "quest_completed")
	assert_true(QuestManager.is_quest_active("gather_moonberries"),
		"a COLLECT-only quest must not be affected by dungeon_completed")


func test_dungeon_completed_does_not_leak_across_unrelated_quests() -> void:
	# Regression: a naive implementation progressed KILL_ALL for EVERY active
	# quest regardless of which dungeon actually cleared — beating an
	# unrelated boss (e.g. Atalake's) would wrongly auto-complete "Clean the
	# Basement" just because both quests were active at once.
	QuestManager.accept_quest("task_clean_basement")
	watch_signals(EventBus)
	EventBus.dungeon_completed.emit("hermit_warning_555")
	assert_signal_not_emitted(EventBus, "quest_completed")
	assert_true(QuestManager.is_quest_active("task_clean_basement"),
		"an unrelated dungeon's completion must not progress this quest's KILL_ALL")
