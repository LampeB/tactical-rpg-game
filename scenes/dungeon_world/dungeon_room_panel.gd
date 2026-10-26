extends CanvasLayer
## In-code UI panel displayed when the party enters a special dungeon room.
## Built entirely in GDScript — no .tscn needed.
## Call the appropriate show_*() method to configure content, then add_child() this node.
## Emits closed when the panel is dismissed (action taken or "Leave" pressed).

signal closed(action: String, payload: Variant)

const PANEL_W := 500.0
const BTN_MIN_W := 140.0

var _panel_root: Control    = null
var _overlay:    ColorRect  = null
var _panel_box:  PanelContainer = null
var _title_lbl:  Label      = null
var _desc_lbl:   Label      = null
var _content:    VBoxContainer = null
var _btn_row:    HBoxContainer = null


func _ready() -> void:
	layer = 20
	_build_frame()


# =============================================================
# Public API — one call per room type
# =============================================================

func show_rest(room_name: String, heal_pct: float) -> void:
	_set_title(room_name)
	_set_desc("A place to rest weary bones.\nRestore %d%% of maximum HP." % int(heal_pct * 100))
	_add_btn("Rest", func(): _emit("rest", null))
	_add_btn("Leave", func(): _emit("leave", null))


func show_cure(room_name: String) -> void:
	_set_title(room_name)
	_set_desc("A basin of clear, luminous water.\nAll curses afflicting the party will be lifted.")
	_add_btn("Cleanse", func(): _emit("cure", null))
	_add_btn("Leave", func(): _emit("leave", null))


## can_leave: false while a BOSS room in the dungeon is still uncleared.
func show_exit(can_leave: bool) -> void:
	_set_title("Dungeon Exit")
	if can_leave:
		_set_desc("The way out stands open.\nLeave the dungeon?")
		_add_btn("Leave", func(): _emit("exit_leave", null))
		_add_btn("Stay", func(): _emit("leave", null))
	else:
		_set_desc("A magical seal bars the way out.\nThe dungeon's master still lives.")
		_add_btn("Continue", func(): _emit("leave", null))


## Generic single-button info panel (shrine results, cure results, deal feedback).
func show_info(title: String, desc: String) -> void:
	_set_title(title)
	_set_desc(desc)
	_add_btn("Continue", func(): _emit("leave", null))


## CHOICE event panel — one button per option label. Emits choice_selected
## with the picked index. No Leave button: event choices are commitments.
func show_choice(room_name: String, prompt: String, labels: Array) -> void:
	_set_title(room_name)
	_set_desc(prompt)
	for i in range(labels.size()):
		var idx: int = i
		var btn := _make_btn(str(labels[i]), func(): _emit("choice_selected", idx))
		btn.custom_minimum_size = Vector2(BTN_MIN_W * 2, 0)
		_content.add_child(btn)


func show_shrine(room_name: String) -> void:
	_set_title(room_name)
	_set_desc("An ancient shrine hums with power.\nPray and receive a blessing — or a curse.")
	_add_btn("Pray", func(): _emit("shrine", null))
	_add_btn("Leave", func(): _emit("leave", null))


func show_vault(room_name: String, has_key: bool, is_empty: bool = false) -> void:
	_set_title(room_name)
	if is_empty:
		_set_desc("The vault has been emptied.")
	elif has_key:
		_set_desc("The lock clicks open. Treasure awaits inside.")
		_add_btn("Open Vault", func(): _emit("vault_open", null))
	else:
		_set_desc("A heavy door bars the way.\nYou need a key to open it.")
	_add_btn("Leave", func(): _emit("leave", null))


## deals: Array of {item_name, cost_label, index, affordable, needs_char_pick} Dictionaries.
## squad_names: party member display names for the STAT-cost character picker.
func show_item_deal(room_name: String, deals: Array, squad_names: Array = []) -> void:
	_apply_bargain_theme()
	_set_title(room_name)
	_set_desc("A hooded figure unrolls a contract written in red ink.\n\"Everything has a price. Will you pay it?\"")
	for i in range(deals.size()):
		var deal: Dictionary = deals[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		_content.add_child(row)

		var item_lbl := Label.new()
		item_lbl.text = deal.get("item_name", "???")
		item_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(item_lbl)

		var cost_lbl := Label.new()
		cost_lbl.text = deal.get("cost_label", "?")
		cost_lbl.add_theme_color_override("font_color", Color(0.90, 0.28, 0.20))
		row.add_child(cost_lbl)

		# STAT-cost deals: pick which party member pays the price.
		var picker: OptionButton = null
		if deal.get("needs_char_pick", false) and not squad_names.is_empty():
			picker = OptionButton.new()
			for n in range(squad_names.size()):
				picker.add_item(str(squad_names[n]))
			picker.selected = 0
			row.add_child(picker)

		var idx: int = int(deal.get("index", i))
		var buy_btn := _make_btn("Sign", _make_deal_callback(idx, picker))
		buy_btn.custom_minimum_size = Vector2(80, 0)
		if not deal.get("affordable", true):
			buy_btn.disabled = true
			buy_btn.tooltip_text = "You cannot pay this price."
			cost_lbl.add_theme_color_override("font_color", Color(0.45, 0.40, 0.40))
		row.add_child(buy_btn)
	_add_btn("Walk Away", func(): _emit("leave", null))


## Builds the Sign-button callback, reading the picker selection at press time.
func _make_deal_callback(idx: int, picker: OptionButton) -> Callable:
	return func():
		var char_idx: int = picker.selected if picker else 0
		_emit("deal_buy", {"index": idx, "char_idx": char_idx})


## Dark contract styling — only used by the Deviled Bargain (ITEM_DEAL) panel.
func _apply_bargain_theme() -> void:
	if _overlay:
		_overlay.color = Color(0.08, 0.0, 0.0, 0.72)
	if _panel_box:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.09, 0.05, 0.06)
		style.border_color = Color(0.55, 0.10, 0.08)
		style.set_border_width_all(2)
		style.set_corner_radius_all(6)
		style.set_content_margin_all(16)
		_panel_box.add_theme_stylebox_override("panel", style)
	if _title_lbl:
		_title_lbl.add_theme_color_override("font_color", Color(0.85, 0.20, 0.15))
	if _desc_lbl:
		_desc_lbl.add_theme_color_override("font_color", Color(0.80, 0.70, 0.65))


