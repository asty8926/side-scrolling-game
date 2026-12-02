class_name SimWorld
extends RefCounted
## The deterministic simulation. Advances one fixed tick (1/60 s) per step().
##
## Rules (docs/roadmap.md "Determinism rule", AGENTS.md section 3):
## - The only input is the per-player InputFrame list given to step().
## - No scene tree, no nodes, no wall clock, no global random: randomness comes
##   from `rng` (seeded, part of the state).
## - All state is integers (SimUnits fixed-point). Entities live in an Array in
##   insertion order; never iterate a Dictionary for gameplay.
## - Everything that matters is written by snapshot() in a fixed field order,
##   so state_hash() changes if and only if the state changes.

## Snapshot header. Bump SNAPSHOT_VERSION whenever the field list changes.
const SNAPSHOT_MAGIC: int = 0x57534D53  # "SMSW"
const SNAPSHOT_VERSION: int = 24
## Players a world accepts input from (party of up to 4).
const MAX_PLAYERS: int = 4
## Most fighters (players + dummies/mobs) a world and its snapshot hold.
const MAX_FIGHTERS: int = 8

## Ticks stepped since the world was created.
var tick: int = 0
## Seed this world was created with (kept for replays and debugging).
var world_seed: int = 0
## The sim-owned random generator. Only sim code may draw from it.
var rng: SimRng
## Rolling digest of every input frame consumed, so two runs that received
## different inputs never share a hash (early replay desync detection).
var input_digest: int = 0
## Recent input frames per player index (index = InputFrame.player). Grows
## when a new player index first sends input; every known player gets one
## frame per tick (an empty one when nothing was sent).
var histories: Array[InputHistory] = []
## Events emitted during the last step() (cleared at the start of each step).
## Output only, not part of the snapshot or hash.
var events: Array[SimEvent] = []
## Where each fighter began the current tick (barrier sides); rebuilt every
## step, never in a snapshot.
var tick_start_x: PackedInt64Array = PackedInt64Array()
## Static configuration (set once by SimSetup, not part of the snapshot).
## Null room/movement means "no fighters" (e.g. the empty setup).
var room: RoomLayout
var movement: MovementParams
var input_settings: InputSettings = InputSettings.new()
## Derived from room + movement when the fighters' world is configured.
var tier_height: int = 0
## Player-controlled fighters, stable insertion order.
var fighters: Array[SimFighter] = []
## Melee contacts of the current tick (always empty between ticks).
var pending_hits: Array[SimCombat.PendingHit] = []
## Projectiles in flight, in creation (id) order.
var projectiles: Array[SimProjectile] = []
## Most projectiles alive at once (a snapshot limit).
const MAX_PROJECTILES: int = 64
## Dropped recovery items on the floor, in creation (id) order.
var pickups: Array[SimPickup] = []
## Most pickups at once (a snapshot limit; more drops are skipped). # ours
const MAX_PICKUPS: int = 16
## Healing areas on the floor (Aura of Nature).
var auras: Array[SimAura] = []
## Most auras at once (a snapshot limit; more are skipped). # ours
const MAX_AURAS: int = 8
## A pickup vanishes after this long. # ours
const PICKUP_LIFETIME_TICKS: int = 1800
## A living player this close (center to center, sub) picks it up. # ours
const PICKUP_REACH: int = 500
## Static character data, indexed by each fighter's `character` field.
var characters: Array[CharacterData] = []
## Entities in stable insertion order.
var entities: Array[SimEntity] = []
var _next_entity_id: int = 1
## Remaining ticks of a Special Active blackout (0 = none). Part of the snapshot.
var skill_blackout_ticks: int = 0
## Fighter id of the current blackout caster, or -1.
var skill_blackout_caster: int = -1


func _init(seed_value: int = 1) -> void:
	world_seed = seed_value
	rng = SimRng.new(seed_value)


## Sets the static room/movement/input data. Returns the validation problems
## (empty = configured). Call before adding fighters.
func configure(room_layout: RoomLayout, movement_params: MovementParams, settings: InputSettings) -> Array[String]:
	var problems: Array[String] = []
	if room_layout == null or movement_params == null or settings == null:
		problems.append("room, movement and input settings are required")
		return problems
	var movement_problems: Array[String] = movement_params.validate()
	problems.append_array(movement_problems)
	# Room checks derive the tier height from the jump, which needs valid movement.
	if movement_problems.is_empty():
		problems.append_array(room_layout.validate(movement_params))
	problems.append_array(settings.validate())
	if problems.is_empty():
		room = room_layout
		movement = movement_params
		input_settings = settings
		tier_height = room_layout.tier_height(movement_params)
	return problems


