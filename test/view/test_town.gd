extends GutTest
## The first town (docs/systems/11): 4 NPCs with names and roles, talk with
## the interact key (the sim pauses while talking), a dungeon gate at the
## east end. NPCs and dialogue are view data.


const SAVE: String = "user://test_town_shop.cfg"


func after_each() -> void:
	SimDriver.setup_override = &""  # the gate test changes setup
	SaveGame.default_path = SaveGame.PATH
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE + ".other"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE + ".new"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE + ".tmp"))
	for action: StringName in [&"interact", &"attack_z", &"attack_x", &"up", &"down"]:
		Input.action_release(action)  # parse_input_event presses stay held


func _driver(setup: StringName = &"town") -> SimDriver:
	var driver: SimDriver = SimDriver.new()
	driver.setup = setup
	driver.paused = true
	driver.reload_on_change = false
	add_child_autofree(driver)
	return driver


func _town_view(driver: SimDriver) -> TownView:
	var view: TownView = TownView.new()
	view.driver = driver
	add_child_autofree(view)
	return view


func _press(action: StringName) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)


func test_the_town_data_is_valid() -> void:
	var town: TownData = load(SimSetup.TOWN) as TownData
	assert_eq(town.validate(), [] as Array[String])
	assert_eq(town.npcs.size(), 4)
	var roles: Array[int] = []
	for npc: NpcData in town.npcs:
		roles.append(npc.role)
	assert_true(roles.has(NpcData.Role.MERCHANT) and roles.has(NpcData.Role.BLACKSMITH) and roles.has(NpcData.Role.ACCESSORIES) and roles.has(NpcData.Role.STORY))


func test_bad_town_data_is_refused() -> void:
	var town: TownData = (load(SimSetup.TOWN) as TownData).duplicate() as TownData
	town.npcs = town.npcs.slice(0, 2)
	assert_false(town.validate().is_empty(), "fewer than 3 NPCs")
	town = (load(SimSetup.TOWN) as TownData).duplicate() as TownData
	town.gate_x = town.room.right + 100
	assert_false(town.validate().is_empty(), "gate outside")
	var mute: NpcData = NpcData.new()
	mute.display_name = "Mute"
	assert_false(mute.validate().is_empty(), "no lines")


func test_the_town_setup_is_peaceful() -> void:
	var world: SimWorld = SimSetup.create(&"town", 1)
	assert_not_null(world)
	assert_eq(world.fighters.size(), 1, "just the ranger")
	assert_eq(world.door_fighter(), null)
	assert_eq(TrainingHud.room_title(&"town"), "Hearth Village")


func test_talking_to_an_npc_pauses_and_walks_through_the_lines() -> void:
	var driver: SimDriver = _driver()
	var view: TownView = _town_view(driver)
	await get_tree().process_frame
	var town: TownData = view.town
	var elder: NpcData = town.npcs[2]  # the smith still speaks plain lines
	driver.world.fighters[0].x = elder.x - 500
	driver.step_once()
	assert_string_contains(view.prompt_text(), elder.display_name)
	view.interact()
	assert_eq(view.talking_to(), elder)
	assert_eq(view.shown_line(), elder.lines[0])
	assert_true(driver.menu_paused, "the sim waits while talking")
	for i: int in range(1, elder.lines.size()):
		view.interact()
		assert_eq(view.shown_line(), elder.lines[i])
	view.interact()
	assert_null(view.talking_to(), "closed after the last line")
	assert_false(driver.menu_paused)


func test_the_interact_key_opens_the_dialogue() -> void:
	var driver: SimDriver = _driver()
	var view: TownView = _town_view(driver)
	await get_tree().process_frame
	driver.world.fighters[0].x = view.town.npcs[1].x
	driver.step_once()
	_press(&"interact")
	await get_tree().process_frame
	assert_eq(view.talking_to(), view.town.npcs[1])


func test_nobody_near_means_no_dialogue() -> void:
	var driver: SimDriver = _driver()
	var view: TownView = _town_view(driver)
	await get_tree().process_frame
	driver.world.fighters[0].x = view.town.room.spawn_x
	driver.step_once()
	view.interact()
	assert_null(view.talking_to())
	assert_eq(view.prompt_text(), "")


