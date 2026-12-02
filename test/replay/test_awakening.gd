extends ReplayTest
## Awakening (docs/systems/06, ElWiki Awakening_Mode): 100 hits dealt or 50
## taken make a bead (max 3); Ctrl spends every bead for 30 s each with +20%
## attack and a short world freeze; Rena's NF refills, and stays full at 3.

const UNIT: int = SimFighter.MP_UNIT


func _world() -> SimWorld:
	return SimSetup.create(&"training", 1)


func _step(world: SimWorld, held: int = 0, previous: int = 0) -> void:
	world.step([InputFrame.from_held(0, previous, held)] as Array[InputFrame])


func _awaken(world: SimWorld) -> void:
	_step(world, InputFrame.AWAKEN)
	_step(world, 0, InputFrame.AWAKEN)


func _count(world: SimWorld, type: StringName) -> int:
	var n: int = 0
	for event: SimEvent in world.events:
		n += 1 if event.type == type else 0
	return n


func test_the_ranger_data_matches_elwiki() -> void:
	var data: CharacterData = load(SimSetup.RANGER) as CharacterData
	assert_eq(data.awk_max_beads, 3)
	assert_eq(data.awk_charge_per_bead / data.awk_charge_dealt, 100, "100 hits dealt")
	assert_eq(data.awk_charge_per_bead / data.awk_charge_taken, 50, "50 hits taken")
	assert_eq(data.awk_ticks_per_bead, 30 * 60)
	assert_eq(data.awk_damage_pct, 20)
	assert_eq((load(SimSetup.DUMMY) as CharacterData).awk_max_beads, 0, "the dummy cannot awaken")


func test_hits_dealt_and_taken_fill_beads_up_to_three() -> void:
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	for _i: int in 100:
		SimCombat._awakening_charge(world, ranger, 0)
	assert_eq(ranger.awk_beads, 1, "100 dealt")
	for _i: int in 50:
		SimCombat._awakening_charge(world, ranger, 1)
	assert_eq(ranger.awk_beads, 2, "50 taken")
	for _i: int in 400:
		SimCombat._awakening_charge(world, ranger, 1)
	assert_eq(ranger.awk_beads, 3)
	assert_eq(ranger.awk_charge, 0, "a full set stops charging")


func test_landing_a_kick_charges_the_gauge() -> void:
	var presses: Dictionary[int, int] = {0: InputFrame.Z}
	var result: ReplayRunner.Result = ReplayRunner.run(tapped(&"training", 20, presses))
	assert_eq(result.world.fighters[0].awk_charge, 1)


func test_ctrl_spends_every_bead_for_thirty_seconds_each() -> void:
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	ranger.awk_beads = 2
	_step(world, InputFrame.AWAKEN)
	assert_eq(_count(world, &"awaken"), 1)
	assert_true(ranger.is_awakened())
	assert_eq(ranger.awk_stacks, 2)
	assert_eq(ranger.awk_beads, 0)
	assert_eq(ranger.awk_ticks, 2 * 1800)
	assert_gt(ranger.hitstop, 0, "the world freezes")


func test_no_bead_no_awakening() -> void:
	var world: SimWorld = _world()
	_awaken(world)
	assert_false(world.fighters[0].is_awakened())


func test_cannot_awaken_while_being_hit() -> void:
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	ranger.awk_beads = 1
	ranger.hitstun = 20
	_step(world, InputFrame.AWAKEN)
	assert_false(ranger.is_awakened())
	assert_eq(ranger.awk_beads, 1)


func test_awakening_adds_twenty_percent_damage() -> void:
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	var moves: MoveSet = world.characters[0].moveset
	var z1: MoveData = moves.moves[moves.index_of(&"ranger_z1")]
	assert_eq(SimCombat._awakened_damage(world, ranger, 1000, z1), 1000)
	ranger.awk_ticks = 100
	ranger.awk_stacks = 1
	assert_eq(SimCombat._awakened_damage(world, ranger, 1000, z1), 1200)


func test_reawakening_adds_time_and_stacks() -> void:
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	ranger.awk_beads = 1
	_awaken(world)
	for _i: int in 40:
		_step(world)
	var left: int = ranger.awk_ticks
	ranger.awk_beads = 1
	_step(world, InputFrame.AWAKEN)
	assert_eq(ranger.awk_stacks, 2)
	assert_eq(ranger.awk_ticks, left - 1 + 1800)


