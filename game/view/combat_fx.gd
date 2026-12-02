class_name CombatFx
extends Node3D
## View-only hit sparks (styled per hit type), damage numbers, knockdown /
## down / death / respawn effects, dust puffs and dash trails. Finishing
## blows and boss kills also get a short flash, slower sparks, and a camera
## punch (the sim keeps ticking at 60 Hz; Engine.time_scale is never changed).
##
## Reads SimWorld.events and fighter positions after each tick. Never writes
## to the sim, and does not emit new sim events.

@export var driver: SimDriver
## Optional: punched on a finishing blow or boss death.
@export var camera: SideCamera
## Motion trail behind a running or sliding fighter. Off by default (t25u):
## it is kept for a future speed-pickup buff (Elsword's speed item from boxes
## and chests shows a whitish trail while the buff lasts). A pickup only has
## to set this to true, then back to false when the buff ends.
@export var show_dash_trail: bool = false
## Ghost color: slightly white, same transparency as before.
@export var dash_trail_color: Color = Color(0.92, 0.95, 1.0, 0.35)

const SPARK_DIRS: Array[Vector3] = [
	Vector3(0.55, 0.95, 0.12),
	Vector3(-0.40, 1.05, -0.10),
	Vector3(0.15, 1.20, 0.25),
	Vector3(-0.20, 0.70, -0.30),
	Vector3(0.70, 0.60, -0.08),
	Vector3(-0.65, 0.55, 0.18),
	Vector3(0.10, 0.50, 0.40),
	Vector3(-0.05, 1.10, -0.22),
]
const DUST_DIRS: Array[Vector3] = [
	Vector3(0.45, 0.35, 0.20),
	Vector3(-0.40, 0.30, -0.15),
	Vector3(0.10, 0.25, 0.35),
	Vector3(-0.15, 0.40, -0.30),
	Vector3(0.30, 0.20, -0.25),
]

## Spark look per hit kind (see spark_style).
const NORMAL_KICK_COLOR: Color = Color(1.0, 0.82, 0.35)
const NORMAL_ARROW_COLOR: Color = Color(0.65, 0.90, 1.0)
const KNOCKDOWN_COLOR: Color = Color(1.0, 0.42, 0.18)
const LAUNCH_COLOR: Color = Color(1.0, 0.97, 0.75)
const DOWN_HIT_COLOR: Color = Color(0.75, 0.70, 0.62)
const KNOCKDOWN_RING_COLOR: Color = Color(1.0, 0.55, 0.25, 0.8)
const DEATH_COLOR: Color = Color(0.72, 0.45, 1.0, 0.85)
const RESPAWN_COLOR: Color = Color(0.85, 0.95, 1.0, 0.6)

var _pieces: Array[FxPiece] = []
var _trail_ticks: Dictionary[int, int] = {}
## Screen darken during a Special Active or Awakening freeze (view only).
var _veil: ColorRect
## Brief flash on a finishing blow or boss kill (view only).
var _impact_flash: ColorRect
## Real-time seconds of slowed FX left (does not slow the sim).
var _slow_left: float = 0.0
const SLOW_SCALE: float = 0.4
const SLOW_TIME: float = 0.22
const BOSS_SLOW_TIME: float = 0.32
const FINISH_NUMBER_COLOR: Color = Color(1.0, 0.98, 0.82)
const IMPACT_FLASH_COLOR: Color = Color(1.0, 0.92, 0.75, 0.28)


func _ready() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 30
	layer.name = "BlackoutLayer"
	_veil = ColorRect.new()
	_veil.name = "BlackoutVeil"
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.color = Color(0.02, 0.02, 0.08, 0.0)
	layer.add_child(_veil)
	_impact_flash = ColorRect.new()
	_impact_flash.name = "ImpactFlash"
	_impact_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_impact_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_impact_flash.color = Color(1.0, 0.92, 0.75, 0.0)
	layer.add_child(_impact_flash)
	add_child(layer)
	if driver == null:
		return
	if not driver.is_node_ready():
		await driver.ready
	driver.ticked.connect(_on_ticked)


func _process(delta: float) -> void:
	_update_blackout_veil()
	_update_impact_flash(delta)
	var fx_delta: float = delta * SLOW_SCALE if _slow_left > 0.0 else delta
	if _slow_left > 0.0:
		_slow_left = maxf(0.0, _slow_left - delta)
	var remaining: Array[FxPiece] = []
	for piece: FxPiece in _pieces:
		if piece.advance(fx_delta):
			remaining.append(piece)
		else:
			piece.node.queue_free()
	_pieces = remaining


func _on_ticked(_tick: int) -> void:
	if driver != null:
		present(driver.world)
	_update_blackout_veil()


