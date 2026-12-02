class_name SimCombat
extends RefCounted
## Deterministic attack state machine and 2D AABB hit detection. Frame ticks
## are zero based. Hit results are events (HP/hitstun responses arrive in #45).

## Display phase of a move. Move state itself is its index + tick on SimFighter.
enum Phase { IDLE, STARTUP, ACTIVE, RECOVERY }


static func current_move(world: SimWorld, f: SimFighter) -> MoveData:
	if f.move < 0 or f.character >= world.characters.size():
		return null
	var moveset: MoveSet = world.characters[f.character].moveset
	if moveset == null or f.move >= moveset.moves.size():
		return null
	return moveset.moves[f.move]


## Phase of `move` on move tick `move_tick`.
static func phase_at(move: MoveData, move_tick: int) -> Phase:
	if move == null or move_tick < 0 or move_tick >= move.length():
		return Phase.IDLE
	if move_tick < move.startup:
		return Phase.STARTUP
	if move_tick < move.startup + move.active:
		return Phase.ACTIVE
	return Phase.RECOVERY


## Resolves a cancel or a new attack at the start of the tick, before movement.
static func begin_tick(world: SimWorld, f: SimFighter, history: InputHistory) -> void:
	if f.character >= world.characters.size():
		return
	var data: CharacterData = world.characters[f.character]
	_tick_knockdown(world, f, data)
	_tick_mp(f, data, history)
	_tick_awakening(world, f, data, history)
	if f.is_down():
		f.idle_ticks = 0
		f.dash_attack_ticks = 0
		_end_chain(f)
		return  # falling, lying or getting up: no input
	if f.hitstun > 0:
		f.idle_ticks = 0
		f.dash_attack_ticks = 0
		_end_chain(f)
		return  # cannot act in hitstun (it expires in apply_motion, after movement)
	f.kd = maxi(0, f.kd - data.kd_recovery_per_tick)
	var moveset: MoveSet = data.moveset
	if moveset == null:
		return
	var move: MoveData = current_move(world, f)
	if move != null and move.land_move != &"" and not f.is_grounded():
		# A dive (land_move) stays on its last active tick until it lands, so a
		# long fall still ends in the landing move (`↑↑Z` shockwave).
		var held: int = mini(f.move_tick, move.startup + move.active - 1)
		# The command key is `tick - move_tick`: holding move_tick back shifts
		# it, so carry an already counted key along (the landing shockwave
		# must stay the same Nature's Force command after a long fall).
		if f.nf_last_key >= 0 and held != f.move_tick and f.nf_last_key == world.tick - f.move_tick:
			f.nf_last_key = world.tick - held
		f.move_tick = held
	if move != null and f.move_tick >= move.length():
		# A late hit can leave a gap after the last root-motion tick; finish
		# the pass (clamped at walls and edges) before turning or recovering.
		_finish_pass(world, f)
		if move.turn_at_end:
			_face_hit_targets(world, f)
		# A multi-part move goes straight into its next part.
		if move.next_move != &"" and moveset.index_of(move.next_move) >= 0:
			_start(world, f, moveset.index_of(move.next_move))
			return
		# A string move that ends on its own may still continue (W, wait, W).
		if not move.cancel_into.is_empty() and world.input_settings.combo_continue_ticks > 0:
			f.chain_move = f.move
			f.chain_ticks = world.input_settings.combo_continue_ticks
		f.move = SimFighter.NO_MOVE
		f.move_tick = 0
		f.idle_ticks = 0
		f.pending_dir_cancel = 0
		f.hit_keys.clear()
		move = null
	if move != null and move.start != MoveData.Start.SKILL and phase_at(move, f.move_tick) != Phase.STARTUP:
		# Skills cancel a command once its attack is out (Elsword: skills
		# from commands).
		if _try_skill(world, f, history, moveset, data, world.input_settings.buffer_ticks):
			return
	if move != null:
		# A new `>>` / `<<` during recovery queues a run (and a possible new
		# dash attack) and beats cancel_into (so `>>W` `>>W` is a new slide,
		# not the follow-up `>>ZZ`).
		if try_dash_cancel(world, f, history, move):
			move = null
		elif f.move_tick >= move.cancel_from and f.move_tick <= move.cancel_to:
			for next: int in _chain_candidates(moveset, move):
				if _pressed_for(history, moveset.moves[next], world.input_settings.buffer_ticks):
					# Finish a short pass before the cancel (an early Z must
					# not leave the ranger on the near side). Then face the
					# target so the next Z still points at them.
					_finish_pass(world, f)
					if move.turn_at_end:
						_face_hit_targets(world, f)
					_start(world, f, next)
					return
		else:
			return
		if move != null:
			return
	var buffer: int = mini(world.input_settings.buffer_ticks, f.idle_ticks)
	f.idle_ticks = mini(f.idle_ticks + 1, InputHistory.CAPACITY)
	if _try_skill(world, f, history, moveset, data, buffer):
		return
	if not f.is_grounded():
		_end_chain(f)
		_age_dash_attack_window(f)
		_start_air_move(world, f, history, moveset, buffer)
		return
	# A same-tick `>` + Z during a queued recovery `<<` must flip in place
	# first; otherwise `_dash_command_dir` would start a slide the other way.
	_resolve_queued_turn(world, f, history)
	# Dash attacks: currently running, the run key just released (linger), or
	# the second tap of `>>` / `<<` on this tick (combat runs before movement
	# starts the dash, so a same-tick Z would otherwise become a standing kick).
	# A button with no dash-start move (today: X) still starts its standing
	# attack; otherwise the press would sit in the buffer and expire mid-linger.
	var dash_command: int = _dash_command_dir(world, f, history)
	if dash_command != 0:
		for i: int in moveset.moves.size():
			var candidate: MoveData = moveset.moves[i]
			if candidate.start == MoveData.Start.DASH and history.buffered_press(_button(candidate), buffer):
				f.facing = dash_command
				_start(world, f, i)
				return
	if _continue_chain(world, f, history, moveset):
		return
	for i: int in moveset.moves.size():
		var candidate: MoveData = moveset.moves[i]
		if candidate.start == MoveData.Start.NEUTRAL and history.buffered_press(_button(candidate), buffer):
			_start(world, f, i)
			return
	_age_dash_attack_window(f)


## Knockdown timers (docs/systems/02-kd-knockdown.md): a launch bonus fades,
## a knocked-down fighter lands, lies for `down_ticks`, gets up for
## `getup_ticks` (invulnerable), then stays invulnerable for
## `getup_invuln_ticks` while able to act.
static func _tick_knockdown(world: SimWorld, f: SimFighter, data: CharacterData) -> void:
	if f.kd_bonus_ticks > 0:
		f.kd_bonus_ticks -= 1
		if f.kd_bonus_ticks == 0:
			f.kd_bonus = 0
	if f.invuln_ticks > 0:
		f.invuln_ticks -= 1
	if (f.down_state == SimFighter.DOWN_LYING or f.down_state == SimFighter.GETTING_UP) and not SimMovement.has_support(world, f):
		# Pushed off a ledge last tick: fall before any get-up can finish.
		SimMovement.lose_support(f)
	match f.down_state:
		SimFighter.DOWN_FALLING:
			if f.is_grounded():
				f.down_state = SimFighter.DOWN_LYING
				f.down_ticks = data.down_ticks
				f.vx = 0
				world.emit_event(&"down", f.id)
		SimFighter.DOWN_LYING:
			f.down_ticks -= 1
			if f.down_ticks <= 0 and f.hp <= 0:
				_die(world, f, data)
			elif f.down_ticks <= 0:
				f.down_state = SimFighter.GETTING_UP
				f.down_ticks = data.getup_ticks
				world.emit_event(&"getup", f.id)
				if f.down_ticks <= 0:
					_stand_up(world, f, data)
		SimFighter.GETTING_UP:
			f.down_ticks -= 1
			if f.down_ticks <= 0:
				_stand_up(world, f, data)
		SimFighter.DEAD:
			if data.respawn_ticks > 0 and not world.stays_dead(f):
				f.down_ticks -= 1
				if f.down_ticks <= 0:
					_respawn(world, f, data)


## MP regeneration (docs/systems/08-mp-economy.md): a slow passive rate, or
## Rena's faster stance after standing still with no button held.
static func _tick_mp(f: SimFighter, data: CharacterData, history: InputHistory) -> void:
	for slot: int in SimFighter.SKILL_SLOTS:
		if f.skill_cooldown(slot) > 0:
			f.set_skill_cooldown(slot, f.skill_cooldown(slot) - 1)
	if data.max_mp <= 0 or f.is_dead():
		return
	var still: bool = f.is_grounded() and not f.is_in_move() and not f.is_incapacitated() and f.vx == 0 and history.held_now() == 0
	f.still_ticks = mini(f.still_ticks + 1, data.mp_still_after_ticks) if still else 0
	var rate: int = data.mp_still_regen if f.still_ticks >= data.mp_still_after_ticks else data.mp_regen
	add_mp(f, data, rate * SimFighter.MP_UNIT / 60)
	_tick_mana_break(f, data, history)


