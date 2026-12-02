class_name CharacterData
extends Resource
## Static data of one character type (player character or training dummy).

@export var id: StringName = &""
## # proposal, tune
@export_range(1, 10000000, 1) var max_hp: int = 10000
## Damage of a 100% hit. # proposal, tune
@export_range(0, 100000, 1) var attack: int = 100
@export var hurtbox: HurtboxData
@export_group("Knockdown (docs/systems/02-kd-knockdown.md)")
## KD lost per tick once out of hitstun (Elsword's decay outside launches is
## not documented). # ours
@export_range(0, 100, 1, "suffix:/tick") var kd_recovery_per_tick: int = 1
## A hit that lands while the gauge is at or above this knocks down.
## ElWiki: PvE 130, PvP 100 [doc].
@export_range(1, 1000, 1) var kd_cap: int = 130
## A launch raises the cap by this percent of kd_cap. ElWiki S4: +34% [doc].
@export_range(0, 200, 1, "suffix:%") var launch_cap_bonus_pct: int = 34
## The launch bonus fades linearly to 0 over this many ticks. ElWiki PvE:
## "for the next 30 seconds" [doc]; the exact curve is unclear.
@export_range(1, 7200, 1, "suffix:ticks") var launch_bonus_ticks: int = 1800
## Ticks lying on the ground after a knockdown, before getting up. [est]
@export_range(1, 600, 1, "suffix:ticks") var down_ticks: int = 48
## Ticks of the get-up: invulnerable and unable to act. [est]
@export_range(0, 300, 1, "suffix:ticks") var getup_ticks: int = 24
## Extra invulnerable ticks once standing again (can act). Elsword's value is
## not documented. # ours
@export_range(0, 300, 1, "suffix:ticks") var getup_invuln_ticks: int = 30
## Percent of damage taken by hits on a knocked-down target (ElWiki: PvE
## "reduced damage while the enemy is on the ground"; value unknown). # ours
@export_range(0, 100, 1, "suffix:%") var down_damage_pct: int = 50
## Gravity while falling after a knockdown in the air ("will fall more
## quickly", ElWiki). # ours
@export_range(1, 200, 1, "suffix:sub/tick²") var down_fall_gravity: int = 30
## Each air hit in one juggle lowers the next pop by this percent of the
## move's air_pop_vy (juggle decay), so air combos end. # ours
@export_range(0, 100, 1, "suffix:%") var juggle_decay_pct: int = 12
## Extra gravity per air hit in one juggle (gravity scaling). # ours
@export_range(0, 20, 1, "suffix:sub/tick²") var juggle_gravity_step: int = 1
## Ticks from death (after lying down) to the respawn at home; 0 = stays
## dead until the debug reset (F4), which revives only fighters without a
## player, so a player character needs a positive value. # ours
@export_range(0, 36000, 1, "suffix:ticks") var respawn_ticks: int = 0
@export_group("MP (docs/systems/08-mp-economy.md)")
## 0 = no MP at all (the dummy, monsters). Elsword starts every class at 300. # doc
@export_range(0, 1000, 1, "suffix:MP") var max_mp: int = 0
## MP for each hit landed (a move's mp_gain overrides it). ~5 per Z hit. # est (community)
@export_range(0, 100, 1, "suffix:MP") var mp_on_hit: int = 5
## MP for each hit taken (comeback). Elsword gives MP when hit too. # est
@export_range(0, 100, 1, "suffix:MP") var mp_when_hit: int = 7
## Passive regeneration. ~1 MP/s. # est (community)
@export_range(0, 100, 1, "suffix:MP/s") var mp_regen: int = 1
## Rena's stance: after standing still for mp_still_after_ticks, 5 MP/s. # doc
@export_range(0, 100, 1, "suffix:MP/s") var mp_still_regen: int = 5
## "After a second standing still" (ElWiki, Rena). # doc
@export_range(1, 600, 1, "suffix:ticks") var mp_still_after_ticks: int = 60
## Mana Break (ElWiki): MP charged per tick while holding Z or X in hitstun;
## 0 = cannot Mana Break (monsters). # est
@export_range(0, 50, 1, "suffix:MP/tick") var mana_break_rate: int = 0
## Charge needed before a hit triggers the escape ("the first break line"). # doc
@export_range(1, 1000, 1, "suffix:MP") var mana_break_min: int = 100
## Invulnerability after a Mana Break (ElWiki: it "ends as the player touches
## the solid ground"; ours is a fixed time that covers the fall). # est
@export_range(0, 300, 1, "suffix:ticks") var mana_break_invuln_ticks: int = 40
@export_group("Awakening (docs/systems/06-awakening.md)")
## Most beads; 0 = cannot awaken (monsters). ElWiki: 3. # doc
@export_range(0, 3, 1) var awk_max_beads: int = 0
## Charge per bead. ElWiki: 100 hits dealt or 50 taken per bead. # doc
@export_range(1, 1000, 1) var awk_charge_per_bead: int = 100
## Charge for each hit landed. # doc
@export_range(0, 100, 1) var awk_charge_dealt: int = 1
## Charge for each hit taken (twice a dealt hit). # doc
@export_range(0, 100, 1) var awk_charge_taken: int = 2
## Duration per bead spent. ElWiki: 30 s. # doc
@export_range(1, 36000, 1, "suffix:ticks") var awk_ticks_per_bead: int = 1800
## Attack bonus while awakened. ElWiki: +20%. # doc
@export_range(0, 200, 1, "suffix:%") var awk_damage_pct: int = 20
## World freeze on activation. ElWiki: ~0.3 s since 2021. # doc
@export_range(0, 32, 1, "suffix:ticks") var awk_freeze_ticks: int = 18
## Nature's Force: MP per NF over the max when awakening refills NF. ElWiki: 15. # doc
@export_range(0, 100, 1, "suffix:MP") var nf_awaken_excess_mp: int = 15
@export_group("Nature's Force (docs/systems/07-natures-force.md)")
## Most NF orbs; 0 = no Nature's Force (everyone but elves). ElWiki: 5. # doc
@export_range(0, 9, 1) var nf_max: int = 0
## Commands landed per NF; a multi-hit command counts once. ElWiki: 3. # doc
@export_range(1, 20, 1) var nf_commands_per: int = 3
## Extra damage of the NF explosion on a string's last command, % of attack.
## ElWiki: 370% (PvE). # doc
@export_range(0, 2000, 1, "suffix:%") var nf_burst_pct: int = 370
## Arrow (X) command MP gain bonus per NF held. ElWiki: +10% per NF. # doc
@export_range(0, 100, 1, "suffix:%") var nf_mp_gain_pct: int = 10
@export_group("Monster AI (SimAI)")
## NONE: no AI (the player, the training dummy). WALKER: walks up to the
## nearest player, then attacks with `ai_attack_move` when in range.
enum AiKind { NONE, WALKER }
@export var ai: AiKind = AiKind.NONE
## Own walk speed (0 = the shared MovementParams.walk_speed). # ours
@export_range(0, 2000, 1, "suffix:sub/tick") var walk_speed: int = 0
## Notices a player this close (horizontal distance). # ours
@export_range(0, 50000, 100, "suffix:sub") var ai_aggro_range: int = 7000
## Starts its attack when the player is this close. # ours
@export_range(0, 10000, 50, "suffix:sub") var ai_attack_range: int = 900
## Stops walking this close (so it does not walk through the player). # ours
@export_range(0, 10000, 50, "suffix:sub") var ai_stop_range: int = 700
## Walk away while the player is closer than this (0 = stand still). Used
## by ranged monsters that keep a pocket; melee and the Slinger leave it 0. # ours
@export_range(0, 10000, 50, "suffix:sub") var ai_retreat_range: int = 0
## Ticks between two attacks (counted from the attack's start). # ours
@export_range(0, 3600, 1, "suffix:ticks") var ai_cooldown_ticks: int = 90
## NEUTRAL move the AI starts to attack (its button is pressed for it).
@export var ai_attack_move: StringName = &""
## Optional second NEUTRAL move for a player farther than ai_attack_range
## but within ai_far_range (a boss's charge). Shares the cooldown. # ours
@export var ai_far_move: StringName = &""
@export_range(0, 30000, 100, "suffix:sub") var ai_far_range: int = 0
## Optional anti-air move (NEUTRAL, or a 0-MP SKILL on a skill key when Z and
## X are taken) for a player in the air above the monster
## (higher than a third of a body) within ai_attack_range: a mini-boss's
## uppercut against jump-ins and juggles. Shares the cooldown. # ours
@export var ai_anti_air_move: StringName = &""
## Optional mid-range move (NEUTRAL or a 0-MP SKILL) for a player farther
## than ai_attack_range but within ai_mid_range (a boss's jump smash).
## Shares the cooldown. Closer than the far move. # ours
@export var ai_mid_move: StringName = &""
@export_range(0, 30000, 100, "suffix:sub") var ai_mid_range: int = 0
## Optional phase-2 move (NEUTRAL or a 0-MP SKILL) used instead of the
## close / mid / far attacks when HP is at most this percent of max
## (0 = never). Shares the cooldown. # ours
@export_range(0, 100, 1, "suffix:%") var ai_enrage_hp_pct: int = 0
@export var ai_enrage_move: StringName = &""
## How far the enrage move can be selected (the shockwave's floor travel).
## Outside this range the usual mid/far/walk choices still run. # ours
@export_range(0, 30000, 100, "suffix:sub") var ai_enrage_range: int = 0
@export_group("Stoic threshold")
## Hits in one combo before the monster breaks out (ElWiki Stoic
## Thresholds: it gets Super Armor and pushes back and knocks down nearby
## targets). 0 = never. Hits taken under super armor do not count. # ours
@export_range(0, 200, 1, "suffix:hits") var stoic_hits: int = 0
## The CHAIN_ONLY break-out move started at the threshold (give it
## super_armor and a KNOCKDOWN hitbox around the monster).
@export var stoic_move: StringName = &""
@export_group("Drops")
## Recovery items this monster can drop when it dies (one at most, picked
## by the sim's seeded rng). ElWiki Power-ups "Recovery Items". [doc]
@export var drops: Array[PickupData] = []
## Chance of a drop on death. # ours
@export_range(0, 100, 1, "suffix:%") var drop_chance_pct: int = 0
@export_group("")
## Null for characters that do not attack (the training dummy).
@export var moveset: MoveSet


