class_name CharacterSelectView
extends CanvasLayer
## Elsword-style character select and creation (docs/systems/14): pick a
## named slot or create one (Rena only for now), then enter town. Tests and
## `--setup=` skip this overlay. View and app only; never the sim.

@export var driver: SimDriver

const PAUSE_REASON: StringName = &"slots"
const HINT: String = "Up / Down  select    Z  play or create    X  delete or cancel"

var _slots: Array[SaveGame] = []
var _index: int = 0
## "list", "create" or "delete".
var _mode: String = "list"
var _name_edit: LineEdit
var _title: Label
var _hint: Label
var _rows: VBoxContainer
var _create_box: VBoxContainer
var _delete_box: VBoxContainer
var _error: Label
## Set once a slot is chosen this session (survives scene reloads).
static var chosen_path: String = ""
## Tests turn this off: set_input_as_handled is only valid in a real input frame.
var swallow_input: bool = true
func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	if _should_skip():
		visible = false
		return
	open()


func _should_skip() -> bool:
	# A chosen slot already started the game; a scene reload (change_setup)
	# must not show the list again.
	if chosen_path != "":
		return true
	if SimDriver.setup_override != &"":
		return true
	# GUT instantiates scenes; never write user:// or pause the sim from here.
	for arg: String in OS.get_cmdline_args():
		if arg.contains("gut"):
			return true
	return false


func open() -> void:
	_mode = "list"
	_refresh_slots()
	visible = true
	_set_chrome_visible(false)
	if driver != null:
		driver.hold_pause(PAUSE_REASON, true)
	_refresh()


func close() -> void:
	visible = false
	_mode = "list"
	_set_chrome_visible(true)
	if driver != null:
		driver.hold_pause(PAUSE_REASON, false)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or event == null or not event.is_pressed() or event.is_echo():
		return
	if _mode == "create":
		_handle_create(event)
		return
	if _mode == "delete":
		_handle_delete(event)
		return
	if event.is_action("ui_up") or event.is_action("up"):
		_index = (_index + SaveSlots.SLOT_COUNT - 1) % SaveSlots.SLOT_COUNT
		_refresh()
		if swallow_input:
			get_viewport().set_input_as_handled()
	elif event.is_action("ui_down") or event.is_action("down"):
		_index = (_index + 1) % SaveSlots.SLOT_COUNT
		_refresh()
		if swallow_input:
			get_viewport().set_input_as_handled()
	elif event.is_action("attack_z") or event.is_action("ui_accept"):
		_confirm()
		if swallow_input:
			get_viewport().set_input_as_handled()
	elif event.is_action("attack_x") or event.is_action("ui_cancel"):
		# After a character is already in play, X closes the list (pause menu).
		if chosen_path != "" and (not _slots[_index].is_playable()):
			close()
		elif _slots[_index].is_playable():
			_mode = "delete"
			_refresh()
		if swallow_input:
			get_viewport().set_input_as_handled()


func _handle_create(event: InputEvent) -> void:
	# Z and X are letters in the name; only Enter and Esc finish this step.
	if event.is_action("ui_accept") and not event.is_action("attack_z"):
		_finish_create()
		if swallow_input:
			get_viewport().set_input_as_handled()
	elif event.is_action("ui_cancel") and not event.is_action("attack_x"):
		_mode = "list"
		if _name_edit != null:
			_name_edit.release_focus()
		_refresh()
		if swallow_input:
			get_viewport().set_input_as_handled()


func _handle_delete(event: InputEvent) -> void:
	if event.is_action("attack_z") or event.is_action("ui_accept"):
		_finish_delete()
		if swallow_input:
			get_viewport().set_input_as_handled()
	elif event.is_action("attack_x") or event.is_action("ui_cancel"):
		_mode = "list"
		_refresh()
		if swallow_input:
			get_viewport().set_input_as_handled()


func _confirm() -> void:
	if _slots.is_empty():
		return
	var save: SaveGame = _slots[_index]
	if save.is_playable():
		_play(save)
	else:
		_mode = "create"
		_error.text = ""
		_refresh()
		if _name_edit != null:
			_name_edit.text = ""
			_name_edit.grab_focus()


func _play(save: SaveGame) -> void:
	var path: String = _slot_path(_index)
	SaveGame.default_path = path
	chosen_path = path
	SaveGame.invalidate()
	SimSetup.set_skill_loadout(SkillBook.effective(save.skill_slots, save.level))
	GearBook.apply_save(save)
	var next: StringName = save.last_setup
	if not SimSetup.has_setup(next):
		next = &"town"
	close()
	if driver != null:
		if driver.setup != next:
			driver.change_setup(next)
		else:
			# Same room: apply this save's gear without rebuilding (and without
			# stacking on a previous character's bonuses).
			SimSetup.apply_gear_bonus(driver.world)


func _finish_create() -> void:
	var text: String = _name_edit.text.strip_edges() if _name_edit != null else ""
	if not SaveGame.is_valid_name(text):
		_error.text = "Name must be %d-%d letters (spaces, hyphens and apostrophes are fine)." % [SaveGame.NAME_MIN, SaveGame.NAME_MAX]
		return
	var save: SaveGame = SaveGame.new()
	save.character_name = text
	save.class_id = SaveGame.CLASS_RANGER
	save.last_setup = &"town"
	save.skill_slots = SkillBook.default_slots(save.level)
	SaveSlots.ensure_dir()
	var path: String = _slot_path(_index)
	var error: Error = save.save_to(path)
	if error != OK:
		_error.text = "Could not save the character."
		return
	_mode = "list"
	if _name_edit != null:
		_name_edit.release_focus()
	_refresh_slots()
	_play(save)