func test_it_ends_after_its_time() -> void:
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	ranger.awk_beads = 1
	_awaken(world)
	var ended: int = 0
	for _i: int in 1900:
		_step(world)
		ended += _count(world, &"awaken_end")
	assert_false(ranger.is_awakened())
	assert_eq(ranger.awk_stacks, 0)
	assert_eq(ended, 1)


func test_awakening_refills_nf_and_turns_extra_nf_into_mp() -> void:
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	ranger.nf = 2
	ranger.mp = 0
	ranger.awk_beads = 1
	_step(world, InputFrame.AWAKEN)
	assert_eq(ranger.nf, 5)
	assert_gte(ranger.mp, 2 * 15 * UNIT, "2 NF over the max = 30 MP")


func test_three_bead_awakening_keeps_nf_full() -> void:
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	var moves: MoveSet = world.characters[0].moveset
	var z4: MoveData = moves.moves[moves.index_of(&"ranger_z4")]
	ranger.nf = 5
	ranger.awk_ticks = 100
	ranger.awk_stacks = 3
	assert_gt(SimCombat._nature_force(world, ranger, world.fighters[1], z4, 10), 0, "the explosion still fires")
	assert_eq(ranger.nf, 5, "unlimited NF")
	ranger.awk_stacks = 2
	SimCombat._nature_force(world, ranger, world.fighters[1], z4, 20)
	assert_eq(ranger.nf, 4, "2 stacks spend as usual")


func test_awakening_survives_a_snapshot() -> void:
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	ranger.awk_charge = 42
	ranger.awk_beads = 1
	ranger.awk_ticks = 500
	ranger.awk_stacks = 2
	var copy: SimWorld = _world()
	assert_eq(copy.restore(world.snapshot()), OK)
	var other: SimFighter = copy.fighters[0]
	assert_eq([other.awk_charge, other.awk_beads, other.awk_ticks, other.awk_stacks], [42, 1, 500, 2])


func test_the_hud_text() -> void:
	var data: CharacterData = load(SimSetup.RANGER) as CharacterData
	var f: SimFighter = SimFighter.new()
	f.awk_beads = 1
	f.awk_charge = 40
	assert_eq(TrainingHud.awk_text(f, data), "◆◇◇  40%")
	f.awk_beads = 3
	assert_eq(TrainingHud.awk_text(f, data), "◆◆◆  Ctrl!")
	f.awk_ticks = 1630
	f.awk_stacks = 3
	assert_eq(TrainingHud.awk_text(f, data), "AWAKENED x3  28 s")
	assert_eq(TrainingHud.awk_text(f, load(SimSetup.DUMMY) as CharacterData), "")


func test_awakening_events_have_sounds() -> void:
	var world: SimWorld = _world()
	assert_eq(SoundFx.sound_for(world, SimEvent.new(0, &"awaken", 1)), &"skill")
	assert_eq(SoundFx.sound_for(world, SimEvent.new(0, &"awaken_bead", 1)), &"gate")


func test_ctrl_during_hit_stop_awakens_once_it_ends() -> void:
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	ranger.awk_beads = 1
	world.fighters[1].hitstop = 2  # a global pause
	_step(world, InputFrame.AWAKEN)
	assert_false(ranger.is_awakened(), "nothing runs on the frozen tick")
	_step(world, 0, InputFrame.AWAKEN)
	_step(world)
	assert_true(ranger.is_awakened(), "the buffered Ctrl awakens after the pause")
	assert_eq(ranger.awk_beads, 0)
	var stacks: int = ranger.awk_stacks
	ranger.awk_beads = 1
	_step(world)
	assert_eq(ranger.awk_stacks, stacks, "one press awakens once")


func test_a_big_hit_can_make_several_beads() -> void:
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	var data: CharacterData = world.characters[0].duplicate() as CharacterData
	data.awk_charge_per_bead = 10
	data.awk_charge_dealt = 25
	world.characters[0] = data
	SimCombat._awakening_charge(world, ranger, 0)
	assert_eq(ranger.awk_beads, 2)
	assert_eq(ranger.awk_charge, 5)


func test_awakening_settings_are_validated() -> void:
	var data: CharacterData = (load(SimSetup.RANGER) as CharacterData).duplicate() as CharacterData
	data.awk_ticks_per_bead = 0
	assert_string_contains("; ".join(data.validate()), "awk_ticks_per_bead")