## Darkens the screen while a Special Active blackout or the Awakening freeze
## is running. Ordinary short hit-stop is left alone.
func _update_blackout_veil() -> void:
	if _veil == null:
		return
	var alpha: float = 0.0
	if driver != null and driver.world != null:
		if driver.world.skill_blackout_ticks > 0:
			alpha = 0.58
		else:
			for fighter: SimFighter in driver.world.fighters:
				if fighter.player >= 0 and fighter.is_awakened() and fighter.hitstop > 4:
					alpha = 0.58
					break
	_veil.color = Color(0.02, 0.02, 0.08, alpha)


## Spawns view FX for the events and trailing fighters in `world`.
func present(world: SimWorld) -> void:
	if world == null:
		return
	for event: SimEvent in world.events:
		match event.type:
			&"hit":
				_spawn_hit(world, event)
				if _is_finishing_hit(world, event):
					_play_finish(world, event.target)
			&"dash", &"land":
				_spawn_dust(world, event.actor)
			&"knockdown":
				_spawn_ring(world, event.actor, KNOCKDOWN_RING_COLOR, 1.0)
			&"down":
				_spawn_dust(world, event.actor, 1.6)
			&"death":
				var boss: bool = _is_boss(world, event.actor)
				_spawn_ring(world, event.actor, DEATH_COLOR, 2.0 if boss else 1.4)
				if boss:
					_play_finish(world, event.actor, true)
			&"respawn":
				_spawn_column(world, event.actor)
	for fighter: SimFighter in world.fighters:
		_maybe_trail(world, fighter)


func active_count() -> int:
	return _pieces.size()


func damage_labels() -> Array[Label3D]:
	var labels: Array[Label3D] = []
	for piece: FxPiece in _pieces:
		var label: Label3D = piece.node as Label3D
		if label != null:
			labels.append(label)
	return labels


func _spawn_hit(world: SimWorld, event: SimEvent) -> void:
	var target: SimFighter = _fighter_by_id(world, event.target)
	if target == null:
		return
	var height: float = _body_height(world)
	var origin: Vector3 = SimUnits.to_vector3(target.x, target.y) + Vector3(0.0, height * 0.62, 0.0)
	var style: SparkStyle = spark_style(event)
	var spark_color: Color = style.color
	var size: float = style.size
	var speed: float = style.speed
	var up: float = style.up
	for direction: Vector3 in SPARK_DIRS:
		var spark: MeshInstance3D = _box_bit(Vector3(0.10, 0.04, 0.04) * size, spark_color)
		spark.position = origin
		add_child(spark)
		var velocity: Vector3 = Vector3(direction.x * (1.0 - up), direction.y + up * 1.5, direction.z) * speed
		_pieces.append(FxPiece.new(spark, velocity, 14.0, 0.22 * style.life, spark_color, Vector3(1.0, 1.0, 1.0), Vector3(0.15, 0.15, 0.15)))
	if event.hit_type == MoveData.HitType.KNOCKDOWN and not event.on_down:
		_spawn_flash(origin, KNOCKDOWN_COLOR)
	if event.damage > 0:
		var finishing: bool = _is_finishing_hit(world, event)
		var label: Label3D = Label3D.new()
		label.name = "DamageNumber"
		label.text = str(event.damage)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.pixel_size = 0.008
		label.font_size = 92 if finishing else 64
		label.outline_size = 22 if finishing else 16
		label.modulate = FINISH_NUMBER_COLOR if finishing else Color(1.0, 0.92, 0.45)
		label.outline_modulate = Color(0.18, 0.08, 0.02, 0.9)
		var drift: float = 0.12 if finishing else 0.06
		label.position = origin + Vector3(drift * (1.0 if (event.target % 2) == 0 else -1.0), 0.45, 0.15)
		add_child(label)
		var life: float = 1.05 if finishing else 0.75
		var from_scale: Vector3 = Vector3(1.55, 1.55, 1.55) if finishing else Vector3(1.18, 1.18, 1.18)
		_pieces.append(FxPiece.new(label, Vector3(0.0, 1.85 if finishing else 1.6, 0.0), 0.0, life, label.modulate, from_scale, Vector3(0.7, 0.7, 0.7)))


## True when this hit brought the target to 0 HP (a finishing blow).
static func _is_finishing_hit(world: SimWorld, event: SimEvent) -> bool:
	if event.type != &"hit" or event.damage <= 0:
		return false
	var target: SimFighter = null
	for fighter: SimFighter in world.fighters:
		if fighter.id == event.target:
			target = fighter
			break
	return target != null and target.hp <= 0


static func _is_boss(world: SimWorld, actor_id: int) -> bool:
	for fighter: SimFighter in world.fighters:
		if fighter.id == actor_id and fighter.character >= 0 and fighter.character < world.characters.size():
			return world.characters[fighter.character].stoic_hits > 0
	return false