## Adds a fighter for `player` standing on the floor at the room spawn.
## Returns its id, or -1 when the world has no room configured or is full.
func add_fighter(player: int, character_index: int = 0) -> int:
	if room == null or movement == null:
		push_error("SimWorld.add_fighter: configure() the world first")
		return -1
	if fighters.size() >= MAX_FIGHTERS:
		push_error("SimWorld.add_fighter: at most %d fighters fit in a snapshot" % MAX_FIGHTERS)
		return -1
	if player < SimFighter.NO_PLAYER or player >= MAX_PLAYERS:
		push_error("SimWorld.add_fighter: player %d is not NO_PLAYER or in [0, %d)" % [player, MAX_PLAYERS])
		return -1
	if character_index < 0 or character_index >= characters.size():
		push_error("SimWorld.add_fighter: unknown character %d (add_character first)" % character_index)
		return -1
	var fighter: SimFighter = SimFighter.new()
	fighter.id = _next_entity_id
	_next_entity_id += 1
	fighter.player = player
	fighter.character = character_index
	fighter.x = room.spawn_x
	fighter.home_x = room.spawn_x
	fighter.hp = characters[character_index].max_hp
	fighter.y = room.floor_y
	fighters.append(fighter)
	return fighter.id


## Registers static character data. Returns its index, or -1 with an error
## when the data is invalid.
func add_character(data: CharacterData) -> int:
	if data == null:
		push_error("SimWorld.add_character: no data")
		return -1
	var problems: Array[String] = data.validate()
	if not problems.is_empty():
		push_error("SimWorld.add_character: %s is invalid: %s" % [data.id, "; ".join(problems)])
		return -1
	characters.append(data)
	return characters.size() - 1


## Debug reset (F4), between ticks: every fighter without a player (the
## training dummy, monsters, dead or alive) gets full HP, no
## KD/hitstun/combo, and goes back home.
func reset_dummies() -> void:
	for fighter: SimFighter in fighters:
		if fighter.player != SimFighter.NO_PLAYER or is_door(fighter):
			continue
		fighter.hp = characters[fighter.character].max_hp
		fighter.kd = 0
		fighter.kd_bonus = 0
		fighter.kd_bonus_ticks = 0
		fighter.down_state = SimFighter.STANDING
		fighter.down_ticks = 0
		fighter.invuln_ticks = 0
		fighter.juggle = 0
		fighter.ai_ticks = 0
		fighter.hitstun = 0
		fighter.combo = 0
		fighter.last_damage = 0
		fighter.x = fighter.home_x
		fighter.y = room.floor_y if room != null else fighter.y
		fighter.vx = 0
		fighter.vy = 0
		fighter.ground = SimFighter.ON_FLOOR
		fighter.move = SimFighter.NO_MOVE
		fighter.move_tick = 0
	emit_event(&"reset")


## Debug hot reload, between ticks: replaces character `index` with `data`
## if it is valid. Returns the problems (empty = replaced). Fighters playing a
## move that no longer exists stop it.
func replace_character(index: int, data: CharacterData) -> Array[String]:
	var problems: Array[String] = []
	if index < 0 or index >= characters.size() or data == null:
		problems.append("no character %d to replace" % index)
		return problems
	problems = data.validate()
	if not problems.is_empty():
		return problems
	# Moves are stored as indexes: follow each one by its id into the new
	# move set, so a move shifting into a removed move's slot never takes over.
	var old_moves: MoveSet = characters[index].moveset
	var new_moves: MoveSet = data.moveset
	var old_drops: Array[PickupData] = characters[index].drops
	characters[index] = data
	for fighter: SimFighter in fighters:
		if fighter.character != index:
			continue
		# Stored MP never exceeds the new cap (0 when MP is turned off).
		fighter.mp = mini(fighter.mp, data.max_mp * SimFighter.MP_UNIT)
		# Nature's Force never exceeds the new capacity (0 turns it off).
		fighter.nf = mini(fighter.nf, data.nf_max)
		# Stored beads never exceed the new awakening cap (0 when it is off).
		fighter.awk_beads = mini(fighter.awk_beads, data.awk_max_beads)
		# A Mana Break charge never exceeds the MP it would spend.
		fighter.mana_break = mini(fighter.mana_break, fighter.mp)
		if fighter.move != SimFighter.NO_MOVE:
			fighter.move = _same_move(old_moves, new_moves, fighter.move)
			if fighter.move == SimFighter.NO_MOVE:
				fighter.move_tick = 0
				fighter.hit_keys.clear()
		# A continuation window follows its move by id too, or closes.
		if fighter.chain_move != SimFighter.NO_MOVE:
			fighter.chain_move = _same_move(old_moves, new_moves, fighter.chain_move)
			if fighter.chain_move == SimFighter.NO_MOVE:
				fighter.chain_ticks = 0
	# Arrows in flight follow their move too, and vanish without data.
	var alive: Array[SimProjectile] = []
	for projectile: SimProjectile in projectiles:
		if projectile.character == index:
			projectile.move = _same_move(old_moves, new_moves, projectile.move)
		if projectile.move != SimFighter.NO_MOVE and SimCombat.projectile_data(self, projectile) != null:
			alive.append(projectile)
	projectiles = alive
	# Pickups follow their item by id into the new drop table, and vanish
	# when it no longer has that item.
	var kept: Array[SimPickup] = []
	for pickup: SimPickup in pickups:
		if pickup.character == index:
			pickup.index = _same_drop(old_drops, data.drops, pickup.index)
		if pickup_data(pickup) != null:
			kept.append(pickup)
	pickups = kept
	# Auras follow their move like arrows, and vanish without data.
	var kept_auras: Array[SimAura] = []
	for aura: SimAura in auras:
		if aura.character == index:
			aura.move = _same_move(old_moves, new_moves, aura.move)
		if aura.move != SimFighter.NO_MOVE and aura_data(aura) != null:
			kept_auras.append(aura)
	auras = kept_auras
	return problems


