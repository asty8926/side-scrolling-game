class_name MoveSet
extends Resource
## All the moves of one character. Moves refer to each other by id.

@export var moves: Array[MoveData] = []


## Index of the move with `move_id`, or -1.
func index_of(move_id: StringName) -> int:
	for i: int in moves.size():
		if moves[i] != null and moves[i].id == move_id:
			return i
	return -1


func validate() -> Array[String]:
	var problems: Array[String] = []
	var seen: Array[StringName] = []
	for i: int in moves.size():
		var move: MoveData = moves[i]
		if move == null:
			problems.append("move %d is empty" % i)
			continue
		var label: String = "move %d (%s)" % [i, move.id]
		if seen.has(move.id):
			problems.append("%s: duplicate id" % label)
		seen.append(move.id)
		for problem: String in move.validate():
			problems.append("%s: %s" % [label, problem])
	for move: MoveData in moves:
		if move == null:
			continue
		for next: StringName in move.cancel_into:
			if index_of(next) < 0:
				problems.append("move %s: cancel_into '%s' does not exist" % [move.id, next])
		if move.land_move != &"" and index_of(move.land_move) < 0:
			problems.append("move %s: land_move '%s' does not exist" % [move.id, move.land_move])
		if move.next_move != &"" and (index_of(move.next_move) < 0 or move.next_move == move.id):
			problems.append("move %s: next_move '%s' does not exist or is itself" % [move.id, move.next_move])
		elif _next_move_loops(move):
			problems.append("move %s: its next_move chain loops back on itself" % move.id)
	return problems


## True when following `next_move` links from `move` reaches a move twice
## (A -> B -> A would chain forever without returning to idle).
func _next_move_loops(move: MoveData) -> bool:
	var visited: Array[StringName] = [move.id]
	var next: StringName = move.next_move
	while next != &"":
		if visited.has(next):
			return true
		visited.append(next)
		var index: int = index_of(next)
		if index < 0:
			return false
		next = moves[index].next_move
	return false
