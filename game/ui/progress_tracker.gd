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
## Monotonic id of the current results run. A pending award stores the id
## it came from, so a retry after leaving and coming back cannot appear on
## the next results screen.
static var _run_id: int = 0
## Kill EXP granted in memory but not yet written (retried on the next tick).
## Kept with `pending_path` so a later slot change or leaving the dungeon
## cannot drop it or give it to another character.
static var pending_kill_exp: int = 0
static var pending_path: String = ""
static var pending_run_id: int = 0
## The part of `pending_kill_exp` that belongs to `pending_run_id` (for the
## results total). The rest is still written to the slot, but not shown on
## a later run.
static var pending_run_exp: int = 0
## Tests set this to a fixed 0-99 so drops are deterministic; -1 rolls at random.
static var last_drop_roll: int = -1
static var last_drops: Array[StringName] = []
static var pending_drops: Array[StringName] = []
## Monster ids whose kills still need to count toward the slot's quest.
## Only kills that already counted on the active hunt are queued, with that hunt's id.
static var pending_quest_kills: Array[StringName] = []
static var pending_quest_id: StringName = &""


static func has_run() -> bool:
	return _run_setup != &""


## Clears the results-screen totals. Does not drop a pending award.
static func reset_run() -> void:
	run_kill_exp = 0
	run_start_level = 1
	_run_setup = &""
	_run_path = ""
	last_drops = []


## Drops a pending award (tests only).
static func reset_pending() -> void:
	pending_kill_exp = 0
	pending_path = ""
	pending_run_id = 0
	pending_run_exp = 0
	pending_drops = []
	pending_quest_kills = []
	pending_quest_id = &""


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
	_run_id += 1


func _hold_pending(path: String, amount: int) -> void:
	if pending_path != "" and pending_path != path:
		push_warning("ProgressTracker: still cannot write %s" % pending_path)
		return
	pending_path = path
	pending_kill_exp += amount
	if pending_run_id != _run_id:
		pending_run_id = _run_id
		pending_run_exp = amount
	else:
		pending_run_exp += amount


func _retry_pending() -> void:
	if (pending_kill_exp <= 0 and pending_drops.is_empty() and pending_quest_kills.is_empty()) or pending_path == "":
		return
	var save: SaveGame = SaveGame.load_from(pending_path)
	if pending_kill_exp > 0:
		Progression.grant(save, pending_kill_exp)
	for drop_id: StringName in pending_drops:
		if save.items.has(drop_id):
			save.items[drop_id] += 1
		else:
			save.items[drop_id] = 1
	if pending_quest_id != &"" and save.quest_id == pending_quest_id:
		for monster_id: StringName in pending_quest_kills:
			QuestBook.note_kill(save, monster_id)
	if save.save_to(pending_path) != OK:
		push_warning("ProgressTracker: cannot write %s" % pending_path)
		return
	# Only the originating run's results should count this award.
	if has_run() and pending_path == _run_path and pending_run_id == _run_id:
		run_kill_exp += pending_run_exp
		last_drops.append_array(pending_drops)
	reset_pending()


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
	var drops: Array[StringName] = []
	var quest_kills: Array[StringName] = []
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
			drops.append(drop_id)
		quest_kills.append(monster_id)
	if gained <= 0 and drops.is_empty() and quest_kills.is_empty():
		return
	var save: SaveGame = SaveGame.load_from(path)
	if gained > 0:
		Progression.grant(save, gained)
	for drop_id: StringName in drops:
		if save.items.has(drop_id):
			save.items[drop_id] += 1
		else:
			save.items[drop_id] = 1
	var counted_kills: Array[StringName] = []
	for monster_id: StringName in quest_kills:
		if QuestBook.note_kill(save, monster_id):
			counted_kills.append(monster_id)
	if save.save_to(path) != OK:
		if gained > 0:
			_hold_pending(path, gained)
		if not drops.is_empty() or not counted_kills.is_empty():
			if pending_path == "" or pending_path == path:
				pending_path = path
				pending_drops.append_array(drops)
				if not counted_kills.is_empty():
					pending_quest_kills.append_array(counted_kills)
					pending_quest_id = save.quest_id
		push_warning("ProgressTracker: cannot write %s" % path)
		return
	if gained > 0:
		run_kill_exp += gained
	last_drops = drops
