class_name FighterView
extends Node3D
## Placeholder fighter: a capsule with a nose that shows the facing.
##
## Reads one SimFighter after every sim tick and interpolates between the last
## two ticks with the physics interpolation fraction, so motion is smooth at
## any display refresh rate. Never writes to the sim.

## Read-only source of the fighter state.
@export var driver: SimDriver
## Index into SimWorld.fighters.
@export var fighter_index: int = 0
@export var body_color: Color = Color(0.25, 0.55, 0.95)
@export var nose_color: Color = Color(0.98, 0.85, 0.25)
## Color of the attack boxes shown while a move's hitboxes are active.
@export var hit_color: Color = Color(1.0, 0.45, 0.1, 0.45)
## Shows HP, KD, combo and last damage above the head (training dummy).
@export var show_readout: bool = false
## Seconds to turn around when the facing flips (0 = instant).
@export_range(0.0, 0.5, 0.01, "suffix:s") var turn_time: float = 0.06

var _previous: Vector3 = Vector3.ZERO
var _current: Vector3 = Vector3.ZERO
var _facing: int = SimFighter.RIGHT
var _has_state: bool = false
var _body: Node3D
var _hit_meshes: Array[MeshInstance3D] = []
var _hit_material: StandardMaterial3D
var _readout: Label3D
var _body_material: StandardMaterial3D
var _shadow: MeshInstance3D
var _flash: float = 0.0
var _flinch: float = 0.0
## 0 = standing, 1 = lying flat on the back (knockdown), eased in _update_feel.
var _tilt: float = 0.0
## Capsule radius in meters: how far a lying body is lifted so it rests on the floor.
var _body_radius: float = 0.0
## Capsule height in meters (both rounded ends included).
var _body_length: float = 0.0
var _down_state: int = SimFighter.STANDING
## Awakening mode: a steady golden glow (docs/systems/06).
var awakened: bool = false
var _invulnerable: bool = false
var _blink_time: float = 0.0


func _ready() -> void:
	_build_placeholder()
	if driver == null:
		return
	if not driver.is_node_ready():
		await driver.ready
	driver.ticked.connect(_on_ticked)
	_read_state(true)


func _process(delta: float) -> void:
	_update_feel(delta)
	if not _has_state:
		return
	var fraction: float = SimDriver.view_fraction(driver)
	position = _previous.lerp(_current, fraction)
	var target_yaw: float = 0.0 if _facing == SimFighter.RIGHT else PI
	if turn_time <= 0.0:
		_body.rotation.y = target_yaw
	else:
		_body.rotation.y = lerp_angle(_body.rotation.y, target_yaw, clampf(delta / turn_time, 0.0, 1.0))
	_place_shadow()


## Height of the placeholder in meters (the camera aims at its middle).
func body_height() -> float:
	if driver != null and driver.world.movement != null:
		return SimUnits.to_meters(driver.world.movement.height)
	return 1.4


## View-only hit flash, 1 at the moment of impact, decaying to 0.
func flash_amount() -> float:
	return _flash


## Triggers the flash / flinch used on a received hit (also used by tests).
func notify_hit() -> void:
	_flash = 1.0
	_flinch = 1.0


func _on_ticked(_tick: int) -> void:
	_read_state(false)


func _read_state(snap: bool) -> void:
	var fighters: Array[SimFighter] = driver.world.fighters
	if fighter_index < 0 or fighter_index >= fighters.size():
		_has_state = false
		visible = false
		return
	var fighter: SimFighter = fighters[fighter_index]
	var position_now: Vector3 = SimUnits.to_vector3(fighter.x, fighter.y)
	_previous = position_now if snap or not _has_state else _current
	_current = position_now
	_facing = fighter.facing
	_down_state = fighter.down_state
	awakened = fighter.is_awakened()
	_invulnerable = fighter.is_invulnerable()
	_show_hitboxes(fighter)
	if _readout != null:
		_readout.text = readout_text(fighter, _kd_limit(fighter))
	_consume_hit_events(fighter)
	if not _has_state:
		position = position_now
		_body.rotation.y = 0.0 if _facing == SimFighter.RIGHT else PI
	_has_state = true
	visible = not fighter.is_dead()  # a defeated fighter is gone until it respawns