## Mana Break charge: grows while holding Z or X during hitstun (up to the
## MP the fighter has); anything else drops it.
static func _tick_mana_break(f: SimFighter, data: CharacterData, history: InputHistory) -> void:
	if data.mana_break_rate > 0 and f.hitstun > 0 and not f.is_down() and (history.held_now() & (InputFrame.Z | InputFrame.X)) != 0:
		f.mana_break = mini(f.mana_break + data.mana_break_rate * SimFighter.MP_UNIT, f.mp)
	else:
		f.mana_break = 0


## Adds `amount` MP steps, capped at the character's max MP.
static func add_mp(f: SimFighter, data: CharacterData, amount: int) -> void:
	if data.max_mp <= 0:
		return
	f.mp = clampi(f.mp + amount, 0, data.max_mp * SimFighter.MP_UNIT)


## Awakening (ElWiki Awakening_Mode): the timer runs down; Ctrl with a bead
## spends every bead for 30 s each, +20% attack, a short world freeze, and
## Nature's Force refilled (kept full at 3 stacks). Re-awakening adds time.
static func _tick_awakening(world: SimWorld, f: SimFighter, data: CharacterData, history: InputHistory) -> void:
	if f.awk_ticks > 0:
		f.awk_ticks -= 1
		if f.awk_ticks == 0:
			f.awk_stacks = 0
			world.emit_event(&"awaken_end", f.id)
	# Ctrl is buffered like attacks (InputSettings.buffer_ticks), so a press
	# on a hit-stop tick (when this does not run) still awakens right after;
	# spending every bead makes it fire once.
	if data.awk_max_beads <= 0 or f.awk_beads <= 0 or f.is_dead() or f.is_down() or f.hitstun > 0:
		return  # checked first, so a Ctrl press stays buffered until it is legal
	if not history.buffered_press(InputFrame.AWAKEN, world.input_settings.buffer_ticks):
		return
	f.awk_stacks = mini(f.awk_stacks + f.awk_beads, SimFighter.MAX_BEADS)
	f.awk_ticks += f.awk_beads * data.awk_ticks_per_bead
	f.awk_beads = 0
	# The freeze and the invuln dodge are awk_freeze_ticks for 1, 2 or 3 beads
	# (only the awakened duration and stack count scale with beads spent).
	f.hitstop = maxi(f.hitstop, data.awk_freeze_ticks)  # a global pause
	f.invuln_ticks = maxi(f.invuln_ticks, data.awk_freeze_ticks)
	if data.nf_max > 0:
		# ElWiki: awakening recovers 5 NF (our nf_max); each NF that would go
		# over the max gives 15 MP, so the excess is the NF already held.
		var excess: int = f.nf
		f.nf = data.nf_max
		add_mp(f, data, excess * data.nf_awaken_excess_mp * SimFighter.MP_UNIT)
	world.emit_event(&"awaken", f.id, f.awk_stacks)


## A Special Active's first hit spends up to nf_skill_cost NF (none at 3
## awakening stacks) for a blast of 370% × 1.2 per NF (ElWiki). Skills never
## build NF. `first_hit` is false for a projectile's later hits (a Perfect
## Storm pulse), which never spend, whatever was hit in between.
static func _nature_force_skill(world: SimWorld, attacker: SimFighter, target: SimFighter, move: MoveData, data: CharacterData, start_tick: int, first_hit: bool) -> int:
	if move.nf_skill_cost <= 0 or not first_hit:
		return 0
	# The first hit is past even with no NF to spend: an NF refill (awakening)
	# before a later hit must not give that hit a blast.
	attacker.nf_last_key = maxi(start_tick, -1)
	if attacker.nf <= 0:
		return 0
	var used: int = mini(attacker.nf, move.nf_skill_cost)
	if attacker.awk_stacks < SimFighter.MAX_BEADS:
		attacker.nf -= used
	world.emit_event(&"nf_burst", attacker.id, target.id, move.id)
	return data.attack * data.nf_burst_pct * 12 / 10 * used / 100


## Awakening charge for a landed hit: the attacker for dealing, the target
## for taking it; a full gauge becomes a bead.
static func _awakening_charge(world: SimWorld, f: SimFighter, amount_of: int) -> void:
	if f == null or f.character >= world.characters.size():
		return
	var data: CharacterData = world.characters[f.character]
	if data.awk_max_beads <= 0 or f.awk_beads >= data.awk_max_beads:
		return
	var amount: int = data.awk_charge_dealt if amount_of == 0 else data.awk_charge_taken
	f.awk_charge += amount
	# Every full gauge in this hit becomes a bead, up to the cap.
	while f.awk_charge >= data.awk_charge_per_bead and f.awk_beads < data.awk_max_beads:
		f.awk_charge -= data.awk_charge_per_bead
		f.awk_beads += 1
		world.emit_event(&"awaken_bead", f.id, f.awk_beads)
	if f.awk_beads >= data.awk_max_beads:
		f.awk_charge = 0


## Damage with the attacker's awakening bonus.
static func _awakened_damage(world: SimWorld, attacker: SimFighter, damage: int, move: MoveData) -> int:
	if attacker == null or not attacker.is_awakened() or attacker.character >= world.characters.size():
		return damage
	if move.awakened_damage_percent > 0 and move.damage_percent > 0:
		damage = damage * move.awakened_damage_percent / move.damage_percent
	return damage * (100 + world.characters[attacker.character].awk_damage_pct) / 100


## Nature's Force (ElWiki): the first hit of each Z/X command counts toward
## the next NF (every nf_commands_per); a string's last command spends 1 NF
## for an explosion. Returns the explosion's extra damage (0 = none).
static func _nature_force(world: SimWorld, attacker: SimFighter, target: SimFighter, move: MoveData, start_tick: int, first_hit: bool = true) -> int:
	if attacker.character >= world.characters.size() or world.is_door(target):
		return 0
	var data: CharacterData = world.characters[attacker.character]
	if data.nf_max <= 0 or start_tick == attacker.nf_last_key:
		return 0
	if move.button > MoveData.AttackButton.X:
		return _nature_force_skill(world, attacker, target, move, data, start_tick, first_hit)


	if _is_skill_followup(data.moveset, move):
		return 0  # a skill's later stages (Assault Kick) are not commands
	attacker.nf_last_key = maxi(start_tick, -1)
	var bonus: int = 0
	if move.nf_finisher and attacker.nf > 0:
		if attacker.awk_stacks < SimFighter.MAX_BEADS:
			attacker.nf -= 1  # 3-bead awakening: unlimited NF (ElWiki)
		bonus = data.attack * data.nf_burst_pct / 100
		world.emit_event(&"nf_burst", attacker.id, target.id, move.id)
	attacker.nf_commands += 1
	if attacker.nf_commands >= data.nf_commands_per:
		attacker.nf_commands = 0
		if attacker.nf < data.nf_max:
			attacker.nf += 1
			world.emit_event(&"nf_gain", attacker.id)
	return bonus


## True for a move reached only through a skill's next_move chain.
static func _is_skill_followup(moveset: MoveSet, move: MoveData) -> bool:
	if move.start != MoveData.Start.CHAIN_ONLY:
		return false
	for other: MoveData in moveset.moves:
		if other != null and other.next_move == move.id:
			return other.start == MoveData.Start.SKILL or _is_skill_followup(moveset, other)
	return false


## MP for a landed hit: the attacker per move, the target for being hit.
static func _hit_mp(world: SimWorld, attacker_id: int, target: SimFighter, move: MoveData) -> void:
	for f: SimFighter in world.fighters:
		if f.id == attacker_id and f.character < world.characters.size():
			var data: CharacterData = world.characters[f.character]
			var gain: int = (move.mp_gain if move.mp_gain >= 0 else data.mp_on_hit) * SimFighter.MP_UNIT
			if move.button == MoveData.AttackButton.X:
				gain = gain * (100 + data.nf_mp_gain_pct * f.nf) / 100  # NF passive
			add_mp(f, data, gain)
			break
	if target.character < world.characters.size():
		var target_data: CharacterData = world.characters[target.character]
		add_mp(target, target_data, target_data.mp_when_hit * SimFighter.MP_UNIT)


## HP 0 and done lying down: the fighter is gone until its respawn.
static func _die(world: SimWorld, f: SimFighter, data: CharacterData) -> void:
	f.down_state = SimFighter.DEAD
	f.down_ticks = data.respawn_ticks
	f.vx = 0
	f.vy = 0
	f.combo = 0
	f.kd = 0
	f.juggle = 0
	world.emit_event(&"death", f.id)
	if not world.is_monster(f) or world.room == null:
		return
	world.roll_drop(f)
	# This death may open sub-room barriers (each once: it was the last
	# monster left of them) and unlock the door.
	for i: int in world.room.barriers.size():
		# It was closed while this monster lived, so an open barrier left of
		# its home just opened.
		if f.home_x < world.room.barriers[i] and not world.barrier_closed(i):
			world.emit_event(&"barrier_open", f.id, i)
	if world.door_fighter() != null and world.monsters_left() == 0:
		world.emit_event(&"door_unlock", world.door_fighter().id)


