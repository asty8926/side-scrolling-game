class_name RankRules
extends Resource
## End-of-dungeon rank thresholds (docs/systems/09-dungeons.md "Rank").
## Elsword grades several categories and derives the overall letter from
## them, not from a total score (community sources; the exact rules are not
## published). Our categories and formulas are explicit. Each array lists the
## bar for SS, S, A, B and C, in that order; anything worse is D. All values
## are [ours].

const LETTERS: Array[String] = ["SS", "S", "A", "B", "C", "D"]

## Most hits in one combo: at least this many for each letter. # proposal, tune
@export var combo: PackedInt32Array = PackedInt32Array([30, 20, 12, 7, 3])
## Technique points (DungeonRun.technique): at least this many. # proposal, tune
@export var technique: PackedInt32Array = PackedInt32Array([300, 220, 150, 90, 40])
## Hits taken: at most this many. # proposal, tune
@export var hits_taken: PackedInt32Array = PackedInt32Array([0, 3, 6, 10, 15])
## Clear time in seconds: at most this long. # proposal, tune
@export var seconds: PackedInt32Array = PackedInt32Array([150, 210, 270, 360, 480])
## The overall letter is at most this many letters better than the worst
## category (one bad category caps the rank). # proposal, tune
@export_range(0, 5) var worst_cap: int = 2
## ED paid for a clear, by overall letter SS, S, A, B, C, D (one value per
## letter, D included). Until monsters drop ED, the results screen pays
## this. # proposal, tune
@export var clear_ed: PackedInt32Array = PackedInt32Array([1500, 1200, 1000, 800, 600, 400])


func validate() -> Array[String]:
	var problems: Array[String] = []
	_check_bars(problems, "combo", combo, false)
	_check_bars(problems, "technique", technique, false)
	_check_bars(problems, "hits_taken", hits_taken, true)
	_check_bars(problems, "seconds", seconds, true)
	if clear_ed.size() != LETTERS.size():
		problems.append("clear_ed needs %d values (SS..D)" % LETTERS.size())
	for value: int in clear_ed:
		if value < 0:
			problems.append("clear_ed values must be >= 0")
			break
	return problems


## ED paid for a clear with overall letter index `letter` (0 when unset).
func clear_payout(letter: int) -> int:
	if clear_ed.is_empty():
		return 0
	return maxi(0, clear_ed[clampi(letter, 0, clear_ed.size() - 1)])


## Adds a problem when `bars` has the wrong size or does not get easier from
## SS to C (`rising`: lower-is-better categories have rising bars).
static func _check_bars(problems: Array[String], label: String, bars: PackedInt32Array, rising: bool) -> void:
	if bars.size() != LETTERS.size() - 1:
		problems.append("%s needs %d bars (SS..C)" % [label, LETTERS.size() - 1])
		return
	for i: int in range(1, bars.size()):
		if (rising and bars[i] < bars[i - 1]) or (not rising and bars[i] > bars[i - 1]):
			problems.append("%s bars must get easier from SS to C" % label)
			return


## Letter index (0 = SS .. 5 = D) where a higher value is better.
static func _at_least(value: int, bars: PackedInt32Array) -> int:
	for i: int in bars.size():
		if value >= bars[i]:
			return i
	return bars.size()


## Letter index where a lower value is better.
static func _at_most(value: int, bars: PackedInt32Array) -> int:
	for i: int in bars.size():
		if value <= bars[i]:
			return i
	return bars.size()


## Letter indexes per category: [combo, technique, hits taken, time].
func grade(run: DungeonRun) -> Array[int]:
	return [
		_at_least(run.max_combo, combo),
		_at_least(run.technique, technique),
		_at_most(run.hits_taken, hits_taken),
		_at_most(run.seconds(), seconds),
	] as Array[int]


## Overall letter index: the average of the category letters (rounded toward
## the worse letter),
## no more than `worst_cap` letters better than the worst one.
func overall(letters: Array[int]) -> int:
	var total: int = 0
	var worst: int = 0
	for letter: int in letters:
		total += letter
		worst = maxi(worst, letter)
	var average: int = ceili(float(total) / float(maxi(1, letters.size())))
	return maxi(average, worst - worst_cap)
