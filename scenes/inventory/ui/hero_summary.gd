extends PanelContainer
## Short stats and worn equipment of one hero, under the hero cards of the game
## menu. Follows the backpack; "All stats" asks for the full sheet.

signal all_stats_requested()

const _EquipmentScene: PackedScene = preload("res://scenes/inventory/ui/equipment_slots_panel.tscn")
const _MAIN_STATS: Array[Array] = [
	["Physical attack", Enums.Stat.PHYSICAL_ATTACK],
	["Magical attack", Enums.Stat.MAGICAL_ATTACK],
	["Physical defense", Enums.Stat.PHYSICAL_DEFENSE],
	["Magical defense", Enums.Stat.MAGICAL_DEFENSE],
	["Speed", Enums.Stat.SPEED],
]

var _character_id: String = ""

@onready var _content: VBoxContainer = $VBox/Scroll/Content


func _ready() -> void:
	$VBox/AllStatsButton.pressed.connect(func() -> void: all_stats_requested.emit())
	EventBus.inventory_changed.connect(_on_inventory_changed)


func setup(character_id: String) -> void:
	_character_id = character_id
	for child in _content.get_children():
		child.queue_free()
	if GameManager.party == null:
		return
	var hero: CharacterData = GameManager.party.roster.get(character_id)
	var inventory: GridInventory = GameManager.party.grid_inventories.get(character_id)
	if hero == null or inventory == null:
		return
	_add_stats(hero, inventory)
	_content.add_child(UiKit.section("Equipment", "", DesignTokens.GAP_S))
	var equipment: VBoxContainer = _EquipmentScene.instantiate()
	_content.add_child(equipment)
	equipment.setup(inventory)


func _add_stats(hero: CharacterData, inventory: GridInventory) -> void:
	_content.add_child(UiKit.section("Stats"))
	var gear: Dictionary = inventory.get_computed_stats().get("stats", {})
	for i in range(_MAIN_STATS.size()):
		var stat: Enums.Stat = _MAIN_STATS[i][1]
		var bonus: int = int(gear.get(stat, 0.0))
		_content.add_child(UiKit.stat_row(_MAIN_STATS[i][0], str(hero.get_base_stat(stat) + bonus),
			"%+d" % bonus if bonus != 0 else ""))
	var crit_rate: float = Constants.BASE_CRITICAL_RATE * 100.0 + gear.get(Enums.Stat.CRITICAL_RATE, 0.0)
	var crit_damage: float = Constants.BASE_CRITICAL_DAMAGE * 100.0 + gear.get(Enums.Stat.CRITICAL_DAMAGE, 0.0)
	_content.add_child(UiKit.stat_row("Critical hits", "%.0f%% (%.0f%%)" % [crit_rate, crit_damage]))
	var entity: CombatEntity = CombatEntity.from_character(hero, inventory, {})
	_content.add_child(UiKit.stat_row("Armor per turn", str(entity.base_armor)))
	_content.add_child(UiKit.stat_row("Spirit shield per turn", str(entity.base_spirit_shield)))


func _on_inventory_changed(_changed_id: String) -> void:
	setup(_character_id)
