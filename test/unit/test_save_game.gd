extends GutTest
## Player progress in user://save.cfg (SaveGame): clears, best rank and best
## time; invalid files never crash.

const PATH: String = "user://test_save_game.cfg"


func after_each() -> void:
	ProgressTracker.reset_run()
	ProgressTracker.reset_pending()
	SaveGame.invalidate()
	SaveGame.default_path = SaveGame.PATH
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH + ".tmp"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH + ".new"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH + ".bak"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH + ".b"))
	for n: int in range(2, 10):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("%s.bak.%d" % [PATH, n]))


func test_a_missing_file_is_a_fresh_save() -> void:
	var save: SaveGame = SaveGame.load_from(PATH)
	assert_eq(save.clears, 0)
	assert_eq(save.best_rank, -1)
	assert_eq(save.best_text(), "-")


func test_clears_and_bests_round_trip() -> void:
	var save: SaveGame = SaveGame.new()
	assert_true(save.record_clear(2, 600 * 60), "the first clear is a best")
	assert_false(save.record_clear(3, 700 * 60), "worse rank and slower: no best")
	assert_true(save.record_clear(3, 500 * 60), "a faster time is a best")
	assert_eq(save.save_to(PATH), OK)
	var loaded: SaveGame = SaveGame.load_from(PATH)
	assert_eq(loaded.clears, 3)
	assert_eq(loaded.best_rank, 2)
	assert_eq(loaded.best_ticks, 500 * 60)
	assert_eq(loaded.best_text(), "%s  8:20" % RankRules.LETTERS[2])


func test_bad_values_keep_the_defaults() -> void:
	var config: ConfigFile = ConfigFile.new()
	config.set_value("save", "version", SaveGame.VERSION)
	config.set_value("dungeon", "clears", -4)
	config.set_value("dungeon", "best_rank", 99)
	config.set_value("dungeon", "best_ticks", "fast")
	config.save(PATH)
	var save: SaveGame = SaveGame.load_from(PATH)
	assert_eq(save.clears, 0)
	assert_eq(save.best_rank, -1)
	assert_eq(save.best_ticks, 0)


func test_an_unknown_version_starts_fresh() -> void:
	var config: ConfigFile = ConfigFile.new()
	config.set_value("save", "version", 99)
	config.set_value("dungeon", "clears", 7)
	config.save(PATH)
	assert_eq(SaveGame.load_from(PATH).clears, 0)


func test_the_results_screen_records_the_run_and_shows_the_best() -> void:
	var screen: ResultsScreen = ResultsScreen.new()
	screen.save_path = PATH
	add_child_autofree(screen)
	var run: DungeonRun = DungeonRun.new()
	run.ticks = 90 * 60
	screen.show_run(run)
	assert_true(screen.new_best, "the first clear")
	var best: Label = screen.find_child("Best", true, false) as Label
	assert_string_contains(best.text, "NEW BEST")
	assert_eq(SaveGame.load_from(PATH).clears, 1)
	var again: ResultsScreen = ResultsScreen.new()
	again.save_path = PATH
	add_child_autofree(again)
	run.ticks = 120 * 60
	again.show_run(run)
	assert_false(again.new_best, "same rank, slower")
	assert_eq(SaveGame.load_from(PATH).clears, 2)
	assert_string_contains((again.find_child("Best", true, false) as Label).text, "1:30")


func test_a_failed_write_keeps_the_previous_save() -> void:
	var save: SaveGame = SaveGame.new()
	save.record_clear(1, 300 * 60)
	assert_eq(save.save_to(PATH), OK)
	assert_false(FileAccess.file_exists(PATH + ".tmp"), "the temporary file is renamed away")
	# A directory where the staged file goes makes the next write fail.
	assert_eq(DirAccess.make_dir_absolute(ProjectSettings.globalize_path(PATH + ".new")), OK)
	save.record_clear(0, 200 * 60)
	assert_ne(save.save_to(PATH), OK, "the failure is reported")
	var kept: SaveGame = SaveGame.load_from(PATH)
	assert_eq(kept.clears, 1, "the previous save is intact")
	assert_eq(kept.best_rank, 1)