func test_the_bead_cap_must_fit_a_snapshot() -> void:
	var data: CharacterData = (load(SimSetup.RANGER) as CharacterData).duplicate() as CharacterData
	data.awk_max_beads = SimFighter.MAX_BEADS + 1
	assert_string_contains("; ".join(data.validate()), "awk_max_beads")


func test_ctrl_in_the_last_hitstun_tick_waits_until_it_is_legal() -> void:
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	ranger.awk_beads = 1
	ranger.hitstun = 1
	_step(world, InputFrame.AWAKEN)
	assert_false(ranger.is_awakened(), "not while hit")
	_step(world, 0, InputFrame.AWAKEN)
	_step(world)
	assert_true(ranger.is_awakened(), "the press was kept, not spent on the refusal")


func test_an_attack_pressed_early_in_the_awakening_freeze_still_starts() -> void:
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	ranger.awk_beads = 1
	_awaken(world)
	assert_true(ranger.is_awakened())
	assert_gt(ranger.hitstop, 10, "a long freeze")
	_step(world, InputFrame.Z)  # early in the freeze
	var previous: int = InputFrame.Z
	for _i: int in 30:
		_step(world, 0, previous)
		previous = 0
		if ranger.move != SimFighter.NO_MOVE:
			break
	assert_ne(ranger.move, SimFighter.NO_MOVE, "the Z kept its place in the buffer")


func test_an_early_attack_survives_walking_input_during_the_freeze() -> void:
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	ranger.awk_beads = 1
	_awaken(world)
	_step(world, InputFrame.Z)  # early in the freeze
	_step(world, InputFrame.RIGHT, InputFrame.Z)  # then hold → for the rest
	for _i: int in 30:
		_step(world, InputFrame.RIGHT, InputFrame.RIGHT)
		if ranger.move != SimFighter.NO_MOVE:
			break
	assert_ne(ranger.move, SimFighter.NO_MOVE, "holding → does not drop the buffered Z")


func test_negative_awakening_rates_are_refused() -> void:
	for field: String in ["awk_charge_dealt", "awk_charge_taken", "awk_damage_pct", "awk_freeze_ticks", "nf_awaken_excess_mp"]:
		var data: CharacterData = (load(SimSetup.RANGER) as CharacterData).duplicate() as CharacterData
		data.set(field, -1)
		assert_string_contains("; ".join(data.validate()), field)


func test_an_early_attack_survives_an_up_down_change_during_the_freeze_and_starts_once() -> void:
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	ranger.awk_beads = 1
	_awaken(world)
	_step(world, InputFrame.Z)  # early in the freeze
	_step(world, InputFrame.DOWN, InputFrame.Z)  # then hold ↓ for the rest
	var starts: int = 0
	var was_idle: bool = true
	for _i: int in 40:
		_step(world, InputFrame.DOWN, InputFrame.DOWN)
		if ranger.move != SimFighter.NO_MOVE and was_idle:
			starts += 1
		was_idle = ranger.move == SimFighter.NO_MOVE
	assert_eq(starts, 1, "the buffered Z starts one attack after the freeze")


func test_a_press_in_a_frozen_frame_keeps_its_up_context() -> void:
	var up_z: InputHistory = InputHistory.new()
	up_z.push(InputFrame.from_held(0, 0, InputFrame.UP | InputFrame.Z))
	up_z.mark_frozen()
	up_z.push(InputFrame.from_held(0, InputFrame.UP | InputFrame.Z, 0))  # ↑ let go while frozen
	up_z.mark_frozen()
	up_z.push(InputFrame.new(0))
	assert_true(up_z.buffered_press_holding(InputFrame.Z, InputFrame.UP, 1), "↑ + Z stays ↑ + Z")
	var plain_z: InputHistory = InputHistory.new()
	plain_z.push(InputFrame.from_held(0, 0, InputFrame.Z))
	plain_z.mark_frozen()
	plain_z.push(InputFrame.from_held(0, InputFrame.Z, InputFrame.UP))  # ↑ pressed while frozen
	plain_z.mark_frozen()
	plain_z.push(InputFrame.new(0))
	assert_false(plain_z.buffered_press_holding(InputFrame.Z, InputFrame.UP, 1), "Z does not become ↑ + Z")
	assert_true(plain_z.buffered_press(InputFrame.Z, 1), "but it is still fresh (one live tick old)")
	assert_false(plain_z.buffered_press(InputFrame.Z, 8), "and consumed once")


