class_name StageBanner
extends CanvasLayer
## Dungeon stage flow on screen (docs/systems/09-dungeons.md): monsters left
## in this sub-room, "barrier open" when a section is cleared, "break the
## door" once every monster is down, then a white fade and the teleport to
## the next stage `break_delay_ticks` after the door breaks (the sim's
## `stage_exit`). A stage without a door (the boss room) ends with DUNGEON
## CLEAR when its monsters are down, then the results screen (rank) until
## the player continues. Tracks the run's stats (DungeonRun). Hidden outside
## dungeons. Reads the sim; stage changes go through SimDriver.

@export var driver: SimDriver

## How long "DUNGEON CLEAR" shows before going back to the arena. # ours
const CLEAR_SECONDS: float = 2.5
## Fade to white on the teleport, and back in on the next stage. [est]
const FADE_SECONDS: float = 0.5

## Set when a stage ends with a fade, so the next stage's banner fades in.
static var fade_in_pending: bool = false

var _status: Label
var _clear: Label
var _fade: ColorRect
var _clear_left: float = -1.0
var _fade_out_left: float = -1.0
var _fade_in_left: float = -1.0
var _results: ResultsScreen


func _ready() -> void:
	layer = 5
	_build()
	var arriving: bool = fade_in_pending
	if fade_in_pending:
		fade_in_pending = false
		_fade_in_left = FADE_SECONDS
		_fade.color.a = 1.0
	if driver == null:
		return
	if not driver.is_node_ready():
		await driver.ready
	if SimSetup.is_dungeon(driver.setup) and not arriving:
		DungeonRun.start()  # a fresh entry (not a teleport from the last stage)
	driver.ticked.connect(_on_ticked)
	_on_ticked(driver.world.tick)


func is_cleared() -> bool:
	return _clear_left >= 0.0 or _fade_out_left >= 0.0 or results_shown()


func results_shown() -> bool:
	return _results != null and _results.visible


## The results screen node once shown (public for tests).
func results() -> ResultsScreen:
	return _results


## 0 (clear) .. 1 (white) (public for tests).
func fade_amount() -> float:
	return _fade.color.a


func _process(delta: float) -> void:
	if _fade_in_left >= 0.0:
		_fade_in_left -= delta
		_fade.color.a = clampf(_fade_in_left / FADE_SECONDS, 0.0, 1.0)
	if _fade_out_left >= 0.0:
		_fade_out_left -= delta
		_fade.color.a = clampf(1.0 - _fade_out_left / FADE_SECONDS, 0.0, 1.0)
		if _fade_out_left < 0.0:
			_leave_stage()
	if _clear_left >= 0.0:
		_clear_left -= delta
		if _clear_left < 0.0 and driver != null:
			_show_results()


## Teleport: the next stage (HP and MP carry over), or the arena after the last.
func _leave_stage() -> void:
	if driver == null:
		return
	var next: StringName = SimSetup.next_stage(driver.setup)
	if next != &"":
		# A scene reload builds a new banner that fades in; an in-place swap
		# (reload_on_change off) fades this one back in.
		if driver.reload_on_change:
			fade_in_pending = true
		else:
			_fade_in_left = FADE_SECONDS
		driver.advance_stage(next)
	else:
		_show_results()


func _show_results() -> void:
	_clear.visible = false
	_fade.color.a = 0.0
	if _results == null:
		_results = ResultsScreen.new()
		_results.name = "Results"
		_results.continued.connect(_on_results_continued)
		add_child(_results)
	_results.show_run(DungeonRun.active)


func _on_results_continued() -> void:
	DungeonRun.active = null
	if driver != null:
		driver.change_setup(&"arena")


func _on_ticked(tick: int) -> void:
	var world: SimWorld = driver.world
	var dungeon: bool = SimSetup.is_dungeon(driver.setup)
	_status.visible = dungeon and not is_cleared()
	if not dungeon:
		DungeonRun.active = null
		return
	_status.text = status_text(world)
	if is_cleared():
		return
	if DungeonRun.active == null:
		DungeonRun.start()
	if tick > 0:
		DungeonRun.active.record(world)  # tick 0 is a fresh world, not a step
	for event: SimEvent in world.events:
		if event.type == &"stage_exit":
			_fade_out_left = FADE_SECONDS
			_status.visible = false
			return
	if world.door_fighter() == null and world.monsters_left() == 0:
		# The boss room: no door; beating the last monster ends the dungeon.
		_clear_left = CLEAR_SECONDS
		_clear.text = "DUNGEON CLEAR"
		_clear.visible = true
		_status.visible = false


## What to do now, for the player's sub-room.
static func status_text(world: SimWorld) -> String:
	if world.door_broken():
		return "Door broken!"
	if world.door_fighter() != null and world.monsters_left() == 0:
		return "Break the door!  >>"
	if world.room != null and world.room.door == null:
		return "BOSS  -  monsters left: %d" % world.monsters_left()
	var player_x: int = world.fighters[0].x if not world.fighters.is_empty() else 0
	var section: int = world.section_of(player_x)
	var here: int = 0
	for f: SimFighter in world.fighters:
		if world.is_monster(f) and not f.is_dead() and world.section_of(f.home_x) == section:
			here += 1
	if here == 0 and world.room != null and section < world.room.barriers.size() and not world.barrier_closed(section):
		return "Barrier open  -  head right  >>"
	return "Monsters left: %d" % here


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
	_fade = ColorRect.new()
	_fade.name = "Fade"
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.color = Color(1.0, 1.0, 1.0, 0.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
