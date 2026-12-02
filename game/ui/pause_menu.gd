class_name PauseMenu
extends CanvasLayer
## Esc or Start: pauses the sim and shows Resume, Fullscreen on/off, the
## controls (physical key labels, so AZERTY shows W, plus the gamepad
## buttons) and Quit. Esc, Start or Resume closes it. Presses made in the
## menu never reach the sim.

@export var driver: SimDriver
@export var display_mode: DisplayMode
@export var sound_fx: SoundFx
@export var character_select: CharacterSelectView
@export var skill_window: SkillWindow
@export var inventory_window: InventoryWindow
@export var class_window: ClassWindow

## Gameplay actions and what they do, in the order shown.
const CONTROLS: Array[Array] = [
	[&"left", "walk left (double-tap: run)"],
	[&"right", "walk right (double-tap: run)"],
	[&"up", "jump (twice: double jump)"],
	[&"down", "drop through a platform"],
	[&"attack_z", "kick (Z strings)"],
	[&"attack_x", "arrows (X strings)"],
	[&"skill_1", "skill 1"],
	[&"skill_2", "skill 2"],
	[&"skill_3", "skill 3"],
	[&"skill_4", "skill 4"],
	[&"skill_menu", "skill window"],
	[&"inventory_menu", "inventory"],
	[&"awaken", "awaken"],
	[&"interact", "talk (town)"],
]
## Rooms the menu can jump to: [setup, button text].
const ROOMS: Array[Array] = [
	[&"training", "Practice"],
	[&"arena", "Training room"],
	[&"town", "Town"],
	[&"dungeon", "Dungeon: stage 1"],
	[&"dungeon_3", "Dungeon: boss room"],
]
const DEBUG_CONTROLS: Array[Array] = [
	[&"debug_overlay", "debug overlay"],
	[&"debug_pause", "pause the sim"],
	[&"debug_step", "step one tick"],
	[&"debug_reset", "reset dummy and monsters"],
	[&"debug_kd_gauge", "KD gauges"],
	[&"debug_record_replay", "record a replay"],
]

var _root: Control
var _fullscreen_button: Button
var _sound_button: Button
var _resume_button: Button
var _controls_label: Label


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_root.visible = false
	if display_mode != null:
		display_mode.fullscreen_changed.connect(func(_on: bool) -> void: _refresh())


func is_open() -> bool:
	return _root != null and _root.visible


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo() or not event.is_action_pressed(&"pause_menu"):
		return
	if is_open():
		close()
	else:
		open()
	get_viewport().set_input_as_handled()


## Puts keyboard focus back on Resume (inventory closes over an open pause menu).
func restore_keyboard_focus() -> void:
	if is_open() and _resume_button != null:
		_resume_button.grab_focus()


func open() -> void:
	if is_open():
		return
	if driver != null:
		driver.hold_pause(&"menu", true)
	_refresh()
	_root.visible = true
	_resume_button.grab_focus()


func close() -> void:
	if not is_open():
		return
	_root.visible = false
	if driver != null:
		driver.hold_pause(&"menu", false)
		driver.discard_buffered_input()


## Closes the pause menu and opens character select (pick or create a slot).
func open_character_select() -> void:
	close()
	if character_select != null:
		character_select.open()


func open_skill_window() -> void:
	close()
	if skill_window != null:
		skill_window.open()


func open_inventory_window() -> void:
	close()
	if inventory_window != null:
		inventory_window.open()


func open_class_window() -> void:
	close()
	if class_window != null:
		class_window.open()


## Leaves the menu and loads another room (a restart when it is the current one).
func go_to(setup: StringName) -> void:
	close()
	if driver != null:
		driver.change_setup(setup)


## Volume steps the Sound button cycles through.
const VOLUME_STEPS: Array[int] = [0, 25, 50, 80, 100]


## Next volume step (Off, 25, 50, 80, 100, then Off again); saved.
func cycle_volume() -> void:
	if sound_fx != null:
		var next: int = VOLUME_STEPS[0]
		for step: int in VOLUME_STEPS:
			if step > sound_fx.volume:
				next = step
				break
		sound_fx.set_volume(next)
	_refresh()


func toggle_fullscreen() -> void:
	if display_mode != null:
		display_mode.set_fullscreen(not display_mode.is_fullscreen())
	_refresh()


## The controls list as shown (public for tests).
static func controls_text() -> String:
	var lines: PackedStringArray = PackedStringArray()
	for row: Array in CONTROLS:
		lines.append(_row(row))
	if OS.is_debug_build():
		lines.append("")
		for row: Array in DEBUG_CONTROLS:
			lines.append(_row(row))
	lines.append("")
	lines.append("F11 / Alt+Enter  fullscreen     Esc / Start  this menu")
	return "\n".join(lines)


static func _row(row: Array) -> String:
	var action: StringName = row[0]
	var what: String = row[1]
	var key: String = KeyLabel.for_action(action) if InputMap.has_action(action) else "?"
	var pad: String = GamepadMap.for_action(action)
	if pad == "":
		return "%-6s %s" % [key, what]
	return "%-6s %-14s %s" % [key, pad, what]


func _refresh() -> void:
	var on: bool = display_mode.is_fullscreen() if display_mode != null else false
	_fullscreen_button.text = "Fullscreen: %s" % ("On" if on else "Off")
	var level: int = sound_fx.volume if sound_fx != null else 0
	_sound_button.text = "Sound: %s" % ("Off" if level == 0 else "%d%%" % level)
	_controls_label.text = controls_text()


func _build() -> void:
	_root = Control.new()
	_root.name = "Menu"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var dim: ColorRect = ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0.0, 0.0, 0.0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "Panel"
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -330
	panel.offset_right = 330
	panel.offset_top = -460
	panel.offset_bottom = 460
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.08, 0.11, 0.94)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", style)
	_root.add_child(panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	var title: Label = Label.new()
	title.text = "Paused"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	column.add_child(title)
	_resume_button = _button(column, "Resume", "ResumeButton", close)
	_fullscreen_button = _button(column, "Fullscreen", "FullscreenButton", toggle_fullscreen)
	_sound_button = _button(column, "Sound", "SoundButton", cycle_volume)
	_button(column, "Characters", "CharactersButton", open_character_select)
	_button(column, "Skills", "SkillsButton", open_skill_window)
	_button(column, "Inventory", "InventoryButton", open_inventory_window)
	_button(column, "Class", "ClassButton", open_class_window)
	var rooms: HBoxContainer = HBoxContainer.new()
	rooms.name = "Rooms"
	rooms.add_theme_constant_override("separation", 12)
	column.add_child(rooms)
	for entry: Array in ROOMS:
		var room_setup: StringName = entry[0]
		var label: String = entry[1]
		var button: Button = _button(rooms, label, "Room_%s" % room_setup, go_to.bind(room_setup))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(column, "Quit", "QuitButton", func() -> void: get_tree().quit())
	var heading: Label = Label.new()
	heading.text = "Controls"
	heading.add_theme_font_size_override("font_size", 22)
	column.add_child(heading)
	_controls_label = Label.new()
	_controls_label.name = "Controls"
	_controls_label.add_theme_font_size_override("font_size", 16)
	_controls_label.add_theme_color_override("font_color", Color(0.86, 0.86, 0.82))
	column.add_child(_controls_label)


func _button(parent: Control, text: String, node_name: String, action: Callable) -> Button:
	var button: Button = Button.new()
	button.name = node_name
	button.text = text
	button.custom_minimum_size = Vector2(0, 44)
	button.add_theme_font_size_override("font_size", 20)
	button.pressed.connect(action)
	parent.add_child(button)
	return button
