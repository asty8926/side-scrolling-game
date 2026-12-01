class_name DoorView
extends Node3D
## Draws the stage door (a DoorData fighter): a stone frame with a wooden
## double door sized from its hurtbox. It looks dim and chained while locked
## (monsters left), rims gold once it can be hit, shakes and cracks as its
## HP drops, and bursts into planks when broken, leaving a white portal
## until the stage exit. View only; never writes to the sim.

@export var driver: SimDriver
@export var fighter_index: int = 0

## Shake on each hit, in seconds and meters. # ours
const SHAKE_SECONDS: float = 0.18
const SHAKE_METERS: float = 0.08
## HP fractions below which a crack appears. # ours
const CRACK_AT: Array[float] = [0.66, 0.33]

var _panels: Node3D
var _chains: Node3D
var _portal: MeshInstance3D
var _cracks: Array[MeshInstance3D] = []
var _debris: Array[MeshInstance3D] = []
var _debris_velocity: Array[Vector3] = []
var _panel_material: StandardMaterial3D
var _rim_material: StandardMaterial3D
var _last_hp: int = -1
var _shake_left: float = 0.0
var _broken: bool = false
var _locked: bool = true
var _width: float = 1.0
var _height: float = 2.0


func _ready() -> void:
	if driver == null:
		return
	if not driver.is_node_ready():
		await driver.ready
	_build()
	driver.ticked.connect(_on_ticked)
	_on_ticked(driver.world.tick)


func is_shown_locked() -> bool:
	return _locked


func is_shown_broken() -> bool:
	return _broken


## How many cracks show (public for tests).
func cracks_shown() -> int:
	var n: int = 0
	for crack: MeshInstance3D in _cracks:
		if crack.visible:
			n += 1
	return n


func _fighter() -> SimFighter:
	var fighters: Array[SimFighter] = driver.world.fighters
	return fighters[fighter_index] if fighter_index >= 0 and fighter_index < fighters.size() else null


func _on_ticked(_tick: int) -> void:
	var door: SimFighter = _fighter()
	if door == null:
		return
	var data: CharacterData = driver.world.characters[door.character]
	position = Vector3(SimUnits.to_meters(door.x), SimUnits.to_meters(door.y), -0.6)
	if _last_hp >= 0 and door.hp < _last_hp:
		_shake_left = SHAKE_SECONDS
	_last_hp = door.hp
	_locked = driver.world.door_locked(door)
	_chains.visible = _locked
	_rim_material.emission_energy_multiplier = 0.0 if _locked else 1.6
	var fraction: float = float(door.hp) / float(maxi(1, data.max_hp))
	_panel_material.albedo_color = Color(0.45, 0.30, 0.18).darkened(0.35 * (1.0 - fraction) + (0.3 if _locked else 0.0))
	for i: int in _cracks.size():
		_cracks[i].visible = fraction < CRACK_AT[i]
	if door.is_dead() and not _broken:
		_break()


func _process(delta: float) -> void:
	if _panels == null:
		return
	if _shake_left > 0.0:
		_shake_left -= delta
		_panels.position.x = SHAKE_METERS * sin(_shake_left * 90.0) * (_shake_left / SHAKE_SECONDS)
	else:
		_panels.position.x = 0.0
	for i: int in _debris.size():
		_debris_velocity[i].y -= 9.8 * delta
		_debris[i].position += _debris_velocity[i] * delta
		_debris[i].rotation.z += delta * 6.0
		_debris[i].visible = _debris[i].position.y > -1.0
	if _portal.visible:
		var material: StandardMaterial3D = (_portal.mesh as BoxMesh).material as StandardMaterial3D
		material.emission_energy_multiplier = 1.5 + 0.5 * sin(Time.get_ticks_msec() / 160.0)


