extends GutTest
## Dialogue graphs (docs/systems/11 "Dialogue"): lines, choices, conditions on
## flags and actions, validated at load; the runner never hangs.

const K := DialogueNode.Kind


func _node(id: StringName, kind: DialogueNode.Kind, next: StringName = &"", text: String = "Hi") -> DialogueNode:
	var each: DialogueNode = DialogueNode.new()
	each.id = id
	each.kind = kind
	each.next = next
	each.text = text
	return each


func _graph(nodes: Array[DialogueNode], start: StringName = &"a") -> DialogueGraph:
	var graph: DialogueGraph = DialogueGraph.new()
	graph.start = start
	graph.nodes = nodes
	return graph


func _has(problems: Array[String], part: String) -> bool:
	return "; ".join(problems).contains(part)


func test_the_shipped_dialogues_are_valid() -> void:
	for path: String in ["res://data/dialogue/elder.tres", "res://data/dialogue/pell.tres"]:
		var graph: DialogueGraph = load(path) as DialogueGraph
		assert_not_null(graph, path)
		assert_eq(graph.validate(), [] as Array[String], path)


func test_links_must_exist_and_the_start_too() -> void:
	assert_true(_has(_graph([_node(&"a", K.LINE, &"b")]).validate(), "missing node 'b'"))
	assert_true(_has(_graph([_node(&"a", K.END)], &"zz").validate(), "start node"))
	assert_true(_has(_graph([_node(&"a", K.END), _node(&"a", K.END)]).validate(), "used twice"))


func test_every_node_is_reachable_and_can_end() -> void:
	var lonely: Array[DialogueNode] = [_node(&"a", K.END), _node(&"b", K.LINE, &"a")]
	assert_true(_has(_graph(lonely).validate(), "b can never be reached"))
	var trap: Array[DialogueNode] = [_node(&"a", K.LINE, &"b"), _node(&"b", K.LINE, &"a")]
	assert_true(_has(_graph(trap).validate(), "can never reach an END"))


func test_actions_and_conditions_cannot_loop_on_their_own() -> void:
	var flag: DialogueNode = _node(&"a", K.ACTION, &"b")
	flag.action = &"set_flag"
	flag.arg = &"x"
	var test: DialogueNode = _node(&"b", K.CONDITION, &"a")
	test.arg = &"x"
	test.else_next = &"c"
	var nodes: Array[DialogueNode] = [flag, test, _node(&"c", K.END)]
	assert_true(_has(_graph(nodes).validate(), "loop"))


func test_choices_and_actions_are_checked() -> void:
	var ask: DialogueNode = _node(&"a", K.CHOICE)
	ask.choices = PackedStringArray(["Yes", "No"])
	ask.choice_next = [&"b"] as Array[StringName]
	assert_true(_has(_graph([ask, _node(&"b", K.END)]).validate(), "one target per choice"))
	var odd: DialogueNode = _node(&"a", K.ACTION, &"b")
	odd.action = &"explode"
	assert_true(_has(_graph([odd, _node(&"b", K.END)]).validate(), "unknown explode"))
	var bare: DialogueNode = _node(&"a", K.ACTION, &"b")
	bare.action = &"set_flag"
	assert_true(_has(_graph([bare, _node(&"b", K.END)]).validate(), "needs an arg"))


func test_the_runner_follows_flags_choices_and_requests() -> void:
	var graph: DialogueGraph = load("res://data/dialogue/elder.tres") as DialogueGraph
	var flags: Dictionary[StringName, bool] = {}
	var runner: DialogueRunner = DialogueRunner.new(graph, flags)
	assert_eq(runner.current().id, &"hello")
	runner.advance()
	assert_eq(runner.current().kind, K.CHOICE)
	assert_true(flags[&"met_elder"])
	runner.advance(7)
	assert_eq(runner.current().kind, K.CHOICE, "an out-of-range choice is ignored")
	runner.advance(2)
	runner.advance()
	assert_true(runner.is_done())
	assert_eq(DialogueRunner.new(graph, flags).current().id, &"again")
	var shop: DialogueNode = _node(&"a", K.ACTION, &"b")
	shop.action = &"open_shop"
	shop.arg = &"pell"
	var shop_runner: DialogueRunner = DialogueRunner.new(_graph([shop, _node(&"b", K.LINE, &"c"), _node(&"c", K.END)]), {})
	assert_eq(shop_runner.requests, PackedStringArray(["open_shop:pell"]))
	assert_eq(shop_runner.current().id, &"b")


func test_an_npc_with_a_broken_dialogue_is_refused() -> void:
	var npc: NpcData = NpcData.new()
	npc.display_name = "Broken"
	npc.dialogue = _graph([_node(&"a", K.LINE, &"nowhere")])
	assert_true(_has(npc.validate(), "Broken: dialogue node a leads to missing node"))


func test_open_shop_needs_a_real_shop() -> void:
	var shop: DialogueNode = _node(&"a", K.ACTION, &"b")
	shop.action = &"open_shop"
	shop.arg = &"no_such_shop"
	assert_true(_has(_graph([shop, _node(&"b", K.END)]).validate(), "missing shop"))


func test_a_long_chain_of_two_way_conditions_validates_quickly() -> void:
	var nodes: Array[DialogueNode] = []
	for i: int in 40:
		var test: DialogueNode = _node(StringName("c%d" % i), K.CONDITION, StringName("c%d" % (i + 1)))
		test.arg = &"x"
		test.else_next = test.next
		nodes.append(test)
	nodes.append(_node(&"c40", K.END))
	var started: int = Time.get_ticks_msec()
	assert_eq(_graph(nodes, &"c0").validate(), [] as Array[String])
	assert_lt(Time.get_ticks_msec() - started, 1000, "memoized, not 2^40 paths")