func test_a_replacement_that_lost_the_old_file_still_loads_the_new_save() -> void:
	# What a failed Windows rename can leave: no save.cfg, a verified .tmp.
	var save: SaveGame = SaveGame.new()
	save.record_clear(0, 200 * 60)
	assert_eq(save.save_to(PATH), OK)
	assert_eq(DirAccess.rename_absolute(PATH, PATH + ".tmp"), OK)
	var loaded: SaveGame = SaveGame.load_from(PATH)
	assert_eq(loaded.clears, 1, "progress comes from the temporary file")
	assert_eq(loaded.best_rank, 0)


func test_a_file_without_a_version_starts_fresh() -> void:
	var config: ConfigFile = ConfigFile.new()
	config.set_value("dungeon", "clears", 7)
	config.save(PATH)
	assert_eq(SaveGame.load_from(PATH).clears, 0)


func test_a_failed_write_after_a_recovery_keeps_the_recovered_save() -> void:
	var save: SaveGame = SaveGame.new()
	save.record_clear(0, 200 * 60)
	assert_eq(save.save_to(PATH), OK)
	assert_eq(DirAccess.rename_absolute(PATH, PATH + ".tmp"), OK)
	var loaded: SaveGame = SaveGame.load_from(PATH)
	# The next write fails after the recovered file is promoted back.
	loaded.record_clear(1, 300 * 60)
	loaded.clears = -1  # an impossible value: the read-back check fails
	assert_ne(loaded.save_to(PATH), OK)
	assert_true(FileAccess.file_exists(PATH), "the recovered save is the primary file again")
	assert_false(FileAccess.file_exists(PATH + ".tmp"), "the failed staging file is removed")
	assert_eq(SaveGame.load_from(PATH).clears, 1, "the recovered progress survives")


func test_ed_and_items_round_trip_and_clears_pay_ed() -> void:
	var save: SaveGame = SaveGame.new()
	var rules: RankRules = load("res://data/rank/dungeon_rank.tres") as RankRules
	var payout: int = rules.clear_payout(2)
	assert_gt(payout, 0, "an A clear pays ED")
	save.record_clear(2, 600 * 60, payout)
	assert_eq(save.ed, payout, "a clear pays ED by rank")
	var apple: ItemData = ItemData.new()
	apple.id = &"apple"
	apple.display_name = "Apple"
	apple.price = 50
	assert_true(save.buy(apple))
	assert_true(save.buy(apple))
	assert_eq(save.save_to(PATH), OK)
	var loaded: SaveGame = SaveGame.load_from(PATH)
	assert_eq(loaded.ed, payout - 100)
	assert_eq(loaded.items[&"apple"], 2)
	loaded.ed = 10
	assert_false(loaded.buy(apple), "not enough ED")
	assert_eq(loaded.items[&"apple"], 2)


func test_bad_wallet_values_are_dropped() -> void:
	var config: ConfigFile = ConfigFile.new()
	config.set_value("save", "version", SaveGame.VERSION)
	config.set_value("wallet", "ed", -5)
	config.set_value("items", "apple", 0)
	config.set_value("items", "bread", 3)
	config.save(PATH)
	var save: SaveGame = SaveGame.load_from(PATH)
	assert_eq(save.ed, 0)
	assert_false(save.items.has(&"apple"))
	assert_eq(save.items[&"bread"], 3)


func test_a_save_from_another_version_is_backed_up_before_it_is_replaced() -> void:
	var config: ConfigFile = ConfigFile.new()
	config.set_value("save", "version", 99)
	config.set_value("dungeon", "clears", 42)
	config.save(PATH)
	var original: PackedByteArray = FileAccess.get_file_as_bytes(PATH)
	var save: SaveGame = SaveGame.load_from(PATH)
	save.record_clear(1, 300 * 60)
	assert_eq(save.save_to(PATH), OK)
	assert_eq(FileAccess.get_file_as_bytes(PATH + ".bak"), original, "the backup is a byte-identical copy")
	var kept: ConfigFile = ConfigFile.new()
	assert_eq(kept.load(PATH + ".bak"), OK, "the other-version file is kept")
	var clears: int = kept.get_value("dungeon", "clears", 0)
	assert_eq(clears, 42)
	assert_eq(SaveGame.load_from(PATH).clears, 1)
	save.record_clear(1, 300 * 60)
	assert_eq(save.save_to(PATH), OK)
	assert_eq(kept.load(PATH + ".bak"), OK)
	clears = kept.get_value("dungeon", "clears", 0)
	assert_eq(clears, 42, "a current save does not overwrite the backup")


