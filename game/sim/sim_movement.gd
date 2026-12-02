class_name SimMovement
extends RefCounted
## Fighter movement on the 2D gameplay plane (docs/systems/01-combat-inputs.md,
## Movement). Pure integer rules, one call per fighter per tick:
##
## - Hold ← / → to walk; double tap (`>>` / `<<`) to dash that way and face it.
## - A double-tap during attack recovery queues the run and delays its start
##   so a quick opposite press (`<<>`) flips facing in place with no step.
## - While dashing, a single press of the opposite direction stops the dash and
##   turns around with zero speed on that tick.
## - Releasing the dash direction on the ground stops the dash.
## - Runs only start on the ground: a double-tap in the air does nothing.
## - ↑ jumps (buffered, so a press just before landing still jumps); ↑ in the
##   air is the double jump. Jumping while running keeps `dash_jump_speed`.
## - In the air, ← / → steer by `air_accel` per tick up to `air_max_speed`;
##   with no direction held the fighter keeps its horizontal speed.
## - ↓ on a one-way platform drops through it; ↓ on the floor does nothing.
## - One-way platforms only stop downward motion from above; walls clamp x.


## The fighter's walk speed: its character's own (monsters) or the shared one.
static func walk_speed(world: SimWorld, f: SimFighter) -> int:
	if f.character < world.characters.size() and world.characters[f.character].walk_speed > 0:
		return world.characters[f.character].walk_speed
	return world.movement.walk_speed


## False when `f` stands on a platform it no longer overlaps (walked or was
## pushed off the edge).
static func has_support(world: SimWorld, f: SimFighter) -> bool:
	if f.ground < 0 or world.room == null or f.ground >= world.room.platforms.size():
		return true
	var platform: RoomPlatform = world.room.platforms[f.ground]
	var half: int = world.movement.half_width
	return not (f.x + half < platform.left() or f.x - half > platform.right())


## Starts a fall from the ledge. Pushed off while lying or getting up: fall,
## and lie down again (full timer) on landing.
static func lose_support(f: SimFighter) -> void:
	f.ground = SimFighter.IN_AIR
	f.vy = 0
	f.air_jumps = 1
	if f.is_down():
		f.down_state = SimFighter.DOWN_FALLING
		f.down_ticks = 0


static func step_fighter(world: SimWorld, f: SimFighter, history: InputHistory) -> void:
	var m: MovementParams = world.movement
	var room: RoomLayout = world.room
	var window: int = world.input_settings.double_tap_window_ticks
	var attacking: bool = f.is_in_move() or f.is_incapacitated()
	var held: int = 0 if attacking else history.held_now()
	var pressed: int = 0 if attacking else history.pressed_ago(0)
	var dir: int = 0
	if (held & InputFrame.RIGHT) != 0:
		dir += 1
	if (held & InputFrame.LEFT) != 0:
		dir -= 1

	# Dash start / reverse / stop.
	var reversed: bool = apply_dash_intent(world, f, history, attacking, pressed, dir, window)

	# Horizontal speed.
	if reversed or f.lock_x_this_tick:
		f.vx = 0
		f.lock_x_this_tick = false
	elif not f.is_grounded() and (f.is_incapacitated() or f.is_in_move()):
		pass  # launched, juggled, knocked away, or attacking in the air: keep the speed
	elif not f.is_grounded() and not attacking:
		f.vx = air_speed(m, f.vx, dir)
		if dir != 0 and f.dash_dir == 0:
			f.facing = dir
	elif f.dash_dir != 0:
		f.vx = f.dash_dir * m.dash_speed
	else:
		f.vx = dir * walk_speed(world, f)
		# Monsters keep the facing SimAI already set, so a retreat walk
		# can move away while still looking at the player.
		if dir != 0 and f.player != SimFighter.NO_PLAYER:
			f.facing = dir

	# Drop-through, jump, double jump.
	if f.is_grounded() and f.ground >= 0 and (pressed & InputFrame.DOWN) != 0:
		f.ground = SimFighter.IN_AIR
		f.drop_ticks = m.drop_ticks
		f.vy = 0
		f.air_jumps = 1
		world.emit_event(&"drop", f.id)
	elif not attacking and f.is_grounded() and history.buffered_press(InputFrame.UP, world.input_settings.buffer_ticks):
		f.ground = SimFighter.IN_AIR
		f.vy = m.jump_velocity
		f.air_jumps = 1
		if f.dash_dir != 0:
			f.vx = f.dash_dir * m.dash_jump_speed
		world.emit_event(&"jump", f.id)
	elif (not attacking or (not f.is_incapacitated() and SimCombat.in_air_recovery(world, f))) \
			and not f.is_grounded() and f.air_jumps > 0 and history.buffered_press(InputFrame.UP, 0):
		if f.is_in_move():
			SimCombat.cancel_move(f)  # ↑Z ↑ ↑Z: the double jump cancels the air attack's recovery
		f.vy = m.double_jump_velocity
		f.air_jumps -= 1
		f.air_moves = 0
		world.emit_event(&"double_jump", f.id)

	# Integrate x, clamp to walls.
	f.x = clampi(f.x + f.vx, room.left + m.half_width, room.right - m.half_width)

	# Still supported? Walking off a platform edge starts a fall.
	if not has_support(world, f):
		lose_support(f)

	if f.is_grounded():
		return

	# Gravity, then vertical move with one-way landing.
	var gravity: int = m.gravity
	var air_move: MoveData = SimCombat.current_move(world, f)
	if air_move != null and not f.is_grounded() and f.move_tick < air_move.hover_ticks and f.air_moves <= 1:
		f.vy = 0
		gravity = 0
	elif f.character < world.characters.size():
		var data: CharacterData = world.characters[f.character]
		if f.down_state == SimFighter.DOWN_FALLING:
			gravity = data.down_fall_gravity
		else:
			gravity += f.juggle * data.juggle_gravity_step
	f.vy = maxi(f.vy - gravity, -m.max_fall_speed)
	var old_y: int = f.y
	var new_y: int = f.y + f.vy
	# Platforms are ignored on every tick the drop timer is running, including
	# the drop tick itself (so drop_ticks = 1 still falls through).
	var dropping: bool = f.drop_ticks > 0
	if dropping:
		f.drop_ticks -= 1
	var landed_on: int = SimFighter.IN_AIR
	var landed_y: int = new_y
	if f.vy <= 0:
		if new_y <= room.floor_y:
			landed_on = SimFighter.ON_FLOOR
			landed_y = room.floor_y
		if not dropping:
			var tier_height: int = world.tier_height
			for i: int in room.platforms.size():
				var platform: RoomPlatform = room.platforms[i]
				var top: int = platform.top(room.floor_y, tier_height)
				var overlaps: bool = f.x + m.half_width >= platform.left() and f.x - m.half_width <= platform.right()
				if overlaps and old_y >= top and new_y <= top and (landed_on == SimFighter.IN_AIR or top > landed_y):
					landed_on = i
					landed_y = top
	if landed_on != SimFighter.IN_AIR:
		f.y = landed_y
		f.vy = 0
		f.ground = landed_on
		f.air_jumps = 1
		f.drop_ticks = 0
		f.juggle = 0
		f.air_moves = 0
		if f.is_incapacitated():
			f.vx = 0
		world.emit_event(&"land", f.id)
		SimCombat.on_land(world, f)
	else:
		f.y = new_y


