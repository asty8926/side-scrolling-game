class_name SimDriver
extends Node
## Steps the SimWorld exactly once per physics tick (60 Hz, see project.godot).
##
## It owns the world and exposes it read-only to view and debug nodes. Views
## read `world` to draw; they never write to it.
## InputSampler builds each per-tick InputFrame before the sim step.

## Emitted after each sim tick, with the new tick number.
signal ticked(tick: int)
## Emitted after each sim tick with the input frames that tick consumed.
signal stepped(frames: Array[InputFrame])
## change_setup(next) could not switch; the current setup keeps running.
signal setup_change_failed(next: StringName)

## Seed of the world created when this node enters the tree.
@export var world_seed: int = 1
## Which SimSetup builds the world (static data + initial entities).
@export var setup: StringName = &"test_room"

var world: SimWorld = SimWorld.new(1)
## Setup picked from the pause menu; survives the scene reload that applies it.
static var setup_override: StringName = &""
## change_setup reloads the scene (so views match the new world). Tests turn
## this off and get the new world in place instead.
var reload_on_change: bool = true
## Player HP and MP carried into the next dungeon stage ([hp, mp], empty = none).
static var carry: PackedInt64Array = PackedInt64Array()
## Debug: when true the sim does not advance (F2); F3 steps one tick.
var paused: bool = false
## Set by the pause menu: no ticks, and F2/F3/F4 are ignored, whatever the
## debug pause says; the debug pause is kept for when the menu closes.
var menu_paused: bool = false:
	set(value):
		menu_paused = value
		if value:
			_hold_view = true
## Why the UI holds the sim (e.g. &"menu", &"talk"); menu_paused is true
## while any reason is set, so one UI closing never resumes under another.
var _pause_reasons: Dictionary[StringName, bool] = {}
## True from a pause until the next sim tick: views keep showing the last
## tick, so resuming between two ticks never drags them backward.
var _hold_view: bool = false
var _step_requested: bool = false
var input_settings: InputSettings
var _sampler: InputSampler


func _ready() -> void:
	if Engine.physics_ticks_per_second != SimUnits.TICKS_PER_SECOND:
		push_error("SimDriver: physics_ticks_per_second is %d, the sim expects %d" % [Engine.physics_ticks_per_second, SimUnits.TICKS_PER_SECOND])
	# `godot --path . -- --setup=dungeon` starts in another room.
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--setup=") and setup_override == &"":
			setup_override = StringName(arg.trim_prefix("--setup="))
	if setup_override != &"" and SimSetup.has_setup(setup_override):
		setup = setup_override
	var created: SimWorld = SimSetup.create(setup, world_seed)
	if created == null:
		carry = PackedInt64Array()  # never carry HP/MP into a later, unrelated setup
		set_physics_process(false)
		return
	world = created
	_apply_carry()
	input_settings = load("res://data/input_settings.tres") as InputSettings
	if input_settings == null:
		push_error("SimDriver: failed to load res://data/input_settings.tres")
		set_physics_process(false)
		return
	var problems: Array[String] = input_settings.validate()
	if not problems.is_empty():
		push_error("SimDriver: invalid input settings: %s" % "; ".join(problems))
		set_physics_process(false)
		return
	_sampler = InputSampler.new()
	add_child(_sampler)


func _unhandled_input(event: InputEvent) -> void:
	# Debug only: F4 resets the training dummy between two ticks.
	if not OS.is_debug_build() or event.is_echo() or menu_paused:
		return
	if event.is_action_pressed(&"debug_reset"):
		world.reset_dummies()
	elif event.is_action_pressed(&"debug_pause"):
		paused = not paused
	elif event.is_action_pressed(&"debug_step"):
		paused = true
		_step_requested = true


func _physics_process(_delta: float) -> void:
	# Pausing skips sim steps (not Engine.time_scale), so a step is exactly one tick.
	if menu_paused or (paused and not _step_requested):
		_hold_view = true
		return
	_step_requested = false
	step_once()


## Goes on to the next dungeon stage, keeping the player's HP and MP (Elsword
## keeps them between stages).
func advance_stage(next: StringName) -> void:
	if not world.fighters.is_empty():
		carry = PackedInt64Array([world.fighters[0].hp, world.fighters[0].mp])
	change_setup(next)


func _apply_carry() -> void:
	if carry.size() == 2 and not world.fighters.is_empty():
		world.fighters[0].hp = carry[0]
		world.fighters[0].mp = carry[1]
	carry = PackedInt64Array()


## Deferred scene reload for change_setup; a failed reload is reported, not
## silently dropped (the current room then keeps running).
func _reload_scene() -> void:
	if not is_inside_tree():
		return
	var err: Error = get_tree().reload_current_scene()
	if err != OK:
		carry = PackedInt64Array()  # the current room keeps running; drop the abandoned HP/MP
		push_error("SimDriver.change_setup: could not reload the scene for '%s' (%s)" % [setup_override, error_string(err)])
		setup_change_failed.emit(setup_override)


## Switches to another SimSetup (pause menu: training arena or the dungeon,
## or a restart after a stage clear).
func change_setup(next: StringName) -> void:
	if not SimSetup.has_setup(next):
		carry = PackedInt64Array()
		push_error("SimDriver.change_setup: unknown setup '%s'" % next)
		setup_change_failed.emit(next)
		return
	setup_override = next
	if reload_on_change and is_inside_tree():
		_reload_scene.call_deferred()
		return
	var created: SimWorld = SimSetup.create(next, world_seed)
	if created == null:
		carry = PackedInt64Array()
		setup_change_failed.emit(next)
		return
	setup = next
	world = created
	_apply_carry()


## Interpolation fraction for views: 1.0 (hold the last tick) while no ticks
## run and until the first tick after resuming, so a paused picture stands
## still and never steps back; the engine's fraction otherwise.
static func view_fraction(driver: SimDriver) -> float:
	if driver != null and (driver.menu_paused or driver.paused or driver._hold_view):
		return 1.0
	return Engine.get_physics_interpolation_fraction()


## Sets or clears one UI pause reason; the sim runs again only when no reason
## is left.
func hold_pause(reason: StringName, on: bool) -> void:
	if on:
		_pause_reasons[reason] = true
	else:
		_pause_reasons.erase(reason)
	menu_paused = not _pause_reasons.is_empty()


## True while `reason` holds the sim paused (e.g. &"menu", &"talk").
func is_paused_by(reason: StringName) -> bool:
	return _pause_reasons.has(reason)


## Drops input pressed while paused (see InputSampler.discard_latches).
func discard_buffered_input() -> void:
	if _sampler != null:
		_sampler.discard_latches()


## One sim tick. Called by _physics_process; tests may call it directly.
func step_once() -> void:
	var inputs: Array[InputFrame] = _collect_inputs()
	world.step(inputs)
	_hold_view = false
	ticked.emit(world.tick)
	stepped.emit(inputs)


func _collect_inputs() -> Array[InputFrame]:
	var frames: Array[InputFrame] = []
	if _sampler != null:
		frames.append(_sampler.sample_tick())
	return frames