## HP 0 on the stage door: it breaks (gone from the sim), and the stage
## ends `break_delay_ticks` later (SimWorld._tick_door).
static func _break_door(world: SimWorld, door: SimFighter) -> void:
	var data: DoorData = world.characters[door.character] as DoorData
	door.down_state = SimFighter.DEAD
	door.down_ticks = data.break_delay_ticks
	door.combo = 0
	world.emit_event(&"door_break", door.id)


## Back at home with full HP, briefly invulnerable (like a get-up).
static func _respawn(world: SimWorld, f: SimFighter, data: CharacterData) -> void:
	f.hp = data.max_hp
	f.x = f.home_x
	world.teleported(f)
	f.y = world.room.floor_y if world.room != null else f.y
	f.ground = SimFighter.ON_FLOOR
	f.vx = 0
	f.vy = 0
	f.kd = 0
	f.kd_bonus = 0
	f.kd_bonus_ticks = 0
	f.hitstun = 0
	f.ai_ticks = 0
	f.last_damage = 0
	_stand_up(world, f, data)
	world.emit_event(&"respawn", f.id)


static func _stand_up(world: SimWorld, f: SimFighter, data: CharacterData) -> void:
	f.down_state = SimFighter.STANDING
	f.down_ticks = 0
	f.invuln_ticks = data.getup_invuln_ticks
	f.combo = 0
	world.emit_event(&"stand", f.id)


## The KD gauge value at which the next hit knocks down: kd_cap plus what is
## left of the last launch bonus (fading linearly).
static func kd_limit(data: CharacterData, f: SimFighter) -> int:
	if f.kd_bonus <= 0 or f.kd_bonus_ticks <= 0:
		return data.kd_cap
	return data.kd_cap + f.kd_bonus * f.kd_bonus_ticks / data.launch_bonus_ticks


## Whether a hit can touch `target` now (invulnerable get-ups let hits through).
static func can_be_hit(target: SimFighter) -> bool:
	return not target.is_invulnerable()


## Like can_be_hit, plus the skill-blackout caster (invulnerable for as long
## as the freeze lasts, without writing that window onto invuln_ticks so a
## leftover freeze cannot outlive an early end).
static func can_be_hit_in(world: SimWorld, target: SimFighter) -> bool:
	return can_be_hit(target) and not is_skill_blackout_caster(world, target)


## Damage of `move` from `attacker_character` on `target`: reduced while the
## target is knocked down (falling or lying).
static func hit_damage(world: SimWorld, attacker_character: int, target: SimFighter, move: MoveData) -> int:
	return down_scaled(world, target, world.characters[attacker_character].attack * move.damage_percent / 100)


## `damage` after the knockdown reduction of `target` (applied once, to the
## whole hit: ordinary damage plus any Nature's Force burst).
static func down_scaled(world: SimWorld, target: SimFighter, damage: int) -> int:
	if target.is_down() and target.character < world.characters.size():
		return damage * world.characters[target.character].down_damage_pct / 100
	return damage


static func _start(world: SimWorld, f: SimFighter, index: int) -> void:
	f.move = index
	f.move_tick = 0
	f.idle_ticks = 0
	f.hit_keys.clear()
	f.dash_dir = 0
	f.dash_attack_ticks = 0
	f.dir_cancel_facing = 0
	f.queued_dash_dir = 0
	f.queued_dash_ticks = 0
	f.pending_dir_cancel = 0
	_end_chain(f)
	var move: MoveData = current_move(world, f)
	if move.invincible_to >= 0:
		f.invuln_ticks = maxi(f.invuln_ticks, move.invincible_to + 1)
	# A jump attack (start_vy) leaves the ground; start_vx then applies as in the air.
	if move.start_vy != 0:
		if f.is_grounded():
			f.ground = SimFighter.IN_AIR
		f.vy = move.start_vy
	if f.is_grounded():
		f.vx = 0
	elif move.start_vx >= 0:
		# Air attacks keep their momentum unless the move sets a speed.
		f.vx = move.start_vx * f.facing
		# Monsters aim a jump attack so the landing smash meets the player.
		if f.player == SimFighter.NO_PLAYER:
			SimAI.aim_jump_velocity(world, f, move)
	world.emit_event(&"move_start", f.id, 0, move.id)


## Indexes of `move`'s cancel_into, ↑-only moves first (`ZZZ↑Z` beats
## `ZZZZ` when ↑ was held with the press).
static func _chain_candidates(moveset: MoveSet, move: MoveData) -> Array[int]:
	var first: Array[int] = []
	var rest: Array[int] = []
	for next_id: StringName in move.cancel_into:
		var next: int = moveset.index_of(next_id)
		if next < 0:
			continue
		if moveset.moves[next].needs_up:
			first.append(next)
		else:
			rest.append(next)
	first.append_array(rest)
	return first


## Consumes a buffered press that starts `move` (↑ must be held with it for
## needs_up moves).
static func _pressed_for(history: InputHistory, move: MoveData, buffer: int) -> bool:
	if move.needs_up:
		return history.buffered_press_holding(_button(move), InputFrame.UP, buffer)
	return history.buffered_press(_button(move), buffer)


## Air commands: one air attack per jump (the double jump allows another).
## A dash jump uses DASH_AIR moves, after the double jump AIR_DOUBLE moves,
## otherwise AIR moves; a button with no special move falls back to AIR.
static func _start_air_move(world: SimWorld, f: SimFighter, history: InputHistory, moveset: MoveSet, buffer: int) -> void:
	if f.air_moves > 0 or f.is_incapacitated():
		return
	# After a double jump its moves win, even after a dash jump (dash_dir
	# stays set in the air): `>>↑↑Z` is the dive, not `>>↑Z`.
	var kinds: Array[MoveData.Start] = []
	if f.air_jumps == 0:
		kinds.append(MoveData.Start.AIR_DOUBLE)
	if f.dash_dir != 0:
		kinds.append(MoveData.Start.DASH_AIR)
	kinds.append(MoveData.Start.AIR)
	for button: int in [InputFrame.Z, InputFrame.X]:
		for kind: MoveData.Start in kinds:
			for i: int in moveset.moves.size():
				var candidate: MoveData = moveset.moves[i]
				if candidate.start == kind and _button(candidate) == button and history.buffered_press(button, buffer):
					f.air_moves += 1
					_start(world, f, i)
					return


## Landing during an air attack ends it, or starts its land_move (the
## `↑↑Z` shockwave). Called by SimMovement on the landing tick.
static func on_land(world: SimWorld, f: SimFighter) -> void:
	var move: MoveData = current_move(world, f)
	if move == null or not move.ends_on_landing:
		return
	var moveset: MoveSet = world.characters[f.character].moveset
	var land: int = moveset.index_of(move.land_move) if move.land_move != &"" else -1
	if land >= 0:
		# The land move is the same command: if the dive already counted for
		# Nature's Force, its shockwave must not count again.
		var counted: bool = f.nf_last_key >= 0 and f.nf_last_key == world.tick - f.move_tick
		_start(world, f, land)
		if counted:
			f.nf_last_key = world.tick - f.move_tick
		return
	cancel_move(f)


## True in the recovery of an air attack: the double jump may cancel it.
static func in_air_recovery(world: SimWorld, f: SimFighter) -> bool:
	var move: MoveData = current_move(world, f)
	return move != null and move.ends_on_landing and not f.is_grounded() \
		and phase_at(move, f.move_tick) == Phase.RECOVERY


## Ends the current move now (landing, or a double-jump cancel).
static func cancel_move(f: SimFighter) -> void:
	f.move = SimFighter.NO_MOVE
	f.move_tick = 0
	f.idle_ticks = 0
	f.hit_keys.clear()


## Ends a string's after-move continuation window.
static func _end_chain(f: SimFighter) -> void:
	f.chain_move = SimFighter.NO_MOVE
	f.chain_ticks = 0


## After a string move ended on its own, a buffered press of the next move's
## button inside combo_continue_ticks continues the string instead of
## restarting it. Walking, a run, or a queued run ends the window.
static func _continue_chain(world: SimWorld, f: SimFighter, history: InputHistory, moveset: MoveSet) -> bool:
	if f.chain_ticks <= 0 or f.chain_move < 0 or f.chain_move >= moveset.moves.size():
		_end_chain(f)
		return false
	if (history.held_now() & (InputFrame.LEFT | InputFrame.RIGHT)) != 0 or f.dash_dir != 0 or f.queued_dash_ticks > 0:
		_end_chain(f)
		return false
	var ended: MoveData = moveset.moves[f.chain_move]
	for next: int in _chain_candidates(moveset, ended):
		if _pressed_for(history, moveset.moves[next], world.input_settings.buffer_ticks):
			_start(world, f, next)
			return true
	f.chain_ticks -= 1
	if f.chain_ticks <= 0:
		_end_chain(f)
	return false


