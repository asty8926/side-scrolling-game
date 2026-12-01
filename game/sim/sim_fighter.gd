class_name SimFighter
extends RefCounted
## A character in the sim (integer state only): a player's fighter, or a
## fighter without input (player NO_PLAYER) such as the training dummy.
## x = pushbox center, y = feet, in sub-units; velocities in sub-units/tick.

const RIGHT: int = 1
const LEFT: int = -1
## `ground` value when standing on the room floor.
const ON_FLOOR: int = -1
## `ground` value when airborne.
const IN_AIR: int = -2
## `player` of a fighter that reads no input.
const NO_PLAYER: int = -1
## `move` when no move is playing.
const NO_MOVE: int = -1
## `down_state` values (knockdown, docs/systems/02-kd-knockdown.md).
const STANDING: int = 0
## Knocked down in the air, falling fast.
const DOWN_FALLING: int = 1
## Lying on the ground.
const DOWN_LYING: int = 2
## Getting up: invulnerable, cannot act.
const GETTING_UP: int = 3
## Defeated (HP 0, after lying down): not drawn, not hittable; respawns after
## CharacterData.respawn_ticks (0 = only the debug reset revives it, and that
## reset skips players).
const DEAD: int = 4

var id: int = 0
## Player index whose InputHistory drives this fighter, or NO_PLAYER.
var player: int = 0
## Index into SimWorld.characters.
var character: int = 0
var x: int = 0
var y: int = 0
var vx: int = 0
var vy: int = 0
## RIGHT (1) or LEFT (-1).
var facing: int = RIGHT
## ON_FLOOR, IN_AIR, or the index of the platform stood on.
var ground: int = ON_FLOOR
## Air jumps still available (1 = the double jump).
var air_jumps: int = 1
## 0 when not dashing, else RIGHT/LEFT (dash direction).
var dash_dir: int = 0
## Ticks left ignoring one-way platforms after a drop-through.
var drop_ticks: int = 0

## Index of the playing move in the character's MoveSet, or NO_MOVE.
var move: int = NO_MOVE
## Ticks since the move started (0 on its first tick).
var move_tick: int = 0
## Ticks since the fighter was last free of a move (capped), so a press made
## during a finished string's recovery does not restart it.
var idle_ticks: int = 0
## (hitbox index << 32) | target id, for every hit the current move landed:
## each hitbox hits each target once per activation.
var hit_keys: PackedInt64Array = PackedInt64Array()
var hp: int = 0
## Ticks left unable to act after being hit.
var hitstun: int = 0
## KD gauge: hits add their KD; a hit landing at or above the cap knocks down.
var kd: int = 0
## Hits taken in a row while in hitstun (1 = a fresh hit).
var combo: int = 0
## Damage of the last hit taken.
var last_damage: int = 0
## Where the debug reset puts the fighter back.
var home_x: int = 0
## Ticks a dash attack may still start after the run key was released (0 = none).
var dash_attack_ticks: int = 0
## Ticks of hit-stop left (freezes this fighter and, via SimWorld.step, the
## rest of the sim until it expires). Not motion, just a pause counter.
var hitstop: int = 0
## When non-zero, the fighter is in the `<<>` twitch: facing the other way
## with no step, waiting for a press of this facing (the original forward)
## to snap back and reset the string.
var dir_cancel_facing: int = 0
## Recovery double-tap that has not started moving yet (0 = none).
var queued_dash_dir: int = 0
## Ticks left before a queued recovery dash starts, or is dropped if unheld.
var queued_dash_ticks: int = 0
## A `<<` / `>>` (and maybe the opposite tap) read during a move's startup or
## active ticks, applied at its first recovery tick: ±1 = queue a run that way,
## ±2 = turn in place to face that sign (`<<>`), 0 = none.
var pending_dir_cancel: int = 0
## Move index whose string may still continue after it ended (-1 = none).
var chain_move: int = -1
## Ticks left for that continuation (InputSettings.combo_continue_ticks).
var chain_ticks: int = 0
## STANDING, DOWN_FALLING, DOWN_LYING, GETTING_UP or DEAD.
var down_state: int = STANDING
## Ticks left in DOWN_LYING or GETTING_UP, or until the respawn when DEAD.
var down_ticks: int = 0
## Ticks left of invulnerability after getting up (hits pass through).
var invuln_ticks: int = 0
## KD cap raised by the last launch (full amount, before fading).
var kd_bonus: int = 0
## Ticks left of that launch bonus; it fades linearly to 0.
var kd_bonus_ticks: int = 0
## Air hits taken since last on the ground (juggle decay and gravity scaling).
var juggle: int = 0
## Air attacks started since the last landing or double jump (one per jump).
var air_moves: int = 0
## Monster AI: ticks before it may attack again (SimAI).
var ai_ticks: int = 0
## MP in 1/MP_UNIT steps (so 1 MP per second is 1 per tick).
var mp: int = 0
## Mana Break charge in MP steps (ElWiki: hold Z or X while being hit). Spent
## as a forced knockdown escape on the next hit once past the first 100 MP.
var mana_break: int = 0
## Nature's Force orbs (ElWiki, elves only): 0 to the character's nf_max.
var nf: int = 0
## Commands landed toward the next NF (1 NF per nf_commands_per).
var nf_commands: int = 0
## Start tick of the last command counted for NF (a multi-hit command counts
## once); -1 = none.
var nf_last_key: int = -1
## Awakening charge toward the next bead (hits dealt and taken).
var awk_charge: int = 0
## Awakening beads ready (0 to the character's awk_max_beads).
var awk_beads: int = 0
## Ticks of awakening left; 0 = not awakened.
var awk_ticks: int = 0
## Beads spent on the current awakening (1-3; class bonuses at 3).
var awk_stacks: int = 0
## Ticks standing still with no button held (Rena's MP regeneration stance).
var still_ticks: int = 0
## Cooldown ticks left per skill slot (A, S, D, C).
var skill_cd_1: int = 0
var skill_cd_2: int = 0
var skill_cd_3: int = 0
var skill_cd_4: int = 0