## Index in `new_drops` of the item at `index` in `old_drops`, by id, or -1.
static func _same_drop(old_drops: Array[PickupData], new_drops: Array[PickupData], index: int) -> int:
	if index < 0 or index >= old_drops.size() or old_drops[index] == null:
		return -1
	for i: int in new_drops.size():
		if new_drops[i] != null and new_drops[i].id == old_drops[index].id:
			return i
	return -1


## Index in `new_moves` of the move at `move` in `old_moves`, by id, or NO_MOVE.
static func _same_move(old_moves: MoveSet, new_moves: MoveSet, move: int) -> int:
	if old_moves == null or new_moves == null or move < 0 or move >= old_moves.moves.size():
		return SimFighter.NO_MOVE
	return new_moves.index_of(old_moves.moves[move].id)


## Debug hot reload, between ticks: like configure(), then puts fighters that
## stood on a platform that no longer exists into the air.
func replace_static(room_layout: RoomLayout, movement_params: MovementParams, settings: InputSettings) -> Array[String]:
	var problems: Array[String] = configure(room_layout, movement_params, settings)
	if problems.is_empty():
		for fighter: SimFighter in fighters:
			if fighter.ground >= room.platforms.size():
				fighter.ground = SimFighter.IN_AIR
			elif fighter.ground >= 0:
				var platform: RoomPlatform = room.platforms[fighter.ground]
				if fighter.x + movement.half_width < platform.left() or fighter.x - movement.half_width > platform.right():
					# The platform moved away: fall from where the fighter was.
					fighter.ground = SimFighter.IN_AIR
					fighter.vy = 0
					fighter.air_jumps = 1
				else:
					# Stand on the new top (a new tier or tier height).
					fighter.y = platform.top(room.floor_y, tier_height)
			elif fighter.ground == SimFighter.ON_FLOOR:
				fighter.y = room.floor_y
	return problems


## Adds an entity, gives it the next id and returns that id.
## Adding the same entity object twice is an error and returns -1.
func add_entity(entity: SimEntity) -> int:
	if entities.has(entity):
		push_error("SimWorld.add_entity: entity %d is already in the world" % entity.id)
		return -1
	entity.id = _next_entity_id
	_next_entity_id += 1
	entities.append(entity)
	return entity.id


