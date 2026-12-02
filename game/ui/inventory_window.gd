class_name InventoryWindow
extends CanvasLayer
## Inventory and equipment (docs/systems/14). Opened from the pause menu or
## the inventory_menu key (I). Equipping writes the current character slot
## and updates SimSetup gear bonuses.

const LAYER: int = 35
const SLOT_ORDER: Array[StringName] = [GearBook.WEAPON, GearBook.ARMOR, GearBook.ACCESSORY]

@export var driver: SimDriver
@export var character_select: CharacterSelectView
@export var pause_menu: PauseMenu

var _root: Control
var _title: Label
var _slot_labels: Array[Label] = []
var _item_labels: Array[Label] = []
var _hint: Label
var _error: Label
var _focus_col: int = 1
var _slot_index: int = 0
var _item_index: int = 0
var _path: String = ""
var _save: SaveGame = SaveGame.new()
var _bag: Array[StringName] = []
var swallow_input: bool = true


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()


func is_open() -> bool:
	return visible


func open() -> void:
	if is_open():
		return
	if character_select != null and character_select.visible:
		return
	_load_from_save()
	_focus_col = 1
	_slot_index = 0
	_item_index = 0
	_error.text = ""
	visible = true
	_refresh()
	var viewport: Viewport = get_viewport()
	if viewport != null:
		viewport.gui_release_focus()
	if driver != null:
		driver.hold_pause(&"inventory", true)
		driver.discard_buffered_input()


func close() -> void:
	if not is_open():
		return
	visible = false
	if driver != null:
		driver.hold_pause(&"inventory", false)
		driver.discard_buffered_input()
	if pause_menu != null and pause_menu.is_open():
		pause_menu.restore_keyboard_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo() or not event.is_pressed():
		return
	if _is_inventory_menu(event):
		if is_open():
			close()
		else:
			open()
		_swallow()
		return
	if not is_open():
		return
	if (InputMap.has_action("pause_menu") and event.is_action("pause_menu")) or event.is_action("ui_cancel"):
		close()
		_swallow()
		return
	if event.is_action("up"):
		_move(-1)
		_swallow()
	elif event.is_action("down"):
		_move(1)
		_swallow()
	elif event.is_action("left"):
		_focus_col = 0
		_refresh()
		_swallow()
	elif event.is_action("right"):
		_focus_col = 1
		_refresh()
		_swallow()
	elif event.is_action("attack_z") or event.is_action("interact") or event.is_action("ui_accept"):
		_activate()
		_swallow()
	elif event.is_action("attack_x"):
		_unequip()
		_swallow()


func _is_inventory_menu(event: InputEvent) -> bool:
	if InputMap.has_action("inventory_menu") and event.is_action("inventory_menu"):
		return true
	if event is InputEventKey:
		var key: InputEventKey = event as InputEventKey
		return key.physical_keycode == KEY_I
	return false


func _swallow() -> void:
	if swallow_input:
		get_viewport().set_input_as_handled()


func _move(delta: int) -> void:
	if _focus_col == 0:
		_slot_index = posmod(_slot_index + delta, SLOT_ORDER.size())
	elif not _bag.is_empty():
		_item_index = posmod(_item_index + delta, _bag.size())
	_error.text = ""
	_refresh()


func _equipped(slot: StringName) -> StringName:
	match slot:
		GearBook.WEAPON:
			return _save.equipped_weapon
		GearBook.ARMOR:
			return _save.equipped_armor
		GearBook.ACCESSORY:
			return _save.equipped_accessory
	return &""


func _set_equipped(slot: StringName, id: StringName) -> void:
	match slot:
		GearBook.WEAPON:
			_save.equipped_weapon = id
		GearBook.ARMOR:
			_save.equipped_armor = id
		GearBook.ACCESSORY:
			_save.equipped_accessory = id


func _activate() -> void:
	if _bag.is_empty():
		_error.text = "The bag is empty."
		_refresh()
		return
	var id: StringName = _bag[_item_index]
	if not GearBook.is_known(id):
		_error.text = "This item cannot be used yet."
		_refresh()
		return
	if _recording_blocks_edits():
		return
	var slot: StringName = GearBook.slot_of(id)
	_slot_index = SLOT_ORDER.find(slot)
	_commit(slot, id)


func _unequip() -> void:
	if _recording_blocks_edits():
		return
	_commit(SLOT_ORDER[_slot_index], &"")


func _recording_blocks_edits() -> bool:
	if ReplayRecorder.is_active():
		_error.text = "Can't change equipment while recording."
		_refresh()
		return true
	return false


func _commit(slot: StringName, id: StringName) -> void:
	if _recording_blocks_edits():
		return
	if _path != "":
		var latest: SaveGame = SaveGame.load_from(_path)
		if latest.rejected or not latest.is_playable():
			_error.text = "Could not save the equipment."
			_refresh()
			return
		match slot:
			GearBook.WEAPON:
				latest.equipped_weapon = id
			GearBook.ARMOR:
				latest.equipped_armor = id
			GearBook.ACCESSORY:
				latest.equipped_accessory = id
		var error: Error = latest.save_to(_path)
		if error != OK:
			_error.text = "Could not save the equipment."
			_refresh()
			return
		_save = latest
	else:
		_set_equipped(slot, id)
	_error.text = ""
	GearBook.apply_save(_save)
	if driver != null:
		SimSetup.apply_gear_bonus(driver.world)
	_refresh()


