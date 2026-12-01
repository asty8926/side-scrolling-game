class_name AuraView
extends Node3D
## Draws healing areas (SimWorld.auras, Perfect Storm's Aura of Nature): a
## translucent green disc on the floor with a soft column of light that
## pulses on every heal and fades in its last second. View only.

@export var driver: SimDriver

const COLOR: Color = Color(0.45, 1.0, 0.5, 0.28)

var _meshes: Dictionary[int, MeshInstance3D] = {}
var _time: float = 0.0


func _ready() -> void:
	if driver == null:
		return
	if not driver.is_node_ready():
		await driver.ready
	driver.ticked.connect(_on_ticked)
	_on_ticked(driver.world.tick)


## Meshes shown, by aura id (public for tests).
func shown_ids() -> Array[int]:
	var ids: Array[int] = []
	for id: int in _meshes:
		ids.append(id)
	ids.sort()
	return ids


func _on_ticked(_tick: int) -> void:
	var world: SimWorld = driver.world
	var alive: Dictionary[int, bool] = {}
	for aura: SimAura in world.auras:
		var shot: ProjectileData = world.aura_data(aura)
		if shot == null:
			continue
		alive[aura.id] = true
		var mesh: MeshInstance3D = _meshes.get(aura.id, null)
		if mesh == null:
			mesh = _build(aura.id, shot)
			_meshes[aura.id] = mesh
		_fit(mesh.mesh as CylinderMesh, shot)
		mesh.position = Vector3(SimUnits.to_meters(aura.x), SimUnits.to_meters(aura.y) + SimUnits.to_meters(shot.aura_height) / 2.0, 0.0)
		var material: StandardMaterial3D = mesh.material_override as StandardMaterial3D
		material.albedo_color.a = COLOR.a * clampf(aura.ticks_left / 60.0, 0.0, 1.0)
	for id: int in _meshes.keys():
		if not alive.has(id):
			_meshes[id].queue_free()
			_meshes.erase(id)


## The drawn column's (diameter, height) in meters (public for tests).
func mesh_size(id: int) -> Vector2:
	var column: CylinderMesh = _meshes[id].mesh as CylinderMesh
	return Vector2(column.top_radius * 2.0, column.height)


## Keeps the column the size of the healing area (a hot reload can change it).
func _fit(column: CylinderMesh, shot: ProjectileData) -> void:
	var radius: float = SimUnits.to_meters(shot.aura_width) / 2.0
	var height: float = SimUnits.to_meters(shot.aura_height)
	if not is_equal_approx(column.top_radius, radius) or not is_equal_approx(column.height, height):
		column.top_radius = radius
		column.bottom_radius = radius
		column.height = height


func _process(delta: float) -> void:
	_time += delta
	for id: int in _meshes:
		_meshes[id].rotation.y = _time * 0.8


func _build(id: int, shot: ProjectileData) -> MeshInstance3D:
	var column: CylinderMesh = CylinderMesh.new()
	_fit(column, shot)
	column.radial_segments = 24
	column.cap_top = false
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = COLOR
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mesh: MeshInstance3D = MeshInstance3D.new()
	mesh.name = "Aura%d" % id
	mesh.mesh = column
	mesh.material_override = material
	add_child(mesh)
	return mesh
