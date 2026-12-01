class_name DungeonRun
extends RefCounted
## Stats for one dungeon run, from stage 1 to the boss, read from sim events
## after each tick (view side: they feed the results screen and never touch
## the sim). `active` survives the scene reload between stages.

## Technique points for a move used for the 1st, 2nd, 3rd... time in a run;
## later uses give the last value. Rewards variety (docs/systems/09). # ours
const TECHNIQUE_STEPS: Array[int] = [10, 6, 3, 1]

static var active: DungeonRun = null

var ticks: int = 0
var hits: int = 0
var max_combo: int = 0
var hits_taken: int = 0
var damage_taken: int = 0
var technique: int = 0
var _uses: Dictionary[StringName, int] = {}


static func start() -> DungeonRun:
	active = DungeonRun.new()
	return active


func seconds() -> int:
	return ticks / 60


## Adds one tick of `world` (its events) for the player fighter (index 0).
func record(world: SimWorld) -> void:
	if world.fighters.is_empty():
		return
	ticks += 1
	var player: SimFighter = world.fighters[0]
	for event: SimEvent in world.events:
		match event.type:
			&"hit":
				if event.actor == player.id:
					hits += 1
					var target: SimFighter = _fighter(world, event.target)
					if target != null and not world.is_door(target):
						max_combo = maxi(max_combo, target.combo)
				elif event.target == player.id:
					hits_taken += 1
					damage_taken += event.damage
			&"move_start":
				if event.actor == player.id:
					var used: int = _uses.get(event.move_id, 0)
					technique += TECHNIQUE_STEPS[mini(used, TECHNIQUE_STEPS.size() - 1)]
					_uses[event.move_id] = used + 1


static func _fighter(world: SimWorld, id: int) -> SimFighter:
	for f: SimFighter in world.fighters:
		if f.id == id:
			return f
	return null
