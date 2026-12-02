class_name SideCamera
extends Camera3D
## Side camera in the spirit of Elsword: the player stays at the screen
## center, even at a room's collision edges. View only. Tunables live in
## CameraParams (`data/view/side_camera.tres`) and hot-reload.

## What to follow (usually the FighterView).
@export var target: Node3D
## The tunables. If empty, defaults are used (tests can assign a new one).
@export var params: CameraParams
## Optional. When set, a heavy-hit sim event pulses a short view-only shake.
@export var driver: SimDriver

var _focus_x: float = 0.0
var _initialized: bool = false
var _has_focus: bool = false
var _shake: float = 0.0
var _shake_phase: float = 0.0
## View-only zoom punch (1 = normal). Never written into CameraParams.
var _zoom: float = 1.0
var _zoom_from: float = 1.0
var _zoom_time: float = 0.0
var _zoom_duration: float = 0.0
var _prev_player_hitstop: int = 0
## Last params that passed validate(); so we only reject an invalid resource once.
var _applied: CameraParams

## Extra shake/zoom for finishing blows and boss kills. Does not change the
## regular `shake_amplitude` used by camera_shake hits. [ours]
const FINISH_SHAKE: float = 0.14
const BOSS_SHAKE: float = 0.20
const HITSTOP_SHAKE: float = 0.035
const FINISH_ZOOM: float = 0.92
const BOSS_ZOOM: float = 0.86
const HITSTOP_ZOOM: float = 0.975
const FINISH_ZOOM_TIME: float = 0.22
const BOSS_ZOOM_TIME: float = 0.32
const HITSTOP_ZOOM_TIME: float = 0.08


func _ready() -> void:
	# After the fighter view interpolates, so the camera uses this frame's target.
	process_priority = 10
	apply_params()
	if driver != null:
		driver.ticked.connect(_on_sim_ticked)


## Applies framing from `params` (also called after a hot reload).
func apply_params() -> void:
	_ensure_params()
	if params != _applied:
		var problems: Array[String] = params.validate()
		if not problems.is_empty():
			push_error("SideCamera: invalid CameraParams (%s); using defaults" % "; ".join(problems))
			params = CameraParams.new()
		_applied = params
	fov = params.fov
	rotation_degrees = Vector3(-params.pitch_degrees, 0.0, 0.0)


func _process(delta: float) -> void:
	_advance_zoom(delta)
	if target == null:
		return
	apply_params()
	var desired: Vector3 = desired_position(target.global_position)
	if not _initialized:
		global_position = desired
		_initialized = true
		return
	if _shake > 0.0:
		_shake_phase += delta * 90.0
		desired.x += _shake * sin(_shake_phase)
		desired.y += _shake * 0.45 * cos(_shake_phase * 1.3)
		_shake *= exp(-params.shake_decay * delta)
		if _shake < 0.001:
			_shake = 0.0
	global_position = Vector3(
		_smooth(global_position.x, desired.x, params.horizontal_smoothing, delta),
		_smooth(global_position.y, desired.y, params.vertical_smoothing, delta),
		desired.z)


## Where the camera wants to be for a target at `target_position`. Updates the
## (optional) dead-zone focus. Public so tests can check the framing without a window.
## Never clamped to the room: the player stays centered at the walls too.
func desired_position(target_position: Vector3) -> Vector3:
	_ensure_params()
	var half: float = params.dead_zone_half_width
	if not _has_focus:
		_focus_x = target_position.x
		_has_focus = true
	if half <= 0.0:
		_focus_x = target_position.x
	elif target_position.x > _focus_x + half:
		_focus_x = target_position.x - half
	elif target_position.x < _focus_x - half:
		_focus_x = target_position.x + half
	return Vector3(_focus_x, target_position.y + params.height_offset, params.distance * _zoom)


## Half of the visible width at the target's depth along the view axis, in
## meters, for the current window shape (recomputed every frame, so resizing
## is handled). `vertical_offset` is camera y minus target y.
func visible_half_width(vertical_offset: float = -1.0) -> float:
	_ensure_params()
	if vertical_offset < 0.0:
		vertical_offset = params.height_offset
	var aspect: float = 16.0 / 9.0
	if is_inside_tree():
		var view_size: Vector2 = get_viewport().get_visible_rect().size
		if view_size.x > 0.0 and view_size.y > 0.0:
			aspect = view_size.x / view_size.y
	var pitch: float = deg_to_rad(params.pitch_degrees)
	var depth: float = maxf(0.1, params.distance * cos(pitch) + vertical_offset * sin(pitch))
	var half_fov: float = tan(deg_to_rad(params.fov) * 0.5) * depth
	# KEEP_HEIGHT: fov is vertical; KEEP_WIDTH: fov is horizontal.
	return half_fov * aspect if keep_aspect == KEEP_HEIGHT else half_fov


func _on_sim_ticked(_tick: int) -> void:
	if driver == null or driver.world == null:
		return
	_ensure_params()
	# A short view punch when player hit-stop starts (the sim value is unchanged).
	var player_hitstop: int = 0
	for fighter: SimFighter in driver.world.fighters:
		if fighter.player >= 0:
			player_hitstop = maxi(player_hitstop, fighter.hitstop)
	if player_hitstop > 0 and _prev_player_hitstop == 0:
		pulse_impact(&"hitstop")
	_prev_player_hitstop = player_hitstop
	if params.shake_amplitude <= 0.0:
		return
	for event: SimEvent in driver.world.events:
		if event.type == &"hit" and event.camera_shake:
			_shake = maxf(_shake, params.shake_amplitude)
			return


## View-only shake and zoom punch. `kind` is hitstop, finish, or boss.
func pulse_impact(kind: StringName) -> void:
	match kind:
		&"boss":
			_shake = maxf(_shake, BOSS_SHAKE)
			_start_zoom(BOSS_ZOOM, BOSS_ZOOM_TIME)
		&"finish":
			_shake = maxf(_shake, FINISH_SHAKE)
			_start_zoom(FINISH_ZOOM, FINISH_ZOOM_TIME)
		&"hitstop":
			_shake = maxf(_shake, HITSTOP_SHAKE)
			_start_zoom(HITSTOP_ZOOM, HITSTOP_ZOOM_TIME)


func zoom_amount() -> float:
	return _zoom


func shake_amount() -> float:
	return _shake


func _start_zoom(amount: float, duration: float) -> void:
	# A smaller amount is a stronger punch (1 = none). Compare with the
	# current zoom, not the pulse's starting value, so a punch that has
	# already eased back near 1.0 can be replaced.
	if _zoom_duration > 0.0 and _zoom <= amount:
		return
	_zoom_from = amount
	_zoom = amount
	_zoom_time = 0.0
	_zoom_duration = duration


func _advance_zoom(delta: float) -> void:
	if _zoom_duration <= 0.0:
		_zoom = 1.0
		return
	_zoom_time += delta
	var t: float = clampf(_zoom_time / _zoom_duration, 0.0, 1.0)
	# Ease back to 1 after the punch.
	_zoom = lerpf(_zoom_from, 1.0, t * t * (3.0 - 2.0 * t))
	if t >= 1.0:
		_zoom = 1.0
		_zoom_duration = 0.0


func _ensure_params() -> void:
	if params == null:
		params = CameraParams.new()


static func _smooth(from: float, to: float, rate: float, delta: float) -> float:
	if rate <= 0.0:
		return to
	return lerpf(from, to, 1.0 - exp(-rate * delta))
