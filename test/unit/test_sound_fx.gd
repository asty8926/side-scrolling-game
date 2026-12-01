extends GutTest
## Placeholder sound effects: a deterministic synthesized bank, sim events
## mapped to sounds, and the saved volume (pause menu Sound button).

var _path: String = "user://test_sound_settings.cfg"


func before_each() -> void:
	if FileAccess.file_exists(_path):
		DirAccess.remove_absolute(_path)


func after_each() -> void:
	if FileAccess.file_exists(_path):
		DirAccess.remove_absolute(_path)


func test_every_sound_is_short_non_empty_and_the_same_each_build() -> void:
	var a: Dictionary[StringName, AudioStreamWAV] = SfxBank.build()
	var b: Dictionary[StringName, AudioStreamWAV] = SfxBank.build()
	for sound: StringName in SfxBank.NAMES:
		assert_true(a.has(sound), String(sound))
		var seconds: float = float(a[sound].data.size()) / 2.0 / float(SfxBank.RATE)
		assert_between(seconds, 0.05, 1.0, "%s is a short effect" % sound)
		assert_eq(a[sound].data, b[sound].data, "%s is deterministic" % sound)


func test_sim_events_map_to_sounds() -> void:
	var world: SimWorld = SimSetup.create(&"arena", 1)
	var ranger: SimFighter = world.fighters[0]
	var phoru: SimFighter = world.fighters[2]
	var cases: Array[Array] = [
		[&"hit", ranger.id, &"hit"],
		[&"knockdown", phoru.id, &"thud"],
		[&"projectile", ranger.id, &"shot"],
		[&"projectile", phoru.id, &"sling"],
		[&"skill", ranger.id, &"skill"],
		[&"skill_denied", ranger.id, &"denied"],
		[&"death", phoru.id, &"death"],
		[&"barrier_open", phoru.id, &"gate"],
		[&"door_unlock", phoru.id, &"gate"],
		[&"door_break", phoru.id, &"thud"],
		[&"stage_exit", ranger.id, &"clear"],
		[&"move_start", ranger.id, &""],
	]
	for entry: Array in cases:
		var type: StringName = entry[0]
		var actor: int = entry[1]
		var expected: StringName = entry[2]
		var event: SimEvent = SimEvent.new(0, type, actor, 0, &"")
		assert_eq(SoundFx.sound_for(world, event), expected, String(type))


func test_bigger_hits_sound_lower() -> void:
	var small: SimEvent = SimEvent.new(0, &"hit", 0, 0, &"")
	small.damage = 300
	var big: SimEvent = SimEvent.new(0, &"hit", 0, 0, &"")
	big.damage = 3000
	assert_gt(SoundFx.pitch_for(small), SoundFx.pitch_for(big))


func test_a_kick_on_the_dummy_plays_a_hit_and_the_volume_is_saved() -> void:
	var driver: SimDriver = SimDriver.new()
	driver.setup = &"training"
	driver.paused = true
	add_child_autofree(driver)
	var sfx: SoundFx = SoundFx.new()
	sfx.driver = driver
	sfx.settings_path = _path
	add_child_autofree(sfx)
	await get_tree().process_frame
	assert_eq(sfx.volume, 80, "default volume")
	driver.world.step([InputFrame.from_held(0, 0, InputFrame.Z)] as Array[InputFrame])
	for _i: int in 10:
		driver.step_once()
	assert_true(sfx.played.has(&"hit"))
	sfx.set_volume(25)
	assert_eq(GameSettings.load_from(_path).volume, 25)
	var voice: AudioStreamPlayer = sfx.get_node("Voice0") as AudioStreamPlayer
	assert_almost_eq(voice.volume_db, linear_to_db(0.25), 0.01, "a playing sound follows the new volume")
	voice.play()
	sfx.set_volume(0)
	for i: int in SoundFx.VOICES:
		assert_false((sfx.get_node("Voice%d" % i) as AudioStreamPlayer).playing, "Off stops what is playing")


func test_the_pause_menu_sound_button_cycles_and_saves() -> void:
	var sfx: SoundFx = SoundFx.new()
	sfx.settings_path = _path
	add_child_autofree(sfx)
	var menu: PauseMenu = PauseMenu.new()
	menu.sound_fx = sfx
	add_child_autofree(menu)
	await get_tree().process_frame
	menu.open()
	var button: Button = menu.get_node("Menu/Panel").find_child("SoundButton", true, false) as Button
	assert_eq(button.text, "Sound: 80%")
	button.pressed.emit()
	assert_eq(button.text, "Sound: 100%")
	button.pressed.emit()
	assert_eq(button.text, "Sound: Off")
	assert_eq(GameSettings.load_from(_path).volume, 0)
	button.pressed.emit()
	assert_eq(button.text, "Sound: 25%")


func test_an_invalid_saved_volume_keeps_the_default() -> void:
	var config: ConfigFile = ConfigFile.new()
	config.set_value("audio", "volume", 400)
	config.save(_path)
	assert_eq(GameSettings.load_from(_path).volume, 80)