## Step 1 of a tick's combat, for every fighter before any hit test: the
## move's root motion for the current move tick.
static func apply_motion(world: SimWorld, f: SimFighter) -> void:
	# Hitstun ticks down here, after this tick's attack and movement checks,
	# so both stay blocked for the same ticks.
	f.stunned_this_tick = f.hitstun > 0
	# Airborne hitstun holds until landing: a launched or juggled target stays
	# helpless in the air (Elsword air combos).
	if f.hitstun > 0 and (f.is_grounded() or f.hitstun > 1):
		f.hitstun -= 1
	var move: MoveData = current_move(world, f)
	if move == null:
		return
	var motion: int = move.motion_at(f.move_tick) * f.facing
	# Root motion can be 0 on later pass ticks (the slash's array ends
	# before pass_to); still close any remaining gap to the far side.
	if motion != 0:
		var m: MovementParams = world.movement
		var low: int = world.room.left + m.half_width
		var high: int = world.room.right - m.half_width
		if f.ground >= 0:
			# Stop at the platform edge (M0 choice, docs/systems/04 open question 3).
			var platform: RoomPlatform = world.room.platforms[f.ground]
			low = maxi(low, mini(f.x, platform.left()))
			high = mini(high, maxi(f.x, platform.right()))
		var before: int = f.x
		f.x = clampi(f.x + motion, low, high)
		_carry(world, f, f.x - before)
	_complete_pass(world, f)


## Carries fighters already hit by `f`'s current move, by the motion `f`
## actually travelled this tick (so a wall or platform edge stops both).
static func _carry(world: SimWorld, f: SimFighter, delta: int) -> void:
	if delta == 0:
		return
	var move: MoveData = current_move(world, f)
	if move == null or not move.carries_at(f.move_tick):
		return
	var m: MovementParams = world.movement
	var low: int = world.room.left + m.half_width
	var high: int = world.room.right - m.half_width
	for target: SimFighter in world.fighters:
		if target.id == f.id or world.is_door(target) or not _already_hit(f, target.id):
			continue
		var playing: MoveData = current_move(world, target)
		if playing != null and playing.super_armor:
			continue  # Super Armor: no displacement during the move
		target.x = clampi(target.x + delta, low, high)


## Whether this move activation has already recorded a hit on `target_id`.
static func _already_hit(f: SimFighter, target_id: int) -> bool:
	for key: int in f.hit_keys:
		if (key & 0xFFFFFFFF) == target_id:
			return true
	return false


## The already-hit fighter with the lowest id, or null.
static func _first_hit_target(world: SimWorld, f: SimFighter) -> SimFighter:
	var found: SimFighter = null
	for other: SimFighter in world.fighters:
		if other.id != f.id and _already_hit(f, other.id):
			if found == null or other.id < found.id:
				found = other
	return found


## Face a struck target. If the slash could not pass (a wall), this keeps the
## next Z pointed at them instead of always reversing.
static func _face_hit_targets(world: SimWorld, f: SimFighter) -> void:
	var target: SimFighter = _first_hit_target(world, f)
	if target == null or target.x == f.x:
		return
	f.facing = 1 if target.x > f.x else -1


## After a pass-through hit, close any remaining gap to the far side over the
## rest of the pass window (clamped at walls and platform edges). A fixed
## root-motion length alone is not enough when the target is further away.
static func _complete_pass(world: SimWorld, f: SimFighter) -> void:
	var move: MoveData = current_move(world, f)
	if move == null or not move.passes_at(f.move_tick):
		return
	var target: SimFighter = _first_hit_target(world, f)
	if target == null:
		return
	var far: int = _far_side_x(world, f, target)
	var remaining: int = move.pass_to - f.move_tick + 1
	if remaining < 1:
		return
	_step_toward(f, far, remaining)


## Snap to the far side in one step (still clamped at walls and edges). Used
## when the move ends or cancels, so a late hit or an early cancel cannot
## leave the ranger short of a completed pass.
static func _finish_pass(world: SimWorld, f: SimFighter) -> void:
	var move: MoveData = current_move(world, f)
	if move == null or move.pass_from < 0:
		return
	var target: SimFighter = _first_hit_target(world, f)
	if target == null:
		return
	_step_toward(f, _far_side_x(world, f, target), 1)


## Far-side x next to `target`, clamped at room walls and at the platform edge.
static func _far_side_x(world: SimWorld, f: SimFighter, target: SimFighter) -> int:
	if world.room == null or world.movement == null:
		return f.x
	var m: MovementParams = world.movement
	var low: int = world.room.left + m.half_width
	var high: int = world.room.right - m.half_width
	if f.ground >= 0:
		var platform: RoomPlatform = world.room.platforms[f.ground]
		low = maxi(low, mini(f.x, platform.left()))
		high = mini(high, maxi(f.x, platform.right()))
	var move: MoveData = current_move(world, f)
	var overshoot: int = move.pass_overshoot if move != null else 0
	return clampi(target.x + f.facing * (2 * m.half_width + overshoot), low, high)


static func _step_toward(f: SimFighter, far: int, remaining: int) -> void:
	if remaining < 1:
		return
	if f.facing > 0 and f.x < far:
		var step: int = (far - f.x + remaining - 1) / remaining
		f.x = mini(f.x + step, far)
	elif f.facing < 0 and f.x > far:
		var step: int = (f.x - far + remaining - 1) / remaining
		f.x = maxi(f.x - step, far)


## Step 1b: body collision. Walking or running into a monster stops the
## player and does not move the monster (footage: the dummy stays put).
## During an attack, leftover root motion that would overlap the target
## instead drives it forward so a slide kick is not eaten by the body box.
## Pass windows still skip the pair (the `>>ZX` slash-through). Two players
## still split the overlap; two monsters leave it alone. Walls clamp only
## the body that is allowed to move.
static func separate(world: SimWorld) -> void:
	if world.room == null or world.movement == null:
		return
	var m: MovementParams = world.movement
	var low: int = world.room.left + m.half_width
	var high: int = world.room.right - m.half_width
	for i: int in world.fighters.size():
		for j: int in range(i + 1, world.fighters.size()):
			var a: SimFighter = world.fighters[i]
			var b: SimFighter = world.fighters[j]
			if is_passing(world, a) or is_passing(world, b) or a.is_dead() or b.is_dead():
				continue
			if world.is_door(a) or world.is_door(b):
				continue  # the door is scenery: fighters stand in front of it
			if absi(a.y - b.y) >= m.height:
				continue
			if 2 * m.half_width - absi(a.x - b.x) <= 0:
				continue
			var a_attack: bool = a.is_in_move()
			var b_attack: bool = b.is_in_move()
			if a_attack and not b_attack:
				_drive_from_overlap(a, b, low, high, m)
			elif b_attack and not a_attack:
				_drive_from_overlap(b, a, low, high, m)
			elif not a_attack and not b_attack:
				_resolve_bodies(a, b, low, high, m)


## Snap the attacker to the near-side contact of `other` and move `other`
## by the overshoot, so a slide travels its full distance with the target.
static func _drive_from_overlap(attacker: SimFighter, other: SimFighter, low: int, high: int, m: MovementParams) -> void:
	# Side comes from positions, not facing: a backward recoil must not treat
	# a dummy behind the attacker as a target in front.
	var side: int = 1 if attacker.x <= other.x else -1
	var contact: int = other.x - side * 2 * m.half_width
	var overshoot: int = (attacker.x - contact) * side
	if overshoot <= 0:
		return
	other.x = clampi(other.x + side * overshoot, low, high)
	attacker.x = clampi(other.x - side * 2 * m.half_width, low, high)


## Idle bodies: the player is blocked by a monster; the monster is not
## displaced. Two players split the overlap (a leftover wall is taken by
## the one who can still move).
static func _resolve_bodies(a: SimFighter, b: SimFighter, low: int, high: int, m: MovementParams) -> void:
	var a_mobile: bool = a.player >= 0
	var b_mobile: bool = b.player >= 0
	if a_mobile and b_mobile:
		var gap: int = 2 * m.half_width - absi(a.x - b.x)
		var left: SimFighter = a if a.x < b.x or (a.x == b.x and a.id < b.id) else b
		var right: SimFighter = b if left == a else a
		var left_x: int = clampi(left.x - gap / 2, low, high)
		var right_x: int = clampi(right.x + (gap - gap / 2), low, high)
		if right_x - left_x < 2 * m.half_width:
			if left_x == low:
				right_x = mini(left_x + 2 * m.half_width, high)
			else:
				left_x = maxi(right_x - 2 * m.half_width, low)
		left.x = left_x
		right.x = right_x
		return
	if not a_mobile and not b_mobile:
		return
	var player: SimFighter = a if a_mobile else b
	var obstacle: SimFighter = b if a_mobile else a
	if player.x < obstacle.x or (player.x == obstacle.x and player.id < obstacle.id):
		player.x = clampi(obstacle.x - 2 * m.half_width, low, high)
	else:
		player.x = clampi(obstacle.x + 2 * m.half_width, low, high)