## Advances the simulation by exactly one tick.
## `inputs` may be in any order: frames are applied sorted by player index.
## Invalid frames (player outside [0, MAX_PLAYERS), unknown button bits, a
## second frame for the same player) are reported and ignored.
func step(inputs: Array[InputFrame]) -> void:
	events.clear()
	var ordered: Array[InputFrame] = []
	for frame: InputFrame in inputs:
		if frame.player < 0 or frame.player >= MAX_PLAYERS or not frame.is_valid():
			push_error("SimWorld.step: invalid input frame (player %d, held %d, pressed %d, released %d) at tick %d" % [frame.player, frame.held, frame.pressed, frame.released, tick])
			continue
		ordered.append(frame)
	ordered.sort_custom(_input_before)
	var by_player: Array[InputFrame] = []
	for frame: InputFrame in ordered:
		if by_player.size() > 0 and by_player[-1].player == frame.player:
			push_error("SimWorld.step: two input frames for player %d at tick %d, keeping the first" % [frame.player, tick])
			continue
		by_player.append(frame)

	# Tick and frame count first, so moving or dropping a frame changes the digest.
	input_digest = _fold(input_digest, tick)
	input_digest = _fold(input_digest, by_player.size())
	for frame: InputFrame in by_player:
		input_digest = _fold(input_digest, frame.player)
		input_digest = _fold(input_digest, frame.held)
		input_digest = _fold(input_digest, frame.pressed)
		input_digest = _fold(input_digest, frame.released)

	if by_player.size() > 0:
		while histories.size() <= by_player[-1].player:
			histories.append(InputHistory.new())
	var next: int = 0
	for player: int in histories.size():
		if next < by_player.size() and by_player[next].player == player:
			histories[player].push(by_player[next])
			next += 1
		else:
			histories[player].push(InputFrame.new(player))

	var empty_history: InputHistory = InputHistory.new()
	empty_history.push(InputFrame.new())
	# Hit-stop is a short global tick pause (default 2 ticks, not a long freeze):
	# inputs are already recorded above, so a press during the pause is buffered.
	var frozen: bool = skill_blackout_ticks > 0
	if not frozen:
		for fighter: SimFighter in fighters:
			if fighter.hitstop > 0:
				frozen = true
				break
	if frozen:
		var blackout: bool = skill_blackout_ticks > 0
		var blackout_casters: Array[SimFighter] = []
		var stoics: Array[SimFighter] = []
		# Record dash / reverse / recovery-cancel input during the pause so a
		# `>` or `<<` pressed on a frozen tick still takes effect. Position
		# and move ticks stay frozen unless this is a skill blackout (caster
		# and stoic bosses keep playing).
		tick_start_x = PackedInt64Array()
		if blackout:
			for fighter: SimFighter in fighters:
				tick_start_x.append(fighter.x)
		for fighter: SimFighter in fighters:
			var history: InputHistory = histories[fighter.player] if fighter.player >= 0 and fighter.player < histories.size() else empty_history
			# A button during the pause restarts the MP stance delay (no regen
			# and no delay progress while frozen).
			if history.held_now() != 0:
				fighter.still_ticks = 0
			# NF command keys are `tick - elapsed move/projectile ticks`; a frozen
			# tick advances `tick` but no elapsed ticks, so every key moves by
			# one. Move the last counted key with them, so a command still
			# counts once across hit-stop (e.g. both arrows of X3).
			if fighter.nf_last_key >= 0:
				fighter.nf_last_key += 1
			var move: MoveData = SimCombat.current_move(self, fighter)
			if move != null:
				SimCombat.try_dash_cancel(self, fighter, history, move, false)
			var window: int = input_settings.double_tap_window_ticks
			var attacking: bool = fighter.is_in_move() or fighter.is_incapacitated()
			var held: int = 0 if attacking else history.held_now()
			var pressed: int = history.pressed_ago(0)
			var dir: int = 0
			if (held & InputFrame.RIGHT) != 0:
				dir += 1
			if (held & InputFrame.LEFT) != 0:
				dir -= 1
			SimMovement.apply_dash_intent(self, fighter, history, attacking, pressed, dir, window)
			if blackout and SimCombat.is_skill_blackout_caster(self, fighter):
				SimCombat.tick_blackout(self, fighter)
				blackout_casters.append(fighter)
			elif blackout and _is_stoic(fighter) and fighter.hitstop == 0:
				# Bosses have been immune to blackout restraint since 2015-04-28.
				if fighter.player == SimFighter.NO_PLAYER and fighter.character < characters.size() and characters[fighter.character].ai != CharacterData.AiKind.NONE:
					history = SimAI.history_for(SimAI.think(self, fighter))
				SimCombat.begin_tick(self, fighter, history)
				SimMovement.step_fighter(self, fighter, history)
				SimCombat.apply_motion(self, fighter)
				stoics.append(fighter)
			elif fighter.hitstop > 0:
				fighter.hitstop -= 1
		if blackout:
			SimCombat.separate(self)
			clamp_to_barriers(tick_start_x)
			SimCombat.finish_blackout(self, blackout_casters, stoics)
			clamp_to_barriers(tick_start_x)
			if skill_blackout_ticks > 0:
				skill_blackout_ticks -= 1
				if skill_blackout_ticks == 0:
					skill_blackout_caster = -1
		# Presses made during the pause stay fresh until it ends: frozen
		# frames do not count toward the buffer's age (after the dash reads
		# above, since marking may fold this frame into the previous one).
		for history: InputHistory in histories:
			history.mark_frozen()
		tick += 1
		return
	# The exit timer counts from the tick after the break (combat below may
	# break the door this tick).
	_tick_door()
	# Which side of each barrier a fighter started on: a long root-motion
	# step must not carry it through (clamp_to_barriers).
	tick_start_x = PackedInt64Array()
	for fighter: SimFighter in fighters:
		tick_start_x.append(fighter.x)
	for fighter: SimFighter in fighters:
		var history: InputHistory = histories[fighter.player] if fighter.player >= 0 and fighter.player < histories.size() else empty_history
		if fighter.player == SimFighter.NO_PLAYER and fighter.character < characters.size() and characters[fighter.character].ai != CharacterData.AiKind.NONE:
			history = SimAI.history_for(SimAI.think(self, fighter))
		SimCombat.begin_tick(self, fighter, history)
		SimMovement.step_fighter(self, fighter, history)
	for fighter: SimFighter in fighters:
		SimCombat.apply_motion(self, fighter)
	SimCombat.separate(self)
	clamp_to_barriers(tick_start_x)
	for fighter: SimFighter in fighters:
		SimCombat.resolve_hits(self, fighter)
	SimCombat.apply_hits(self)
	SimCombat.step_projectiles(self)
	# begin_tick may have started a blackout on this still-unfrozen tick;
	# a caster hit (melee or a shot already in flight) must end it now.
	SimCombat.end_blackout_if_caster_hit(self)
	for fighter: SimFighter in fighters:
		SimCombat.fire_projectiles(self, fighter)
	for fighter: SimFighter in fighters:
		SimCombat.advance(fighter)
	clamp_to_barriers(tick_start_x)
	_tick_pickups()
	_tick_auras()

	for entity: SimEntity in entities:
		entity.x += entity.vx
		entity.y += entity.vy

	tick += 1


## A fighter run by SimAI (not a player, not a training dummy).
func is_monster(f: SimFighter) -> bool:
	return f.player == SimFighter.NO_PLAYER and f.character >= 0 and f.character < characters.size() and characters[f.character].ai != CharacterData.AiKind.NONE


func _is_stoic(f: SimFighter) -> bool:
	return f.character >= 0 and f.character < characters.size() and characters[f.character].stoic_hits > 0


## Monsters in a room with monsters_respawn off stay dead (the room can be cleared).
func stays_dead(f: SimFighter) -> bool:
	return room != null and not room.monsters_respawn and is_monster(f)


