extends GutTest
## End-of-dungeon stats and rank (docs/systems/09-dungeons.md "Rank").

const SCRATCH_SAVE: String = "user://test_save_results_rank.cfg"


func before_all() -> void:
	SaveGame.default_path = SCRATCH_SAVE


func after_all() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveGame.default_path))
	SaveGame.default_path = SaveGame.PATH


func after_each() -> void:
	ProgressTracker.reset_run()
	ProgressTracker.reset_pending()
	SaveGame.invalidate()
	DungeonRun.active = null


func _rules() -> RankRules:
	return load(ResultsScreen.RULES_PATH) as RankRules


func _run(combo: int, technique: int, taken: int, seconds: int) -> DungeonRun:
	var run: DungeonRun = DungeonRun.new()
	run.max_combo = combo
	run.technique = technique
	run.hits_taken = taken
	run.ticks = seconds * 60
	return run


func test_the_rank_data_is_valid() -> void:
	assert_eq(_rules().validate(), [] as Array[String])
	var bad: RankRules = _rules().duplicate() as RankRules
	bad.hits_taken = PackedInt32Array([5, 3, 6, 10, 15])
	assert_false(bad.validate().is_empty(), "bars must get easier")


func test_each_category_gets_its_letter() -> void:
	var rules: RankRules = _rules()
	assert_eq(rules.grade(_run(30, 300, 0, 100)), [0, 0, 0, 0] as Array[int], "all SS")
	assert_eq(rules.grade(_run(12, 90, 7, 300)), [2, 3, 3, 3] as Array[int])
	assert_eq(rules.grade(_run(0, 0, 99, 9999)), [5, 5, 5, 5] as Array[int], "all D")


func test_the_overall_letter_averages_and_is_capped_by_the_worst() -> void:
	var rules: RankRules = _rules()
	assert_eq(rules.overall([0, 0, 0, 0] as Array[int]), 0, "SS")
	assert_eq(rules.overall([1, 2, 2, 2] as Array[int]), 2, "average 1.75 rounds to A")
	assert_eq(rules.overall([0, 0, 0, 5] as Array[int]), 3, "one D caps it at B")


func test_the_run_counts_hits_combo_technique_and_hits_taken() -> void:
	var world: SimWorld = SimSetup.create(&"arena", 1)
	var run: DungeonRun = DungeonRun.new()
	var previous: int = 0
	for i: int in 180:
		var now: int = InputFrame.Z if i % 8 == 0 else 0
		world.step([InputFrame.from_held(0, previous, now)] as Array[InputFrame])
		previous = now
		run.record(world)
	assert_eq(run.ticks, 180)
	assert_eq(run.seconds(), 3)
	assert_gt(run.hits, 0, "the ZZZZ string hits the dummy")
	assert_gt(run.max_combo, 1)
	assert_gt(run.technique, 0)


func test_repeating_one_move_earns_less_technique_than_variety() -> void:
	var world: SimWorld = SimSetup.create(&"empty", 1)
	var ranger: SimFighter = SimFighter.new()
	ranger.id = 1
	world.fighters.append(ranger)
	var same: DungeonRun = DungeonRun.new()
	var varied: DungeonRun = DungeonRun.new()
	for i: int in 4:
		world.events.clear()
		world.events.append(SimEvent.new(i, &"move_start", 1, 0, &"ranger_zzzz_1"))
		same.record(world)
		world.events.clear()
		world.events.append(SimEvent.new(i, &"move_start", 1, 0, StringName("move_%d" % i)))
		varied.record(world)
	assert_eq(same.technique, 10 + 6 + 3 + 1)
	assert_eq(varied.technique, 40)


func test_hits_on_the_player_count_as_taken() -> void:
	var world: SimWorld = SimSetup.create(&"empty", 1)
	var ranger: SimFighter = SimFighter.new()
	ranger.id = 1
	world.fighters.append(ranger)
	var run: DungeonRun = DungeonRun.new()
	var hit: SimEvent = SimEvent.new(0, &"hit", 7, 1, &"phoru_scratch")
	hit.damage = 250
	world.events.append(hit)
	run.record(world)
	assert_eq(run.hits_taken, 1)
	assert_eq(run.damage_taken, 250)


func test_the_results_screen_shows_letters_and_continues_on_z() -> void:
	var screen: ResultsScreen = ResultsScreen.new()
	add_child_autofree(screen)
	var continued: Array[bool] = [false]
	screen.continued.connect(func() -> void: continued[0] = true)
	screen.show_run(_run(20, 220, 3, 200))
	assert_true(screen.visible)
	assert_eq(screen.overall_letter(), "S")
	assert_eq((screen.find_child("Rank", true, false) as Label).text, "RANK  S")
	var x: InputEventKey = InputEventKey.new()
	x.physical_keycode = KEY_X
	x.pressed = true
	screen._unhandled_input(x)
	assert_false(continued[0], "X does not continue")
	var z: InputEventKey = InputEventKey.new()
	z.physical_keycode = KEY_Z
	z.pressed = true
	screen._unhandled_input(z)
	assert_true(continued[0])
	assert_false(screen.visible)


func test_a_run_lasts_across_stages_and_restarts_on_a_fresh_entry() -> void:
	var driver: SimDriver = SimDriver.new()
	driver.setup = &"dungeon"
	driver.paused = true
	driver.reload_on_change = false
	add_child_autofree(driver)
	var banner: StageBanner = StageBanner.new()
	banner.driver = driver
	add_child_autofree(banner)
	await get_tree().process_frame
	var run: DungeonRun = DungeonRun.active
	assert_not_null(run, "entering stage 1 starts a run")
	for _i: int in 30:
		driver.step_once()
	assert_eq(run.ticks, 30)
	driver.advance_stage(&"dungeon_2")
	driver.step_once()
	assert_eq(DungeonRun.active, run, "the same run on stage 2")
	assert_eq(run.ticks, 31)
	driver.change_setup(&"arena")
	driver.step_once()
	assert_null(DungeonRun.active, "leaving the dungeon ends it")
	SimDriver.setup_override = &""


func test_clear_payouts_are_data_and_validated() -> void:
	var rules: RankRules = load("res://data/rank/dungeon_rank.tres") as RankRules
	assert_eq(rules.validate().size(), 0, "the shipped rules are valid")
	assert_eq(rules.clear_ed.size(), RankRules.LETTERS.size(), "one payout per letter, D included")
	assert_gt(rules.clear_payout(0), rules.clear_payout(5), "SS pays more than D")
	var bad: RankRules = RankRules.new()
	bad.clear_ed = PackedInt32Array([100, -1, 0, 0, 0, 0])
	assert_gt(bad.validate().size(), 0, "a negative payout is rejected")
	bad.clear_ed = PackedInt32Array([100])
	assert_gt(bad.validate().size(), 0, "a short payout table is rejected")
