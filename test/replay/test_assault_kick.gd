extends GutTest
## Rena's second skill: Assault Kick on S (skill 2). ElWiki [doc]: 70 MP, 7 s
## cooldown, PvE stomp 813%, rising kick 1029% (launches), shockwave 257%.
## Built as three moves chained with next_move.

const S: int = InputFrame.SKILL_2

var _previous: int = 0
var _events: Array[SimEvent] = []


func before_each() -> void:
	_previous = 0
	_events.clear()


func _step(world: SimWorld, held: int = 0, ticks: int = 1) -> void:
	for _i: int in ticks:
		world.step([InputFrame.from_held(0, _previous, held)] as Array[InputFrame])
		_previous = held
		_events.append_array(world.events)


func _starts(world: SimWorld) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for event: SimEvent in _events:
		if event.type == &"move_start" and event.actor == world.fighters[0].id:
			out.append(String(event.move_id))
	return out


func _move(world: SimWorld, id: StringName) -> MoveData:
	var moves: MoveSet = world.characters[0].moveset
	return moves.moves[moves.index_of(id)]


func test_assault_kick_data_matches_elwiki() -> void:
	var world: SimWorld = SimSetup.create(&"training", 1)
	var kick: MoveData = _move(world, &"ranger_assault_kick")
	assert_eq(kick.start, MoveData.Start.SKILL)
	assert_eq(kick.button, MoveData.AttackButton.SKILL_2)
	assert_eq(kick.mp_cost, 70)
	assert_eq(kick.cooldown_ticks, 420)
	assert_eq(kick.damage_percent, 813)
	assert_eq(_move(world, &"ranger_assault_kick_rise").damage_percent, 1029)
	assert_eq(_move(world, &"ranger_assault_kick_wave").damage_percent, 257)
	assert_eq(world.characters[0].moveset.validate(), [] as Array[String])


func test_stomp_rising_kick_and_shockwave_play_in_a_row_and_launch() -> void:
	var world: SimWorld = SimSetup.create(&"training", 1)
	var ranger: SimFighter = world.fighters[0]
	var dummy: SimFighter = world.fighters[1]
	ranger.mp = 100 * SimFighter.MP_UNIT
	_step(world, S)
	assert_eq(ranger.mp_points(), 30, "70 MP spent")
	assert_eq(ranger.skill_cooldown(1), 420)
	var airborne: bool = false
	for _i: int in 60:
		_step(world)
		airborne = airborne or not dummy.is_grounded()
	assert_eq(_starts(world), PackedStringArray(["ranger_assault_kick", "ranger_assault_kick_rise", "ranger_assault_kick_wave"]))
	var damage: Array[int] = []
	for event: SimEvent in _events:
		if event.type == &"hit" and event.actor == ranger.id:
			damage.append(event.damage)
	var attack: int = world.characters[0].attack
	assert_eq(damage[0], 813 * attack / 100, "the stomp")
	assert_eq(damage[1], 1029 * attack / 100, "the rising kick")
	assert_true(airborne, "the rising kick launches")


func test_the_follow_up_parts_never_start_from_a_plain_press() -> void:
	var world: SimWorld = SimSetup.create(&"training", 1)
	_step(world, InputFrame.Z)
	_step(world, 0, 2)
	assert_eq(_starts(world), PackedStringArray(["ranger_z1"]))


func test_a_missing_next_move_fails_validation() -> void:
	var moves: MoveSet = MoveSet.new()
	var move: MoveData = MoveData.new()
	move.id = &"test_part"
	move.next_move = &"nope"
	moves.moves = [move] as Array[MoveData]
	assert_false(moves.validate().is_empty())


func test_the_hud_lists_assault_kick() -> void:
	var world: SimWorld = SimSetup.create(&"training", 1)
	var skills: Array[MoveData] = TrainingHud.skills_of(world, world.fighters[0])
	assert_gte(skills.size(), 2)
	assert_eq(TrainingHud.skill_text(skills[1], world.fighters[0]), "[S]  Assault Kick  70 MP")
