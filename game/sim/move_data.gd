class_name MoveData
extends Resource
## One attack (a node of a command string), all in ticks (60/s) and sub-units.
## Frame data and KD values are our proposals (docs/systems/05-game-feel.md);
## damage percents come from ElWiki Rena commands where noted.
##
## A move lasts startup + active + recovery ticks. Move tick 0 is the tick the
## move starts. Its string continues when the button of a move listed in
## `cancel_into` is pressed (or was pressed up to InputSettings.buffer_ticks
## earlier) while the move tick is inside [cancel_from, cancel_to].

## Which button starts this move (Z / X commands, or a skill slot A/S/D/C).
enum AttackButton { Z, X, SKILL_1, SKILL_2, SKILL_3, SKILL_4 }
## What a hit does to the target's KD gauge (ElWiki Knockdown legend).
enum HitType {
	## Adds `kd` to the gauge; knocks down only when the gauge was already at the cap.
	NORMAL,
	## Always knocks down (ElWiki type KD, e.g. Rena's `ZZZZ`, `XXXX`).
	KNOCKDOWN,
	## Adds `kd` and raises the cap for a while instead (ElWiki LA: +34%, decaying).
	LAUNCH,
}
## Most hitboxes per move, so hit keys (hitboxes x fighters) always fit a snapshot.
const MAX_HITBOXES: int = SimFighter.MAX_HIT_KEYS / SimWorld.MAX_FIGHTERS
## Most projectiles one move fires. # proposal, tune
const MAX_PROJECTILES: int = 8
## How the move can start when no move is playing.
enum Start {
	## Only as the next hit of a string (via another move's cancel_into).
	CHAIN_ONLY,
	## From standing/walking on the ground.
	NEUTRAL,
	## While dashing (`>>`).
	DASH,
	## In the air after a jump (`↑Z`, `↑X`).
	AIR,
	## In the air after the double jump (`↑↑Z`).
	AIR_DOUBLE,
	## In the air after a dash jump (`>>↑Z`, `>>↑X`).
	DASH_AIR,
	## A skill on a skill key: on the ground or in the air, and as a cancel
	## of any command's active or recovery ticks; costs `mp_cost`, then waits
	## `cooldown_ticks`.
	SKILL,
}

@export var id: StringName = &""
@export var button: AttackButton = AttackButton.Z
## The last command of a string (ZZZZ, XXXX...): with Nature's Force it spends
## 1 NF on its first hit for an extra explosion (ElWiki, not for one-command
## combos, so only chain-only moves should set it).
@export var nf_finisher: bool = false
## Nature's Force a Special Active spends on its first hit for a bonus blast
## (ElWiki: Tenacity 1, Strength 2, Bravery 3); 0 = none. Multi-part skills
## set it on the first part only.
@export_range(0, 3, 1) var nf_skill_cost: int = 0
## Damage % while the user is awakened, instead of damage_percent (ElWiki
## lists an "Awakening" column for some skills); 0 = same as normal. The
## general awakening attack bonus applies on top.
@export_range(0, 100000, 1, "suffix:%") var awakened_damage_percent: int = 0
@export var start: Start = Start.CHAIN_ONLY

@export_group("Skill")
## MP spent when the skill starts (Start.SKILL only). # doc where sourced
@export_range(0, 1000, 1, "suffix:MP") var mp_cost: int = 0
## Ticks before the skill slot can be used again. # doc where sourced
@export_range(0, 36000, 1, "suffix:ticks") var cooldown_ticks: int = 0
## Skill blackout (暗転): a world time-stop when this Special Active starts,
## while the caster keeps playing the move. 0 = no freeze (Actives, follow-ups).
## Duration is per skill, not a 100-MP rule; Tenacity Special Actives (70 MP
## and up) still freeze. # doc, see docs/systems/05-game-feel.md
@export_range(0, 120, 1, "suffix:ticks") var skill_freeze_ticks: int = 0

@export_group("Frame data")
## Ticks before the first hit can land. # proposal, tune
@export_range(0, 120, 1, "suffix:ticks") var startup: int = 5
## Ticks the attack is out. # proposal, tune
@export_range(1, 120, 1, "suffix:ticks") var active: int = 3
## Ticks after the attack before the fighter is free. # proposal, tune
@export_range(0, 180, 1, "suffix:ticks") var recovery: int = 14
## Melee boxes (kicks).
@export var hitboxes: Array[HitboxData] = []
## Projectiles fired (arrows), each hitting with this move's damage/hitstun/KD.
@export var projectiles: Array[ProjectileData] = []

