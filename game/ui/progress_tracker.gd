class_name ProgressTracker
extends Node
## Awards kill EXP in dungeon rooms and writes the active character slot
## (docs/systems/14). View and app only; never the sim.

@export var driver: SimDriver
var save_path: String = ""
## Kill EXP and starting level for the current dungeon run (results screen).
static var run_kill_exp: int = 0
static var run_start_level: int = 1
static var _run_setup: StringName = &""
static var _run_path: String = ""
## Kill EXP granted in memory but not yet written (retried on the next tick).
## Kept with `pending_path` so a later slot change or leaving the dungeon
## cannot drop it or give it to another character.
static var pending_kill_exp: int = 0
static var pending_path: String = ""


static func has_run() -> bool:
	return _run_setup != &""


## Clears the results-screen totals. Does not drop a pending award.
static func reset_run() -> void:
	run_kill_exp = 0
	run_start_level = 1
	_run_setup = &""
	_run_path = ""


## Drops a pending award (tests only).
static func reset_pending() -> void:
	pending_kill_exp = 0
	pending_path = ""


func _ready() -> void:
	if driver == null:
		return
	if not driver.is_node_ready():
		await driver.ready
	driver.ticked.connect(_on_ticked)


func _begin_run(path: String, setup: StringName) -> void:
	var save: SaveGame = SaveGame.load_from(path)
	run_start_level = save.level
	run_kill_exp = 0
	_run_setup = setup
	_run_path = path


func _retry_pending() -> void:
	if pending_kill_exp <= 0 or pending_path == "":
		return
	var save: SaveGame = SaveGame.load_from(pending_path)
	Progression.grant(save, pending_kill_exp)
	if save.save_to(pending_path) != OK:
		push_warning("ProgressTracker: cannot write %s" % pending_path)
		return
	# Only the current run's results should count this award.
	if has_run() and pending_path == _run_path:
		run_kill_exp += pending_kill_exp
	pending_kill_exp = 0
	pending_path = ""


func _on_ticked(_tick: int) -> void:
	if driver == null or driver.world == null:
		return
	# Retry a failed write even after leaving the dungeon or changing slot.
	_retry_pending()
	if not SimSetup.is_dungeon(driver.setup):
		if has_run():
			reset_run()
		return
	var path: String = save_path if save_path != "" else SaveGame.default_path
	if path == "":
		return
	# Start a run when entering a dungeon, or when the character slot
	# changes. Do not reset across stages of the same dungeon.
	if not has_run() or path != _run_path:
		_begin_run(path, driver.setup)
	var gained: int = 0
	for event: SimEvent in driver.world.events:
		if event.type != &"death":
			continue
		var fighter: SimFighter = null
		for f: SimFighter in driver.world.fighters:
			if f.id == event.actor:
				fighter = f
				break
		if fighter == null or not driver.world.is_monster(fighter):
			continue
		if fighter.character >= driver.world.characters.size():
			continue
		gained += Progression.kill_exp(driver.world.characters[fighter.character].id)
	# A pending award stays on its original path; only fold it in here
	# when this tick is still writing that same slot.
	var to_grant: int = gained
	if pending_path == path:
		to_grant += pending_kill_exp
	if to_grant <= 0:
		return
	var save: SaveGame = SaveGame.load_from(path)
	Progression.grant(save, to_grant)
	if save.save_to(path) != OK:
		pending_kill_exp = to_grant
		pending_path = path
		push_warning("ProgressTracker: cannot write %s" % path)
		return
	pending_kill_exp = 0
	pending_path = ""
	run_kill_exp += to_grant
