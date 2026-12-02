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
static var pending_kill_exp: int = 0


static func has_run() -> bool:
	return _run_setup != &""


static func reset_run() -> void:
	run_kill_exp = 0
	run_start_level = 1
	_run_setup = &""
	_run_path = ""
	pending_kill_exp = 0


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
	pending_kill_exp = 0
	_run_setup = setup
	_run_path = path


func _on_ticked(_tick: int) -> void:
	if driver == null or driver.world == null:
		return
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
	var to_grant: int = gained + pending_kill_exp
	if to_grant <= 0:
		return
	var save: SaveGame = SaveGame.load_from(path)
	Progression.grant(save, to_grant)
	if save.save_to(path) != OK:
		pending_kill_exp = to_grant
		push_warning("ProgressTracker: cannot write %s" % path)
		return
	pending_kill_exp = 0
	run_kill_exp += to_grant