func _build_placeholder() -> void:
	var height: float = body_height()
	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)
	_body_material = _material(body_color)
	var capsule: CapsuleMesh = CapsuleMesh.new()
	capsule.height = height
	capsule.radius = minf(0.3, height * 0.25)
	_body_radius = capsule.radius
	_body_length = capsule.height
	capsule.material = _body_material
	var capsule_instance: MeshInstance3D = MeshInstance3D.new()
	capsule_instance.name = "Capsule"
	capsule_instance.mesh = capsule
	capsule_instance.position = Vector3(0.0, height * 0.5, 0.0)
	_body.add_child(capsule_instance)
	var nose: BoxMesh = BoxMesh.new()
	nose.size = Vector3(0.3, 0.15, 0.2)
	nose.material = _material(nose_color)
	var nose_instance: MeshInstance3D = MeshInstance3D.new()
	nose_instance.name = "FacingNose"
	nose_instance.mesh = nose
	# Body faces +X when rotation.y == 0.
	nose_instance.position = Vector3(capsule.radius + 0.1, height * 0.75, 0.0)
	_body.add_child(nose_instance)
	if show_readout:
		_readout = Label3D.new()
		_readout.name = "Readout"
		_readout.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_readout.pixel_size = 0.008
		_readout.no_depth_test = true
		_readout.font_size = 40
		_readout.outline_size = 12
		_readout.position = Vector3(0.0, height + 1.2, 0.0)
		add_child(_readout)
	_shadow = MeshInstance3D.new()
	_shadow.name = "GroundShadow"
	var blob: CylinderMesh = CylinderMesh.new()
	blob.top_radius = 0.42
	blob.bottom_radius = 0.42
	blob.height = 0.03
	blob.rings = 1
	blob.radial_segments = 16
	var shadow_mat: StandardMaterial3D = StandardMaterial3D.new()
	shadow_mat.albedo_color = Color(0.02, 0.02, 0.03, 0.4)
	shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_mat.disable_receive_shadows = true
	blob.material = shadow_mat
	_shadow.mesh = blob
	_shadow.position = Vector3(0.0, 0.016, 0.0)
	add_child(_shadow)


## The above-head text for `fighter` (public for tests). `kd_limit` is the
## current knockdown threshold (cap plus any launch bonus), 0 if unknown.
static func readout_text(fighter: SimFighter, kd_limit: int = 0) -> String:
	var lines: PackedStringArray = PackedStringArray([
		"HP %d" % fighter.hp,
		"KD %d / %d" % [fighter.kd, kd_limit] if kd_limit > 0 else "KD %d" % fighter.kd,
		"Combo %d" % fighter.combo,
		"Last hit %d" % fighter.last_damage,
	])
	if fighter.hitstun > 0:
		lines.append("hitstun %d" % fighter.hitstun)
	match fighter.down_state:
		SimFighter.DOWN_FALLING:
			lines.append("DOWN (falling)")
		SimFighter.DOWN_LYING:
			lines.append("DOWN %d" % fighter.down_ticks)
		SimFighter.GETTING_UP:
			lines.append("GETTING UP %d" % fighter.down_ticks)
	if fighter.invuln_ticks > 0:
		lines.append("invulnerable %d" % fighter.invuln_ticks)
	return "\n".join(lines)


## Knockdown threshold of `fighter` now, or 0 without character data.
func _kd_limit(fighter: SimFighter) -> int:
	if driver == null or fighter.character >= driver.world.characters.size():
		return 0
	return SimCombat.kd_limit(driver.world.characters[fighter.character], fighter)


## How far to raise a body that pivots at its feet so its capsule (`radius`,
## total `height` with both rounded ends, scaled by sx/sy, tilted by `angle`)
## just touches the floor: 0 upright, one radius flat and unscaled. Past
## 90 degrees the head end is the lower one. View only.
static func floor_lift(radius: float, height: float, angle: float, sx: float, sy: float) -> float:
	var c: float = cos(angle)
	var center_y: float = minf(radius * sy * c, (height - radius) * sy * c)
	var extent: float = sqrt(pow(radius * sx * sin(angle), 2.0) + pow(radius * sy * c, 2.0))
	return extent - center_y