## Whether `f`'s pushbox is off this tick (passing through fighters).
static func is_passing(world: SimWorld, f: SimFighter) -> bool:
	var move: MoveData = current_move(world, f)
	return move != null and move.passes_at(f.move_tick)


## A melee contact found in resolve_hits, applied in apply_hits.
class PendingHit:
	var attacker: SimFighter
	var dir: int
	var target: SimFighter
	var move: MoveData


## Step 2: hits every overlapping hurtbox once per box, with every fighter
## already at its final position for the tick. Contacts are only collected
## here and applied in apply_hits, so two fighters trading active attacks both
## land, whatever the fighter order.
static func resolve_hits(world: SimWorld, f: SimFighter) -> void:
	var move: MoveData = current_move(world, f)
	if move == null:
		return
	for index: int in move.hitboxes.size():
		var box: HitboxData = move.hitboxes[index]
		if f.move_tick < box.from_tick or f.move_tick > box.to_tick:
			continue
		for target: SimFighter in world.fighters:
			if target.id == f.id or target.character >= world.characters.size() or not can_be_hit_in(world, target) or world.door_locked(target):
				continue
			if f.player == SimFighter.NO_PLAYER and target.player == SimFighter.NO_PLAYER:
				# Monsters hit players only (not each other or the dummy).
				continue
			var hurtbox: HurtboxData = world.characters[target.character].hurtbox
			var key: int = (index << 32) | target.id
			if not f.hit_keys.has(key) and overlaps(f, box, target, hurtbox):
				f.hit_keys.append(key)
				var hit: PendingHit = PendingHit.new()
				hit.attacker = f
				hit.dir = f.facing
				hit.target = target
				hit.move = move
				world.pending_hits.append(hit)


## Step 2b: applies the melee contacts of this tick (in the order found).
## Damage is resolved here, per contact, so a second contact on a target the
## first one knocked down already takes the down reduction.
static func apply_hits(world: SimWorld) -> void:
	for hit: PendingHit in world.pending_hits:
		var raw: int = world.characters[hit.attacker.character].attack * hit.move.damage_percent / 100
		raw += _nature_force(world, hit.attacker, hit.target, hit.move, world.tick - hit.attacker.move_tick)
		var damage: int = down_scaled(world, hit.target, raw)
		damage = _awakened_damage(world, hit.attacker, damage, hit.move)
		if not world.is_door(hit.target):
			_awakening_charge(world, hit.attacker, 0)
			_awakening_charge(world, hit.target, 1)
		var finishing: bool = hit.target.hp > 0 and damage > 0 and hit.target.hp - damage <= 0
		world.emit_hit(hit.attacker.id, hit.target.id, hit.move, damage, hit.target.is_down(), finishing)
		_take_hit(world, hit.dir, hit.target, hit.move, damage)
		_hit_mp(world, hit.attacker.id, hit.target, hit.move)
		_apply_hitstop(hit.attacker, hit.target, hit.move)
	world.pending_hits.clear()


## Step 3: projectiles already in flight move, then hit the first hurtbox they
## overlap (fighters in id order) or vanish at a wall / end of lifetime. A
## piercing arrow flies on after a hit, `pierce` times; a multi-hit one
## re-hits everything it overlaps every `rehit_ticks`.
## Advances projectiles. When `restrict` is true, only `owners` may move,
## age, or hit (an empty list pauses every shot). When it is false, every
## shot advances (the live combat path).
static func step_projectiles(world: SimWorld, owners: Array[int] = [], restrict: bool = false) -> void:
	var alive: Array[SimProjectile] = []
	for projectile: SimProjectile in world.projectiles:
		if restrict and owners.find(projectile.owner) < 0:
			alive.append(projectile)
			continue
		var shot: ProjectileData = projectile_data(world, projectile)
		var from_x: int = projectile.x
		projectile.x += projectile.dir * shot.speed
		projectile.ticks_left -= 1
		var spent: bool = false
		if shot.is_multi_hit():
			if projectile.rehit_left > 0:
				projectile.rehit_left -= 1
			elif _projectile_hit_all(world, projectile, shot, from_x):
				projectile.hits += 1
				# The next hit lands exactly rehit_ticks steps later (this step counts).
				projectile.rehit_left = shot.rehit_ticks - 1
				spent = projectile.hits >= shot.max_hits
		else:
			spent = _projectile_hit_in_order(world, projectile, shot, from_x)
		var inside: bool = projectile.x >= world.room.left and projectile.x <= world.room.right
		if not spent and inside and projectile.ticks_left > 0:
			alive.append(projectile)
		elif not spent or shot.is_multi_hit():
			world.emit_event(&"projectile_end", projectile.owner, 0, _move(world, projectile).id)
	world.projectiles = alive


## Step 4: projectiles fired on this move tick appear at their spawn point
## (they first move and can hit on the next tick).
static func fire_projectiles(world: SimWorld, f: SimFighter) -> void:
	var move: MoveData = current_move(world, f)
	if move == null:
		return
	for index: int in move.projectiles.size():
		var shot: ProjectileData = move.projectiles[index]
		if shot.spawn_tick != f.move_tick or world.projectiles.size() >= SimWorld.MAX_PROJECTILES:
			continue
		var projectile: SimProjectile = SimProjectile.new()
		projectile.id = world.take_id()
		projectile.owner = f.id
		projectile.character = f.character
		projectile.move = f.move
		projectile.index = index
		projectile.x = f.x + shot.offset_x * f.facing
		projectile.y = f.y + shot.offset_y
		projectile.dir = f.facing
		projectile.ticks_left = shot.lifetime_ticks
		world.projectiles.append(projectile)
		world.emit_event(&"projectile", f.id, 0, move.id)
		world.add_aura(f, index, shot, projectile.x, f.y)


## The data of a projectile in flight, or null when it no longer exists.
static func projectile_data(world: SimWorld, projectile: SimProjectile) -> ProjectileData:
	var move: MoveData = _move(world, projectile)
	if move == null or projectile.index >= move.projectiles.size():
		return null
	return move.projectiles[projectile.index]


static func _move(world: SimWorld, projectile: SimProjectile) -> MoveData:
	if projectile.character >= world.characters.size():
		return null
	var moveset: MoveSet = world.characters[projectile.character].moveset
	if moveset == null or projectile.move >= moveset.moves.size():
		return null
	return moveset.moves[projectile.move]


## True when the projectile's owner is not a player (a monster's shot).
static func _fired_by_non_player(world: SimWorld, projectile: SimProjectile) -> bool:
	for f: SimFighter in world.fighters:
		if f.id == projectile.owner:
			return f.player == SimFighter.NO_PLAYER
	return false


## Targets the projectile's swept box (from `from_x` to its new x) overlaps,
## in fighter order; appends each one's travel distance to first contact to `distances`.
static func _projectile_targets(world: SimWorld, projectile: SimProjectile, shot: ProjectileData, from_x: int, distances: Array[int]) -> Array[SimFighter]:
	var sweep_left: int = mini(from_x, projectile.x) - shot.width / 2
	var sweep_right: int = maxi(from_x, projectile.x) + shot.width / 2
	var out: Array[SimFighter] = []
	var monster_shot: bool = _fired_by_non_player(world, projectile)
	for target: SimFighter in world.fighters:
		if target.id == projectile.owner or target.character >= world.characters.size() or not can_be_hit_in(world, target) or world.door_locked(target):
			continue
		if monster_shot and target.player == SimFighter.NO_PLAYER:
			continue  # monster shots fly through other monsters and the dummy
		var hurt: HurtboxData = world.characters[target.character].hurtbox
		var bx: int = target.x + hurt.offset_x * target.facing
		var by: int = target.y + hurt.offset_y
		var hurt_left: int = bx - hurt.width / 2
		var hurt_right: int = bx + hurt.width / 2
		if sweep_right < hurt_left or sweep_left > hurt_right:
			continue
		if projectile.y > by + hurt.height or projectile.y + shot.height < by:
			continue
		var near_edge: int = hurt_left if projectile.dir == SimFighter.RIGHT else hurt_right
		# Travel until the arrow's front touches it; 0 for every box it already overlaps.
		out.append(target)
		distances.append(maxi(0, (near_edge - from_x) * projectile.dir - shot.width / 2))
	return out


## A multi-hit projectile hits every target it overlaps. True when any.
static func _projectile_hit_all(world: SimWorld, projectile: SimProjectile, shot: ProjectileData, from_x: int) -> bool:
	var targets: Array[SimFighter] = _projectile_targets(world, projectile, shot, from_x, [] as Array[int])
	for target: SimFighter in targets:
		_projectile_strike(world, projectile, target)
	return not targets.is_empty()