func test_a_save_with_bad_fields_is_backed_up_before_it_is_replaced() -> void:
	var config: ConfigFile = ConfigFile.new()
	config.set_value("save", "version", SaveGame.VERSION)
	config.set_value("dungeon", "clears", "lots")
	config.save(PATH)
	var save: SaveGame = SaveGame.load_from(PATH)
	assert_true(save.repaired, "the bad field was reset")
	assert_false(save.rejected, "the file was still readable")
	save.record_clear(1, 300 * 60)
	assert_eq(save.save_to(PATH), OK)
	var kept: ConfigFile = ConfigFile.new()
	assert_eq(kept.load(PATH + ".bak"), OK, "the original values stay available for repair")
	var clears: String = kept.get_value("dungeon", "clears", "")
	assert_eq(clears, "lots")
	assert_false(SaveGame.load_from(PATH).rejected)
	assert_false(SaveGame.load_from(PATH).repaired)


func test_the_results_screen_says_when_the_clear_and_ed_were_not_saved() -> void:
	assert_eq(DirAccess.make_dir_absolute(ProjectSettings.globalize_path(PATH + ".new")), OK)
	var screen: ResultsScreen = ResultsScreen.new()
	screen.save_path = PATH
	add_child_autofree(screen)
	screen.show_run(DungeonRun.new())
	assert_string_contains((screen.find_child("Best", true, false) as Label).text, "NOT SAVED")
	assert_string_contains((screen.find_child("Earned", true, false) as Label).text, "NOT SAVED")


func test_a_bad_wallet_value_marks_the_save_for_backup() -> void:
	var config: ConfigFile = ConfigFile.new()
	config.set_value("save", "version", SaveGame.VERSION)
	config.set_value("wallet", "ed", "rich")
	config.save(PATH)
	var loaded: SaveGame = SaveGame.load_from(PATH)
	assert_true(loaded.repaired)
	assert_false(loaded.rejected)
	assert_false(SaveGame.is_current_save(PATH), "a repaired file is backed up before it is replaced")


func test_a_purchase_that_cannot_be_saved_is_not_bought() -> void:
	var save: SaveGame = SaveGame.new()
	save.ed = 500
	assert_eq(save.save_to(PATH), OK)
	var shop: ShopView = ShopView.new()
	shop.save_path = PATH
	add_child_autofree(shop)
	shop.open(ShopData.for_id(&"pell"))
	assert_eq(DirAccess.make_dir_absolute(ProjectSettings.globalize_path(PATH + ".new")), OK)
	assert_false(shop.confirm(), "the write failed")
	assert_eq(shop.save.ed, 500, "the wallet is restored")
	assert_false(shop.save.items.has(&"apple"))
	assert_eq(SaveGame.load_from(PATH).ed, 500)


func test_an_interrupted_first_write_is_not_shown_as_saved() -> void:
	var staged: ConfigFile = ConfigFile.new()
	staged.set_value("save", "version", SaveGame.VERSION)
	staged.set_value("dungeon", "clears", 5)
	staged.save(PATH + ".new")  # staged, never verified or renamed
	assert_eq(SaveGame.load_from(PATH).clears, 0, "only a verified .tmp is a fallback")


func test_backups_never_replace_an_earlier_one() -> void:
	for clears: int in [11, 22]:
		var config: ConfigFile = ConfigFile.new()
		config.set_value("save", "version", 99)
		config.set_value("dungeon", "clears", clears)
		config.save(PATH)
		assert_eq(SaveGame.new().save_to(PATH), OK)
	var first: ConfigFile = ConfigFile.new()
	assert_eq(first.load(PATH + ".bak"), OK)
	var second: ConfigFile = ConfigFile.new()
	assert_eq(second.load(PATH + ".bak.2"), OK)
	var a: int = first.get_value("dungeon", "clears", 0)
	var b: int = second.get_value("dungeon", "clears", 0)
	assert_eq([a, b], [11, 22])


