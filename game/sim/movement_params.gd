@tool
class_name MovementParams
extends Resource
## Integer fixed-point movement tuning, in sub-units (1 m = 1000) and ticks
## (60/s). All defaults are our proposals, not Elsword data. Edit the .tres
## in the Inspector, restart to apply (hot reload is #44).

@export_group("Ground movement")
## Sub-units per tick. # proposal, tune
@export_range(1, 2000, 1, "suffix:sub/tick") var walk_speed: int = 65
## Run, sub-units per tick: 12.5 CW/s [est], between 10.5 (too slow, t27u)
## and 15 (too fast, t25u).
@export_range(1, 3000, 1, "suffix:sub/tick") var dash_speed: int = 125
@export_group("Jump")
## Upward sub-units per tick when jumping. With gravity 18 the jump rises
## 15 ticks to 2040 sub and lands after 31, matching footage (GD-6) [seen].
@export_range(1, 1000, 1, "suffix:sub/tick") var jump_velocity: int = 280
## Second jump in the air. # proposal, tune
@export_range(1, 1000, 1, "suffix:sub/tick") var double_jump_velocity: int = 280
## Sub-units per tick per tick. # proposal, tune
@export_range(1, 100, 1, "suffix:sub/tick²") var gravity: int = 18
## Max downward sub-units per tick. # proposal, tune
@export_range(1, 1000, 1, "suffix:sub/tick") var max_fall_speed: int = 300
@export_group("Air")
## Horizontal speed kept from a run when jumping (dash jump). Lower than the
## run so a running jump hops one or two platforms, not half the room. # ours (t25u)
@export_range(0, 3000, 1, "suffix:sub/tick") var dash_jump_speed: int = 120
## Steering toward ← / → in the air: speed change per tick. # ours (t25u)
@export_range(0, 200, 1, "suffix:sub/tick²") var air_accel: int = 5
## Top speed reachable by steering in the air (a dash jump that is faster
## keeps its speed while the same direction is held). # ours (t25u)
@export_range(0, 3000, 1, "suffix:sub/tick") var air_max_speed: int = 65
@export_group("Collision")
## Pushbox half-width (x is its center, y its feet). # proposal, tune
@export_range(1, 2000, 1, "suffix:sub") var half_width: int = 300
## Pushbox height. # proposal, tune
@export_range(1, 4000, 1, "suffix:sub") var height: int = 1400
## Ticks of ignoring the platform after pressing down. # proposal, tune
@export_range(1, 60, 1, "suffix:ticks") var drop_ticks: int = 12


func validate() -> Array[String]:
	var problems: Array[String] = []
	if walk_speed <= 0 or dash_speed < walk_speed:
		problems.append("walk_speed must be > 0 and dash_speed >= walk_speed")
	if jump_velocity <= 0 or double_jump_velocity <= 0 or gravity <= 0 or max_fall_speed <= 0:
		problems.append("jump velocities, gravity and max_fall_speed must be > 0")
	elif jump_velocity <= gravity or double_jump_velocity <= gravity:
		problems.append("jump_velocity and double_jump_velocity must be > gravity, or the jump does not rise")
	if dash_jump_speed < 0 or air_accel < 0 or air_max_speed < 0:
		problems.append("dash_jump_speed, air_accel and air_max_speed must be >= 0")
	if half_width <= 0 or height <= 0 or drop_ticks < 1:
		problems.append("half_width, height and drop_ticks must be > 0")
	return problems


## Peak height above takeoff, with the same discrete integration as the sim.
func single_jump_height() -> int:
	var y: int = 0
	var vy: int = jump_velocity
	while vy > 0:
		vy -= gravity
		y += maxi(vy, 0)
	return y


## Ticks in the air after a takeoff at `start_vy`, using the same gravity step
## as the sim, until the feet meet the takeoff height again.
func air_ticks_to_land(start_vy: int) -> int:
	var y: int = 0
	var vy: int = start_vy
	for t: int in range(1, 301):
		vy = maxi(vy - gravity, -max_fall_speed)
		var new_y: int = y + vy
		if vy <= 0 and new_y <= 0:
			return t
		y = new_y
	return 0
