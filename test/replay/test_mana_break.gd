extends GutTest
## Mana Break (ElWiki, Mana_Break): with 100+ MP, hold Z or X while being hit
## to charge a green bar inside the MP bar (never more than the MP you have);
## the next hit past 100 MP spends the charge and forces a knockdown escape
## with invulnerability.

const UNIT: int = SimFighter.MP_UNIT


func _world() -> SimWorld:
	return SimSetup.create(&"training", 1)


func _step(world: SimWorld, held: int = 0) -> void:
	world.step([InputFrame.from_held(0, 0, held)] as Array[InputFrame])


func _z1(world: SimWorld) -> MoveData:
	var moves: MoveSet = world.characters[0].moveset
	return moves.moves[moves.index_of(&"ranger_z1")]


func test_holding_z_in_hitstun_charges_up_to_current_mp() -> void:
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	ranger.mp = 120 * UNIT
	ranger.hitstun = 60
	_step(world, InputFrame.Z)
	assert_gt(ranger.mana_break, 0, "charging")
	for _i: int in 50:
		_step(world, InputFrame.X)
	assert_eq(ranger.mana_break, ranger.mp, "capped at the MP the ranger has")


func test_releasing_or_acting_freely_drops_the_charge() -> void:
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	ranger.mp = 300 * UNIT
	ranger.hitstun = 60
	for _i: int in 5:
		_step(world, InputFrame.Z)
	assert_gt(ranger.mana_break, 0)
	_step(world)
	assert_eq(ranger.mana_break, 0, "let go: the bar empties")
	ranger.hitstun = 0
	_step(world, InputFrame.Z)
	assert_eq(ranger.mana_break, 0, "no charge outside hitstun")


func test_monsters_cannot_mana_break() -> void:
	var world: SimWorld = _world()
	var dummy: SimFighter = world.fighters[1]
	assert_eq(world.characters[dummy.character].mana_break_rate, 0)


func test_a_hit_past_100_mp_spends_the_charge_and_knocks_down_with_invulnerability() -> void:
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	ranger.mp = 300 * UNIT
	ranger.mana_break = 150 * UNIT
	SimCombat._take_hit(world, SimFighter.LEFT, ranger, _z1(world), 100)
	assert_true(ranger.is_down(), "forced knockdown")
	assert_eq(ranger.mana_break, 0)
	assert_lte(ranger.mp, 150 * UNIT + world.characters[0].mp_when_hit * UNIT, "lost MP equal to the charge")
	assert_gte(ranger.invuln_ticks, world.characters[0].mana_break_invuln_ticks)
	var seen: bool = false
	for event: SimEvent in world.events:
		seen = seen or (event.type == &"mana_break" and event.actor == ranger.id)
	assert_true(seen, "a mana_break event for the view")


func test_a_charge_under_100_mp_does_nothing() -> void:
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	ranger.mp = 300 * UNIT
	ranger.mana_break = 99 * UNIT
	SimCombat._take_hit(world, SimFighter.LEFT, ranger, _z1(world), 100)
	assert_false(ranger.is_down(), "a Z hit is just a flinch")
	assert_eq(ranger.mana_break, 99 * UNIT, "the charge keeps building")


func test_the_charge_survives_a_snapshot() -> void:
	var world: SimWorld = _world()
	world.fighters[0].mp = 200 * UNIT
	world.fighters[0].mana_break = 130 * UNIT
	var copy: SimWorld = _world()
	assert_eq(copy.restore(world.snapshot()), OK)
	assert_eq(copy.fighters[0].mana_break, 130 * UNIT)


func test_bad_mana_break_settings_are_refused() -> void:
	var ranger: CharacterData = (load("res://data/characters/ranger.tres") as CharacterData).duplicate() as CharacterData
	assert_eq(ranger.validate(), [] as Array[String])
	for field: StringName in [&"mana_break_min", &"mana_break_rate", &"mana_break_invuln_ticks"]:
		var copy: CharacterData = ranger.duplicate() as CharacterData
		copy.set(field, 0 if field == &"mana_break_min" else -1)
		assert_string_contains("; ".join(copy.validate()), "mana_break", "%s is checked" % field)
	var cannot: CharacterData = ranger.duplicate() as CharacterData
	cannot.mana_break_rate = 0
	assert_eq(cannot.validate(), [] as Array[String], "rate 0 = cannot Mana Break, still valid")


func test_a_hot_reload_that_lowers_mp_clamps_the_charge() -> void:
	var world: SimWorld = SimSetup.create(&"training", 1)
	var ranger: SimFighter = world.fighters[0]
	ranger.mp = 200 * SimFighter.MP_UNIT
	ranger.mana_break = 130 * SimFighter.MP_UNIT
	var smaller: CharacterData = world.characters[0].duplicate() as CharacterData
	smaller.max_mp = 100
	assert_eq(world.replace_character(0, smaller), [] as Array[String])
	assert_eq(ranger.mana_break, ranger.mp, "clamped to the new MP")
	var copy: SimWorld = SimSetup.create(&"training", 1)
	copy.replace_character(0, smaller)
	assert_eq(copy.restore(world.snapshot()), OK, "a snapshot right after the reload restores")
