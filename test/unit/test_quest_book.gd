extends GutTest
## Kill quests (docs/systems/11): accept, count matching kills, turn in for ED and EXP.


func _save(display: String = "Asty") -> SaveGame:
	var save: SaveGame = SaveGame.new()
	save.character_name = display
	return save


func test_the_catalog_has_the_forest_road_hunt() -> void:
	assert_true(QuestBook.is_known(QuestBook.PHORU_HUNT))
	var quest: QuestBook.Entry = QuestBook.entry(QuestBook.PHORU_HUNT)
	assert_eq(quest.count, 5)
	assert_eq(quest.ed, 200)
	assert_eq(quest.exp, 40)
	assert_true(quest.targets.has(&"phoru"))
	assert_true(quest.targets.has(&"thief_phoru"))
	assert_true(quest.targets.has(&"slinger_phoru"))


func test_accept_starts_the_hunt_once() -> void:
	var save: SaveGame = _save()
	assert_true(QuestBook.accept(save, QuestBook.PHORU_HUNT))
	assert_true(QuestBook.is_active(save, QuestBook.PHORU_HUNT))
	assert_eq(save.quest_count, 0)
	assert_false(QuestBook.accept(save, QuestBook.PHORU_HUNT), "already active")
	assert_false(QuestBook.accept(save, &"no_such"))


func test_kills_count_only_matching_monsters_up_to_the_target() -> void:
	var save: SaveGame = _save()
	QuestBook.accept(save, QuestBook.PHORU_HUNT)
	assert_true(QuestBook.note_kill(save, &"phoru"))
	assert_true(QuestBook.note_kill(save, &"thief_phoru"))
	assert_false(QuestBook.note_kill(save, &"phoru_chief"))
	assert_eq(save.quest_count, 2)
	for _i: int in 3:
		assert_true(QuestBook.note_kill(save, &"slinger_phoru"))
	assert_eq(save.quest_count, 5)
	assert_true(QuestBook.is_ready(save, QuestBook.PHORU_HUNT))
	assert_false(QuestBook.note_kill(save, &"phoru"))


func test_turn_in_pays_ed_and_exp_and_cannot_repeat() -> void:
	var save: SaveGame = _save()
	QuestBook.accept(save, QuestBook.PHORU_HUNT)
	for _i: int in 5:
		QuestBook.note_kill(save, &"phoru")
	assert_true(QuestBook.turn_in(save, QuestBook.PHORU_HUNT))
	assert_eq(save.ed, 200)
	assert_eq(save.exp, 40)
	assert_true(QuestBook.is_done(save, QuestBook.PHORU_HUNT))
	assert_false(QuestBook.is_active(save))
	assert_false(QuestBook.turn_in(save, QuestBook.PHORU_HUNT))
	assert_false(QuestBook.accept(save, QuestBook.PHORU_HUNT), "already turned in")


func test_sync_flags_match_the_quest_state() -> void:
	var save: SaveGame = _save()
	var flags: Dictionary[StringName, bool] = {}
	QuestBook.sync_flags(save, flags)
	assert_false(flags.has(&"quest_active_phoru_hunt"))
	QuestBook.accept(save, QuestBook.PHORU_HUNT)
	QuestBook.sync_flags(save, flags)
	assert_true(flags[&"quest_active_phoru_hunt"])
	assert_false(flags.has(&"quest_ready_phoru_hunt"))
	for _i: int in 5:
		QuestBook.note_kill(save, &"phoru")
	QuestBook.sync_flags(save, flags)
	assert_false(flags.has(&"quest_active_phoru_hunt"), "ready is not also active")
	assert_true(flags[&"quest_ready_phoru_hunt"])
	QuestBook.turn_in(save, QuestBook.PHORU_HUNT)
	QuestBook.sync_flags(save, flags)
	assert_true(flags[&"quest_done_phoru_hunt"])
	assert_false(flags.has(&"quest_ready_phoru_hunt"))


func test_a_save_round_trip_keeps_the_active_hunt() -> void:
	var path: String = "user://quest-book-roundtrip.cfg"
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(path + ".tmp")
	var save: SaveGame = _save()
	QuestBook.accept(save, QuestBook.PHORU_HUNT)
	QuestBook.note_kill(save, &"phoru")
	assert_eq(save.save_to(path), OK)
	var loaded: SaveGame = SaveGame.load_from(path)
	assert_false(loaded.rejected)
	assert_false(loaded.repaired)
	assert_eq(loaded.quest_id, QuestBook.PHORU_HUNT)
	assert_eq(loaded.quest_count, 1)
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(path + ".tmp")
