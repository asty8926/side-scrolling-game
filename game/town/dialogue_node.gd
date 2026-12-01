@tool
class_name DialogueNode
extends Resource
## One node of a dialogue graph (docs/systems/11 "Dialogue"). View and app
## data only, never read by the sim.

enum Kind {
	## Shows `text`, then goes to `next`.
	LINE,
	## Shows `text` and the `choices`; picking choice i goes to `choice_next[i]`.
	CHOICE,
	## Runs `action` with `arg` (see DialogueGraph.ACTIONS), then goes to `next`.
	ACTION,
	## Goes to `next` when the flag `arg` is set, else to `else_next`.
	CONDITION,
	## Closes the dialogue.
	END,
}

@export var id: StringName = &""
@export var kind: Kind = Kind.LINE
## The line, or the question above the choices.
@export_multiline var text: String = ""
@export var next: StringName = &""
@export var choices: PackedStringArray = PackedStringArray()
@export var choice_next: Array[StringName] = []
## ACTION only: one of DialogueGraph.ACTIONS.
@export var action: StringName = &""
## ACTION: the flag or item; CONDITION: the flag to test.
@export var arg: StringName = &""
## CONDITION only: where to go when the flag is not set.
@export var else_next: StringName = &""


## The nodes this one can lead to.
func targets() -> Array[StringName]:
	match kind:
		Kind.LINE, Kind.ACTION:
			return [next] as Array[StringName]
		Kind.CHOICE:
			return choice_next.duplicate()
		Kind.CONDITION:
			return [next, else_next] as Array[StringName]
	return [] as Array[StringName]


## Whether the runner passes through this node without waiting for a press.
func is_automatic() -> bool:
	return kind == Kind.ACTION or kind == Kind.CONDITION