## View-only knockdown lean: 0 standing, 1 lying on the back (public for tests).
func tilt_amount() -> float:
	return _tilt


## Shows the hitboxes that were checked on the tick just simulated (the sim
## advances move_tick after resolving hits).
func _show_hitboxes(fighter: SimFighter) -> void:
	var shown: int = 0
	var move: MoveData = SimCombat.current_move(driver.world, fighter)
	if move != null:
		var checked_tick: int = fighter.move_tick - 1
		for box: HitboxData in move.hitboxes:
			if checked_tick < box.from_tick or checked_tick > box.to_tick:
				continue
			if shown >= _hit_meshes.size():
				_hit_meshes.append(_new_hit_mesh())
			var instance: MeshInstance3D = _hit_meshes[shown]
			(instance.mesh as BoxMesh).size = Vector3(SimUnits.to_meters(box.width), SimUnits.to_meters(box.height), 0.6)
			instance.position = Vector3(SimUnits.to_meters(box.offset_x * fighter.facing), SimUnits.to_meters(box.offset_y + box.height / 2), 0.0)
			instance.visible = true
			shown += 1
	for i: int in range(shown, _hit_meshes.size()):
		_hit_meshes[i].visible = false


func _new_hit_mesh() -> MeshInstance3D:
	if _hit_material == null:
		_hit_material = _material(hit_color)
		_hit_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_hit_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mesh: BoxMesh = BoxMesh.new()
	mesh.material = _hit_material
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = "Hitbox%d" % _hit_meshes.size()
	instance.mesh = mesh
	add_child(instance)
	return instance


static func _material(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	return material


func _consume_hit_events(fighter: SimFighter) -> void:
	if driver == null:
		return
	for event: SimEvent in driver.world.events:
		if event.type == &"hit" and event.target == fighter.id:
			notify_hit()


func _update_feel(delta: float) -> void:
	if _body == null:
		return
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 7.0)
	if _flinch > 0.0:
		_flinch = maxf(0.0, _flinch - delta * 9.0)
	if _body_material != null:
		_body_material.albedo_color = body_color.lerp(Color(1.0, 0.92, 0.78), _flash)
		var glow: float = maxf(_flash, 0.35 if awakened else 0.0)
		_body_material.emission_enabled = glow > 0.04
		_body_material.emission = Color(1.0, 0.82, 0.5) * glow
		_body_material.emission_energy_multiplier = 1.6 * glow
	# Knockdown: fall onto the back quickly, stand up over the get-up.
	var target_tilt: float = 1.0 if _down_state == SimFighter.DOWN_FALLING or _down_state == SimFighter.DOWN_LYING else 0.0
	var tilt_speed: float = 9.0 if target_tilt > _tilt else 3.0
	_tilt = move_toward(_tilt, target_tilt, delta * tilt_speed)
	# Local z: positive leans the head backward, whatever the facing (the yaw
	# turns the body).
	var lean: float = sin(_flinch * PI) * 0.18 * -float(_facing if _facing != 0 else 1)
	_body.rotation.z = lean + _tilt * PI * 0.5
	var squash: float = _flinch * 0.1
	_body.scale = Vector3(1.0 + squash, 1.0 - squash, 1.0 + squash)
	_body.position.y = floor_lift(_body_radius, _body_length, _body.rotation.z, _body.scale.x, _body.scale.y)
	# Invulnerable (getting up and just after): blink.
	if _invulnerable:
		_blink_time += delta
		_body.visible = fmod(_blink_time, 0.12) < 0.07
	else:
		_blink_time = 0.0
		_body.visible = true


func _place_shadow() -> void:
	if _shadow == null:
		return
	# Stay on the floor when the capsule jumps; shrink a little with height.
	_shadow.position.y = 0.016 - position.y
	var shrink: float = clampf(1.0 - position.y * 0.18, 0.35, 1.0)
	_shadow.scale = Vector3(shrink, 1.0, shrink * 0.7)