func _finish_delete() -> void:
	var error: Error = SaveSlots.delete_slot(_index)
	if error != OK:
		_error.text = "Could not delete the character."
		_mode = "list"
		_refresh()
		return
	if chosen_path == _slot_path(_index):
		chosen_path = ""
		SaveGame.default_path = SaveGame.PATH
		SimSetup.reset_skill_loadout()
		SimSetup.reset_gear_bonus()
	_mode = "list"
	_refresh_slots()
	_refresh()


func _refresh_slots() -> void:
	_slots = _load_slots()
	if _index < 0 or _index >= _slots.size():
		_index = 0


func _load_slots() -> Array[SaveGame]:
	return SaveSlots.load_all()


func _slot_path(index: int) -> String:
	return SaveSlots.path_for(index)


func _refresh() -> void:
	_create_box.visible = _mode == "create"
	_delete_box.visible = _mode == "delete"
	_rows.visible = _mode == "list"
	_error.text = _error.text if _mode == "create" or _mode == "delete" else ""
	if _mode == "create":
		_title.text = "Create Character"
		_hint.text = "Type a name    Enter  confirm    Esc  cancel"
		return
	if _mode == "delete":
		var name_text: String = _slots[_index].character_name
		_title.text = "Delete %s?" % name_text
		_hint.text = "Z  delete    X  cancel"
		return
	_title.text = "Character Select"
	_hint.text = HINT
	for i: int in _rows.get_child_count():
		var row: Label = _rows.get_child(i) as Label
		if row == null:
			continue
		var save: SaveGame = _slots[i] if i < _slots.size() else SaveGame.new()
		var mark: String = "▶ " if i == _index else "   "
		if save.is_playable():
			row.text = "%s%s    %s    Lv. %d" % [mark, save.character_name, SaveGame.class_label(save.class_id), save.level]
		else:
			row.text = "%sEmpty slot" % mark


func _set_chrome_visible(on: bool) -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	for child: Node in parent_node.get_children():
		if child == self or not (child is CanvasLayer):
			continue
		# Modal overlays have their own open/close. Hiding them with the
		# HUD is fine; forcing them visible would skip SkillWindow.open().
		if child is SkillWindow:
			if not on:
				(child as SkillWindow).close()
			continue
		if child is PauseMenu:
			if not on:
				(child as PauseMenu).close()
			continue
		if child is InventoryWindow:
			if not on:
				(child as InventoryWindow).close()
			continue
		if child is ClassWindow:
			if not on:
				(child as ClassWindow).close()
			continue
		(child as CanvasLayer).visible = on


func _build() -> void:

	var veil: ColorRect = ColorRect.new()
	veil.color = Color(0.02, 0.03, 0.06, 0.94)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(veil)
	var root: VBoxContainer = VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 16)
	root.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(root)
	# Inset so labels aren't flush with the veil edges.
	var pad: MarginContainer = MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 80)
	pad.add_theme_constant_override("margin_right", 80)
	root.add_child(pad)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	pad.add_child(column)
	_title = _label(36, Color(0.95, 0.93, 0.82))
	_title.text = "Character Select"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_title)
	var subtitle: Label = _label(18, Color(0.75, 0.78, 0.85))
	subtitle.text = "Create a character, give it a name, and play."
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(subtitle)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 8)
	column.add_child(_rows)
	for i: int in SaveSlots.SLOT_COUNT:
		var row: Label = _label(26, Color(0.92, 0.94, 0.96))
		row.name = "Slot_%d" % (i + 1)
		row.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_rows.add_child(row)
	_create_box = VBoxContainer.new()
	_create_box.add_theme_constant_override("separation", 8)
	_create_box.visible = false
	column.add_child(_create_box)
	var class_line: Label = _label(22, Color(0.85, 0.88, 0.7))
	class_line.text = "Class:  Rena  (Ranger)"
	class_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_create_box.add_child(class_line)
	_name_edit = LineEdit.new()
	_name_edit.name = "NameEdit"
	_name_edit.placeholder_text = "Name"
	_name_edit.max_length = SaveGame.NAME_MAX
	_name_edit.custom_minimum_size = Vector2(400, 48)
	_name_edit.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_name_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_edit.add_theme_font_size_override("font_size", 24)
	_name_edit.text_submitted.connect(func(_text: String) -> void: _finish_create())
	_create_box.add_child(_name_edit)
	_delete_box = VBoxContainer.new()
	_delete_box.visible = false
	column.add_child(_delete_box)
	var warn: Label = _label(20, Color(0.95, 0.7, 0.6))
	warn.text = "This cannot be undone."
	warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_delete_box.add_child(warn)
	_error = _label(18, Color(0.95, 0.55, 0.45))
	_error.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_error)
	_hint = _label(16, Color(0.7, 0.72, 0.78))
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.text = HINT
	column.add_child(_hint)


func _label(font_px: int, color: Color) -> Label:
	var label: Label = Label.new()
	label.add_theme_font_size_override("font_size", font_px)
	label.add_theme_color_override("font_color", color)
	return label