func validate() -> Array[String]:
	var problems: Array[String] = []
	if id == &"":
		problems.append("id is empty")
	if max_hp < 1 or attack < 0:
		problems.append("max_hp must be >= 1 and attack >= 0")
	if hurtbox == null:
		problems.append("hurtbox is missing")
	else:
		problems.append_array(hurtbox.validate())
	if kd_recovery_per_tick < 0:
		problems.append("kd_recovery_per_tick must be >= 0 (0 = KD never wears off)")
	if kd_cap < 1 or launch_cap_bonus_pct < 0 or launch_bonus_ticks < 1:
		problems.append("kd_cap and launch_bonus_ticks must be >= 1, launch_cap_bonus_pct >= 0")
	if down_ticks < 1 or getup_ticks < 0 or getup_invuln_ticks < 0 or down_fall_gravity < 1:
		problems.append("down_ticks and down_fall_gravity must be >= 1, getup ticks >= 0")
	if juggle_decay_pct < 0 or juggle_decay_pct > 100 or juggle_gravity_step < 0:
		problems.append("juggle_decay_pct must be in [0, 100] and juggle_gravity_step >= 0")
	if down_damage_pct < 0 or down_damage_pct > 100:
		problems.append("down_damage_pct must be in [0, 100]")
	if max_mp < 0 or mp_on_hit < 0 or mp_when_hit < 0 or mp_regen < 0 or mp_still_regen < 0 or mp_still_after_ticks < 1:
		problems.append("MP values must be >= 0 and mp_still_after_ticks >= 1")
	if respawn_ticks < 0 or walk_speed < 0:
		problems.append("respawn_ticks and walk_speed must be >= 0")
	if ai != AiKind.NONE:
		if ai_attack_range < ai_stop_range:
			problems.append("ai_attack_range must be >= ai_stop_range (else it stops out of reach)")
		if ai_retreat_range < 0 or (ai_retreat_range > 0 and ai_retreat_range > ai_stop_range):
			problems.append("ai_retreat_range must be 0 or <= ai_stop_range")
		if ai_cooldown_ticks < 0:
			problems.append("ai_cooldown_ticks must be >= 0")
		if moveset == null or moveset.index_of(ai_attack_move) < 0:
			problems.append("ai_attack_move '%s' is not in the moveset" % ai_attack_move)
		elif moveset.moves[moveset.index_of(ai_attack_move)].start != MoveData.Start.NEUTRAL:
			problems.append("ai_attack_move '%s' must be a NEUTRAL move" % ai_attack_move)
		else:
			var ai_move: MoveData = moveset.moves[moveset.index_of(ai_attack_move)]
			for other: MoveData in moveset.moves:
				if other != null and other != ai_move and other.start == MoveData.Start.NEUTRAL and other.button == ai_move.button:
					problems.append("ai_attack_move '%s' shares its button with NEUTRAL move '%s' (the AI could start the wrong one)" % [ai_attack_move, other.id])
	if ai_far_move != &"":
		if moveset == null or moveset.index_of(ai_far_move) < 0:
			problems.append("ai_far_move '%s' is not in the moveset" % ai_far_move)
		elif moveset.moves[moveset.index_of(ai_far_move)].start != MoveData.Start.NEUTRAL:
			problems.append("ai_far_move '%s' must be a NEUTRAL move" % ai_far_move)
		else:
			var far_move: MoveData = moveset.moves[moveset.index_of(ai_far_move)]
			if ai_far_move == ai_attack_move:
				problems.append("ai_far_move and ai_attack_move must be different moves")
			for other: MoveData in moveset.moves:
				if other != null and other != far_move and other.start == MoveData.Start.NEUTRAL and other.button == far_move.button:
					problems.append("ai_far_move '%s' shares its button with NEUTRAL move '%s' (the AI could start the wrong one)" % [ai_far_move, other.id])
		if ai_far_range <= ai_attack_range:
			problems.append("ai_far_range must be > ai_attack_range")
	if ai_anti_air_move != &"":
		if moveset == null or moveset.index_of(ai_anti_air_move) < 0:
			problems.append("ai_anti_air_move '%s' is not in the moveset" % ai_anti_air_move)
		elif not moveset.moves[moveset.index_of(ai_anti_air_move)].start in [MoveData.Start.NEUTRAL, MoveData.Start.SKILL]:
			problems.append("ai_anti_air_move '%s' must be a NEUTRAL or SKILL move" % ai_anti_air_move)
		else:
			var anti_air: MoveData = moveset.moves[moveset.index_of(ai_anti_air_move)]
			if ai_anti_air_move == ai_attack_move or ai_anti_air_move == ai_far_move:
				problems.append("ai_anti_air_move needs its own button (it is also the attack or far move)")
			if anti_air.mp_cost > 0:
				problems.append("ai_anti_air_move '%s' must cost no MP (monsters have no MP to pay with)" % ai_anti_air_move)
			for other: MoveData in moveset.moves:
				if other != null and other != anti_air and other.button == anti_air.button and other.start in [MoveData.Start.NEUTRAL, MoveData.Start.SKILL]:
					problems.append("ai_anti_air_move needs its own button (it shares one with '%s')" % other.id)
	_check_ai_optional_move(problems, "ai_mid_move", ai_mid_move, [ai_attack_move, ai_far_move] as Array[StringName])
	if ai_mid_move != &"":
		if ai_mid_range <= ai_attack_range:
			problems.append("ai_mid_range must be > ai_attack_range")
		if ai_far_move != &"" and ai_mid_range >= ai_far_range:
			problems.append("ai_mid_range must be < ai_far_range")
	_check_ai_optional_move(problems, "ai_enrage_move", ai_enrage_move, [ai_attack_move, ai_far_move, ai_anti_air_move, ai_mid_move] as Array[StringName])
	if ai_enrage_move != &"" and (ai_enrage_hp_pct < 1 or ai_enrage_hp_pct > 100):
		problems.append("ai_enrage_hp_pct must be in [1, 100] when ai_enrage_move is set")
	if ai_enrage_move != &"" and ai_enrage_range < 1:
		problems.append("ai_enrage_range must be >= 1 when ai_enrage_move is set")
	if mana_break_rate < 0 or mana_break_min < 1 or mana_break_invuln_ticks < 0:
		problems.append("mana_break_rate and mana_break_invuln_ticks must be >= 0 and mana_break_min >= 1")
	if awk_max_beads < 0 or awk_max_beads > SimFighter.MAX_BEADS:
		problems.append("awk_max_beads must be in [0, %d] (what a snapshot can store)" % SimFighter.MAX_BEADS)
	if awk_max_beads > 0 and (awk_ticks_per_bead < 1 or awk_charge_per_bead < 1):
		problems.append("awk_ticks_per_bead and awk_charge_per_bead must be >= 1")
	if awk_charge_dealt < 0 or awk_charge_taken < 0 or awk_damage_pct < 0 or awk_freeze_ticks < 0:
		problems.append("awk_charge_dealt, awk_charge_taken, awk_damage_pct and awk_freeze_ticks must be >= 0")
	if awk_freeze_ticks > InputHistory.MAX_FREEZE_TICKS:
		problems.append("awk_freeze_ticks must be <= %d (presses made during the freeze stay buffered)" % InputHistory.MAX_FREEZE_TICKS)
	if nf_awaken_excess_mp < 0:
		problems.append("nf_awaken_excess_mp must be >= 0 (awakening must not take MP)")


	if nf_max < 0 or nf_max > SimFighter.MAX_NF:
		problems.append("nf_max must be in [0, %d] (what a snapshot can store)" % SimFighter.MAX_NF)
	if nf_commands_per < 1 or nf_burst_pct < 0 or nf_mp_gain_pct < 0:
		problems.append("nf_commands_per must be >= 1, nf_burst_pct and nf_mp_gain_pct >= 0")
	if drop_chance_pct < 0 or drop_chance_pct > 100:
		problems.append("drop_chance_pct must be in [0, 100]")
	for i: int in drops.size():
		if drops[i] == null:
			problems.append("drop %d is empty" % i)
		else:
			for problem: String in drops[i].validate():
				problems.append("drop %d: %s" % [i, problem])
	if stoic_hits < 0:
		problems.append("stoic_hits must be >= 0")
	if stoic_hits > 0 and (moveset == null or moveset.index_of(stoic_move) < 0):
		problems.append("stoic_move '%s' is not in the moveset" % stoic_move)
	if moveset != null:
		problems.append_array(moveset.validate())
	return problems


## Shared checks for an optional AI move (mid-range or enrage): it exists, is
## NEUTRAL or a 0-MP SKILL, and does not share a button with the other AI moves.
func _check_ai_optional_move(problems: Array[String], label: String, move_id: StringName, taken: Array[StringName]) -> void:
	if move_id == &"":
		return
	if moveset == null or moveset.index_of(move_id) < 0:
		problems.append("%s '%s' is not in the moveset" % [label, move_id])
		return
	var move: MoveData = moveset.moves[moveset.index_of(move_id)]
	if not move.start in [MoveData.Start.NEUTRAL, MoveData.Start.SKILL]:
		problems.append("%s '%s' must be a NEUTRAL or SKILL move" % [label, move_id])
		return
	if move_id in taken:
		problems.append("%s needs its own button (it is also another AI move)" % label)
	if move.mp_cost > 0:
		problems.append("%s '%s' must cost no MP (monsters have no MP to pay with)" % [label, move_id])
	for other: MoveData in moveset.moves:
		if other != null and other != move and other.button == move.button and other.start in [MoveData.Start.NEUTRAL, MoveData.Start.SKILL]:
			problems.append("%s needs its own button (it shares one with '%s')" % [label, other.id])
			return