@export_group("On hit")
## Percent of the attacker's attack stat per hit (ElWiki % where sourced).
@export_range(0, 2000, 1, "suffix:%") var damage_percent: int = 100
## Ticks the target stays in hitstun after this hit. # proposal, tune
@export_range(0, 180, 1, "suffix:ticks") var hitstun_ticks: int = 30
## KD (knockdown) gauge added per hit; negative values reduce it (ElWiki
## Kick: -20). Elsword basic hits are 6.6-7.4 [doc]. # proposal, tune
@export_range(-200, 200, 1) var kd: int = 7
## How the hit treats the KD gauge (normal, always knock down, launch).
@export var hit_type: HitType = HitType.NORMAL
## Sub-units the target is pushed away per hit. # proposal, tune
@export_range(0, 2000, 10, "suffix:sub") var pushback: int = 60
## Ticks both attacker and target pause after a hit (tick-based, not
## Engine.time_scale). Very short on purpose: 2 ticks [ours]. A longer
## freeze seen in some Rena footage is the Ice Eldrit weapon proc, not
## a default mechanic. 0 disables. # proposal, tune
@export_range(0, 30, 1, "suffix:ticks") var hitstop_ticks: int = 2
## Brief view-only camera shake when this move hits. # ours
@export var camera_shake: bool = false
## Upward speed given to the target (launch / knock-up / knocked-away hop).
## 0 keeps a grounded target on the ground. # ours
@export_range(0, 600, 1, "suffix:sub/tick") var launch_vy: int = 0
## Horizontal speed away from the attacker while the target is airborne
## after this hit (launch, knock-away, air knock-back). # ours
@export_range(0, 600, 1, "suffix:sub/tick") var launch_vx: int = 0
## Upward pop when this hit catches an airborne target (air juggle), before
## the target's juggle decay. # ours
@export_range(0, 600, 1, "suffix:sub/tick") var air_pop_vy: int = 90
## MP the attacker gains per hit of this move (-1 = the character's
## mp_on_hit). # est
@export_range(-1, 100, 1, "suffix:MP") var mp_gain: int = -1
## Super Armor for the whole move (ElWiki: "resistance to hitstun/flinching
## and knockdown"): hits still deal damage, but cause no hitstun, KD,
## knockdown or pushback, and do not stop the move. Bosses' attacks. # ours
@export var super_armor: bool = false
## This move's pushback still moves a Super Armor target (no hitstun or KD).
## Rail Stinger "also pushes enemies with Super Armor status" (ElWiki). [doc]
@export var pushes_super_armor: bool = false
## Invincible from the move's start through this move tick (-1 = never):
## Perfect Storm is "invincible until the skill finishes casting" (ElWiki).
@export_range(-1, 300, 1, "suffix:tick") var invincible_to: int = -1

@export_group("String")
## Moves this one can cancel into (next nodes of the string). A candidate
## with needs_up is taken only while ↑ is held, and before the others.
@export var cancel_into: Array[StringName] = []
## Chains only while ↑ is held (`ZZZ↑Z`).
@export var needs_up: bool = false
## First move tick of the cancel window. # proposal, tune
@export_range(0, 300, 1, "suffix:tick") var cancel_from: int = 8
## Last move tick of the cancel window (inclusive). # proposal, tune
@export_range(0, 300, 1, "suffix:tick") var cancel_to: int = 20
## First move tick a back-then-forward input (`<<>`) can cancel this move
## into a facing twitch (used by `ZZZ<<>`). -1 = never. # proposal, tune
@export_range(-1, 300, 1, "suffix:tick") var dir_cancel_from: int = -1

## Started automatically when this move ends (multi-part skills such as
## Assault Kick: stomp, rising kick, shockwave). Empty = none.
@export var next_move: StringName = &""

@export_group("Air")
## Ends when the fighter lands (air attacks).
@export var ends_on_landing: bool = false
## Move started on landing instead (the `↑↑Z` shockwave), or empty. A move
## with a land_move holds its last active tick while airborne, so any fall
## height ends in the landing move.
@export var land_move: StringName = &""
## Forward speed set when the move starts in the air; -1 keeps the current
## speed (air attacks keep their momentum). # ours
@export_range(-1, 600, 1, "suffix:sub/tick") var start_vx: int = -1
## Vertical speed set when the move starts (negative dives). A non-zero
## value on the ground leaves the ground (a jump smash). 0 keeps the current one. # ours
@export_range(-600, 600, 1, "suffix:sub/tick") var start_vy: int = 0
## First ticks of the move with gravity off (a short hang for air arrows),
## only for the first air attack of a jump. # ours
@export_range(0, 60, 1, "suffix:ticks") var hover_ticks: int = 0

