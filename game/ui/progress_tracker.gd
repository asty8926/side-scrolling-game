class_name ProgressTracker
extends Node
## Awards kill EXP in dungeon rooms and writes the active character slot
## (docs/systems/14). View and app only; never the sim.

@export var driver: SimDriver
var save_path: String = ""


func _ready() -> void:
	if driver == null:
		return
	if not driver.is_node_ready():
		await driver.ready
	driver.ticked.connect(_on_ticked)


func _on_ticked(_tick: int) -> void:
	if driver == null or driver.world == null:
		return
	if not SimSetup.is_dungeon(driver.setup):
		return
	var path: String = save_path if save_path != "" else SaveGame.default_path
	if path == "":
		return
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
	if gained <= 0:
		return
	var save: SaveGame = SaveGame.load_from(path)
	Progression.grant(save, gained)
	if save.save_to(path) != OK:
		push_warning("ProgressTracker: cannot write %s" % path)