func test_the_gate_opens_dungeon_select_then_enters() -> void:
	var driver: SimDriver = _driver()
	var view: TownView = _town_view(driver)
	await get_tree().process_frame
	driver.world.fighters[0].x = view.town.gate_x
	driver.step_once()
	assert_eq(driver.setup, &"town", "the gate opens a list, it does not start the run yet")
	assert_true(view.select_open())
	var shown: DungeonData = view.dungeon_select().current()
	assert_not_null(shown)
	assert_eq(shown.id, &"forest_road")
	assert_eq(shown.display_name, "Forest Road")
	assert_eq(shown.stages.size(), 3)
	assert_true(view.confirm_dungeon())
	assert_eq(driver.setup, &"dungeon")


func test_leaving_dungeon_select_requires_stepping_off_the_gate() -> void:
	var driver: SimDriver = _driver()
	var view: TownView = _town_view(driver)
	await get_tree().process_frame
	var gate: int = view.town.gate_x
	driver.world.fighters[0].x = gate
	driver.step_once()
	assert_true(view.select_open())
	view.close_dungeon_select()
	assert_false(view.select_open())
	assert_eq(driver.setup, &"town")
	driver.world.fighters[0].x = gate
	driver.step_once()
	assert_false(view.select_open(), "no reopen while still standing on the gate")
	driver.world.fighters[0].x = view.town.npcs[0].x
	driver.step_once()
	assert_true(view.gate_armed(), "stepping off re-arms the gate")
	driver.world.fighters[0].x = gate
	driver.step_once()
	assert_true(view.select_open(), "the list opens again after stepping off")


func test_a_failed_gate_transition_can_be_retried_after_stepping_off() -> void:
	var driver: SimDriver = _driver()
	var view: TownView = _town_view(driver)
	await get_tree().process_frame
	var gate: int = view.town.gate_x
	driver.world.fighters[0].x = gate
	driver.step_once()
	assert_true(view.confirm_dungeon())
	assert_false(view.gate_armed(), "the gate is used while the transition is pending")
	driver.change_setup(&"town")  # back in town, as after a failed reload
	driver.setup_change_failed.emit(&"dungeon")
	driver.world.fighters[0].x = gate
	driver.step_once()
	assert_eq(driver.setup, &"town", "no retry while still standing on the gate")
	assert_false(view.select_open())
	driver.world.fighters[0].x = view.town.npcs[0].x
	driver.step_once()
	assert_true(view.gate_armed(), "stepping off re-arms the gate")
	driver.world.fighters[0].x = gate
	driver.step_once()
	assert_true(view.select_open())
	assert_true(view.confirm_dungeon())
	assert_eq(driver.setup, &"dungeon", "the second attempt goes through")


func test_the_view_is_off_outside_the_town() -> void:
	var driver: SimDriver = _driver(&"training")
	var view: TownView = _town_view(driver)
	await get_tree().process_frame
	assert_null(view.town)
	assert_eq(view.get_child_count(), 0)


func _talk_to(driver: SimDriver, view: TownView, npc: NpcData) -> void:
	driver.world.fighters[0].x = npc.x
	driver.step_once()
	view.interact()


func test_the_elder_asks_and_the_choice_keys_pick_an_answer() -> void:
	var driver: SimDriver = _driver()
	var view: TownView = _town_view(driver)
	await get_tree().process_frame
	var elder: NpcData = view.town.npcs[0]
	_talk_to(driver, view, elder)
	assert_string_contains(view.shown_line(), "raiding the forest road")
	view.interact()
	assert_string_contains(view.shown_line(), "What would you like to know?")
	assert_string_contains(view.shown_line(), "▶ The Phoru King")
	assert_true(view.flags.has(&"met_elder"), "meeting the elder sets a flag")
	_press(&"down")
	await get_tree().process_frame
	assert_eq(view.choice_index(), 1)
	assert_string_contains(view.shown_line(), "▶ The doors")
	_press(&"interact")
	await get_tree().process_frame
	assert_string_contains(view.shown_line(), "Break them")
	view.interact()
	view.move_choice(2)  # Goodbye (A hunt is last)
	assert_eq(view.choice_index(), 2)
	view.interact()
	assert_string_contains(view.shown_line(), "east of the village")
	view.interact()
	assert_null(view.talking_to())
	assert_false(driver.menu_paused)
	_talk_to(driver, view, elder)
	assert_string_contains(view.shown_line(), "Back again", "a second visit skips the greeting")