## Horizontal speed after one airborne tick of steering toward `dir`.
## Holding the direction you already move in faster than air_max_speed
## (a dash jump) keeps that speed; otherwise speed moves toward
## dir * air_max_speed by at most air_accel. No direction keeps speed.
static func air_speed(m: MovementParams, vx: int, dir: int) -> int:
	if dir == 0:
		return vx
	var target: int = dir * m.air_max_speed
	if signi(vx) == dir and absi(vx) >= m.air_max_speed:
		return vx
	if vx < target:
		return mini(vx + m.air_accel, target)
	return maxi(vx - m.air_accel, target)


## Updates dash_dir, facing, and the recovery-dash queue. Also used during
## hit-stop so a `>` or a second tap pressed while frozen still counts, but
## x does not move until the pause ends.
static func apply_dash_intent(world: SimWorld, f: SimFighter, history: InputHistory, attacking: bool, pressed: int, dir: int, window: int) -> bool:
	var queue: int = _advance_dash_queue(world, f, pressed, dir)
	# 1 = still queued, turned in place, or expired unheld: no x movement.
	# 2 = the queued run just started: dash_dir is set, use dash speed.
	if queue == 1:
		return true
	if queue == 2:
		return false
	var started: int = 0
	var reverse_press: bool = false
	if f.dash_dir != 0:
		var against: int = InputFrame.LEFT if f.dash_dir == SimFighter.RIGHT else InputFrame.RIGHT
		reverse_press = (pressed & against) != 0
	# An opposite press during a dash is always the reverse (below), even when it
	# also completes a double tap. A recovery double-tap is queued in
	# try_dash_cancel; idle double-taps start the run on the second-tap tick.
	if not reverse_press and not attacking and f.is_grounded() and f.queued_dash_ticks == 0 and not f.lock_x_this_tick:
		if history.double_tap(InputFrame.RIGHT, window) and (pressed & InputFrame.RIGHT) != 0:
			started = SimFighter.RIGHT
		elif history.double_tap(InputFrame.LEFT, window) and (pressed & InputFrame.LEFT) != 0:
			started = SimFighter.LEFT
	var reversed: bool = false
	if started != 0:
		f.dash_dir = started
		f.facing = started
		world.emit_event(&"dash", f.id)
	elif f.dash_dir != 0:
		var opposite: int = InputFrame.LEFT if f.dash_dir == SimFighter.RIGHT else InputFrame.RIGHT
		if (pressed & opposite) != 0:
			f.facing = -f.dash_dir
			f.dash_dir = 0
			reversed = true
			world.emit_event(&"dash_reverse", f.id)
		elif f.is_grounded() and dir != f.dash_dir:
			f.dash_dir = 0
			f.dash_attack_ticks = world.input_settings.dash_attack_linger_ticks
			world.emit_event(&"dash_stop", f.id)
	return reversed


## Counts down a recovery-queued dash. 0 = no queue, 1 = hold x still this
## tick, 2 = the run just started (apply dash speed).
static func _advance_dash_queue(world: SimWorld, f: SimFighter, pressed: int, dir: int) -> int:
	if f.queued_dash_ticks <= 0:
		return 0
	var against: int = InputFrame.LEFT if f.queued_dash_dir == SimFighter.RIGHT else InputFrame.RIGHT
	if (pressed & against) != 0:
		f.facing = -f.queued_dash_dir
		f.queued_dash_dir = 0
		f.queued_dash_ticks = 0
		f.dash_dir = 0
		f.dash_attack_ticks = 0
		world.emit_event(&"turn_cancel", f.id)
		return 1
	f.queued_dash_ticks -= 1
	if f.queued_dash_ticks <= 0:
		if dir == f.queued_dash_dir and f.queued_dash_dir != 0 and f.is_grounded():
			f.dash_dir = f.queued_dash_dir
			f.facing = f.queued_dash_dir
			world.emit_event(&"dash", f.id)
			f.queued_dash_dir = 0
			f.queued_dash_ticks = 0
			return 2
		f.queued_dash_dir = 0
		f.queued_dash_ticks = 0
		f.dash_attack_ticks = 0
	return 1
