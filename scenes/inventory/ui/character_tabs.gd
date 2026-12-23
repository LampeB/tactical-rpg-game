extends VBoxContainer
## Vertical party rail. Composes one `PartyCard` per squad member.
## Owns selection state and emits `character_selected`.

signal character_selected(character_id: String)

const PartyCardScene: PackedScene = preload("res://scenes/ui/components/party_card.tscn")

var _current_id: String = ""
var _cards: Dictionary = {}  ## character_id -> PartyCard


func _ready() -> void:
	EventBus.inventory_changed.connect(_refresh_vitals)


func setup(squad: Array, roster: Dictionary) -> void:
	for child in get_children():
		child.queue_free()
	_cards.clear()
	add_theme_constant_override("separation", 8)

	for i in range(squad.size()):
		var char_id: String = squad[i]
		var char_data: CharacterData = roster.get(char_id)
		if not char_data:
			continue
		var card: PartyCard = PartyCardScene.instantiate()
		add_child(card)
		card.setup(char_id, char_data)
		card.card_pressed.connect(_on_card_pressed)
		_cards[char_id] = card
		_refresh_vitals(char_id)


## Gear changes the maximums, and GameManager clamps HP/MP to them first.
func _refresh_vitals(char_id: String) -> void:
	var party: Party = GameManager.party
	if party == null or not _cards.has(char_id):
		return
	var tree: PassiveTreeData = PassiveTreeDatabase.get_passive_tree()
	_cards[char_id].set_vitals(party.get_current_hp(char_id), party.get_max_hp(char_id, tree),
		party.get_current_mp(char_id), party.get_max_mp(char_id, tree))


func select(character_id: String) -> void:
	_current_id = character_id
	for id in _cards:
		_cards[id].button_pressed = (id == character_id)


func _on_card_pressed(character_id: String) -> void:
	if character_id == _current_id:
		_cards[character_id].button_pressed = true
		return
	select(character_id)
	character_selected.emit(character_id)