func _play_finish(world: SimWorld, _actor_id: int, boss: bool = false) -> void:
	_slow_left = maxf(_slow_left, BOSS_SLOW_TIME if boss else SLOW_TIME)
	if _impact_flash != null:
		_impact_flash.color = IMPACT_FLASH_COLOR
	if camera != null:
		camera.pulse_impact(&"boss" if boss else &"finish")
	if boss:
		_spawn_flash(_fighter_origin(world, _actor_id), DEATH_COLOR)


func _fighter_origin(world: SimWorld, actor_id: int) -> Vector3:
	var fighter: SimFighter = _fighter_by_id(world, actor_id)
	if fighter == null:
		return Vector3.ZERO
	return SimUnits.to_vector3(fighter.x, fighter.y) + Vector3(0.0, _body_height(world) * 0.62, 0.0)


func _update_impact_flash(delta: float) -> void:
	if _impact_flash == null:
		return
	var color: Color = _impact_flash.color
	if color.a <= 0.0:
		return
	color.a = maxf(0.0, color.a - delta * 2.2)
	_impact_flash.color = color


func slow_left() -> float:
	return _slow_left


## Spark look for a hit event (public for tests): color, size, speed, how
## much the sparks shoot upward (launches) and life multiplier.
##
## - NORMAL: small, kick gold or arrow blue;
## - KNOCKDOWN: bigger orange burst plus a flash;
## - LAUNCH: pale gold streaks shooting up;
## - a hit on a downed target (OTG): small grey sparks.
static func spark_style(event: SimEvent) -> SparkStyle:
	if event.on_down:
		return SparkStyle.new(&"down", DOWN_HIT_COLOR, 0.8, 4.0, 0.0, 0.8)
	match event.hit_type:
		MoveData.HitType.KNOCKDOWN:
			return SparkStyle.new(&"knockdown", KNOCKDOWN_COLOR, 1.8, 9.0, 0.0, 1.4)
		MoveData.HitType.LAUNCH:
			return SparkStyle.new(&"launch", LAUNCH_COLOR, 1.4, 8.0, 0.8, 1.3)
	var arrow: bool = String(event.move_id).contains("x")
	return SparkStyle.new(&"normal", NORMAL_ARROW_COLOR if arrow else NORMAL_KICK_COLOR, 1.0, 6.5, 0.0, 1.0)


func _spawn_flash(origin: Vector3, color: Color) -> void:
	var flash: MeshInstance3D = _box_bit(Vector3(0.5, 0.5, 0.05), color)
	flash.name = "KnockdownFlash"
	flash.position = origin + Vector3(0.0, 0.0, 0.2)
	add_child(flash)
	_pieces.append(FxPiece.new(flash, Vector3.ZERO, 0.0, 0.16, color, Vector3(0.6, 0.6, 1.0), Vector3(2.6, 2.6, 1.0)))


## A flat ring of bits on the floor around the fighter (knockdown, death).
func _spawn_ring(world: SimWorld, actor_id: int, color: Color, scale_by: float) -> void:
	var fighter: SimFighter = _fighter_by_id(world, actor_id)
	if fighter == null:
		return
	var origin: Vector3 = SimUnits.to_vector3(fighter.x, fighter.y) + Vector3(0.0, 0.1, 0.0)
	for i: int in 12:
		var angle: float = TAU * float(i) / 12.0
		var direction: Vector3 = Vector3(cos(angle), 0.25, sin(angle) * 0.6)
		var bit: MeshInstance3D = _box_bit(Vector3(0.14, 0.06, 0.14) * scale_by, color)
		bit.name = "RingBit"
		bit.position = origin
		add_child(bit)
		_pieces.append(FxPiece.new(bit, direction * 3.2 * scale_by, 1.5, 0.4 * scale_by, color, Vector3(1.0, 1.0, 1.0), Vector3(0.3, 0.3, 0.3)))


## A pale column rising where the fighter respawns.
func _spawn_column(world: SimWorld, actor_id: int) -> void:
	var fighter: SimFighter = _fighter_by_id(world, actor_id)
	if fighter == null:
		return
	var height: float = _body_height(world)
	var column: MeshInstance3D = _box_bit(Vector3(0.7, height * 1.4, 0.3), RESPAWN_COLOR)
	column.name = "RespawnColumn"
	column.position = SimUnits.to_vector3(fighter.x, fighter.y) + Vector3(0.0, height * 0.7, 0.0)
	add_child(column)
	_pieces.append(FxPiece.new(column, Vector3(0.0, 0.6, 0.0), 0.0, 0.5, RESPAWN_COLOR, Vector3(1.0, 1.0, 1.0), Vector3(0.2, 1.3, 0.2)))


