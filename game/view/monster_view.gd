class_name MonsterView
extends FighterView
## FighterView for a monster: glows red during its attack's wind-up (the
## telegraph), and shows a red outline while a Super Armor move plays (ElWiki:
## "often indicated by a red outline"); like every FighterView it disappears
## while dead. View only; never writes to the sim.

## Color the body pulses toward during the telegraph.
@export var telegraph_color: Color = Color(1.0, 0.15, 0.1)

var _telegraph: float = 0.0
var _dead: bool = false
var _armor_shell: MeshInstance3D


## 0..1: how far into the current attack's wind-up (0 when not winding up).
func telegraph_amount() -> float:
	return _telegraph


func is_shown_dead() -> bool:
	return _dead


## True while the red Super Armor outline shows (public for tests).
func is_shown_armored() -> bool:
	return _armor_shell != null and _armor_shell.visible


func _on_ticked(tick: int) -> void:
	super(tick)
	var fighters: Array[SimFighter] = driver.world.fighters
	if fighter_index < 0 or fighter_index >= fighters.size():
		return
	var fighter: SimFighter = fighters[fighter_index]
	_dead = fighter.is_dead()
	_telegraph = telegraph_of(driver.world, fighter)
	if _armor_shell != null:
		var move: MoveData = SimCombat.current_move(driver.world, fighter)
		_armor_shell.visible = not _dead and move != null and move.super_armor


## Wind-up progress of `fighter`'s current move (public for tests).
static func telegraph_of(world: SimWorld, fighter: SimFighter) -> float:
	var move: MoveData = SimCombat.current_move(world, fighter)
	if move == null or move.startup <= 0 or SimCombat.phase_at(move, fighter.move_tick) != SimCombat.Phase.STARTUP:
		return 0.0
	return clampf(float(fighter.move_tick + 1) / float(move.startup), 0.0, 1.0)


## Phoru-style placeholder features on top of the capsule: two ears and two
## eyes, so monsters read as creatures, not as players. View only.
func _build_placeholder() -> void:
	super()
	var height: float = body_height()
	var radius: float = minf(0.3, height * 0.25)
	var ear_material: StandardMaterial3D = _material(body_color.darkened(0.15))
	for side: float in [-1.0, 1.0]:
		var ear: MeshInstance3D = MeshInstance3D.new()
		ear.name = "EarLeft" if side < 0.0 else "EarRight"
		var prism: PrismMesh = PrismMesh.new()
		prism.size = Vector3(0.22, 0.34, 0.12)
		prism.material = ear_material
		ear.mesh = prism
		ear.position = Vector3(-0.02, height + 0.08, side * radius * 0.55)
		ear.rotation.x = side * 0.25
		_body.add_child(ear)
		var eye: MeshInstance3D = MeshInstance3D.new()
		eye.name = "EyeLeft" if side < 0.0 else "EyeRight"
		var ball: SphereMesh = SphereMesh.new()
		ball.radius = 0.055
		ball.height = 0.11
		ball.material = _material(Color(0.08, 0.06, 0.05))
		eye.mesh = ball
		eye.position = Vector3(radius * 0.92, height * 0.8, side * radius * 0.4)
		_body.add_child(eye)
	# Inverted hull: a slightly bigger capsule, back faces only, so it reads
	# as an outline around the body.
	var shell: CapsuleMesh = CapsuleMesh.new()
	shell.radius = _body_radius + 0.05
	shell.height = _body_length + 0.1
	var outline: StandardMaterial3D = StandardMaterial3D.new()
	outline.albedo_color = Color(1.0, 0.1, 0.05)
	outline.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	outline.cull_mode = BaseMaterial3D.CULL_FRONT
	shell.material = outline
	_armor_shell = MeshInstance3D.new()
	_armor_shell.name = "SuperArmor"
	_armor_shell.mesh = shell
	_armor_shell.position = Vector3(0.0, _body_length * 0.5, 0.0)
	_armor_shell.visible = false
	_body.add_child(_armor_shell)


func _update_feel(delta: float) -> void:
	super(delta)
	if _body_material == null or _telegraph <= 0.0:
		return
	# Pulse faster as the scratch gets close.
	var pulse: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.001 * (8.0 + 16.0 * _telegraph))
	var amount: float = clampf(_telegraph * (0.45 + 0.55 * pulse), 0.0, 1.0)
	_body_material.albedo_color = _body_material.albedo_color.lerp(telegraph_color, amount)
	_body_material.emission_enabled = true
	_body_material.emission = telegraph_color * amount
	_body_material.emission_energy_multiplier = 1.2 * amount