## Monsters still standing (not dead).
func monsters_left() -> int:
	var n: int = 0
	for f: SimFighter in fighters:
		if is_monster(f) and not f.is_dead():
			n += 1
	return n


## The stage door (a fighter whose data is a DoorData), or null.
func door_fighter() -> SimFighter:
	for f: SimFighter in fighters:
		if is_door(f):
			return f
	return null


func is_door(f: SimFighter) -> bool:
	return f.character >= 0 and f.character < characters.size() and characters[f.character] is DoorData


## The door cannot be hurt while any monster of the stage is alive (Elsword:
## "beat up every single monster in the room… that's the only way you're
## allowed to break down that invincible door").
func door_locked(f: SimFighter) -> bool:
	return is_door(f) and monsters_left() > 0


## True once the door's HP is gone (it is broken and the exit timer runs).
func door_broken() -> bool:
	var door: SimFighter = door_fighter()
	return door != null and door.is_dead()


## Section of x: how many barriers lie left of (or on) it. Section 0 is the
## spawn side.
func section_of(x: int) -> int:
	if room == null:
		return 0
	var n: int = 0
	for bx: int in room.barriers:
		if x > bx:
			n += 1
	return n


## A barrier stays closed while a monster that starts left of it is alive.
func barrier_closed(index: int) -> bool:
	if room == null or index < 0 or index >= room.barriers.size():
		return false
	for f: SimFighter in fighters:
		if is_monster(f) and not f.is_dead() and f.home_x < room.barriers[index]:
			return true
	return false


## True when a closed barrier stands between x positions `a` and `b`.
func barrier_between(a: int, b: int) -> bool:
	if room == null:
		return false
	for i: int in room.barriers.size():
		var bx: int = room.barriers[i]
		if mini(a, b) <= bx and bx < maxi(a, b) and barrier_closed(i):
			return true
	return false


## Keeps every living fighter on its side of each closed barrier (bodies
## touch the wall; nothing walks or is knocked through it), and left of a
## standing door's front face.
## A fighter moved by a teleport this tick (a respawn at home): its barrier
## side is judged from the new spot.
func teleported(f: SimFighter) -> void:
	var index: int = fighters.find(f)
	if index >= 0 and index < tick_start_x.size():
		tick_start_x[index] = f.x


## `start_x` (optional, one per fighter) is where each fighter began the tick;
## the side of a barrier is judged from there, not from the new position.
func clamp_to_barriers(start_x: PackedInt64Array = PackedInt64Array()) -> void:
	if room == null or movement == null:
		return
	var half: int = movement.half_width
	var door: SimFighter = door_fighter()
	if door != null and not door.is_dead():
		# A standing door closes the end of the stage: nobody walks or
		# combos through it (only the door's front face counts).
		var face: int = door.x - characters[door.character].hurtbox.width / 2
		for f: SimFighter in fighters:
			if f != door and not f.is_dead():
				f.x = mini(f.x, face)
	for i: int in room.barriers.size():
		if not barrier_closed(i):
			continue
		var bx: int = room.barriers[i]
		for j: int in fighters.size():
			var f: SimFighter = fighters[j]
			if f.is_dead():
				continue
			var from_x: int = start_x[j] if j < start_x.size() else f.x
			if f.home_x <= bx if is_monster(f) else from_x <= bx:
				f.x = mini(f.x, bx - half)
			else:
				f.x = maxi(f.x, bx + half)


## A broken door counts down its exit timer; at 0 the stage ends
## (`stage_exit`, once).
func _tick_door() -> void:
	var door: SimFighter = door_fighter()
	if door == null or not door.is_dead() or door.down_ticks <= 0:
		return
	door.down_ticks -= 1
	if door.down_ticks == 0:
		emit_event(&"stage_exit", door.id)


## Drops a recovery item where monster `f` died, with its drop chance
## (seeded rng: deterministic). Skipped at MAX_PICKUPS.
func roll_drop(f: SimFighter) -> void:
	var data: CharacterData = characters[f.character]
	if data.drops.is_empty() or data.drop_chance_pct <= 0 or pickups.size() >= MAX_PICKUPS:
		return
	if not rng.chance(data.drop_chance_pct, 100):
		return
	var pickup: SimPickup = SimPickup.new()
	pickup.id = take_id()
	pickup.character = f.character
	pickup.index = rng.range_int(0, data.drops.size() - 1)
	pickup.x = f.x
	pickup.y = f.y
	pickup.ticks_left = PICKUP_LIFETIME_TICKS
	pickups.append(pickup)
	emit_event(&"drop", f.id, pickup.id, data.drops[pickup.index].id)


## The data of a pickup, or null.
func pickup_data(pickup: SimPickup) -> PickupData:
	if pickup.character < 0 or pickup.character >= characters.size():
		return null
	var drops: Array[PickupData] = characters[pickup.character].drops
	return drops[pickup.index] if pickup.index >= 0 and pickup.index < drops.size() else null