func test_frozen_frames_do_not_age_a_press() -> void:
	var history: InputHistory = InputHistory.new()
	history.push(InputFrame.from_held(0, 0, InputFrame.Z))
	for _i: int in 20:
		history.mark_frozen()
		history.push(InputFrame.new(0))
	history.push(InputFrame.new(0))
	# 21 frozen frames (the press's own included), then two live ones: the
	# press is two live ticks old.
	assert_false(history.buffered_press(InputFrame.Z, 1), "frozen frames are skipped, live ones count")
	assert_true(history.buffered_press(InputFrame.Z, 2))


func test_an_early_attack_survives_a_new_press_in_another_context_during_the_freeze() -> void:
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	ranger.awk_beads = 1
	_awaken(world)
	_step(world, InputFrame.Z)  # Z early in the freeze
	_step(world, InputFrame.DOWN | InputFrame.X, InputFrame.Z)  # then ↓ + X
	for _i: int in 40:
		_step(world, InputFrame.DOWN, InputFrame.DOWN | InputFrame.X)
		if ranger.move != SimFighter.NO_MOVE:
			break
	var move: MoveData = SimCombat.current_move(world, ranger)
	assert_not_null(move, "an attack starts after the freeze")
	assert_eq(move.id if move != null else &"", &"ranger_z1", "the Z made before ↓ + X is not dropped")


func test_a_press_on_the_first_tick_of_the_longest_freeze_still_starts() -> void:
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	ranger.awk_beads = 1
	_awaken(world)
	ranger.hitstop = InputHistory.MAX_FREEZE_TICKS  # the longest freeze data may ask for
	_step(world, InputFrame.Z)
	var previous: int = InputFrame.Z
	for _i: int in InputHistory.MAX_FREEZE_TICKS + 10:
		_step(world, 0, previous)
		previous = 0
		if ranger.move != SimFighter.NO_MOVE:
			break
	assert_ne(ranger.move, SimFighter.NO_MOVE, "the press outlives the longest freeze")


func test_freezes_and_buffers_must_fit_the_input_history() -> void:
	var data: CharacterData = (load(SimSetup.RANGER) as CharacterData).duplicate() as CharacterData
	data.awk_freeze_ticks = InputHistory.MAX_FREEZE_TICKS + 1
	assert_string_contains("; ".join(data.validate()), "awk_freeze_ticks")
	var settings: InputSettings = InputSettings.new()
	settings.buffer_ticks = InputHistory.CAPACITY - InputHistory.MAX_FREEZE_TICKS
	assert_string_contains("; ".join(settings.validate()), "buffer_ticks")
	settings.buffer_ticks = InputHistory.CAPACITY - InputHistory.MAX_FREEZE_TICKS - 1
	assert_eq(settings.validate().size(), 0)


func test_a_frozen_press_survives_back_to_back_freezes() -> void:
	# Like a second player awakening during the first freeze: the world stays
	# frozen far longer than the history holds frames.
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	ranger.awk_beads = 1
	_awaken(world)
	_step(world, InputFrame.Z)  # Z on an early frozen tick
	var previous: int = InputFrame.Z
	for _i: int in InputHistory.CAPACITY * 2:
		ranger.hitstop = InputHistory.MAX_FREEZE_TICKS  # another freeze keeps it frozen
		_step(world, 0, previous)
		previous = 0
	ranger.hitstop = 0
	for _i: int in 10:
		_step(world)
		if ranger.move != SimFighter.NO_MOVE:
			break
	assert_ne(ranger.move, SimFighter.NO_MOVE, "the Z is still buffered after both freezes")


func test_press_free_frozen_frames_fold_into_one() -> void:
	var history: InputHistory = InputHistory.new()
	history.push(InputFrame.from_held(0, 0, InputFrame.Z))
	history.mark_frozen()
	for _i: int in 200:
		history.push(InputFrame.from_held(0, InputFrame.RIGHT, InputFrame.RIGHT))
		history.mark_frozen()
	assert_eq(history.size(), 2, "the press frame and one folded frozen frame")
	assert_eq(history.held_now(), InputFrame.RIGHT, "the folded frame keeps the newest held buttons")
	history.push(InputFrame.new(0))
	assert_true(history.buffered_press(InputFrame.Z, 1), "the press is one live tick old")


