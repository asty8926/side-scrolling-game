class_name PracticeHud
extends CanvasLayer
## Always-on combo practice readout in the training room: the current move
## and a 32-tick input strip (one column per simulation tick). View only.
## The symbols match the F1 debug overlay (`DebugOverlay.input_row`).

const INPUT_COLUMNS: int = 32

@export var driver: SimDriver

var _title: Label
var _move: Label
var _inputs: Label


func _ready() -> void:
	layer = 18
	var root: Control = Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_title = _make_label(root, "Title", Vector2(1500, 16), 26, Color(1.0, 0.86, 0.45))
	_title.text = "Practice"
	_move = _make_label(root, "Move", Vector2(20, 860), 22, Color(0.95, 0.95, 0.9))
	_inputs = _make_label(root, "Inputs", Vector2(20, 900), 22, Color(0.95, 0.95, 0.9))


func _process(_delta: float) -> void:
	visible = driver != null and driver.setup == &"training"
	if visible and driver.world != null:
		refresh(driver.world)


## Rebuilds the move line and the input strip (public for tests).
func refresh(world: SimWorld) -> void:
	_move.text = _move_line(world)
	if world.histories.is_empty():
		_inputs.text = ""
		return
	_inputs.text = "inputs  %s" % DebugOverlay.input_row(world.histories[0], INPUT_COLUMNS)


static func _move_line(world: SimWorld) -> String:
	if world.fighters.is_empty():
		return ""
	var fighter: SimFighter = world.fighters[0]
	var move: MoveData = SimCombat.current_move(world, fighter)
	var combo_count: int = 0
	for other: SimFighter in world.fighters:
		if other.player == SimFighter.NO_PLAYER:
			combo_count = maxi(combo_count, other.combo)
	var combo: String = "combo %d" % combo_count
	if move == null:
		return "free    %s" % combo
	var shown: int = maxi(0, fighter.move_tick - 1)
	var phase_name: String = ["idle", "startup", "ACTIVE", "recovery"][SimCombat.phase_at(move, shown)]
	return "%s  %d/%d %s    %s" % [move.id, shown, move.length(), phase_name, combo]


static func _make_label(parent: Control, id: String, pos: Vector2, size: int, color: Color) -> Label:
	var label: Label = Label.new()
	label.name = id
	label.position = pos
	label.add_theme_font_size_override(&"font_size", size)
	label.add_theme_color_override(&"font_color", color)
	label.add_theme_constant_override(&"outline_size", 8)
	label.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.85))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label
