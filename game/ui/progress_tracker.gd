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
## Tests set this to a fixed 0-99 so drops are deterministic; -1 rolls at random.
static var last_drop_roll: int = -1
static var last_drops: Array[StringName] = []
var _drops: Array[StringName] = []


static func has_run() -> bool:
	return _run_setup != &""


static func reset_run() -> void:
	run_kill_exp = 0
	run_start_level = 1
	_run_setup = &""
	_run_path = ""
	pending_kill_exp = 0
	last_drops = []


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
	_drops = []
	last_drops = []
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
		var monster_id: StringName = driver.world.characters[fighter.character].id
		gained += Progression.kill_exp(monster_id)
		var roll: int = last_drop_roll if last_drop_roll >= 0 else randi() % 100
		var drop_id: StringName = GearBook.roll_drop(monster_id, roll)
		if drop_id != &"":
			_drops.append(drop_id)
	var to_grant: int = gained + pending_kill_exp
	if to_grant <= 0 and _drops.is_empty():
		return
	var save: SaveGame = SaveGame.load_from(path)
	if to_grant > 0:
		Progression.grant(save, to_grant)
	for drop_id: StringName in _drops:
		save.items[drop_id] = save.items.get(drop_id, 0) + 1
		last_drops.append(drop_id)
	if save.save_to(path) != OK:
		pending_kill_exp = to_grant
		push_warning("ProgressTracker: cannot write %s" % path)
		return
	pending_kill_exp = 0
	if to_grant > 0:
		run_kill_exp += to_grant