func test_double_tap_counts_folded_frozen_ticks() -> void:
	var history: InputHistory = InputHistory.new()
	history.push(InputFrame.from_held(0, 0, InputFrame.RIGHT))
	history.push(InputFrame.new(0))
	for _i: int in 18:
		history.push(InputFrame.new(0))
		history.mark_frozen()
	history.push(InputFrame.from_held(0, 0, InputFrame.RIGHT))
	assert_false(history.double_tap(InputFrame.RIGHT, 12), "the taps are 20 ticks apart, the freeze included")
	var quick: InputHistory = InputHistory.new()
	quick.push(InputFrame.from_held(0, 0, InputFrame.RIGHT))
	for _i: int in 3:
		quick.push(InputFrame.new(0))
		quick.mark_frozen()
	quick.push(InputFrame.from_held(0, 0, InputFrame.RIGHT))
	assert_true(quick.double_tap(InputFrame.RIGHT, 12), "4 ticks apart is still a double tap")


func test_a_hot_reload_clamps_stored_beads() -> void:
	var world: SimWorld = _world()
	world.fighters[0].awk_beads = 3
	var index: int = world.fighters[0].character
	var data: CharacterData = world.characters[index].duplicate() as CharacterData
	data.awk_max_beads = 1
	assert_eq(world.replace_character(index, data).size(), 0)
	assert_eq(world.fighters[0].awk_beads, 1)


func test_a_frozen_press_survives_two_freezes_of_direction_mashing() -> void:
	# Co-op style: Z early in one freeze, ↑ / ↓ alternated on every frozen
	# tick, and a second freeze right after the first (another player).
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	ranger.awk_beads = 1
	_awaken(world)
	_step(world, InputFrame.Z)
	var previous: int = InputFrame.Z
	for i: int in InputHistory.CAPACITY * 2:
		if i == InputHistory.MAX_FREEZE_TICKS:
			ranger.hitstop = InputHistory.MAX_FREEZE_TICKS  # the second freeze
		var held: int = InputFrame.UP if i % 2 == 0 else InputFrame.DOWN
		_step(world, held, previous)
		previous = held
		if ranger.hitstop == 0:
			ranger.hitstop = 1 if i < InputHistory.CAPACITY * 2 - 1 else 0
	for _i: int in 10:
		_step(world, 0, previous)
		previous = 0
		if ranger.move != SimFighter.NO_MOVE:
			break
	assert_ne(ranger.move, SimFighter.NO_MOVE, "the Z outlives the mashing and both freezes")


func test_the_awakening_freeze_is_the_same_for_one_two_or_three_beads() -> void:
	var data: CharacterData = load(SimSetup.RANGER) as CharacterData
	var freeze: int = data.awk_freeze_ticks
	for beads: int in [1, 2, 3] as Array[int]:
		var world: SimWorld = _world()
		var ranger: SimFighter = world.fighters[0]
		ranger.awk_beads = beads
		_step(world, InputFrame.AWAKEN)
		assert_eq(ranger.hitstop, freeze, "%d beads: the world freeze does not change" % beads)
		assert_eq(ranger.invuln_ticks, freeze, "%d beads: the invuln dodge does not change" % beads)
		assert_eq(ranger.awk_stacks, beads, "stacks still scale with beads")
		assert_eq(ranger.awk_ticks, beads * data.awk_ticks_per_bead, "duration still scales with beads")


func test_a_well_timed_awakening_dodges_an_incoming_hit_with_any_bead_count() -> void:
	for beads: int in [1, 2, 3] as Array[int]:
		var world: SimWorld = SimSetup.create(&"test_room", 1)
		var ranger: SimFighter = world.fighters[0]
		ranger.awk_beads = beads
		var start_hp: int = ranger.hp
		var phoru: SimFighter = SimSetup.add_monster_at(world, SimSetup.PHORU, ranger.x + 700)
		var reached: bool = false
		for _i: int in 200:
			var move: MoveData = SimCombat.current_move(world, phoru)
			if move != null and move.id == &"phoru_scratch" and phoru.move_tick >= 29:
				reached = true
				break
			_step(world)
		assert_true(reached, "%d beads: the Phoru reached the last startup tick" % beads)
		_step(world, InputFrame.AWAKEN)
		assert_true(ranger.is_awakened())
		assert_gt(ranger.invuln_ticks, 0)
		for _i: int in 40:
			_step(world)
		assert_eq(ranger.hp, start_hp, "%d beads: a well-timed Awakening dodged the scratch" % beads)