func test_a_failed_replace_with_no_primary_left_is_still_saved() -> void:
	# What a crash or failed move can leave once the old save.cfg is gone: a
	# directory in the way makes the final move fail with no primary file.
	assert_eq(DirAccess.make_dir_absolute(ProjectSettings.globalize_path(PATH)), OK)
	var save: SaveGame = SaveGame.new()
	save.record_clear(1, 300 * 60)
	assert_eq(save.save_to(PATH), OK, "the verified .tmp is the save, so the write counts")
	assert_true(FileAccess.file_exists(PATH + ".tmp"), "the verified save stays readable")
	assert_false(FileAccess.file_exists(PATH + ".new"))
	assert_eq(SaveGame.load_from(PATH).clears, 1, "load_from reads the kept .tmp")


func test_the_shop_follows_the_active_character_path() -> void:
	var first: SaveGame = SaveGame.new()
	first.ed = 100
	assert_eq(first.save_to(PATH), OK)
	var second: SaveGame = SaveGame.new()
	second.ed = 999
	assert_eq(second.save_to(PATH + ".b"), OK)
	SaveGame.default_path = PATH + ".b"
	var shop: ShopView = ShopView.new()
	add_child_autofree(shop)
	shop.open(ShopData.for_id(&"pell"))
	assert_eq(shop.save.ed, 999, "the shop reads the selected character, not a snapped path")


func test_a_shop_does_not_write_after_a_character_switch() -> void:
	var first: SaveGame = SaveGame.new()
	first.ed = 500
	assert_eq(first.save_to(PATH), OK)
	var second: SaveGame = SaveGame.new()
	second.character_name = "Mira"
	second.ed = 20
	assert_eq(second.save_to(PATH + ".b"), OK)
	SaveGame.default_path = PATH
	var shop: ShopView = ShopView.new()
	add_child_autofree(shop)
	shop.open(ShopData.for_id(&"pell"))
	assert_eq(shop.save.ed, 500)
	SaveGame.default_path = PATH + ".b"
	assert_false(shop.confirm(), "the shop must not buy after the slot changes")
	assert_false(shop.is_open())
	assert_eq(SaveGame.load_from(PATH).ed, 500)
	assert_eq(SaveGame.load_from(PATH + ".b").ed, 20)
	assert_eq(SaveGame.load_from(PATH + ".b").character_name, "Mira")



func test_skill_slots_are_saved_and_loaded() -> void:
	var save: SaveGame = SaveGame.new()
	save.character_name = "Asty"
	save.level = 10
	save.skill_slots = [&"ranger_perfect_storm", &"ranger_rail_stinger", &"", &""]
	assert_eq(save.save_to(PATH), OK)
	var loaded: SaveGame = SaveGame.load_from(PATH)
	assert_eq(loaded.skill_slots, SkillBook.effective(save.skill_slots, 10))
	assert_false(loaded.repaired)



func test_a_first_job_is_saved_and_loaded() -> void:
	var save: SaveGame = SaveGame.new()
	save.character_name = "Asty"
	save.level = 16
	save.class_id = ClassBook.COMBAT_RANGER
	assert_eq(save.save_to(PATH), OK)
	var loaded: SaveGame = SaveGame.load_from(PATH)
	assert_eq(loaded.class_id, ClassBook.COMBAT_RANGER)
	assert_eq(SaveGame.class_label(loaded.class_id), "Combat Ranger")
	assert_false(loaded.repaired)


func test_an_unknown_class_is_repaired_to_ranger() -> void:
	var config: ConfigFile = ConfigFile.new()
	config.set_value("save", "version", SaveGame.VERSION)
	config.set_value("character", "name", "Asty")
	config.set_value("character", "class_id", "night_watcher")
	config.set_value("character", "level", 16)
	config.save(PATH)
	var loaded: SaveGame = SaveGame.load_from(PATH)
	assert_eq(loaded.class_id, SaveGame.CLASS_RANGER)
	assert_true(loaded.repaired)
	assert_false(loaded.rejected)
