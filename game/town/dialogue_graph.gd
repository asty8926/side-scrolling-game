@tool
class_name DialogueGraph
extends Resource
## A dialogue as a node graph (docs/systems/11 "Dialogue"): lines, choices,
## conditions on flags and actions, stored as a text .tres so diffs stay
## readable. Validated at load: every link must exist, every node must be
## reachable and able to reach an END, and actions/conditions can never loop
## without a line or choice in between (the runner would hang).

## Actions an ACTION node may run, each with an arg: set_flag / clear_flag a
## flag name; give_item an item id (recorded for the inventory to come);
## open_shop a shop in data/shops (the town opens it when the talk ends).
const ACTIONS: Array[StringName] = [&"set_flag", &"clear_flag", &"give_item", &"open_shop", &"accept_quest", &"turn_in_quest"]

@export var start: StringName = &""
@export var nodes: Array[DialogueNode] = []


## The node with `id`, or null.
func node(id: StringName) -> DialogueNode:
	for each: DialogueNode in nodes:
		if each != null and each.id == id:
			return each
	return null


## Problems with this graph, or an empty list.
func validate() -> Array[String]:
	var problems: Array[String] = []
	var ids: Dictionary[StringName, DialogueNode] = {}
	for each: DialogueNode in nodes:
		if each == null:
			problems.append("a dialogue node is empty")
			continue
		if each.id == &"":
			problems.append("a dialogue node needs an id")
		elif ids.has(each.id):
			problems.append("dialogue node id %s is used twice" % each.id)
		else:
			ids[each.id] = each
	if not problems.is_empty():
		return problems
	if not ids.has(start):
		problems.append("the start node %s does not exist" % start)
		return problems
	for each: DialogueNode in nodes:
		problems.append_array(_node_problems(each, ids))
	if not problems.is_empty():
		return problems
	var reached: Dictionary[StringName, bool] = _reachable_from(start, ids)
	for each: DialogueNode in nodes:
		if not reached.has(each.id):
			problems.append("dialogue node %s can never be reached" % each.id)
	var ending: Dictionary[StringName, bool] = _can_end(ids)
	for each: DialogueNode in nodes:
		if not ending.has(each.id):
			problems.append("dialogue node %s can never reach an END" % each.id)
	# Node id -> true while on the current path, false once fully explored
	# (memoized, so a chain of two-way conditions stays linear).
	var visits: Dictionary[StringName, bool] = {}
	for each: DialogueNode in nodes:
		if each.is_automatic() and _automatic_loop(each.id, ids, visits):
			problems.append("actions and conditions loop at %s without a line or choice" % each.id)
			break
	return problems


static func _node_problems(each: DialogueNode, ids: Dictionary[StringName, DialogueNode]) -> Array[String]:
	var problems: Array[String] = []
	match each.kind:
		DialogueNode.Kind.LINE:
			if each.text.strip_edges() == "":
				problems.append("line %s has no text" % each.id)
		DialogueNode.Kind.CHOICE:
			if each.choices.is_empty() or each.choices.size() != each.choice_next.size():
				problems.append("choice %s needs one target per choice" % each.id)
			for label: String in each.choices:
				if label.strip_edges() == "":
					problems.append("choice %s has an empty option" % each.id)
		DialogueNode.Kind.ACTION:
			if not ACTIONS.has(each.action):
				problems.append("action %s runs unknown %s (known: %s)" % [each.id, each.action, ", ".join(ACTIONS)])
			elif each.arg == &"":
				problems.append("action %s (%s) needs an arg" % [each.id, each.action])
			elif each.action == &"open_shop":
				var shop: ShopData = ShopData.for_id(each.arg)
				if shop == null:
					problems.append("action %s opens missing shop %s%s.tres" % [each.id, ShopData.DIR, each.arg])
				else:
					for problem: String in shop.validate():
						problems.append("shop %s: %s" % [each.arg, problem])
			elif each.action == &"accept_quest" or each.action == &"turn_in_quest":
				if not QuestBook.is_known(each.arg):
					problems.append("action %s refers to unknown quest %s" % [each.id, each.arg])
		DialogueNode.Kind.CONDITION:
			if each.arg == &"":
				problems.append("condition %s needs a flag in arg" % each.id)
	for target: StringName in each.targets():
		if not ids.has(target):
			problems.append("dialogue node %s leads to missing node '%s'" % [each.id, target])
	return problems


static func _reachable_from(first: StringName, ids: Dictionary[StringName, DialogueNode]) -> Dictionary[StringName, bool]:
	var reached: Dictionary[StringName, bool] = {first: true}
	var todo: Array[StringName] = [first]
	while not todo.is_empty():
		for target: StringName in ids[todo.pop_back()].targets():
			if not reached.has(target):
				reached[target] = true
				todo.append(target)
	return reached


static func _can_end(ids: Dictionary[StringName, DialogueNode]) -> Dictionary[StringName, bool]:
	var ending: Dictionary[StringName, bool] = {}
	for id: StringName in ids:
		if ids[id].kind == DialogueNode.Kind.END:
			ending[id] = true
	var grew: bool = true
	while grew:
		grew = false
		for id: StringName in ids:
			if ending.has(id):
				continue
			for target: StringName in ids[id].targets():
				if ending.has(target):
					ending[id] = true
					grew = true
					break
	return ending


static func _automatic_loop(id: StringName, ids: Dictionary[StringName, DialogueNode], visits: Dictionary[StringName, bool]) -> bool:
	if visits.has(id):
		return visits[id]  # true: back on the active path, a loop
	var each: DialogueNode = ids[id]
	if not each.is_automatic():
		return false
	visits[id] = true
	for target: StringName in each.targets():
		if _automatic_loop(target, ids, visits):
			return true
	visits[id] = false
	return false
