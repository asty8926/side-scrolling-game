class_name ClassWindow
extends CanvasLayer
## Choose Rena's first job at level 15 [ours]. Opened from the pause menu
## or offered once when the character enters town and is eligible. The
## choice is written to the character slot and cannot be undone.

const LAYER: int = 36

@export var driver: SimDriver
@export var character_select: CharacterSelectView

var _root: Control
var _title: Label
var _body: Label
var _job_labels: Array[Label] = []
var _error: Label
var _hint: Label
var _index: int = 0
var _phase: StringName = &"list"
var _level: int = 1
var _class_id: StringName = ClassBook.RANGER
var _path: String = ""
## Tests set this false: set_input_as_handled is invalid outside a real input frame.
var swallow_input: bool = true
## Tests set this false so a town driver does not auto-open the window.
var auto_offer: bool = true
## Slot paths already considered for a one-time town offer this visit.
var _checked_paths: Dictionary[String, bool] = {}


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()
	if driver != null:
		driver.ticked.connect(_on_ticked)


func is_open() -> bool:
	return visible


func open() -> void:
	if is_open():
		return
	if character_select != null and character_select.visible:
		return
	_load_from_save()
	_index = 0
	_phase = &"done" if ClassBook.is_first_job(_class_id) else &"list"
	_error.text = ""
	visible = true
	_refresh()
	if driver != null:
		driver.hold_pause(&"class", true)
		driver.discard_buffered_input()


func close() -> void:
	if not is_open():
		return
	visible = false
	if driver != null:
		driver.hold_pause(&"class", false)
		driver.discard_buffered_input()


func chosen_id() -> StringName:
	return _class_id


func selected_index() -> int:
	return _index


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if not event.is_pressed():
		return
	if not is_open():
		return
	if (InputMap.has_action("pause_menu") and event.is_action("pause_menu")) or event.is_action("ui_cancel"):
		if _phase == &"confirm":
			_phase = &"list"
			_error.text = ""
			_refresh()
		else:
			close()
		_swallow()
		return
	if event.is_action("up"):
		_move(-1)
		_swallow()
	elif event.is_action("down"):
		_move(1)
		_swallow()
	elif event.is_action("attack_z") or event.is_action("interact") or event.is_action("ui_accept"):
		_confirm()
		_swallow()
	elif event.is_action("attack_x"):
		if _phase == &"confirm":
			_phase = &"list"
			_error.text = ""
			_refresh()
		else:
			close()
		_swallow()


func _swallow() -> void:
	if swallow_input:
		get_viewport().set_input_as_handled()


func _move(delta: int) -> void:
	if _phase != &"list" or not ClassBook.can_advance(_level, _class_id):
		return
	_index = posmod(_index + delta, ClassBook.FIRST_JOBS.size())
	_error.text = ""
	_refresh()


func _confirm() -> void:
	if ClassBook.is_first_job(_class_id) or not ClassBook.can_advance(_level, _class_id):
		close()
		return
	var job: StringName = ClassBook.FIRST_JOBS[_index]
	if _phase != &"confirm":
		_phase = &"confirm"
		_refresh()
		return
	if _path == "" or not SaveGame.exists(_path):
		_error.text = "Could not save the class."
		_refresh()
		return
	var save: SaveGame = SaveGame.load_from(_path)
	if save.rejected or not save.is_playable() or not ClassBook.can_advance(save.level, save.class_id):
		_error.text = "Could not save the class."
		if not save.rejected and save.is_playable():
			_level = save.level
			_class_id = save.class_id
		_refresh()
		return
	save.class_id = job
	var error: Error = save.save_to(_path)
	if error != OK:
		_error.text = "Could not save the class."
		_refresh()
		return
	_class_id = job
	_phase = &"done"
	_error.text = ""
	_refresh()


