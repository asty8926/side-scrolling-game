extends GutTest
## A remapped skill key starts the assigned Special Active, not the default.

const A: int = InputFrame.SKILL_1
const S: int = InputFrame.SKILL_2


func after_each() -> void:
	SimSetup.reset_skill_loadout()


func _step(world: SimWorld, previous: int, held: int) -> void:
	world.step([InputFrame.from_held(0, previous, held)] as Array[InputFrame])


func _move_id(world: SimWorld) -> StringName:
	var ranger: SimFighter = world.fighters[0]
	if ranger.move < 0:
		return &""
	return world.characters[ranger.character].moveset.moves[ranger.move].id


func test_an_empty_loadout_keeps_the_default_keys() -> void:
	var world: SimWorld = SimSetup.create(&"training", 1)
	world.fighters[0].mp = 300 * SimFighter.MP_UNIT
	_step(world, 0, A)
	assert_eq(_move_id(world), &"ranger_rail_stinger")


func test_skill_one_starts_the_assigned_skill() -> void:
	SimSetup.set_skill_loadout(
		[SkillBook.ASSAULT_KICK, SkillBook.RAIL_STINGER, &"", &""] as Array[StringName]
	)
	var world: SimWorld = SimSetup.create(&"training", 1)
	world.fighters[0].mp = 300 * SimFighter.MP_UNIT
	_step(world, 0, A)
	assert_eq(_move_id(world), &"ranger_assault_kick")
	# Cooldown sits on the key slot, not the move's default button.
	assert_gt(world.fighters[0].skill_cooldown(0), 0)
	assert_eq(world.fighters[0].skill_cooldown(1), 0)


func test_an_unassigned_skill_does_not_start() -> void:
	SimSetup.set_skill_loadout([SkillBook.ASSAULT_KICK, &"", &"", &""] as Array[StringName])
	var world: SimWorld = SimSetup.create(&"training", 1)
	world.fighters[0].mp = 300 * SimFighter.MP_UNIT
	_step(world, 0, S)
	assert_eq(_move_id(world), &"")
	_step(world, S, 0)
	_step(world, 0, A)
	assert_eq(_move_id(world), &"ranger_assault_kick")