## Pickups age; the first living player (HP above 0, in fighter order) within reach
## takes one and recovers HP or MP (`pickup` event).
func _tick_pickups() -> void:
	if pickups.is_empty():
		return
	var kept: Array[SimPickup] = []
	for pickup: SimPickup in pickups:
		pickup.ticks_left -= 1
		var taker: SimFighter = null
		for f: SimFighter in fighters:
			if f.player != SimFighter.NO_PLAYER and f.hp > 0 and not f.is_dead() and absi(f.x - pickup.x) <= PICKUP_REACH and absi(f.y - pickup.y) <= maxi(tier_height, 1000):
				taker = f
				break
		var data: PickupData = pickup_data(pickup)
		if taker != null and data != null:
			_apply_pickup(taker, data)
			emit_event(&"pickup", taker.id, pickup.id, data.id)
		elif pickup.ticks_left > 0 and data != null:
			kept.append(pickup)
	pickups = kept


## Leaves the aura of projectile `shot` (of `owner`'s move) at (x, y).
func add_aura(owner: SimFighter, index: int, shot: ProjectileData, x: int, y: int) -> void:
	if not shot.has_aura() or auras.size() >= MAX_AURAS:
		return
	var aura: SimAura = SimAura.new()
	aura.id = take_id()
	aura.owner = owner.id
	aura.character = owner.character
	aura.move = owner.move
	aura.index = index
	aura.x = x
	aura.y = y
	aura.ticks_left = shot.aura_ticks
	auras.append(aura)
	emit_event(&"aura", owner.id, aura.id)


## The projectile data that left an aura, or null.
func aura_data(aura: SimAura) -> ProjectileData:
	if aura.character < 0 or aura.character >= characters.size():
		return null
	var moveset: MoveSet = characters[aura.character].moveset
	if moveset == null or aura.move >= moveset.moves.size():
		return null
	var shots: Array[ProjectileData] = moveset.moves[aura.move].projectiles
	if aura.index >= shots.size() or not shots[aura.index].has_aura():
		return null
	return shots[aura.index]


## Auras age; every `aura_period` ticks each living player inside recovers a
## share of max HP and MP (`aura_heal` event).
func _tick_auras() -> void:
	if auras.is_empty():
		return
	var kept: Array[SimAura] = []
	for aura: SimAura in auras:
		var shot: ProjectileData = aura_data(aura)
		if shot == null:
			continue
		aura.ticks_left -= 1
		if (shot.aura_ticks - aura.ticks_left) % shot.aura_period == 0:
			for f: SimFighter in fighters:
				if f.player == SimFighter.NO_PLAYER or f.is_dead() or f.hp <= 0:
					continue  # only living players (0 HP and still lying down counts as dying)
				if absi(f.x - aura.x) > shot.aura_width / 2 or f.y < aura.y or f.y > aura.y + shot.aura_height:
					continue
				var stats: CharacterData = characters[f.character]
				f.hp = mini(stats.max_hp, f.hp + stats.max_hp * shot.aura_hp_pct / 100)
				f.mp = mini(stats.max_mp * SimFighter.MP_UNIT, f.mp + stats.max_mp * shot.aura_mp_pct * SimFighter.MP_UNIT / 100)
				emit_event(&"aura_heal", f.id, aura.id)
		if aura.ticks_left > 0:
			kept.append(aura)
	auras = kept


func _apply_pickup(f: SimFighter, data: PickupData) -> void:
	var stats: CharacterData = characters[f.character]
	match data.kind:
		PickupData.Kind.HP_PERCENT:
			f.hp = mini(stats.max_hp, f.hp + stats.max_hp * data.amount / 100)
		PickupData.Kind.MP:
			f.mp = mini(stats.max_mp * SimFighter.MP_UNIT, f.mp + data.amount * SimFighter.MP_UNIT)


## Next id for a fighter, entity or projectile (shared, increasing).
func take_id() -> int:
	var id: int = _next_entity_id
	_next_entity_id += 1
	return id


## Records an event for this tick (used by sim systems).
func emit_event(type: StringName, actor: int = 0, target: int = 0, move_id: StringName = &"") -> void:
	events.append(SimEvent.new(tick, type, actor, target, move_id))


## Records a hit with resolved damage and KD (response is added in #45).
func emit_hit(actor: int, target: int, move: MoveData, damage: int, target_down: bool = false, finishing: bool = false) -> void:
	var event: SimEvent = SimEvent.new(tick, &"hit", actor, target, move.id)
	event.damage = damage
	event.kd = move.kd
	event.camera_shake = move.camera_shake
	event.hit_type = move.hit_type
	event.on_down = target_down
	event.finishing = finishing
	events.append(event)


## Serializes the whole state in a fixed field order (little-endian).
func snapshot() -> PackedByteArray:
	var buf: StreamPeerBuffer = StreamPeerBuffer.new()
	buf.big_endian = false
	buf.put_32(SNAPSHOT_MAGIC)
	buf.put_32(SNAPSHOT_VERSION)
	buf.put_64(tick)
	buf.put_64(world_seed)
	for word: int in rng.get_state():
		buf.put_64(word)
	buf.put_64(input_digest)
	buf.put_64(_next_entity_id)
	buf.put_32(histories.size())
	for history: InputHistory in histories:
		history.write_to(buf)
	buf.put_32(fighters.size())
	for fighter: SimFighter in fighters:
		fighter.write_to(buf)
	buf.put_32(projectiles.size())
	for projectile: SimProjectile in projectiles:
		projectile.write_to(buf)
	buf.put_32(pickups.size())
	for pickup: SimPickup in pickups:
		pickup.write_to(buf)
	buf.put_32(auras.size())
	for aura: SimAura in auras:
		aura.write_to(buf)
	buf.put_32(entities.size())
	for entity: SimEntity in entities:
		buf.put_64(entity.id)
		buf.put_64(entity.x)
		buf.put_64(entity.y)
		buf.put_64(entity.vx)
		buf.put_64(entity.vy)
	buf.put_64(skill_blackout_ticks)
	buf.put_64(skill_blackout_caster)
	return buf.data_array