func _load_from_save() -> void:
	_path = ""
	_level = 1
	_class_id = ClassBook.RANGER
	var path: String = CharacterSelectView.chosen_path
	if path == "":
		path = SaveGame.default_path
	if path != "" and SaveGame.exists(path):
		var save: SaveGame = SaveGame.load_from(path)
		if not save.rejected and save.is_playable():
			_path = path
			_level = save.level
			_class_id = save.class_id


func _on_ticked(_tick: int) -> void:
	if not auto_offer or driver == null or is_open():
		return
	if driver.setup != &"town":
		_checked_paths.clear()
		return
	if character_select != null and character_select.visible:
		return
	var path: String = CharacterSelectView.chosen_path
	if path == "":
		path = SaveGame.default_path
	if path == "" or _checked_paths.has(path):
		return
	_checked_paths[path] = true
	_load_from_save()
	if ClassBook.can_advance(_level, _class_id):
		open()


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
	panel.name = "Panel"
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -440
	panel.offset_top = -220
	panel.offset_right = 440
	panel.offset_bottom = 220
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
	_body = Label.new()
	_body.name = "Body"
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_theme_font_size_override("font_size", 20)
	_body.add_theme_color_override("font_color", Color(0.86, 0.86, 0.82))
	column.add_child(_body)
	for i: int in ClassBook.FIRST_JOBS.size():
		var label: Label = Label.new()
		label.name = "Job%d" % (i + 1)
		label.add_theme_font_size_override("font_size", 22)
		column.add_child(label)
		_job_labels.append(label)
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
	_title.text = "Class Advancement"
	var choose: String = KeyLabel.for_action(&"attack_z") if InputMap.has_action(&"attack_z") else "Z"
	var back: String = KeyLabel.for_action(&"attack_x") if InputMap.has_action(&"attack_x") else "X"
	if ClassBook.is_first_job(_class_id):
		_body.text = "You are a %s." % ClassBook.label(_class_id)
		for i: int in _job_labels.size():
			var id: StringName = ClassBook.FIRST_JOBS[i]
			_job_labels[i].text = "%s    %s" % [ClassBook.label(id), ClassBook.blurb(id)]
			_paint(_job_labels[i], id == _class_id, id != _class_id)
		_hint.text = "%s / Esc  close" % back
		return
	if not ClassBook.can_advance(_level, _class_id):
		_body.text = "Reach level %d to choose Rena's first job." % ClassBook.UNLOCK_LEVEL
		for i: int in _job_labels.size():
			var locked: StringName = ClassBook.FIRST_JOBS[i]
			_job_labels[i].text = "%s    %s" % [ClassBook.label(locked), ClassBook.blurb(locked)]
			_paint(_job_labels[i], false, true)
		_hint.text = "%s / Esc  close" % back
		return
	if _phase == &"confirm":
		var job: StringName = ClassBook.FIRST_JOBS[_index]
		_body.text = "Become a %s? This cannot be undone." % ClassBook.label(job)
		for i: int in _job_labels.size():
			var id: StringName = ClassBook.FIRST_JOBS[i]
			_job_labels[i].text = "%s    %s" % [ClassBook.label(id), ClassBook.blurb(id)]
			_paint(_job_labels[i], i == _index, false)
		_hint.text = "%s  confirm    %s  back" % [choose, back]
		return
	_body.text = "You have reached Lv. %d. Choose Rena's first job. This cannot be undone." % ClassBook.UNLOCK_LEVEL
	for i: int in _job_labels.size():
		var id: StringName = ClassBook.FIRST_JOBS[i]
		_job_labels[i].text = "%s    %s" % [ClassBook.label(id), ClassBook.blurb(id)]
		_paint(_job_labels[i], i == _index, false)
	_hint.text = "↑↓  choose    %s  select    %s / Esc  close" % [choose, back]


func _paint(label: Label, selected: bool, muted: bool) -> void:
	if selected:
		label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45))
	elif muted:
		label.add_theme_color_override("font_color", Color(0.48, 0.50, 0.56))
	else:
		label.add_theme_color_override("font_color", Color(0.92, 0.92, 0.88))