## Hits the first hurtbox the arrow's swept box (from `from_x` to its new x)
## overlaps: the one it touches first along its direction, then the lowest
## fighter id (boxes it already overlaps at its start all count as touched first). A fast
## arrow therefore never passes through a target between two ticks.
## Skips fighter id `skip` (a piercing arrow's last target). Returns the id of
## the fighter hit, or 0.
## A single-hit (or piercing) projectile strikes every contact of this sweep in
## hit order (distance, then fighter id), skipping the fighter it hit last,
## until it is spent (`hits > pierce`). Returns whether it is spent.
static func _projectile_hit_in_order(world: SimWorld, projectile: SimProjectile, shot: ProjectileData, from_x: int) -> bool:
	var distances: Array[int] = []
	var targets: Array[SimFighter] = _projectile_targets(world, projectile, shot, from_x, distances)
	var order: Array[int] = []
	for i: int in targets.size():
		if targets[i].id != projectile.last_hit:
			order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool:
		return distances[a] < distances[b] or (distances[a] == distances[b] and targets[a].id < targets[b].id))
	for i: int in order:
		_projectile_strike(world, projectile, targets[i])
		projectile.hits += 1
		projectile.last_hit = targets[i].id
		if projectile.hits > shot.pierce:
			return true
	return false


static func _projectile_strike(world: SimWorld, projectile: SimProjectile, best: SimFighter) -> void:
	var move: MoveData = _move(world, projectile)
	var attacker: SimFighter = null
	for fighter: SimFighter in world.fighters:
		if fighter.id == projectile.owner:
			attacker = fighter
			break
	var damage: int = world.characters[projectile.character].attack * move.damage_percent / 100
	if attacker != null:
		# The command's start tick: every arrow of one command shares it.
		var shot: ProjectileData = projectile_data(world, projectile)
		damage += _nature_force(world, attacker, best, move, world.tick - (shot.lifetime_ticks - projectile.ticks_left) - shot.spawn_tick, projectile.hits == 0)
		if not world.is_door(best):
			_awakening_charge(world, attacker, 0)
	damage = down_scaled(world, best, damage)
	if attacker != null:
		damage = _awakened_damage(world, attacker, damage, move)
	if not world.is_door(best):
		_awakening_charge(world, best, 1)
	var was_down: bool = best.is_down()
	var finishing: bool = best.hp > 0 and damage > 0 and best.hp - damage <= 0
	_take_hit(world, projectile.dir, best, move, damage)
	world.emit_hit(projectile.owner, best.id, move, damage, was_down, finishing)
	_hit_mp(world, projectile.owner, best, move)
	_apply_hitstop(attacker, best, move)


## Step 5: the move advances to its next tick.
static func advance(f: SimFighter) -> void:
	if f.move != SimFighter.NO_MOVE:
		f.move_tick += 1
	elif f.dir_cancel_facing != 0 and f.facing == f.dir_cancel_facing:
		# Keep the no-step lock through this tick's movement, then release.
		f.dir_cancel_facing = 0


## Target response (#45): damage, hitstun, KD, combo count, pushback along
## `dir` (the kicker's facing or the arrow's flight). A hit interrupts the
## target's own move.
static func _take_hit(world: SimWorld, dir: int, target: SimFighter, move: MoveData, damage: int) -> void:
	# A hit on the last blocked tick, or on a knocked-down target, still
	# continues the combo.
	var combo_before: int = target.combo
	target.combo = target.combo + 1 if target.hitstun > 0 or target.stunned_this_tick or target.is_down() else 1
	target.hp = maxi(0, target.hp - damage)
	target.last_damage = damage
	if world.is_door(target):
		# A door only takes damage (no hitstun, KD or pushback); at 0 HP it
		# breaks and its exit timer starts.
		if target.hp == 0 and not target.is_dead():
			_break_door(world, target)
		return
	if target.is_down():
		# Down hit (falling or lying): damage only (already reduced), no
		# hitstun, KD or pushback; the down timer keeps running.
		return
	var data: CharacterData = world.characters[target.character]
	var mana_broke: bool = false
	if target.hp > 0 and data.mana_break_rate > 0 and target.mana_break >= data.mana_break_min * SimFighter.MP_UNIT:
		# Mana Break (ElWiki): spend the charge and force a knockdown to escape.
		target.mp = maxi(0, target.mp - target.mana_break)
		target.mana_break = 0
		mana_broke = true
		world.emit_event(&"mana_break", target.id)
	var playing: MoveData = current_move(world, target)
	if target.hp > 0 and playing != null and playing.super_armor:
		# Super Armor: damage only; the move goes on and the hit is not a combo.
		# Some skills still push.
		target.combo = combo_before
		if move.pushes_super_armor:
			var armored: MovementParams = world.movement
			target.x = clampi(target.x + move.pushback * dir, world.room.left + armored.half_width, world.room.right - armored.half_width)
		return
	if target.hp > 0 and data.stoic_hits > 0 and target.combo >= data.stoic_hits and target.is_grounded():
		_stoic_break(world, target, data)
		return
	# HP 0 always knocks down: the fighter dies once it has lain down.
	if target.hp == 0 or mana_broke or move.hit_type == MoveData.HitType.KNOCKDOWN or target.kd >= kd_limit(data, target):
		_knock_down(world, target, move, dir)
		if mana_broke:
			target.invuln_ticks = maxi(target.invuln_ticks, data.mana_break_invuln_ticks)
	else:
		target.hitstun = move.hitstun_ticks
		target.kd = maxi(0, target.kd + move.kd)
		if move.hit_type == MoveData.HitType.LAUNCH:
			target.kd_bonus = data.kd_cap * data.launch_cap_bonus_pct / 100
			target.kd_bonus_ticks = data.launch_bonus_ticks
		_react(target, data, move, dir)
	target.move = SimFighter.NO_MOVE
	target.move_tick = 0
	target.hit_keys.clear()
	target.dash_dir = 0
	target.dash_attack_ticks = 0
	target.dir_cancel_facing = 0
	target.pending_dir_cancel = 0
	_end_chain(target)
	target.queued_dash_dir = 0
	target.queued_dash_ticks = 0
	var m: MovementParams = world.movement
	target.x = clampi(target.x + move.pushback * dir, world.room.left + m.half_width, world.room.right - m.half_width)


## Stoic threshold reached (ElWiki Stoic Thresholds): the hitstun and KD
## gauge clear and the break-out move starts at once (super armor and a
## knockdown push around the monster). The combo count starts over.
static func _stoic_break(world: SimWorld, target: SimFighter, data: CharacterData) -> void:
	target.hitstun = 0
	target.kd = 0
	target.combo = 0
	target.vx = 0
	world.emit_event(&"stoic", target.id)
	_start(world, target, data.moveset.index_of(data.stoic_move))


## Body reaction to a hit that did not knock down: a launch (launch_vy)
## lifts a grounded target; an airborne target is popped up again by
## air_pop_vy, less on every air hit of the same juggle (juggle decay), and
## pushed away by launch_vx.
static func _react(target: SimFighter, data: CharacterData, move: MoveData, dir: int) -> void:
	if target.is_grounded():
		if move.launch_vy <= 0:
			return
		target.ground = SimFighter.IN_AIR
		target.vy = move.launch_vy
		target.vx = move.launch_vx * dir
		target.juggle = 0
		return
	# A launcher used on an airborne target pops like any air hit: its launch
	# speed decays with the juggle too (no undecayed floor).
	var pop: int = maxi(move.launch_vy, move.air_pop_vy) * maxi(0, 100 - target.juggle * data.juggle_decay_pct) / 100
	if pop > 0:
		target.vy = maxi(target.vy, pop)
	target.vx = move.launch_vx * dir
	target.juggle += 1


## Knockdown (ElWiki): a KD-type hit, or any hit at the cap. The gauge and
## the launch bonus reset. With launch_vy the target is knocked away in a
## hop; otherwise it falls (fast) or lies down at once.
static func _knock_down(world: SimWorld, target: SimFighter, move: MoveData, dir: int) -> void:
	target.kd = 0
	target.kd_bonus = 0
	target.kd_bonus_ticks = 0
	target.hitstun = 0
	if move.launch_vy > 0:
		target.ground = SimFighter.IN_AIR
		target.vy = move.launch_vy
		target.vx = move.launch_vx * dir
		target.down_state = SimFighter.DOWN_FALLING
	elif target.is_grounded():
		var data: CharacterData = world.characters[target.character]
		target.down_state = SimFighter.DOWN_LYING
		target.down_ticks = data.down_ticks
		target.vx = 0
	else:
		target.down_state = SimFighter.DOWN_FALLING
		target.vy = mini(target.vy, 0)
		# Drop the target's own drift: it falls along the hit (often straight down).
		target.vx = move.launch_vx * dir
	world.emit_event(&"knockdown", target.id)


