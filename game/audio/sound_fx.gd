class_name SoundFx
extends Node
## Plays the placeholder SfxBank sounds for sim events (hits, knockdowns,
## shots, skills, deaths, barriers and the stage door). Volume comes from GameSettings
## (pause menu). View only; reads world.events after each tick.

@export var driver: SimDriver
## Where the volume is saved (tests point it at a temporary file).
@export var settings_path: String = GameSettings.PATH

const VOICES: int = 8
## The stage-clear jingle plays once per this many ticks at most.
const CLEAR_REPEAT_TICKS: int = 300

var volume: int = 80
## Sounds started, newest last (public for tests; capped).
var played: Array[StringName] = []
var _bank: Dictionary[StringName, AudioStreamWAV] = {}
var _voices: Array[AudioStreamPlayer] = []
var _next_voice: int = 0
var _last_clear_tick: int = -CLEAR_REPEAT_TICKS


func _ready() -> void:
	_bank = SfxBank.build()
	for i: int in VOICES:
		var voice: AudioStreamPlayer = AudioStreamPlayer.new()
		voice.name = "Voice%d" % i
		add_child(voice)
		_voices.append(voice)
	volume = GameSettings.load_from(settings_path).volume
	if driver == null:
		return
	if not driver.is_node_ready():
		await driver.ready
	driver.ticked.connect(_on_ticked)


## Sets and saves the volume (0..100). Sounds already playing follow it
## (Off stops them).
func set_volume(level: int) -> void:
	volume = clampi(level, 0, 100)
	for voice: AudioStreamPlayer in _voices:
		if volume <= 0:
			voice.stop()
		else:
			voice.volume_db = _volume_db()
	var settings: GameSettings = GameSettings.load_from(settings_path)
	settings.volume = volume
	var err: Error = settings.save_to(settings_path)
	if err != OK:
		push_error("SoundFx: could not save the volume to %s (%s)" % [settings_path, error_string(err)])


func _volume_db() -> float:
	return linear_to_db(float(volume) / 100.0)


func _on_ticked(tick: int) -> void:
	for event: SimEvent in driver.world.events:
		var sound: StringName = sound_for(driver.world, event)
		if sound == &"clear":
			if tick - _last_clear_tick < CLEAR_REPEAT_TICKS:
				continue
			_last_clear_tick = tick
		if sound != &"":
			play(sound, pitch_for(event))


## Which sound an event makes, or &"" for none (public for tests).
static func sound_for(world: SimWorld, event: SimEvent) -> StringName:
	match event.type:
		&"hit":
			return &"hit"
		&"knockdown":
			return &"thud"
		&"projectile":
			for f: SimFighter in world.fighters:
				if f.id == event.actor:
					return &"shot" if f.player != SimFighter.NO_PLAYER else &"sling"
			return &"shot"
		&"skill":
			return &"skill"
		&"skill_denied":
			return &"denied"
		&"death":
			return &"death"
		&"barrier_open", &"door_unlock":
			return &"gate"
		&"pickup", &"aura_heal":
			return &"pickup"
		&"stoic", &"awaken":
			return &"skill"
		&"awaken_bead":
			return &"gate"
		&"door_break":
			return &"thud"
		&"stage_exit":
			return &"clear"
	return &""


## Bigger hits sound a little lower (view only).
static func pitch_for(event: SimEvent) -> float:
	if event.type != &"hit":
		return 1.0
	return clampf(1.25 - float(event.damage) / 4000.0, 0.7, 1.25)


func play(sound: StringName, pitch: float = 1.0) -> void:
	if not _bank.has(sound):
		return
	played.append(sound)
	if played.size() > 64:
		played.remove_at(0)
	if volume <= 0:
		return
	var voice: AudioStreamPlayer = _voices[_next_voice]
	_next_voice = (_next_voice + 1) % _voices.size()
	voice.stream = _bank[sound]
	voice.pitch_scale = pitch
	voice.volume_db = _volume_db()
	voice.play()