func test_the_merchant_remembers_the_elder() -> void:
	var driver: SimDriver = _driver()
	var view: TownView = _town_view(driver)
	await get_tree().process_frame
	var pell: NpcData = view.town.npcs[1]
	_talk_to(driver, view, pell)
	assert_string_contains(view.shown_line(), "Food for the road")
	view.interact()
	view.interact()
	view.move_choice(1)  # "Not now"
	view.interact()
	assert_null(view.talking_to())
	# Meet the elder in the same view, then go back to Pell: the flag the
	# elder set must carry across NPCs.
	_talk_to(driver, view, view.town.npcs[0])
	view.interact()
	view.move_choice(2)  # Goodbye
	view.interact()
	view.interact()
	assert_null(view.talking_to(), "the elder's talk is closed")
	_talk_to(driver, view, pell)
	assert_string_contains(view.shown_line(), "Corrin sent you")


func _rich_save(ed: int) -> void:
	var save: SaveGame = SaveGame.new()
	save.ed = ed
	assert_eq(save.save_to(SAVE), OK)


func _playable_save() -> void:
	var save: SaveGame = SaveGame.new()
	save.character_name = "Asty"
	assert_eq(save.save_to(SAVE), OK)


func test_corrin_offers_a_hunt_and_accepting_it_is_saved() -> void:
	_playable_save()
	var driver: SimDriver = _driver()
	var view: TownView = _town_view(driver)
	view.save_path = SAVE
	await get_tree().process_frame
	_talk_to(driver, view, view.town.npcs[0])
	view.interact()  # past the greeting, to the menu
	view.move_choice(3)  # A hunt
	view.interact()
	assert_string_contains(view.shown_line(), "Five of them")
	view.interact()
	view.interact()  # I'll take it (first choice)
	assert_string_contains(view.shown_line(), "Come back when five have fallen")
	view.interact()  # back to the menu
	view.move_choice(2)
	view.interact()
	view.interact()  # Goodbye
	assert_null(view.talking_to())
	var save: SaveGame = SaveGame.load_from(SAVE)
	assert_eq(save.quest_id, QuestBook.PHORU_HUNT)
	assert_eq(save.quest_count, 0)
	# A second visit while the hunt is on does not offer it again.
	_talk_to(driver, view, view.town.npcs[0])
	assert_string_contains(view.shown_line(), "Back again")
	view.interact()
	view.move_choice(3)
	view.interact()
	assert_string_contains(view.shown_line(), "Keep at it")
	view.interact()
	view.move_choice(2)
	view.interact()
	view.interact()
	# Five matching kills, then the board pays out.
	for _i: int in 5:
		assert_true(QuestBook.note_kill(save, &"phoru"))
	assert_eq(save.save_to(SAVE), OK)
	_talk_to(driver, view, view.town.npcs[0])
	view.interact()
	view.move_choice(3)
	view.interact()
	assert_string_contains(view.shown_line(), "The village owes you")
	view.interact()  # turn in, then thanks
	assert_string_contains(view.shown_line(), "200 ED")
	view.interact()
	view.move_choice(2)
	view.interact()
	view.interact()
	save = SaveGame.load_from(SAVE)
	assert_eq(save.ed, 200)
	assert_eq(save.exp, 40)
	assert_true(QuestBook.is_done(save, QuestBook.PHORU_HUNT))
	assert_eq(save.quest_id, &"")



