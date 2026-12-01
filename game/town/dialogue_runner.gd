class_name DialogueRunner
extends RefCounted
## Walks a validated DialogueGraph: passes through actions and conditions,
## stops on lines and choices, finishes on END. Flags are shared through the
## `flags` dictionary the caller owns (the town keeps one per session).

var graph: DialogueGraph
var flags: Dictionary[StringName, bool]
## give_item / open_shop requests made so far, as "action:arg".
var requests: PackedStringArray = PackedStringArray()
var _current: DialogueNode = null


func _init(dialogue: DialogueGraph, shared_flags: Dictionary[StringName, bool]) -> void:
	graph = dialogue
	flags = shared_flags
	_go(graph.start)


## The node on screen (a LINE or CHOICE), or null once the dialogue is over.
func current() -> DialogueNode:
	return _current


func is_done() -> bool:
	return _current == null


## Moves on from a line, or picks choice `index` of a choice node (an index
## out of range is ignored).
func advance(index: int = 0) -> void:
	if _current == null:
		return
	if _current.kind == DialogueNode.Kind.CHOICE:
		if index < 0 or index >= _current.choice_next.size():
			return
		_go(_current.choice_next[index])
	else:
		_go(_current.next)


func _go(id: StringName) -> void:
	var each: DialogueNode = graph.node(id)
	# Validation forbids automatic loops, so this ends after at most
	# nodes.size() steps.
	while each != null and each.is_automatic():
		if each.kind == DialogueNode.Kind.CONDITION:
			each = graph.node(each.next if flags.get(each.arg, false) else each.else_next)
			continue
		match each.action:
			&"set_flag":
				flags[each.arg] = true
			&"clear_flag":
				flags.erase(each.arg)
			_:
				requests.append("%s:%s" % [each.action, each.arg])
		each = graph.node(each.next)
	_current = null if each == null or each.kind == DialogueNode.Kind.END else each