## Fixed fields in snapshot order (hit_keys follow as a count + values).
## Append new fields at the end and bump SimWorld.SNAPSHOT_VERSION.
## Transient, not in snapshots: whether this tick started in hitstun (set by
## SimCombat.apply_motion before any hit of the tick, so it is never stale).
var stunned_this_tick: bool = false
## Transient, not in snapshots: begin_tick already resolved an in-place
## `<<>` this tick, so movement must not walk on the opposite press.
var lock_x_this_tick: bool = false

const FIELD_COUNT: int = 51
## Most Nature's Force orbs any character can hold (snapshot validation).
const MAX_NF: int = 9
## Most awakening beads any character can hold (snapshot validation).
const MAX_BEADS: int = 3
## Skill slots 0..3 (keys A, S, D, C).
const SKILL_SLOTS: Array[int] = [0, 1, 2, 3]
## `mp` steps per MP point: 60, so a rate in MP per second is the per-tick step.
const MP_UNIT: int = 60
## Most hits one move can record (hitboxes x targets).
const MAX_HIT_KEYS: int = 256


func is_grounded() -> bool:
	return ground != IN_AIR


func is_in_move() -> bool:
	return move != NO_MOVE


func is_in_hitstun() -> bool:
	return hitstun > 0


## Knocked down: falling, lying or getting up.
func is_down() -> bool:
	return down_state != STANDING


## Cannot act: in hitstun or knocked down.
func is_incapacitated() -> bool:
	return hitstun > 0 or down_state != STANDING


## Hits pass through: getting up, the invulnerable ticks after it, or dead.
func is_invulnerable() -> bool:
	return invuln_ticks > 0 or down_state == GETTING_UP or down_state == DEAD


func is_dead() -> bool:
	return down_state == DEAD


func skill_cooldown(slot: int) -> int:
	match slot:
		0:
			return skill_cd_1
		1:
			return skill_cd_2
		2:
			return skill_cd_3
	return skill_cd_4


func set_skill_cooldown(slot: int, ticks: int) -> void:
	match slot:
		0:
			skill_cd_1 = ticks
		1:
			skill_cd_2 = ticks
		2:
			skill_cd_3 = ticks
		_:
			skill_cd_4 = ticks


## Whole MP points (rounded down).
## Awakening mode is on.
func is_awakened() -> bool:
	return awk_ticks > 0


func mp_points() -> int:
	return mp / MP_UNIT


func write_to(buf: StreamPeerBuffer) -> void:
	for value: int in [id, player, character, x, y, vx, vy, facing, ground, air_jumps, dash_dir, drop_ticks, move, move_tick, idle_ticks, hp, hitstun, kd, combo, last_damage, home_x, dash_attack_ticks, hitstop, dir_cancel_facing, queued_dash_dir, queued_dash_ticks, pending_dir_cancel, chain_move, chain_ticks, down_state, down_ticks, invuln_ticks, kd_bonus, kd_bonus_ticks, juggle, air_moves, ai_ticks, mp, still_ticks, skill_cd_1, skill_cd_2, skill_cd_3, skill_cd_4, mana_break, nf, nf_commands, nf_last_key, awk_charge, awk_beads, awk_ticks, awk_stacks]:
		buf.put_64(value)
	buf.put_32(hit_keys.size())
	for key: int in hit_keys:
		buf.put_64(key)


