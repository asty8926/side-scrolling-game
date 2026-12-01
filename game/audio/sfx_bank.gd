class_name SfxBank
extends RefCounted
## Placeholder sound effects synthesized in code (no audio files yet, free and
## license-clean). Each sound is a short 16-bit mono AudioStreamWAV built from
## sine sweeps, square beeps and seeded noise, so the bank is identical on
## every run. Real recorded sounds can replace these one by one later.

const RATE: int = 22050
const NAMES: Array[StringName] = [
	&"hit", &"thud", &"shot", &"sling", &"skill", &"denied", &"death", &"gate", &"clear", &"pickup",
]


## Every sound by name.
static func build() -> Dictionary[StringName, AudioStreamWAV]:
	var bank: Dictionary[StringName, AudioStreamWAV] = {}
	for sound: StringName in NAMES:
		bank[sound] = _wav(samples_for(sound))
	return bank


## The raw samples (-1..1) of one sound (public for tests).
static func samples_for(sound: StringName) -> PackedFloat32Array:
	match sound:
		&"hit":
			return _mix(_noise(0.07, 18.0, 11), _sweep(0.09, 180.0, 90.0, 22.0), 0.7, 0.6)
		&"thud":
			return _sweep(0.22, 110.0, 45.0, 12.0)
		&"shot":
			return _mix(_noise(0.09, 25.0, 23), _sweep(0.09, 900.0, 1700.0, 20.0), 0.35, 0.3)
		&"sling":
			return _sweep(0.10, 420.0, 240.0, 18.0)
		&"skill":
			return _mix(_sweep(0.32, 380.0, 1400.0, 6.0), _sweep(0.32, 760.0, 2800.0, 8.0), 0.6, 0.25)
		&"denied":
			return _concat([_square(0.07, 150.0), _silence(0.04), _square(0.07, 150.0)])
		&"death":
			return _sweep(0.45, 420.0, 70.0, 5.0)
		&"gate":
			return _concat([_tone(0.11, 660.0), _tone(0.11, 880.0), _tone(0.2, 1320.0)])
		&"clear":
			return _concat([_tone(0.12, 523.0), _tone(0.12, 659.0), _tone(0.12, 784.0), _tone(0.4, 1046.0)])
		&"pickup":
			return _concat([_tone(0.06, 988.0), _tone(0.1, 1319.0)])
	push_error("SfxBank: unknown sound '%s'" % sound)
	return PackedFloat32Array()


static func _count(seconds: float) -> int:
	return int(seconds * RATE)


static func _sweep(seconds: float, from_hz: float, to_hz: float, decay: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	var phase: float = 0.0
	var n: int = _count(seconds)
	for i: int in n:
		var t: float = float(i) / float(RATE)
		var hz: float = lerpf(from_hz, to_hz, float(i) / float(n))
		phase += TAU * hz / float(RATE)
		out.append(sin(phase) * exp(-decay * t))
	return out


static func _tone(seconds: float, hz: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = _sweep(seconds, hz, hz, 3.0)
	# Short attack so notes do not click.
	for i: int in mini(out.size(), 200):
		out[i] *= float(i) / 200.0
	return out


static func _square(seconds: float, hz: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	for i: int in _count(seconds):
		var t: float = float(i) / float(RATE)
		out.append(0.5 if fmod(t * hz, 1.0) < 0.5 else -0.5)
	return out


static func _noise(seconds: float, decay: float, seed_value: int) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	var state: int = seed_value
	for i: int in _count(seconds):
		state = (state * 1103515245 + 12345) & 0x7fffffff
		var t: float = float(i) / float(RATE)
		out.append((float(state) / float(0x7fffffff) * 2.0 - 1.0) * exp(-decay * t))
	return out


static func _silence(seconds: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(_count(seconds))
	return out


static func _mix(a: PackedFloat32Array, b: PackedFloat32Array, gain_a: float, gain_b: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	for i: int in maxi(a.size(), b.size()):
		var va: float = a[i] if i < a.size() else 0.0
		var vb: float = b[i] if i < b.size() else 0.0
		out.append(va * gain_a + vb * gain_b)
	return out


static func _concat(parts: Array[PackedFloat32Array]) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	for part: PackedFloat32Array in parts:
		out.append_array(part)
	return out


static func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i: int in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = bytes
	return wav