func _load_from_save() -> void:
	_path = ""
	_save = SaveGame.new()
	var path: String = CharacterSelectView.chosen_path
	if path == "":
		path = SaveGame.default_path
	if path != "" and SaveGame.exists(path):
		var save: SaveGame = SaveGame.load_from(path)
		if save.is_playable():
			_path = path
			_save = save
	GearBook.apply_save(_save)
	_rebuild_bag()


func _rebuild_bag() -> void:
	var ids: Array[StringName] = []
	for id: StringName in _save.items:
		if _save.items[id] > 0:
			ids.append(id)
	ids.sort()
	_bag = ids


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.05, 0.82)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(dim)
	var panel: PanelContainer = PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -440
	panel.offset_top = -280
	panel.offset_right = 440
	panel.offset_bottom = 280
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.08, 0.11, 0.96)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(28)
	panel.add_theme_stylebox_override("panel", style)
	_root.add_child(panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	_title = Label.new()
	_title.name = "Title"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 32)
	column.add_child(_title)
	var body: HBoxContainer = HBoxContainer.new()
	body.add_theme_constant_override("separation", 28)
	column.add_child(body)
	var slots_col: VBoxContainer = VBoxContainer.new()
	slots_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slots_col.add_theme_constant_override("separation", 6)
	body.add_child(slots_col)
	var slots_head: Label = Label.new()
	slots_head.text = "Equipped"
	slots_head.add_theme_font_size_override("font_size", 22)
	slots_col.add_child(slots_head)
	for i: int in SLOT_ORDER.size():
		var label: Label = Label.new()
		label.name = "Slot%d" % (i + 1)
		label.add_theme_font_size_override("font_size", 20)
		slots_col.add_child(label)
		_slot_labels.append(label)
	var list_col: VBoxContainer = VBoxContainer.new()
	list_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_col.add_theme_constant_override("separation", 6)
	body.add_child(list_col)
	var list_head: Label = Label.new()
	list_head.text = "Bag"
	list_head.add_theme_font_size_override("font_size", 22)
	list_col.add_child(list_head)
	for i: int in 8:
		var label: Label = Label.new()
		label.name = "Item%d" % (i + 1)
		label.add_theme_font_size_override("font_size", 20)
		list_col.add_child(label)
		_item_labels.append(label)
	_error = Label.new()
	_error.name = "Error"
	_error.add_theme_font_size_override("font_size", 18)
	_error.add_theme_color_override("font_color", Color(1.0, 0.45, 0.38))
	column.add_child(_error)
	_hint = Label.new()
	_hint.name = "Hint"
	_hint.add_theme_font_size_override("font_size", 16)
	_hint.add_theme_color_override("font_color", Color(0.78, 0.78, 0.74))
	column.add_child(_hint)


func _refresh() -> void:
	_rebuild_bag()
	if _item_index >= _bag.size():
		_item_index = maxi(_bag.size() - 1, 0)
	var bonus: Vector2i = GearBook.bonuses(_save.equipped_weapon, _save.equipped_armor, _save.equipped_accessory)
	var parts: PackedStringArray = PackedStringArray()
	if bonus.x > 0:
		parts.append("+%d ATK" % bonus.x)
	if bonus.y > 0:
		parts.append("+%d HP" % bonus.y)
	_title.text = "Inventory" if parts.is_empty() else "Inventory    " + "    ".join(parts)
	var slot_names: PackedStringArray = PackedStringArray(["Weapon", "Armor", "Accessory"])
	for i: int in SLOT_ORDER.size():
		var id: StringName = _equipped(SLOT_ORDER[i])
		var name_text: String = GearBook.label(id) if id != &"" else "—"
		var extra: String = "  %s" % GearBook.stats_text(id) if id != &"" else ""
		_slot_labels[i].text = "%s    %s%s" % [slot_names[i], name_text, extra]
		_paint(_slot_labels[i], _focus_col == 0 and i == _slot_index)
	for i: int in _item_labels.size():
		if i >= _bag.size():
			_item_labels[i].text = ""
			_item_labels[i].visible = i == 0 and _bag.is_empty()
			if _item_labels[i].visible:
				_item_labels[i].text = "Empty"
				_paint(_item_labels[i], false)
			continue
		_item_labels[i].visible = true
		var id: StringName = _bag[i]
		var count: int = _save.items[id]
		var text: String = "%s  ×%d" % [GearBook.label(id) if GearBook.is_known(id) else String(id), count]
		var stats: String = GearBook.stats_text(id)
		if stats != "":
			text += "    %s" % stats
		_item_labels[i].text = text
		_paint(_item_labels[i], _focus_col == 1 and i == _item_index)
	var use: String = KeyLabel.for_action(&"attack_z") if InputMap.has_action(&"attack_z") else "Z"
	var clear: String = KeyLabel.for_action(&"attack_x") if InputMap.has_action(&"attack_x") else "X"
	_hint.text = "%s equip    %s unequip    Esc close" % [use, clear]


func _paint(label: Label, selected: bool) -> void:
	if selected:
		label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45))
	else:
		label.add_theme_color_override("font_color", Color(0.92, 0.92, 0.88))