func _break() -> void:
	_broken = true
	_panels.visible = false
	_chains.visible = false
	_portal.visible = true
	for i: int in 8:
		var plank: MeshInstance3D = _box(self, "Debris%d" % i, Vector3(0.12, _height * 0.22, 0.08), Vector3(0.0, _height * 0.5, 0.2), _panel_material)
		var side: float = -1.0 if i % 2 == 0 else 1.0
		_debris.append(plank)
		_debris_velocity.append(Vector3(side * (1.0 + 0.4 * float(i)), 3.0 + 0.5 * float(i % 3), 0.6))


func _build() -> void:
	var door: SimFighter = _fighter()
	if door == null:
		return
	var data: CharacterData = driver.world.characters[door.character]
	_width = SimUnits.to_meters(data.hurtbox.width)
	_height = SimUnits.to_meters(data.hurtbox.height)
	var stone: StandardMaterial3D = _material(Color(0.42, 0.40, 0.38))
	var pillar: float = 0.25 + 0.1 * _width
	_box(self, "PillarLeft", Vector3(pillar, _height + 0.3, 0.6), Vector3(-_width * 0.5 - pillar * 0.5, (_height + 0.3) * 0.5, 0.0), stone)
	_box(self, "PillarRight", Vector3(pillar, _height + 0.3, 0.6), Vector3(_width * 0.5 + pillar * 0.5, (_height + 0.3) * 0.5, 0.0), stone)
	_box(self, "Lintel", Vector3(_width + pillar * 2.0 + 0.2, 0.4, 0.7), Vector3(0.0, _height + 0.5, 0.0), stone)
	_rim_material = _material(Color(1.0, 0.82, 0.35))
	_rim_material.emission_enabled = true
	_rim_material.emission = Color(1.0, 0.78, 0.3)
	_box(self, "Rim", Vector3(_width + 0.08, 0.08, 0.66), Vector3(0.0, _height + 0.04, 0.0), _rim_material)
	_panels = Node3D.new()
	_panels.name = "Panels"
	add_child(_panels)
	_panel_material = _material(Color(0.45, 0.30, 0.18))
	for side: float in [-1.0, 1.0]:
		_box(_panels, "Leaf" + ("Left" if side < 0.0 else "Right"), Vector3(_width * 0.5 - 0.03, _height, 0.18), Vector3(side * _width * 0.25, _height * 0.5, 0.05), _panel_material)
	var iron: StandardMaterial3D = _material(Color(0.2, 0.2, 0.22))
	for band: float in [0.25, 0.75]:
		_box(_panels, "Band%d" % int(band * 100.0), Vector3(_width, 0.1, 0.22), Vector3(0.0, _height * band, 0.08), iron)
	for i: int in CRACK_AT.size():
		var crack: MeshInstance3D = _box(_panels, "Crack%d" % i, Vector3(0.05, _height * 0.45, 0.21), Vector3((-0.2 + 0.35 * float(i)) * _width, _height * (0.4 + 0.2 * float(i)), 0.09), _material(Color(0.08, 0.05, 0.03)))
		crack.rotation.z = 0.4 - 0.8 * float(i)
		crack.visible = false
		_cracks.append(crack)
	_chains = Node3D.new()
	_chains.name = "Chains"
	add_child(_chains)
	for slope: float in [-1.0, 1.0]:
		var chain: MeshInstance3D = _box(_chains, "Chain" + ("A" if slope < 0.0 else "B"), Vector3(_width * 1.15, 0.09, 0.1), Vector3(0.0, _height * 0.5, 0.2), iron)
		chain.rotation.z = slope * atan2(_height * 0.8, _width)
	var portal_material: StandardMaterial3D = _material(Color(0.95, 0.97, 1.0, 0.8))
	portal_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	portal_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	portal_material.emission_enabled = true
	portal_material.emission = Color(0.85, 0.93, 1.0)
	_portal = _box(self, "Portal", Vector3(_width - 0.1, _height - 0.1, 0.05), Vector3(0.0, _height * 0.5, 0.0), portal_material)
	_portal.visible = false


func _material(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.85
	return material


func _box(parent: Node, node_name: String, size: Vector3, center: Vector3, material: Material) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.position = center
	parent.add_child(instance)
	return instance