static func read_from(buf: StreamPeerBuffer) -> SimFighter:
	if buf.get_available_bytes() < FIELD_COUNT * 8 + 4:
		return null
	var f: SimFighter = SimFighter.new()
	f.id = buf.get_64()
	f.player = buf.get_64()
	f.character = buf.get_64()
	f.x = buf.get_64()
	f.y = buf.get_64()
	f.vx = buf.get_64()
	f.vy = buf.get_64()
	f.facing = buf.get_64()
	f.ground = buf.get_64()
	f.air_jumps = buf.get_64()
	f.dash_dir = buf.get_64()
	f.drop_ticks = buf.get_64()
	f.move = buf.get_64()
	f.move_tick = buf.get_64()
	f.idle_ticks = buf.get_64()
	f.hp = buf.get_64()
	f.hitstun = buf.get_64()
	f.kd = buf.get_64()
	f.combo = buf.get_64()
	f.last_damage = buf.get_64()
	f.home_x = buf.get_64()
	f.dash_attack_ticks = buf.get_64()
	f.hitstop = buf.get_64()
	f.dir_cancel_facing = buf.get_64()
	f.queued_dash_dir = buf.get_64()
	f.queued_dash_ticks = buf.get_64()
	f.pending_dir_cancel = buf.get_64()
	f.chain_move = buf.get_64()
	f.chain_ticks = buf.get_64()
	f.down_state = buf.get_64()
	f.down_ticks = buf.get_64()
	f.invuln_ticks = buf.get_64()
	f.kd_bonus = buf.get_64()
	f.kd_bonus_ticks = buf.get_64()
	f.juggle = buf.get_64()
	f.air_moves = buf.get_64()
	f.ai_ticks = buf.get_64()
	f.mp = buf.get_64()
	f.still_ticks = buf.get_64()
	f.skill_cd_1 = buf.get_64()
	f.skill_cd_2 = buf.get_64()
	f.skill_cd_3 = buf.get_64()
	f.skill_cd_4 = buf.get_64()
	f.mana_break = buf.get_64()
	f.nf = buf.get_64()
	f.nf_commands = buf.get_64()
	f.nf_last_key = buf.get_64()
	f.awk_charge = buf.get_64()
	f.awk_beads = buf.get_64()
	f.awk_ticks = buf.get_64()
	f.awk_stacks = buf.get_64()
	var key_count: int = buf.get_32()
	if key_count < 0 or key_count > MAX_HIT_KEYS or buf.get_available_bytes() < key_count * 8:
		return null
	for i: int in key_count:
		f.hit_keys.append(buf.get_64())
	if (f.facing != RIGHT and f.facing != LEFT) or f.ground < IN_AIR or f.player < NO_PLAYER or f.character < 0:
		return null
	if f.air_jumps < 0 or absi(f.dash_dir) > 1 or f.drop_ticks < 0:
		return null
	if f.move < NO_MOVE or f.move_tick < 0 or f.idle_ticks < 0 or f.hp < 0 or f.hitstun < 0 or f.kd < 0 or f.combo < 0 or f.dash_attack_ticks < 0 or f.hitstop < 0:
		return null
	if absi(f.dir_cancel_facing) > 1:
		return null
	if absi(f.queued_dash_dir) > 1 or f.queued_dash_ticks < 0:
		return null
	if absi(f.pending_dir_cancel) > 2 or f.chain_move < NO_MOVE or f.chain_ticks < 0:
		return null
	if f.down_state < STANDING or f.down_state > DEAD or f.down_ticks < 0 or f.invuln_ticks < 0 or f.kd_bonus < 0 or f.kd_bonus_ticks < 0 or f.juggle < 0 or f.air_moves < 0 or f.ai_ticks < 0 or f.mp < 0 or f.mana_break < 0 or f.mana_break > f.mp or f.nf < 0 or f.nf > MAX_NF or f.nf_commands < 0 or f.nf_last_key < -1 or f.awk_charge < 0 or f.awk_beads < 0 or f.awk_beads > MAX_BEADS or f.awk_ticks < 0 or f.awk_stacks < 0 or f.awk_stacks > MAX_BEADS or (f.awk_stacks > 0) != (f.awk_ticks > 0) or f.still_ticks < 0 or mini(mini(f.skill_cd_1, f.skill_cd_2), mini(f.skill_cd_3, f.skill_cd_4)) < 0:
		return null
	return f
