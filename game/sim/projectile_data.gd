class_name ProjectileData
extends Resource
## One projectile (an arrow) a move fires, in sub-units and ticks. It flies
## straight in the facing direction at `speed`, hits the first hurtbox it
## overlaps (with the move's damage, hitstun and KD), then disappears; it also
## disappears at a room wall or after `lifetime_ticks`.

## Move tick it is fired on (inside the move's active phase). # proposal, tune
@export_range(0, 300, 1, "suffix:tick") var spawn_tick: int = 6
## Spawn point forward from the shooter's feet. # proposal, tune
@export_range(-2000, 5000, 10, "suffix:sub") var offset_x: int = 400
## Spawn height above the shooter's feet. # proposal, tune
@export_range(0, 5000, 10, "suffix:sub") var offset_y: int = 800
## Sub-units per tick (400 = 24 m/s). # proposal, tune
@export_range(1, 3000, 10, "suffix:sub/tick") var speed: int = 400
## Ticks before it vanishes. # proposal, tune
@export_range(1, 600, 1, "suffix:ticks") var lifetime_ticks: int = 30
## # proposal, tune
@export_range(10, 5000, 10, "suffix:sub") var width: int = 500
## # proposal, tune
@export_range(10, 2000, 10, "suffix:sub") var height: int = 120


## Hits before it is spent. 1 = an arrow (stops on its first target).
## More = a lingering area (Perfect Storm's tornado): it flies on and hits
## every target it overlaps, then waits `rehit_ticks` before hitting again.
@export_range(1, 50, 1, "suffix:hits") var max_hits: int = 1
@export_range(0, 120, 1, "suffix:ticks") var rehit_ticks: int = 0
## Single-hit arrows only: how many targets it flies through after the first
## (Rail Stinger pierces 1). It never hits the same fighter twice in a row. [doc]
@export_range(0, 8, 1, "suffix:targets") var pierce: int = 0

@export_group("Aura")
## A healing area left where the projectile appears (Perfect Storm's Aura of
## Nature), for this many ticks; 0 = none. [doc] ElWiki: 3 s.
@export_range(0, 1800, 1, "suffix:ticks") var aura_ticks: int = 0
## Width and height of the area around its center / above the floor. # ours
@export_range(0, 20000, 100, "suffix:sub") var aura_width: int = 0
@export_range(0, 10000, 100, "suffix:sub") var aura_height: int = 2000
## Ticks between two heals. [doc] ElWiki: "a little faster than every second".
@export_range(1, 600, 1, "suffix:ticks") var aura_period: int = 55
## Each heal: percent of max HP and of max MP for every player inside. [doc]
@export_range(0, 100, 1, "suffix:%") var aura_hp_pct: int = 0
@export_range(0, 100, 1, "suffix:%") var aura_mp_pct: int = 0


func has_aura() -> bool:
	return aura_ticks > 0


func is_multi_hit() -> bool:
	return max_hits > 1


func validate(first_active: int, last_active: int) -> Array[String]:
	var problems: Array[String] = []
	if max_hits < 1 or rehit_ticks < 0 or (max_hits > 1 and rehit_ticks < 1):
		problems.append("max_hits must be >= 1, and a multi-hit projectile needs rehit_ticks >= 1")
	if aura_ticks < 0 or (aura_ticks > 0 and (aura_width <= 0 or aura_height <= 0 or aura_period < 1)):
		problems.append("an aura needs aura_width, aura_height and aura_period > 0")
	if aura_hp_pct < 0 or aura_hp_pct > 100 or aura_mp_pct < 0 or aura_mp_pct > 100:
		problems.append("aura_hp_pct and aura_mp_pct must be in [0, 100]")
	if pierce < 0 or (pierce > 0 and is_multi_hit()):
		problems.append("pierce must be >= 0 and only on a single-hit projectile")
	if speed <= 0 or lifetime_ticks < 1 or width <= 0 or height <= 0:
		problems.append("speed, lifetime_ticks, width and height must be > 0")
	if spawn_tick < first_active or spawn_tick > last_active:
		problems.append("spawn_tick %d is outside the move's active phase (%d..%d)" % [spawn_tick, first_active, last_active])
	return problems
