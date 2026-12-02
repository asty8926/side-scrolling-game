class_name SimAI
extends RefCounted
## Deterministic monster AI (M1 step 4). Each tick a monster's brain turns the
## world state into the buttons it "holds" for that tick; the usual combat and
## movement code then plays them, like a player's input. No randomness, so
## replays and rollback stay exact.
##
## WALKER: face the nearest living player; walk toward it while it is within
## `ai_aggro_range` and farther than `ai_stop_range`; when it is within
## `ai_attack_range` on about the same height and the cooldown is over,
## press the attack move's button (its long startup is the telegraph).
## With `ai_retreat_range` > 0, walk away while the player is closer than
## that (a ranged monster keeping its pocket; default 0 leaves melee and
## the Slinger standing). Facing still turns toward the player, so a throw
## in range comes out toward them.
## With `ai_far_move`, a player farther than the attack range but within
## `ai_far_range` gets that move instead (a boss's charge). With
## `ai_mid_move`, a player in between the attack range and `ai_mid_range`
## gets that move (a boss's jump smash; its horizontal speed is aimed so the landing smash meets the player). With `ai_anti_air_move`, a player
## in the air above it (more than a third of a body higher) and within the
## attack range gets that move (an uppercut or jump smash). When HP is at
## most `ai_enrage_hp_pct` of max and the player is within `ai_enrage_range`,
## `ai_enrage_move` is used (a boss's phase-2 shockwave). Farther than that,
## the usual mid, far and walk choices still run, so the boss can close in.


## Buttons `f` holds this tick (an InputFrame bitmask), and its cooldown tick.
static func think(world: SimWorld, f: SimFighter) -> int:
	if f.character >= world.characters.size():
		return 0
	var data: CharacterData = world.characters[f.character]
	if data.ai == CharacterData.AiKind.NONE or f.is_dead():
		return 0
	if f.ai_ticks > 0:
		f.ai_ticks -= 1
	if f.is_incapacitated() or f.is_in_move() or not f.is_grounded():
		return 0
	var target: SimFighter = nearest_player(world, f)
	if target == null:
		return 0
	var dx: int = target.x - f.x
	var dir: int = SimFighter.RIGHT if dx > 0 else (SimFighter.LEFT if dx < 0 else f.facing)
	var distance: int = absi(dx)
	if distance > data.ai_aggro_range:
		return 0
	f.facing = dir
	var height: int = world.movement.height if world.movement != null else 0
	var above: int = target.y - f.y
	if data.ai_anti_air_move != &"" and distance <= data.ai_attack_range and not target.is_grounded() and above > height / 3 and above < height * 3 and f.ai_ticks == 0:
		return _press_ai_move(f, data, data.ai_anti_air_move)
	var same_height: bool = absi(target.y - f.y) < height
	var enraged: bool = data.ai_enrage_move != &"" and data.ai_enrage_hp_pct > 0 and data.max_hp > 0 and f.hp * 100 <= data.max_hp * data.ai_enrage_hp_pct
	if enraged and same_height and distance <= data.ai_enrage_range and f.ai_ticks == 0:
		return _press_ai_move(f, data, data.ai_enrage_move)
	if distance <= data.ai_attack_range and same_height and f.ai_ticks == 0:
		return _press_ai_move(f, data, data.ai_attack_move)
	if data.ai_mid_move != &"" and distance <= data.ai_mid_range and same_height and f.ai_ticks == 0:
		return _press_ai_move(f, data, data.ai_mid_move)
	if data.ai_far_move != &"" and distance <= data.ai_far_range and same_height and f.ai_ticks == 0:
		return _press_ai_move(f, data, data.ai_far_move)
	if distance > data.ai_stop_range:
		return InputFrame.RIGHT if dir == SimFighter.RIGHT else InputFrame.LEFT
	if data.ai_retreat_range > 0 and distance < data.ai_retreat_range:
		return InputFrame.LEFT if dir == SimFighter.RIGHT else InputFrame.RIGHT
	return 0




## Starts `move_id` and resets the attack cooldown.
static func _press_ai_move(f: SimFighter, data: CharacterData, move_id: StringName) -> int:
	var moveset: MoveSet = data.moveset
	f.ai_ticks = data.ai_cooldown_ticks
	return SimCombat.button_of(moveset.moves[moveset.index_of(move_id)])



## Sets `f.vx` so a jump attack lands with its landing smash on the nearest
## player. Monsters only. The move's `start_vx` stays as a fallback when there
## is no target or the air time cannot be measured.
static func aim_jump_velocity(world: SimWorld, f: SimFighter, move: MoveData) -> void:
	if f.player != SimFighter.NO_PLAYER or move.start_vy == 0 or world.movement == null:
		return
	var ticks: int = world.movement.air_ticks_to_land(move.start_vy)
	if ticks <= 0:
		return
	var target: SimFighter = nearest_player(world, f)
	if target == null:
		return
	var aim_x: int = target.x
	if f.character < world.characters.size():
		var moveset: MoveSet = world.characters[f.character].moveset
		if moveset != null and move.land_move != &"":
			var land: int = moveset.index_of(move.land_move)
			if land >= 0:
				var land_move: MoveData = moveset.moves[land]
				if not land_move.hitboxes.is_empty():
					# Put the first landing box's center on the target.
					aim_x = target.x - f.facing * land_move.hitboxes[0].offset_x
	var travel: int = (aim_x - f.x) * f.facing
	if travel < 0:
		travel = 0
	# Nearest integer speed. Cap at twice the data's start_vx so a typo in
	# mid range cannot launch the boss across the room.
	var cap: int = maxi(move.start_vx * 2, 1)
	var speed: int = mini((travel + ticks / 2) / ticks, cap)
	f.vx = speed * f.facing


## The closest living player-controlled fighter (ties: lowest id) on this
## side of every closed barrier, or null.
static func nearest_player(world: SimWorld, f: SimFighter) -> SimFighter:
	var best: SimFighter = null
	var best_distance: int = 0
	for other: SimFighter in world.fighters:
		if other.player == SimFighter.NO_PLAYER or other.is_dead():
			continue
		if world.barrier_between(f.x, other.x):
			continue  # a closed sub-room barrier: this section has not started
		var distance: int = absi(other.x - f.x)
		if best == null or distance < best_distance:
			best = other
			best_distance = distance
	return best


## A one-frame history holding `held` (pressed on this tick).
static func history_for(held: int) -> InputHistory:
	var history: InputHistory = InputHistory.new()
	history.push(InputFrame.from_held(0, 0, held))
	return history