## SHA-256 of snapshot(), as a lowercase hex string.
func state_hash() -> String:
	var ctx: HashingContext = HashingContext.new()
	var err: Error = ctx.start(HashingContext.HASH_SHA256)
	if err != OK:
		push_error("SimWorld.state_hash: HashingContext.start failed: %s" % error_string(err))
		return ""
	err = ctx.update(snapshot())
	if err != OK:
		push_error("SimWorld.state_hash: HashingContext.update failed: %s" % error_string(err))
		return ""
	return ctx.finish().hex_encode()


## Replaces the whole state with a snapshot. On any problem returns an error
## and leaves the current state untouched.
func restore(data: PackedByteArray) -> Error:
	var buf: StreamPeerBuffer = StreamPeerBuffer.new()
	buf.big_endian = false
	buf.data_array = data
	var header_size: int = 4 + 4 + 8 * 8 + 4 + 4
	if data.size() < header_size:
		push_error("SimWorld.restore: snapshot too small (%d bytes)" % data.size())
		return ERR_INVALID_DATA
	if buf.get_32() != SNAPSHOT_MAGIC:
		push_error("SimWorld.restore: not a SimWorld snapshot (bad magic)")
		return ERR_INVALID_DATA
	var version: int = buf.get_32()
	if version != SNAPSHOT_VERSION and version != 23:
		push_error("SimWorld.restore: snapshot version %d, expected %d" % [version, SNAPSHOT_VERSION])
		return ERR_INVALID_DATA

	var new_tick: int = buf.get_64()
	var new_seed: int = buf.get_64()
	var rng_words: PackedInt64Array = PackedInt64Array()
	for i: int in 4:
		rng_words.append(buf.get_64())
	var new_digest: int = buf.get_64()
	var new_next_id: int = buf.get_64()
	var history_count: int = buf.get_32()
	if history_count < 0 or history_count > MAX_PLAYERS:
		push_error("SimWorld.restore: invalid player history count %d" % history_count)
		return ERR_INVALID_DATA
	var new_histories: Array[InputHistory] = []
	for i: int in history_count:
		var history: InputHistory = InputHistory.read_from(buf)
		if history == null:
			push_error("SimWorld.restore: invalid input history for player %d" % i)
			return ERR_INVALID_DATA
		new_histories.append(history)
	if buf.get_available_bytes() < 4:
		push_error("SimWorld.restore: snapshot truncated before the fighter list")
		return ERR_INVALID_DATA
	var fighter_count: int = buf.get_32()
	if fighter_count < 0 or fighter_count > MAX_FIGHTERS:
		push_error("SimWorld.restore: invalid fighter count %d" % fighter_count)
		return ERR_INVALID_DATA
	var new_fighters: Array[SimFighter] = []
	for i: int in fighter_count:
		var fighter: SimFighter = SimFighter.read_from(buf)
		if fighter == null or (room != null and fighter.ground >= room.platforms.size()) or fighter.player >= MAX_PLAYERS or not _fighter_data_ok(fighter):
			push_error("SimWorld.restore: invalid fighter %d" % i)
			return ERR_INVALID_DATA
		new_fighters.append(fighter)
	if buf.get_available_bytes() < 4:
		push_error("SimWorld.restore: snapshot truncated before the projectile list")
		return ERR_INVALID_DATA
	var projectile_count: int = buf.get_32()
	if projectile_count < 0 or projectile_count > MAX_PROJECTILES:
		push_error("SimWorld.restore: invalid projectile count %d" % projectile_count)
		return ERR_INVALID_DATA
	var new_projectiles: Array[SimProjectile] = []
	for i: int in projectile_count:
		var projectile: SimProjectile = SimProjectile.read_from(buf)
		if projectile == null or SimCombat.projectile_data(self, projectile) == null:
			push_error("SimWorld.restore: invalid projectile %d" % i)
			return ERR_INVALID_DATA
		new_projectiles.append(projectile)
	if buf.get_available_bytes() < 4:
		push_error("SimWorld.restore: snapshot truncated before the pickup list")
		return ERR_INVALID_DATA
	var pickup_count: int = buf.get_32()
	if pickup_count < 0 or pickup_count > MAX_PICKUPS:
		push_error("SimWorld.restore: invalid pickup count %d" % pickup_count)
		return ERR_INVALID_DATA
	var new_pickups: Array[SimPickup] = []
	for i: int in pickup_count:
		var pickup: SimPickup = SimPickup.read_from(buf)
		if pickup == null or pickup_data(pickup) == null:
			push_error("SimWorld.restore: invalid pickup %d" % i)
			return ERR_INVALID_DATA
		new_pickups.append(pickup)
	if buf.get_available_bytes() < 4:
		push_error("SimWorld.restore: snapshot truncated before the aura list")
		return ERR_INVALID_DATA
	var aura_count: int = buf.get_32()
	if aura_count < 0 or aura_count > MAX_AURAS:
		push_error("SimWorld.restore: invalid aura count %d" % aura_count)
		return ERR_INVALID_DATA
	var new_auras: Array[SimAura] = []
	for i: int in aura_count:
		var aura: SimAura = SimAura.read_from(buf)
		if aura == null or aura_data(aura) == null:
			push_error("SimWorld.restore: invalid aura %d" % i)
			return ERR_INVALID_DATA
		new_auras.append(aura)
	if buf.get_available_bytes() < 4:
		push_error("SimWorld.restore: snapshot truncated before the entity list")
		return ERR_INVALID_DATA
	var count: int = buf.get_32()
	var tail: int = 16 if version >= 24 else 0
	if count < 0 or buf.get_available_bytes() != count * 5 * 8 + tail:
		push_error("SimWorld.restore: entity count %d does not match snapshot size %d" % [count, data.size()])
		return ERR_INVALID_DATA
	var new_entities: Array[SimEntity] = []
	for i: int in count:
		var entity: SimEntity = SimEntity.new()
		entity.id = buf.get_64()
		entity.x = buf.get_64()
		entity.y = buf.get_64()
		entity.vx = buf.get_64()
		entity.vy = buf.get_64()
		new_entities.append(entity)

	if not new_fighters.is_empty() and room == null:
		push_error("SimWorld.restore: snapshot has fighters but this world has no room configured")
		return ERR_INVALID_DATA
	var last_id: int = 0
	for fighter: SimFighter in new_fighters:
		if fighter.id <= last_id:
			push_error("SimWorld.restore: fighter ids must be positive and increasing")
			return ERR_INVALID_DATA
		last_id = fighter.id
	var last_fighter_id: int = last_id
	last_id = 0
	for projectile: SimProjectile in new_projectiles:
		if projectile.id <= last_id:
			push_error("SimWorld.restore: projectile ids must be positive and increasing")
			return ERR_INVALID_DATA
		last_id = projectile.id
	last_fighter_id = maxi(last_fighter_id, last_id)
	last_id = 0
	for pickup: SimPickup in new_pickups:
		if pickup.id <= last_id:
			push_error("SimWorld.restore: pickup ids must be positive and increasing")
			return ERR_INVALID_DATA
		last_id = pickup.id
	last_fighter_id = maxi(last_fighter_id, last_id)
	last_id = 0
	for aura: SimAura in new_auras:
		if aura.id <= last_id:
			push_error("SimWorld.restore: aura ids must be positive and increasing")
			return ERR_INVALID_DATA
		last_id = aura.id
	last_fighter_id = maxi(last_fighter_id, last_id)
	last_id = 0
	for entity: SimEntity in new_entities:
		if entity.id <= last_id:
			push_error("SimWorld.restore: entity ids must be positive and increasing (got %d after %d)" % [entity.id, last_id])
			return ERR_INVALID_DATA
		last_id = entity.id
	if new_next_id <= maxi(last_id, last_fighter_id):
		push_error("SimWorld.restore: next entity id %d is not above the last id %d" % [new_next_id, last_id])
		return ERR_INVALID_DATA
	var new_blackout_ticks: int = 0
	var new_blackout_caster: int = -1
	if version >= 24:
		if buf.get_available_bytes() < 16:
			push_error("SimWorld.restore: snapshot truncated before the skill blackout")
			return ERR_INVALID_DATA
		new_blackout_ticks = buf.get_64()
		new_blackout_caster = buf.get_64()
		if new_blackout_ticks < 0 or new_blackout_ticks > 120:
			push_error("SimWorld.restore: invalid skill_blackout_ticks %d" % new_blackout_ticks)
			return ERR_INVALID_DATA

	var new_rng: SimRng = SimRng.new()
	if not new_rng.set_state(rng_words):
		return ERR_INVALID_DATA

	tick = new_tick
	world_seed = new_seed
	rng = new_rng
	input_digest = new_digest
	_next_entity_id = new_next_id
	histories = new_histories
	fighters = new_fighters
	projectiles = new_projectiles
	pickups = new_pickups
	auras = new_auras
	entities = new_entities
	skill_blackout_ticks = new_blackout_ticks
	skill_blackout_caster = new_blackout_caster
	return OK


func _fighter_data_ok(fighter: SimFighter) -> bool:
	if fighter.character >= characters.size():
		return false
	if fighter.move == SimFighter.NO_MOVE:
		return true
	var moveset: MoveSet = characters[fighter.character].moveset
	return moveset != null and fighter.move < moveset.moves.size()


static func _input_before(a: InputFrame, b: InputFrame) -> bool:
	if a.player != b.player:
		return a.player < b.player
	return false


## FNV-1a style fold of one int into a 32-bit digest (stays below 2^63).
static func _fold(digest: int, value: int) -> int:
	var h: int = digest
	for shift: int in [0, 16, 32, 48]:
		h ^= (value >> shift) & 0xFFFF
		h = SimRng._mul32(h, 0x01000193)
	return h
