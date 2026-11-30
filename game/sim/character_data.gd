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
	if moveset != null:
		problems.append_array(moveset.validate())
	return problems