## Pause attacker and target for `move.hitstop_ticks` (the next world steps
## skip motion while any fighter still has hitstop left).
static func _apply_hitstop(attacker: SimFighter, target: SimFighter, move: MoveData) -> void:
	if move.hitstop_ticks <= 0:
		return
	if attacker != null:
		attacker.hitstop = maxi(attacker.hitstop, move.hitstop_ticks)
	if target != null:
		target.hitstop = maxi(target.hitstop, move.hitstop_ticks)


## A double-tap of ← or → during recovery ends the move and queues a run.
## The run does not start moving until `dash_confirm_ticks` expire while the
## direction is still held. A quick opposite press (`<<>`) flips facing in
## place with no step. A same-tick Z still starts a slide (`>>W`).
##
## Before recovery (startup and active ticks) the taps are not dropped: they
## are kept in pending_dir_cancel and applied on the first recovery tick, and
## beat cancel_into there. Without this a `<<` during X3's long active window
## (16 ticks, two arrows) was lost and the next X chained into X4.
static func try_dash_cancel(world: SimWorld, f: SimFighter, history: InputHistory, move: MoveData, apply_pass: bool = true) -> bool:
	var window: int = world.input_settings.double_tap_window_ticks
	if f.move_tick < move.startup + move.active:
		_note_dir_intent(f, history, window)
		return false
	var queued: int = 0
	if history.double_tap(InputFrame.RIGHT, window):
		queued = SimFighter.RIGHT
	elif history.double_tap(InputFrame.LEFT, window):
		queued = SimFighter.LEFT
	elif absi(f.pending_dir_cancel) == 2:
		_turn_in_place(world, f, signi(f.pending_dir_cancel), apply_pass)
		return true
	elif absi(f.pending_dir_cancel) == 1:
		queued = f.pending_dir_cancel
	else:
		return false
	f.pending_dir_cancel = 0
	# During hit-stop we still end the move, but we must not move x. The
	# snap to the far side runs on the next live cancel (root motion already
	# covers the new long slash; this is only a safety).
	if apply_pass:
		_finish_pass(world, f)
		if move.turn_at_end:
			_face_hit_targets(world, f)
	# Keep the input buffer alive so a Z / X pressed on a frozen tick still
	# starts after the pause (`buffer` is mini(buffer_ticks, idle_ticks)).
	f.move = SimFighter.NO_MOVE
	f.move_tick = 0
	f.idle_ticks = world.input_settings.buffer_ticks
	f.hit_keys.clear()
	f.dash_dir = 0
	f.dash_attack_ticks = world.input_settings.dash_attack_linger_ticks
	f.dir_cancel_facing = 0
	f.queued_dash_dir = queued
	f.queued_dash_ticks = world.input_settings.dash_confirm_ticks
	f.facing = queued
	f.vx = 0
	world.emit_event(&"dash_cancel", f.id)
	return true


static func overlaps(attacker: SimFighter, hit: HitboxData, target: SimFighter, hurt: HurtboxData) -> bool:
	var ax: int = attacker.x + hit.offset_x * attacker.facing
	var bx: int = target.x + hurt.offset_x * target.facing
	var ay: int = attacker.y + hit.offset_y
	var by: int = target.y + hurt.offset_y
	return absi(ax - bx) * 2 <= hit.width + hurt.width and ay <= by + hurt.height and ay + hit.height >= by


## Remembers a `<<` / `>>` (second tap this tick) or, after one, an opposite
## press (`<<>`) during a move's startup/active ticks.
static func _note_dir_intent(f: SimFighter, history: InputHistory, window: int) -> void:
	var pressed: int = history.pressed_ago(0)
	if absi(f.pending_dir_cancel) == 1:
		var against: int = InputFrame.LEFT if f.pending_dir_cancel == SimFighter.RIGHT else InputFrame.RIGHT
		if (pressed & against) != 0:
			f.pending_dir_cancel = -2 * f.pending_dir_cancel
			return
	if history.double_tap(InputFrame.RIGHT, window):
		f.pending_dir_cancel = SimFighter.RIGHT
	elif history.double_tap(InputFrame.LEFT, window):
		f.pending_dir_cancel = SimFighter.LEFT


## Ends the move at its first recovery tick facing `facing`, with no run and
## no step: the `<<>` read during startup/active.
static func _turn_in_place(world: SimWorld, f: SimFighter, facing: int, apply_pass: bool) -> void:
	if apply_pass:
		_finish_pass(world, f)
	f.move = SimFighter.NO_MOVE
	f.move_tick = 0
	f.idle_ticks = world.input_settings.buffer_ticks
	f.hit_keys.clear()
	f.dash_dir = 0
	f.dash_attack_ticks = 0
	f.dir_cancel_facing = 0
	f.queued_dash_dir = 0
	f.queued_dash_ticks = 0
	f.pending_dir_cancel = 0
	f.facing = facing
	f.vx = 0
	# Hit-stop ticks do not run movement, so only lock x on a live tick.
	f.lock_x_this_tick = apply_pass
	world.emit_event(&"dash_cancel", f.id)
	world.emit_event(&"turn_cancel", f.id)


## Counts down the post-release dash-attack window. Also called while airborne
## so a jump cannot extend the window past dash_attack_linger_ticks.
static func _age_dash_attack_window(f: SimFighter) -> void:
	if f.dash_dir == 0 and f.dash_attack_ticks > 0:
		f.dash_attack_ticks -= 1



## If a recovery run is queued and the opposite direction is pressed this tick,
## flip facing in place and drop the queue so the following Z/X is a standing hit.
static func _resolve_queued_turn(world: SimWorld, f: SimFighter, history: InputHistory) -> void:
	if f.queued_dash_ticks <= 0 or f.queued_dash_dir == 0:
		return
	var against: int = InputFrame.LEFT if f.queued_dash_dir == SimFighter.RIGHT else InputFrame.RIGHT
	if (history.pressed_ago(0) & against) == 0:
		return
	f.facing = -f.queued_dash_dir
	f.queued_dash_dir = 0
	f.queued_dash_ticks = 0
	f.dash_dir = 0
	f.dash_attack_ticks = 0
	f.lock_x_this_tick = true
	world.emit_event(&"turn_cancel", f.id)

## Facing used for a dash attack this tick: an active run, a just-released run
## still inside the linger window, or a `>>` / `<<` whose second tap is now.
static func _dash_command_dir(world: SimWorld, f: SimFighter, history: InputHistory) -> int:
	if f.lock_x_this_tick:
		return 0
	if f.dash_dir != 0:
		return f.dash_dir
	if f.queued_dash_dir != 0:
		return f.queued_dash_dir
	if f.dash_attack_ticks > 0:
		return f.facing
	var window: int = world.input_settings.double_tap_window_ticks
	if history.double_tap(InputFrame.RIGHT, window):
		return SimFighter.RIGHT
	if history.double_tap(InputFrame.LEFT, window):
		return SimFighter.LEFT
	return 0


## The InputFrame button that starts `move` (Z or X).
static func button_of(move: MoveData) -> int:
	return _button(move)


static func _button(move: MoveData) -> int:
	match move.button:
		MoveData.AttackButton.Z:
			return InputFrame.Z
		MoveData.AttackButton.X:
			return InputFrame.X
		MoveData.AttackButton.SKILL_1:
			return InputFrame.SKILL_1
		MoveData.AttackButton.SKILL_2:
			return InputFrame.SKILL_2
		MoveData.AttackButton.SKILL_3:
			return InputFrame.SKILL_3
	return InputFrame.SKILL_4




## Special Active blackout (ElWiki "time-stop"; wikiwiki 暗転停止): freeze
## everyone except the caster, who keeps playing the skill and is invulnerable
## for `skill_freeze_ticks`. Mini-bosses and bosses (stoic_hits > 0) have
## been immune since 2015-04-28; doors and regular monsters still freeze.
static func _apply_skill_freeze(world: SimWorld, caster: SimFighter, skill: MoveData) -> void:
	var ticks: int = skill.skill_freeze_ticks
	# A later (or same-tick) blackout overwrites an earlier one: this caster
	# must keep playing, so drop any hitstop a previous cast just applied.
	caster.hitstop = 0
	# Invulnerability is the active blackout itself (is_skill_blackout_caster),
	# not invuln_ticks, so it ends when the first hit clears the freeze and
	# any independent invulnerability is kept.
	world.skill_blackout_ticks = ticks
	world.skill_blackout_caster = caster.id
	world.emit_event(&"skill_freeze", caster.id, ticks, skill.id)
	for other: SimFighter in world.fighters:
		if other.id == caster.id:
			continue
		if other.character >= world.characters.size():
			continue
		var data: CharacterData = world.characters[other.character]
		if data.stoic_hits > 0:
			continue
		other.hitstop = ticks


## True when `f` is the recorded caster of the world's active skill blackout.
## Ordinary hit-stop and the Awakening freeze leave skill_blackout_ticks at 0.
static func is_skill_blackout_caster(world: SimWorld, f: SimFighter) -> bool:
	return world.skill_blackout_ticks > 0 and f.id == world.skill_blackout_caster and f.hitstop == 0


