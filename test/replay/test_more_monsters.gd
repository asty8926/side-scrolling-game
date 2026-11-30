extends GutTest
## Two more monsters (all values [ours]): the Thief Phoru (fast, frail, quick
## jab) and the Slinger Phoru (keeps its distance and throws stones that fly
## through other monsters).

const THIEF: String = "res://data/characters/thief_phoru.tres"
const SLINGER: String = "res://data/characters/slinger_phoru.tres"


func _room_with(path: String, offset: int) -> SimWorld:
	var world: SimWorld = SimSetup.create(&"test_room", 1)
	SimSetup.add_monster_at(world, path, world.room.spawn_x + offset)
	return world


func _run(world: SimWorld, ticks: int, events: Array[SimEvent] = []) -> void:
	for _i: int in ticks:
		world.step([InputFrame.from_held(0, 0, 0)] as Array[InputFrame])
		events.append_array(world.events)


func test_both_monsters_have_valid_data() -> void:
	for path: String in [THIEF, SLINGER]:
		var data: CharacterData = load(path) as CharacterData
		assert_not_null(data, path)
		assert_eq(data.validate(), [] as Array[String], path)
		assert_eq(data.ai, CharacterData.AiKind.WALKER)


func test_the_thief_closes_in_faster_than_a_phoru() -> void:
	var thief_world: SimWorld = _room_with(THIEF, 6000)
	var phoru_world: SimWorld = _room_with(SimSetup.PHORU, 6000)
	_run(thief_world, 60)
	_run(phoru_world, 60)
	var thief_moved: int = thief_world.room.spawn_x + 6000 - thief_world.fighters[1].x
	var phoru_moved: int = phoru_world.room.spawn_x + 6000 - phoru_world.fighters[1].x
	assert_gt(thief_moved, phoru_moved)


func test_the_slinger_keeps_its_distance_and_hits_with_a_stone() -> void:
	var world: SimWorld = _room_with(SLINGER, 7000)
	var events: Array[SimEvent] = []
	var ranger: SimFighter = world.fighters[0]
	var hp: int = ranger.hp
	_run(world, 240, events)
	var slinger: SimFighter = world.fighters[1]
	assert_gte(absi(slinger.x - ranger.x), 3500, "stays back")
	var thrown: int = 0
	var hits: int = 0
	for event: SimEvent in events:
		if event.type == &"projectile" and event.actor == slinger.id:
			thrown += 1
		elif event.type == &"hit" and event.actor == slinger.id and event.target == ranger.id:
			hits += 1
	assert_gt(thrown, 0, "throws")
	assert_gt(hits, 0, "the stone lands")
	assert_lt(ranger.hp, hp)


func test_a_stone_flies_through_another_monster() -> void:
	var world: SimWorld = _room_with(SLINGER, 4500)
	var phoru: SimFighter = SimSetup.add_monster_at(world, SimSetup.PHORU, world.room.spawn_x + 2500)
	var phoru_hp: int = phoru.hp
	var events: Array[SimEvent] = []
	_run(world, 120, events)
	var slinger_id: int = world.fighters[1].id
	var hit_ranger: bool = false
	for event: SimEvent in events:
		if event.type == &"hit" and event.actor == slinger_id:
			assert_eq(event.target, world.fighters[0].id, "only the player is hit")
			hit_ranger = true
	assert_true(hit_ranger)
	assert_eq(phoru.hp, phoru_hp, "the Phoru in the way is untouched")


## Two worlds with the same monster and the same per-tick inputs must agree on
## every tick (repeated-run state-hash check).
func _assert_deterministic(path: String, offset: int) -> void:
	var a: SimWorld = _room_with(path, offset)
	var b: SimWorld = _room_with(path, offset)
	var previous: int = 0
	var mismatch: int = -1
	for i: int in 600:
		var held: int = InputFrame.Z if i % 37 == 0 else (InputFrame.X if i % 53 == 0 else 0)
		var frame: Array[InputFrame] = [InputFrame.from_held(0, previous, held)] as Array[InputFrame]
		a.step(frame)
		b.step([InputFrame.from_held(0, previous, held)] as Array[InputFrame])
		previous = held
		if mismatch < 0 and a.state_hash() != b.state_hash():
			mismatch = i
	assert_eq(mismatch, -1, "%s: hashes agree on every tick" % path)
	assert_lt(a.fighters[0].hp, a.characters[0].max_hp, "%s reached and hit the ranger" % path)


func test_the_thief_is_deterministic() -> void:
	_assert_deterministic(THIEF, 4000)


func test_the_slinger_is_deterministic() -> void:
	_assert_deterministic(SLINGER, 6000)