@export_group("Motion")
## Forward sub-units moved on each move tick (index = move tick, missing = 0;
## negative = backward, e.g. arrow recoil). Per-hit distances are listed in
## docs/reference/rena-combo-movement.md (1 character width = 600 sub). Root motion stops at walls and at platform edges
## (M0 choice for docs/systems/04 open question 3). # proposal, tune
@export var root_motion: PackedInt32Array = PackedInt32Array()
## First move tick with the pushbox off, so the fighter passes through other
## fighters (the `>>ZX` slash-through); -1 = never. # proposal, tune
@export_range(-1, 300, 1, "suffix:tick") var pass_from: int = -1
## Last move tick with the pushbox off (inclusive). # proposal, tune
@export_range(-1, 300, 1, "suffix:tick") var pass_to: int = -1
## Extra sub-units past the target's far side that a pass-through ends at
## (0 = right behind them). docs/reference/rena-combo-movement.md. # proposal, tune
@export_range(0, 3000, 10, "suffix:sub") var pass_overshoot: int = 0
## Turn around when the move ends (face the target you passed). # proposal, tune
@export var turn_at_end: bool = false
## Last move tick on which a fighter already hit by this move is carried
## along by the attacker's actual root motion that tick; -1 = no carry.
## # proposal, tune
@export_range(-1, 300, 1, "suffix:tick") var carry_to: int = -1


## Whether the pushbox is off on move tick `move_tick`.
func passes_at(move_tick: int) -> bool:
	return pass_from >= 0 and move_tick >= pass_from and move_tick <= pass_to


## Whether a previously hit target is carried on move tick `move_tick`.
func carries_at(move_tick: int) -> bool:
	return carry_to >= 0 and move_tick <= carry_to


## Total ticks of the move.
func length() -> int:
	return startup + active + recovery


## Sub-units forward on move tick `move_tick`.
func motion_at(move_tick: int) -> int:
	if move_tick < 0 or move_tick >= root_motion.size():
		return 0
	return root_motion[move_tick]


func validate() -> Array[String]:
	var problems: Array[String] = []
	var total: int = length()
	if id == &"":
		problems.append("id is empty")
	if active < 1 or startup < 0 or recovery < 0:
		problems.append("startup and recovery must be >= 0, active >= 1")
	if hitstun_ticks < 0 or damage_percent < 0 or pushback < 0 or hitstop_ticks < 0:
		problems.append("damage_percent, hitstun_ticks, pushback and hitstop_ticks must be >= 0")
	if hitstop_ticks > InputHistory.MAX_FREEZE_TICKS:
		problems.append("hitstop_ticks must be <= %d, got %d" % [InputHistory.MAX_FREEZE_TICKS, hitstop_ticks])
	if launch_vy < 0 or launch_vx < 0 or air_pop_vy < 0:
		problems.append("launch_vy, launch_vx and air_pop_vy must be >= 0 (launch_vx points away from the attacker)")
	var on_skill_key: bool = button >= AttackButton.SKILL_1
	if (start == Start.SKILL) != on_skill_key:
		problems.append("skills (start SKILL) and only skills go on a skill key")
	if mp_cost < 0 or cooldown_ticks < 0:
		problems.append("mp_cost and cooldown_ticks must be >= 0")
	if skill_freeze_ticks < 0:
		problems.append("skill_freeze_ticks must be >= 0")
	if skill_freeze_ticks > 120:
		problems.append("skill_freeze_ticks must be <= 120, got %d" % skill_freeze_ticks)
	if skill_freeze_ticks > 0 and start != Start.SKILL:
		problems.append("skill_freeze_ticks is only valid on a SKILL move")
	if hitboxes.size() > MAX_HITBOXES:
		problems.append("%d hitboxes, at most %d per move" % [hitboxes.size(), MAX_HITBOXES])
	for i: int in hitboxes.size():
		var box: HitboxData = hitboxes[i]
		if box == null:
			problems.append("hitbox %d is empty" % i)
			continue
		for problem: String in box.validate(startup, startup + active - 1):
			problems.append("hitbox %d: %s" % [i, problem])
	if projectiles.size() > MAX_PROJECTILES:
		problems.append("%d projectiles, at most %d per move" % [projectiles.size(), MAX_PROJECTILES])
	for i: int in projectiles.size():
		var shot: ProjectileData = projectiles[i]
		if shot == null:
			problems.append("projectile %d is empty" % i)
			continue
		for problem: String in shot.validate(startup, startup + active - 1):
			problems.append("projectile %d: %s" % [i, problem])
	if not cancel_into.is_empty() and (cancel_from < 0 or cancel_from > cancel_to or cancel_to >= total):
		problems.append("cancel window %d..%d must be inside the move (0..%d)" % [cancel_from, cancel_to, total - 1])
	if pass_from >= 0 and (pass_from > pass_to or pass_to >= total):
		problems.append("pass window %d..%d must be inside the move (0..%d)" % [pass_from, pass_to, total - 1])
	if pass_overshoot < 0:
		problems.append("pass_overshoot must be >= 0")
	if carry_to >= 0 and carry_to >= total:
		problems.append("carry_to %d must be inside the move (0..%d)" % [carry_to, total - 1])
	if dir_cancel_from >= 0 and dir_cancel_from >= total:
		problems.append("dir_cancel_from %d must be inside the move (0..%d)" % [dir_cancel_from, total - 1])
	if root_motion.size() > total:
		problems.append("root_motion has %d entries but the move lasts %d ticks" % [root_motion.size(), total])
	return problems