func test_a_failed_quest_save_is_retried() -> void:
	_playable_save()
	var driver: SimDriver = _driver()
	var view: TownView = _town_view(driver)
	view.save_path = SAVE
	await get_tree().process_frame
	_talk_to(driver, view, view.town.npcs[0])
	view.interact()
	view.move_choice(3)
	view.interact()
	view.interact()
	view.interact()  # I'll take it
	assert_string_contains(view.shown_line(), "Come back when five have fallen")
	view.interact()  # back to the menu
	view.move_choice(2)
	# Block the write the way other tests do: a directory where the staged file should go.
	assert_eq(DirAccess.make_dir_absolute(ProjectSettings.globalize_path(SAVE + ".new")), OK)
	view.interact()  # Goodbye
	view.interact()  # applies accept_quest
	assert_null(view.talking_to())
	assert_eq(SaveGame.load_from(SAVE).quest_id, &"", "a failed write leaves the previous save")
	assert_eq(view._pending_quest_actions[SAVE], &"accept_quest")
	assert_eq(view._pending_quest_ids[SAVE], QuestBook.PHORU_HUNT)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE + ".new"))
	view._retry_quest_write()
	assert_false(view._pending_quest_actions.has(SAVE))
	assert_eq(SaveGame.load_from(SAVE).quest_id, QuestBook.PHORU_HUNT)


func test_a_retried_quest_save_keeps_a_later_purchase() -> void:
	_playable_save()
	var driver: SimDriver = _driver()
	var view: TownView = _town_view(driver)
	view.save_path = SAVE
	await get_tree().process_frame
	_talk_to(driver, view, view.town.npcs[0])
	view.interact()
	view.move_choice(3)
	view.interact()
	view.interact()
	view.interact()
	view.interact()
	view.move_choice(2)
	assert_eq(DirAccess.make_dir_absolute(ProjectSettings.globalize_path(SAVE + ".new")), OK)
	view.interact()
	view.interact()
	assert_eq(view._pending_quest_actions[SAVE], &"accept_quest")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE + ".new"))
	var mid: SaveGame = SaveGame.load_from(SAVE)
	assert_eq(mid.quest_id, &"")
	mid.ed = 80
	mid.items[&"apple"] = 1
	assert_eq(mid.save_to(SAVE), OK)
	view._retry_quest_write()
	var loaded: SaveGame = SaveGame.load_from(SAVE)
	assert_eq(loaded.quest_id, QuestBook.PHORU_HUNT)
	assert_eq(loaded.ed, 80, "the later purchase is kept")
	assert_eq(loaded.items[&"apple"], 1)


func test_the_gate_waits_until_a_pending_hunt_is_saved() -> void:
	_playable_save()
	var driver: SimDriver = _driver()
	var view: TownView = _town_view(driver)
	view.save_path = SAVE
	await get_tree().process_frame
	_talk_to(driver, view, view.town.npcs[0])
	view.interact()
	view.move_choice(3)
	view.interact()
	view.interact()
	view.interact()
	view.interact()
	view.move_choice(2)
	assert_eq(DirAccess.make_dir_absolute(ProjectSettings.globalize_path(SAVE + ".new")), OK)
	view.interact()
	view.interact()
	assert_eq(view._pending_quest_actions[SAVE], &"accept_quest")
	driver.world.fighters[0].x = view.town.gate_x
	driver.step_once()
	assert_true(view.select_open())
	assert_false(view.confirm_dungeon(), "the gate waits for the hunt to be saved")
	assert_eq(driver.setup, &"town")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE + ".new"))
	assert_true(view.confirm_dungeon())
	assert_eq(driver.setup, &"dungeon")
	assert_eq(SaveGame.load_from(SAVE).quest_id, QuestBook.PHORU_HUNT)