func _spawn_dust(world: SimWorld, actor_id: int, scale_by: float = 1.0) -> void:
	var fighter: SimFighter = _fighter_by_id(world, actor_id)
	if fighter == null:
		return
	var origin: Vector3 = SimUnits.to_vector3(fighter.x, fighter.y) + Vector3(0.0, 0.06, 0.0)
	var color: Color = Color(0.55, 0.46, 0.32, 0.7)
	for direction: Vector3 in DUST_DIRS:
		var puff: MeshInstance3D = _box_bit(Vector3(0.22, 0.08, 0.18) * scale_by, color)
		puff.position = origin
		add_child(puff)
		_pieces.append(FxPiece.new(puff, direction * 1.8 * scale_by, 2.5, 0.35 * scale_by, color, Vector3(1.0, 1.0, 1.0), Vector3(2.2, 0.6, 2.2)))


func _maybe_trail(world: SimWorld, fighter: SimFighter) -> void:
	if not show_dash_trail or not _should_trail(world, fighter):
		_trail_ticks.erase(fighter.id)
		return
	var ticks: int = 0
	if _trail_ticks.has(fighter.id):
		ticks = _trail_ticks[fighter.id]
	ticks += 1
	_trail_ticks[fighter.id] = ticks
	if ticks % 2 != 0:
		return
	var height: float = _body_height(world)
	var color: Color = dash_trail_color
	var ghost: MeshInstance3D = MeshInstance3D.new()
	var capsule: CapsuleMesh = CapsuleMesh.new()
	capsule.height = height
	capsule.radius = minf(0.3, height * 0.25)
	capsule.material = _unshaded(color)
	ghost.mesh = capsule
	ghost.position = SimUnits.to_vector3(fighter.x, fighter.y) + Vector3(0.0, height * 0.5, 0.0)
	add_child(ghost)
	_pieces.append(FxPiece.new(ghost, Vector3.ZERO, 0.0, 0.18, color, Vector3(1.0, 1.0, 1.0), Vector3(0.7, 0.85, 0.7)))


func _should_trail(world: SimWorld, fighter: SimFighter) -> bool:
	if fighter.dash_dir != 0:
		return true
	var move: MoveData = SimCombat.current_move(world, fighter)
	if move != null and String(move.id).begins_with("ranger_dash"):
		return true
	return world.movement != null and absi(fighter.vx) >= (world.movement.dash_speed * 8) / 10


func _body_height(world: SimWorld) -> float:
	if world != null and world.movement != null:
		return SimUnits.to_meters(world.movement.height)
	return 1.4


func _fighter_by_id(world: SimWorld, id: int) -> SimFighter:
	for fighter: SimFighter in world.fighters:
		if fighter.id == id:
			return fighter
	return null


func _box_bit(size: Vector3, color: Color) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	mesh.material = _unshaded(color)
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	return instance


func _unshaded(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.disable_receive_shadows = true
	return material


class SparkStyle extends RefCounted:
	var kind: StringName
	var color: Color
	var size: float
	var speed: float
	var up: float
	var life: float

	func _init(style_kind: StringName, style_color: Color, style_size: float, style_speed: float, style_up: float, style_life: float) -> void:
		kind = style_kind
		color = style_color
		size = style_size
		speed = style_speed
		up = style_up
		life = style_life


class FxPiece extends RefCounted:
	var node: Node3D
	var velocity: Vector3
	var gravity: float
	var life: float
	var max_life: float
	var start_color: Color
	var start_scale: Vector3
	var end_scale: Vector3

	func _init(fx_node: Node3D, fx_velocity: Vector3, fx_gravity: float, fx_life: float, color: Color, from_scale: Vector3, to_scale: Vector3) -> void:
		node = fx_node
		velocity = fx_velocity
		gravity = fx_gravity
		life = fx_life
		max_life = fx_life
		start_color = color
		start_scale = from_scale
		end_scale = to_scale

	func advance(delta: float) -> bool:
		life -= delta
		if life <= 0.0 or node == null or not is_instance_valid(node):
			return false
		node.position += velocity * delta
		velocity.y -= gravity * delta
		var t: float = clampf(1.0 - life / max_life, 0.0, 1.0)
		node.scale = start_scale.lerp(end_scale, t)
		var fade: Color = start_color
		fade.a = start_color.a * (1.0 - t)
		var label: Label3D = node as Label3D
		if label != null:
			label.modulate = fade
		else:
			var mesh_instance: MeshInstance3D = node as MeshInstance3D
			if mesh_instance != null:
				var material: StandardMaterial3D = mesh_instance.mesh.surface_get_material(0) as StandardMaterial3D
				if material == null:
					material = mesh_instance.get_active_material(0) as StandardMaterial3D
				if material != null:
					material.albedo_color = fade
		return true
