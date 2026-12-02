extends GutTest
## ClassBook: first-job ids, labels, and the level-15 unlock [ours].


func test_the_three_first_jobs_are_known() -> void:
	assert_true(ClassBook.is_known(ClassBook.RANGER))
	assert_true(ClassBook.is_base(ClassBook.RANGER))
	assert_false(ClassBook.is_first_job(ClassBook.RANGER))
	assert_eq(ClassBook.FIRST_JOBS.size(), 3)
	for id: StringName in ClassBook.FIRST_JOBS:
		assert_true(ClassBook.is_known(id))
		assert_true(ClassBook.is_first_job(id))
		assert_false(ClassBook.is_base(id))
		assert_ne(ClassBook.label(id), String(id))
		assert_ne(ClassBook.blurb(id), "")
		assert_false(ClassBook.blurb(id).contains("Erendil"))
	assert_false(ClassBook.is_known(&"night_watcher"))
	assert_eq(ClassBook.label(ClassBook.RANGER), "Rena")
	assert_eq(ClassBook.label(ClassBook.COMBAT_RANGER), "Combat Ranger")
	assert_eq(ClassBook.label(ClassBook.SNIPING_RANGER), "Sniping Ranger")
	assert_eq(ClassBook.label(ClassBook.TRAPPING_RANGER), "Trapping Ranger")


func test_advancement_is_quest_free_at_level_15() -> void:
	assert_eq(ClassBook.UNLOCK_LEVEL, 15)
	assert_false(ClassBook.can_advance(14, ClassBook.RANGER))
	assert_true(ClassBook.can_advance(15, ClassBook.RANGER))
	assert_true(ClassBook.can_advance(99, ClassBook.RANGER))
	assert_false(ClassBook.can_advance(20, ClassBook.COMBAT_RANGER))
	assert_eq(SaveGame.class_label(ClassBook.COMBAT_RANGER), "Combat Ranger")