func test_a_shop_purchase_keeps_a_hunt_written_while_the_shop_is_open() -> void:
	var seed: SaveGame = SaveGame.new()
	seed.character_name = "Asty"
	seed.ed = 200
	assert_eq(seed.save_to(SAVE), OK)
	var driver: SimDriver = _driver()
	var view: TownView = _town_view(driver)
	view.save_path = SAVE
	await get_tree().process_frame
	_talk_to(driver, view, view.town.npcs[0])
	view.interact()
	view.move_choice(3)
	view.interact()
	view.interact()
	view.interact()
	view.interact()
	view.move_choice(2)
	assert_eq(DirAccess.make_dir_absolute(ProjectSettings.globalize_path(SAVE + ".new")), OK)
	view.interact()
	view.interact()
	assert_eq(view._pending_quest_actions[SAVE], &"accept_quest")
	view.open_shop(&"pell")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE + ".new"))
	view._retry_quest_write()
	assert_false(view._pending_quest_actions.has(SAVE))
	assert_eq(SaveGame.load_from(SAVE).quest_id, QuestBook.PHORU_HUNT)
	assert_true(view.shop_view().confirm(), "the first item is an Apple")
	var loaded: SaveGame = SaveGame.load_from(SAVE)
	assert_eq(loaded.quest_id, QuestBook.PHORU_HUNT, "the purchase does not overwrite the hunt")
	assert_eq(loaded.items[&"apple"], 1)
	assert_eq(loaded.ed, 150)


func test_a_pending_hunt_on_one_slot_survives_a_write_on_another() -> void:
	_playable_save()
	var other: String = SAVE + ".other"
	var seed: SaveGame = SaveGame.new()
	seed.character_name = "Asty"
	assert_eq(seed.save_to(other), OK)
	var driver: SimDriver = _driver()
	var view: TownView = _town_view(driver)
	view.save_path = SAVE
	await get_tree().process_frame
	_talk_to(driver, view, view.town.npcs[0])
	view.interact()
	view.move_choice(3)
	view.interact()
	view.interact()
	view.interact()
	view.interact()
	view.move_choice(2)
	assert_eq(DirAccess.make_dir_absolute(ProjectSettings.globalize_path(SAVE + ".new")), OK)
	view.interact()
	view.interact()
	assert_eq(view._pending_quest_actions[SAVE], &"accept_quest")
	view.save_path = other
	view._apply_requests(PackedStringArray(["accept_quest:phoru_hunt"]))
	assert_eq(SaveGame.load_from(other).quest_id, QuestBook.PHORU_HUNT)
	assert_eq(view._pending_quest_actions[SAVE], &"accept_quest", "the first slot is still pending")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE + ".new"))
	view._retry_quest_write()
	assert_eq(SaveGame.load_from(SAVE).quest_id, QuestBook.PHORU_HUNT)


func test_pell_opens_his_shop_and_a_purchase_is_saved() -> void:
	_rich_save(200)
	var driver: SimDriver = _driver()
	var view: TownView = _town_view(driver)
	view.save_path = SAVE
	await get_tree().process_frame
	_talk_to(driver, view, view.town.npcs[1])
	view.interact()
	view.interact()
	assert_string_contains(view.shown_line(), "Show me your wares")
	view.interact()
	var shop: ShopView = view.shop_view()
	assert_true(shop.is_open(), "the dialogue's open_shop action opens the shop")
	assert_true(driver.menu_paused, "the sim waits while shopping")
	assert_string_contains(shop.list_text(), "▶ Apple")
	assert_false(shop.list_text().to_lower().contains("mana"), "no MP potions")
	_press(&"interact")  # buy an apple (50 ED)
	await get_tree().process_frame
	assert_eq(SaveGame.load_from(SAVE).ed, 150)
	assert_eq(SaveGame.load_from(SAVE).items[&"apple"], 1)
	_press(&"down")
	await get_tree().process_frame
	_press(&"down")
	await get_tree().process_frame
	assert_false(shop.confirm(), "roast meat costs 300, only 150 left")
	assert_eq(SaveGame.load_from(SAVE).ed, 150)
	_press(&"attack_x")
	await get_tree().process_frame
	assert_false(shop.is_open())
	assert_false(driver.menu_paused)


func test_the_leave_row_closes_the_shop() -> void:
	var driver: SimDriver = _driver()
	var view: TownView = _town_view(driver)
	view.save_path = SAVE
	await get_tree().process_frame
	view.open_shop(&"pell")
	var shop: ShopView = view.shop_view()
	shop.move(-1)  # wraps to Leave
	assert_eq(shop.selected(), shop.shop.items.size())
	view.interact()
	assert_false(shop.is_open())
	assert_false(driver.menu_paused)


