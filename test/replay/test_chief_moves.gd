extends GutTest
## The Phoru Chief (mini-boss) has three moves (docs/systems/09-dungeons.md,
## "1 mini-boss (3 moves)"): a slam up close, a leaping rush from mid range,
## and an uppercut against a player in the air above it.


func _arena(chief_x: int) -> Array:
	var world: SimWorld = SimSetup.create(&"test_room", 1)
	var chief: SimFighter = SimSetup.add_monster_at(world, SimSetup.PHORU_CHIEF, chief_x)
	return [world, chief]


func _move_id(world: SimWorld, f: SimFighter) -> StringName:
	var move: MoveData = SimCombat.current_move(world, f)
	return move.id if move != null else &""


func _step(world: SimWorld, held: int = 0) -> void:
	world.step([InputFrame.from_held(0, 0, held)] as Array[InputFrame])


func test_the_chief_has_three_valid_moves() -> void:
	var data: CharacterData = load(SimSetup.PHORU_CHIEF) as CharacterData
	assert_eq(data.validate(), [] as Array[String])
	assert_eq(data.moveset.moves.size(), 3)
	assert_eq(data.ai_far_move, &"phoru_chief_leap")
	assert_eq(data.ai_anti_air_move, &"phoru_chief_uppercut")


func test_up_close_it_slams() -> void:
	var setup: Array = _arena(0)
	var world: SimWorld = setup[0]
	var chief: SimFighter = setup[1]
	world.fighters[0].x = chief.x - 1000
	_step(world)
	_step(world)
	assert_eq(_move_id(world, chief), &"phoru_chief_slam")


func test_from_mid_range_it_leaps_forward() -> void:
	var setup: Array = _arena(0)
	var world: SimWorld = setup[0]
	var chief: SimFighter = setup[1]
	world.fighters[0].x = chief.x - 3500
	_step(world)
	_step(world)
	assert_eq(_move_id(world, chief), &"phoru_chief_leap")
	var x: int = chief.x
	for _i: int in 40:
		_step(world)
	assert_lt(chief.x, x - 1000, "the leap carries it toward the player")


func test_a_player_jumping_in_gets_the_uppercut() -> void:
	var setup: Array = _arena(0)
	var world: SimWorld = setup[0]
	var chief: SimFighter = setup[1]
	var ranger: SimFighter = world.fighters[0]
	ranger.x = chief.x - 900
	chief.ai_ticks = 12  # busy while the jump rises
	_step(world, InputFrame.UP)
	var started: StringName = &""
	for _i: int in 20:
		_step(world)
		if started == &"" and _move_id(world, chief) != &"":
			started = _move_id(world, chief)
	assert_eq(started, &"phoru_chief_uppercut")


func test_the_anti_air_move_needs_its_own_button() -> void:
	var data: CharacterData = (load(SimSetup.PHORU_CHIEF) as CharacterData).duplicate(true) as CharacterData
	data.ai_anti_air_move = &"phoru_chief_slam"
	data.ai_attack_move = &"phoru_chief_slam"
	assert_string_contains("; ".join(data.validate()), "own button")
	data.ai_anti_air_move = &"nope"
	assert_string_contains("; ".join(data.validate()), "not in the moveset")