## npcs: Array of {id, display_name} Dictionaries.
func show_npc(room_name: String, npcs: Array) -> void:
	_set_title(room_name)
	_set_desc("A group of travellers has set up camp here.")
	for i in range(npcs.size()):
		var npc: Dictionary = npcs[i]
		var npc_id: String = npc.get("id", "")
		var btn := _make_btn(npc.get("display_name", npc_id), func(): _emit("npc_select", npc_id))
		btn.custom_minimum_size = Vector2(BTN_MIN_W * 2, 0)
		_content.add_child(btn)
	_add_btn("Leave", func(): _emit("leave", null))


func show_challenge(room_name: String, desc: String) -> void:
	_set_title(room_name)
	_set_desc(desc if not desc.is_empty() else "A powerful enemy lurks here.\nFight for greater rewards, or walk away.")
	_add_btn("Fight", func(): _emit("challenge_fight", null))
	_add_btn("Leave", func(): _emit("leave", null))


func show_cache(room_name: String, is_empty: bool = false) -> void:
	_set_title(room_name)
	if is_empty:
		_set_desc("The chests have already been looted.")
	else:
		_set_desc("Several unlocked chests line the walls.")
		_add_btn("Loot", func(): _emit("cache_loot", null))
	_add_btn("Leave", func(): _emit("leave", null))


func show_passage(room_name: String, target_name: String) -> void:
	_set_title(room_name)
	_set_desc("A magical sigil pulses on the floor.\nDestination: %s" % target_name)
	_add_btn("Step Through", func(): _emit("passage_travel", null))
	_add_btn("Leave", func(): _emit("leave", null))


# =============================================================
# Private — UI construction
# =============================================================

func _build_frame() -> void:
	_overlay = ColorRect.new()
	_overlay.color = Color(0.0, 0.0, 0.0, 0.55)
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_overlay)

	var host := Control.new()
	host.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(host)

	_panel_box = PanelContainer.new()
	_panel_box.set_anchor(SIDE_LEFT,   0.5)
	_panel_box.set_anchor(SIDE_RIGHT,  0.5)
	_panel_box.set_anchor(SIDE_TOP,    0.5)
	_panel_box.set_anchor(SIDE_BOTTOM, 0.5)
	_panel_box.set_offset(SIDE_LEFT,   -PANEL_W * 0.5)
	_panel_box.set_offset(SIDE_RIGHT,   PANEL_W * 0.5)
	_panel_box.set_offset(SIDE_TOP,    -180.0)
	_panel_box.set_offset(SIDE_BOTTOM,  180.0)
	host.add_child(_panel_box)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	_panel_box.add_child(vbox)

	_title_lbl = Label.new()
	_title_lbl.add_theme_font_size_override("font_size", 22)
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_title_lbl)

	var sep := HSeparator.new()
	vbox.add_child(sep)

	_desc_lbl = Label.new()
	_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_desc_lbl.custom_minimum_size = Vector2(PANEL_W - 40.0, 50.0)
	vbox.add_child(_desc_lbl)

	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 6)
	vbox.add_child(_content)

	_btn_row = HBoxContainer.new()
	_btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_btn_row.add_theme_constant_override("separation", 12)
	vbox.add_child(_btn_row)


func _set_title(text: String) -> void:
	if _title_lbl:
		_title_lbl.text = text


func _set_desc(text: String) -> void:
	if _desc_lbl:
		_desc_lbl.text = text


func _add_btn(label: String, callback: Callable) -> void:
	if _btn_row:
		_btn_row.add_child(_make_btn(label, callback))


func _make_btn(label: String, callback: Callable) -> Button:
	var btn := Button.new()
	btn.text = label
	btn.custom_minimum_size = Vector2(BTN_MIN_W, 0)
	btn.pressed.connect(callback)
	return btn


func _emit(action: String, payload: Variant) -> void:
	closed.emit(action, payload)
	queue_free()