func test_the_shop_data_is_valid_and_has_no_mp_potions() -> void:
	var stock: ShopData = ShopData.for_id(&"pell")
	assert_eq(stock.validate(), [] as Array[String])
	var bad: ShopData = stock.duplicate(true) as ShopData
	var potion: ItemData = ItemData.new()
	potion.id = &"mana_potion"
	potion.display_name = "Mana Potion"
	bad.items.append(potion)
	bad.items.append(stock.items[0])
	var problems: String = "; ".join(bad.validate())
	assert_string_contains(problems, "MP potions")
	assert_string_contains(problems, "twice")


func test_the_pause_menu_and_a_talk_keep_their_own_pause() -> void:
	var driver: SimDriver = _driver()
	var view: TownView = _town_view(driver)
	await get_tree().process_frame
	var smith: NpcData = view.town.npcs[2]
	driver.world.fighters[0].x = smith.x
	driver.step_once()
	view.interact()
	driver.hold_pause(&"menu", true)
	driver.hold_pause(&"menu", false)  # the menu opened and closed mid-talk
	assert_true(driver.menu_paused, "the talk still holds the sim")
	driver.hold_pause(&"menu", true)
	for _i: int in smith.lines.size():
		view.interact()
	assert_null(view.talking_to())
	assert_true(driver.menu_paused, "the open menu still holds the sim")
	driver.hold_pause(&"menu", false)
	assert_false(driver.menu_paused)


func test_the_z_that_closes_a_talk_does_not_kick() -> void:
	var driver: SimDriver = _driver()
	var view: TownView = _town_view(driver)
	await get_tree().process_frame
	var smith: NpcData = view.town.npcs[2]
	driver.world.fighters[0].x = smith.x
	driver.step_once()
	view.interact()
	for _i: int in smith.lines.size():
		_press(&"attack_z")
		await get_tree().process_frame
	assert_null(view.talking_to())
	driver.step_once()
	assert_eq(driver.world.fighters[0].move, SimFighter.NO_MOVE, "no kick on resume")


func test_the_hint_names_the_bound_keys() -> void:
	var driver: SimDriver = _driver()
	var view: TownView = _town_view(driver)
	await get_tree().process_frame
	var hint: Label = view.find_child("Hint", true, false) as Label
	assert_string_contains(hint.text, KeyLabel.for_action(&"attack_z"))
	assert_string_contains(hint.text, KeyLabel.for_action(&"interact"))


func test_the_interact_key_does_nothing_under_the_pause_menu() -> void:
	var driver: SimDriver = _driver()
	var view: TownView = _town_view(driver)
	await get_tree().process_frame
	var smith: NpcData = view.town.npcs[2]
	driver.world.fighters[0].x = smith.x
	driver.step_once()
	view.interact()
	var line: String = view.shown_line()
	driver.hold_pause(&"menu", true)
	for _i: int in smith.lines.size() + 1:
		_press(&"interact")
		await get_tree().process_frame
		Input.action_release(&"interact")
	assert_eq(view.talking_to(), smith, "the talk stays open under the menu")
	assert_eq(view.shown_line(), line, "and does not advance")
	driver.hold_pause(&"menu", false)
	_press(&"interact")
	await get_tree().process_frame
	assert_ne(view.shown_line(), line, "with the menu closed the key advances the talk again")


func test_closing_the_shop_after_a_character_switch_releases_the_pause() -> void:
	var driver: SimDriver = _driver()
	var view: TownView = _town_view(driver)
	await get_tree().process_frame
	view.open_shop(&"pell")
	assert_true(view.shop_view().is_open())
	assert_true(driver.menu_paused)
	SaveGame.default_path = SAVE + ".other"
	await get_tree().process_frame
	assert_false(view.shop_view().is_open(), "the shop closes when the active slot changes")
	assert_false(driver.menu_paused, "the talk pause is released with the shop")