## Starts a multi-part skill's next_move once the current part has finished,
## matching begin_tick so Assault Kick's rise still starts during the blackout.
static func _complete_blackout_move(world: SimWorld, f: SimFighter) -> void:
	var move: MoveData = current_move(world, f)
	if move == null or f.move_tick < move.length() or f.character >= world.characters.size():
		return
	var moveset: MoveSet = world.characters[f.character].moveset
	if moveset == null:
		return
	_finish_pass(world, f)
	if move.turn_at_end:
		_face_hit_targets(world, f)
	if move.next_move != &"" and moveset.index_of(move.next_move) >= 0:
		_start(world, f, moveset.index_of(move.next_move))
		return
	f.move = SimFighter.NO_MOVE
	f.move_tick = 0
	f.idle_ticks = 0
	f.pending_dir_cancel = 0
	f.hit_keys.clear()


## During a skill blackout the caster (no hitstop) keeps playing the current
## move: complete a finished part, tick invuln, apply root motion. Hits are
## resolved after the world has clamped the caster to closed barriers.
static func tick_blackout(world: SimWorld, f: SimFighter) -> void:
	_complete_blackout_move(world, f)
	if f.invuln_ticks > 0:
		f.invuln_ticks -= 1
	apply_motion(world, f)


## Ends leftover blackout hitstop on everyone but the casters. Called before
## a landing hit applies the move's own hit-stop, so the first hit clears 暗転
## (wikiwiki) instead of `maxi`-ing with the remaining freeze.
static func _clear_blackout(world: SimWorld, casters: Array[SimFighter]) -> void:
	for other: SimFighter in world.fighters:
		if other.hitstop <= 0:
			continue
		var is_caster: bool = false
		for caster: SimFighter in casters:
			if caster.id == other.id:
				is_caster = true
				break
		if not is_caster:
			other.hitstop = 0


static func _pending_from(world: SimWorld, casters: Array[SimFighter]) -> bool:
	for hit: PendingHit in world.pending_hits:
		for caster: SimFighter in casters:
			if hit.attacker.id == caster.id:
				return true
	return false


static func _hit_event_from(world: SimWorld, casters: Array[SimFighter]) -> bool:
	for event: SimEvent in world.events:
		if event.type != &"hit":
			continue
		for caster: SimFighter in casters:
			if event.actor == caster.id:
				return true
	return false



static func _fighter(world: SimWorld, id: int) -> SimFighter:
	for f: SimFighter in world.fighters:
		if f.id == id:
			return f
	return null


static func _move_by_id(world: SimWorld, f: SimFighter, move_id: StringName) -> MoveData:
	if f == null or f.character >= world.characters.size():
		return null
	var moveset: MoveSet = world.characters[f.character].moveset
	if moveset == null:
		return null
	var i: int = moveset.index_of(move_id)
	return moveset.moves[i] if i >= 0 else null


## After a hit ends the blackout, keep the move's own hit-stop from every
## hit that landed this tick (casters and stoics). Clear only leftover
## blackout hit-stop on everyone else.
static func _apply_impact_hitstop(world: SimWorld, casters: Array[SimFighter]) -> void:
	var impact: Dictionary[int, int] = {}
	for event: SimEvent in world.events:
		if event.type != &"hit":
			continue
		var actor: SimFighter = _fighter(world, event.actor)
		if actor == null:
			continue
		var move: MoveData = _move_by_id(world, actor, event.move_id)
		if move == null:
			continue
		# Keep the longer freeze when two hits land on the same fighter
		# (a caster hitting the boss, then the boss hitting someone else).
		if impact.has(event.target):
			impact[event.target] = maxi(impact[event.target], move.hitstop_ticks)
		else:
			impact[event.target] = move.hitstop_ticks
		if impact.has(event.actor):
			impact[event.actor] = maxi(impact[event.actor], move.hitstop_ticks)
		else:
			impact[event.actor] = move.hitstop_ticks
	for other: SimFighter in world.fighters:
		if impact.has(other.id):
			other.hitstop = impact[other.id]
			continue
		var is_caster: bool = false
		for caster: SimFighter in casters:
			if caster.id == other.id:
				is_caster = true
				break
		if not is_caster:
			other.hitstop = 0


static func _end_world_blackout(world: SimWorld) -> void:
	world.skill_blackout_ticks = 0
	world.skill_blackout_caster = -1


## Ends a blackout started on the still-unfrozen cast tick when a caster hit
## has already landed (an earlier projectile, or a same-tick melee).
static func end_blackout_if_caster_hit(world: SimWorld) -> void:
	if world.skill_blackout_ticks <= 0:
		return
	var casters: Array[SimFighter] = []
	var caster: SimFighter = _fighter(world, world.skill_blackout_caster)
	if caster != null:
		casters.append(caster)
	if _pending_from(world, casters) or _hit_event_from(world, casters):
		_end_world_blackout(world)
		_apply_impact_hitstop(world, casters)


static func finish_blackout(world: SimWorld, casters: Array[SimFighter], stoics: Array[SimFighter] = []) -> void:
	for caster: SimFighter in casters:
		resolve_hits(world, caster)
	for stoic: SimFighter in stoics:
		resolve_hits(world, stoic)
	if _pending_from(world, casters):
		# End leftover freeze before apply_hits assigns the move's own hit-stop.
		_clear_blackout(world, casters)
		_end_world_blackout(world)
	apply_hits(world)
	var owners: Array[int] = []
	for caster: SimFighter in casters:
		owners.append(caster.id)
	for stoic: SimFighter in stoics:
		owners.append(stoic.id)
	step_projectiles(world, owners, true)
	if _hit_event_from(world, casters):
		_end_world_blackout(world)
		_apply_impact_hitstop(world, casters)
	for caster: SimFighter in casters:
		fire_projectiles(world, caster)
		advance(caster)
	for stoic: SimFighter in stoics:
		fire_projectiles(world, stoic)
		advance(stoic)


## Skill slot (0..3) of a skill move's default key, or -1.
static func skill_slot(move: MoveData) -> int:
	match move.button:
		MoveData.AttackButton.SKILL_1:
			return 0
		MoveData.AttackButton.SKILL_2:
			return 1
		MoveData.AttackButton.SKILL_3:
			return 2
		MoveData.AttackButton.SKILL_4:
			return 3
	return -1


## Slot of `skill` under the current loadout (SimSetup.skill_loadout), or
## skill_slot() when the loadout is empty (defaults).
static func skill_slot_for(skill: MoveData) -> int:
	return skill_slot_in(SimSetup.skill_loadout, skill)


## Slot of `skill` in `assigned` (four ids), or skill_slot() when `assigned`
## is empty, or -1 when the skill is not assigned.
static func skill_slot_in(assigned: Array[StringName], skill: MoveData) -> int:
	if assigned.size() == 4:
		for i: int in assigned.size():
			if assigned[i] == skill.id:
				return i
		return -1
	return skill_slot(skill)


static func _button_of_slot(slot: int) -> int:
	match slot:
		0:
			return InputFrame.SKILL_1
		1:
			return InputFrame.SKILL_2
		2:
			return InputFrame.SKILL_3
	return InputFrame.SKILL_4


## A skill key press starts its skill if the MP and the slot's cooldown
## allow it (spending the MP, starting the cooldown); otherwise a
## `skill_denied` event tells the HUD, and nothing else is eaten.
static func _try_skill(world: SimWorld, f: SimFighter, history: InputHistory, moveset: MoveSet, data: CharacterData, buffer: int) -> bool:
	for i: int in moveset.moves.size():
		var skill: MoveData = moveset.moves[i]
		if skill.start != MoveData.Start.SKILL:
			continue
		var slot: int = skill_slot_for(skill)
		if slot < 0:
			continue
		if not history.buffered_press(_button_of_slot(slot), buffer):
			continue
		if f.mp < skill.mp_cost * SimFighter.MP_UNIT or f.skill_cooldown(slot) > 0:
			# buffered_press consumed the press, so this reports it once.
			world.emit_event(&"skill_denied", f.id, 0, skill.id)
			return false
		f.mp -= skill.mp_cost * SimFighter.MP_UNIT
		f.set_skill_cooldown(slot, skill.cooldown_ticks)
		# Like the chain and dash cancels: finish a pass, then face the
		# struck target so the skill points at them (before _start clears
		# hit_keys).
		var outgoing: MoveData = current_move(world, f)
		_finish_pass(world, f)
		if outgoing != null and outgoing.turn_at_end:
			_face_hit_targets(world, f)
		_end_chain(f)
		f.pending_dir_cancel = 0
		f.dash_dir = 0
		_start(world, f, i)
		world.emit_event(&"skill", f.id, 0, skill.id)
		if skill.skill_freeze_ticks > 0:
			_apply_skill_freeze(world, f, skill)
		return true
	return false
