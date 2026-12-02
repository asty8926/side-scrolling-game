class_name Progression
extends RefCounted
## Per-character levels and EXP (docs/systems/14). View and app only; never
## the sim. Amounts and the curve are [ours] until a later pass matches
## Elsword tables. Combat stats do not scale with level yet.

const MAX_LEVEL: int = 99


## EXP needed to go from `level` to the next one. 0 at the cap.
static func exp_to_next(level: int) -> int:
	if level < 1 or level >= MAX_LEVEL:
		return 0
	return 80 + 40 * level


## EXP for killing this character. Doors and the dummy give nothing.
static func kill_exp(id: StringName) -> int:
	match id:
		&"phoru":
			return 10
		&"thief_phoru":
			return 14
		&"slinger_phoru":
			return 16
		&"tree_knight":
			return 18
		&"apple_mong":
			return 15
		&"phoru_chief":
			return 40
		&"phoru_king":
			return 80
		_:
			return 0


## Bonus EXP for a dungeon clear (rank 0 is the best letter).
static func clear_exp(rank: int) -> int:
	return maxi(0, 100 - 15 * rank)


## Adds `amount` EXP and spends it on as many levels as it covers.
## Returns the number of levels gained.
static func grant(save: SaveGame, amount: int) -> int:
	if save == null or amount <= 0 or save.level >= MAX_LEVEL:
		return 0
	save.exp += amount
	var gained: int = 0
	while save.level < MAX_LEVEL:
		var need: int = exp_to_next(save.level)
		if need <= 0 or save.exp < need:
			break
		save.exp -= need
		save.level += 1
		gained += 1
	if save.level >= MAX_LEVEL:
		save.exp = 0
	return gained
