class_name StageBanner
extends CanvasLayer
## Dungeon stage flow on screen: how many monsters are left, "gate open" once
## they are down, and "STAGE CLEAR" when the player walks into the gate. Then
## the next stage loads after CLEAR_SECONDS (back to the arena after the last). Hidden
## in rooms without a gate. Reads the sim; the restart goes through SimDriver.

@export var driver: SimDriver

## How long "STAGE CLEAR" shows before the stage restarts. # ours
const CLEAR_SECONDS: float = 2.5

var _status: Label
var _clear: Label
var _clear_left: float = -1.0


func _ready() -> void:
	layer = 5
	_build()
	if driver == null:
		return
	if not driver.is_node_ready():
		await driver.ready
	driver.ticked.connect(_on_ticked)
	_on_ticked(driver.world.tick)


func is_cleared() -> bool:
	return _clear_left >= 0.0


func _process(delta: float) -> void:
	if _clear_left < 0.0:
		return
	_clear_left -= delta
	if _clear_left < 0.0 and driver != null:
		var next: StringName = SimSetup.next_stage(driver.setup)
		if next != &"":
			driver.advance_stage(next)
		else:
			driver.change_setup(&"arena")


func _on_ticked(_tick: int) -> void:
	var world: SimWorld = driver.world
	var gated: bool = world.room != null and world.room.has_door
	_status.visible = gated and not is_cleared()
	if not gated:
		return
	_status.text = status_text(world)
	for event: SimEvent in world.events:
		if event.type == &"door_enter" and not is_cleared():
			_clear_left = CLEAR_SECONDS
			_clear.text = clear_text(driver.setup)
			_clear.visible = true
			_status.visible = false


## "STAGE CLEAR" between stages, "DUNGEON CLEAR" after the last one.
static func clear_text(setup: StringName) -> String:
	return "STAGE CLEAR" if SimSetup.next_stage(setup) != &"" else "DUNGEON CLEAR"


## "Monsters left: n", then "Gate open" once they are all down.
static func status_text(world: SimWorld) -> String:
	if world.door_open():
		return "Gate open  -  head right  >>"
	return "Monsters left: %d" % world.monsters_left()


func _build() -> void:
	_status = Label.new()
	_status.name = "Status"
	_status.anchor_left = 0.5
	_status.anchor_right = 0.5
	_status.offset_left = -300
	_status.offset_right = 300
	_status.offset_top = 64
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.add_theme_font_size_override("font_size", 24)
	_status.add_theme_color_override("font_color", Color(0.95, 0.92, 0.82))
	_status.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08, 0.9))
	_status.add_theme_constant_override("outline_size", 6)
	_status.visible = false
	add_child(_status)
	_clear = Label.new()
	_clear.name = "Clear"
	_clear.text = "STAGE CLEAR"
	_clear.anchor_left = 0.5
	_clear.anchor_right = 0.5
	_clear.anchor_top = 0.32
	_clear.offset_left = -400
	_clear.offset_right = 400
	_clear.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_clear.add_theme_font_size_override("font_size", 64)
	_clear.add_theme_color_override("font_color", Color(1.0, 0.86, 0.38))
	_clear.add_theme_color_override("font_outline_color", Color(0.15, 0.08, 0.02, 0.95))
	_clear.add_theme_constant_override("outline_size", 12)
	_clear.visible = false
	add_child(_clear)
