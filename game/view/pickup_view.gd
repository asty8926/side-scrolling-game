class_name PickupView
extends Node3D
## Draws dropped recovery items (SimWorld.pickups): food as a small
## egg-like shape, fruit as a sphere, in the item's color, bobbing and
## spinning over the floor with a soft glow. View only; never writes to the sim.

@export var driver: SimDriver

## Bob height (m) and speed. # ours
const BOB_METERS: float = 0.08
const BOB_SPEED: float = 4.0

var _meshes: Dictionary[int, MeshInstance3D] = {}
var _time: float = 0.0


func _ready() -> void:
	if driver == null:
		return
	if not driver.is_node_ready():
		await driver.ready
	driver.ticked.connect(_on_ticked)
	_on_ticked(driver.world.tick)


## Meshes shown, by pickup id (public for tests).
func shown_ids() -> Array[int]:
	var ids: Array[int] = []
	for id: int in _meshes:
		ids.append(id)
	ids.sort()
	return ids


func _on_ticked(_tick: int) -> void:
	var world: SimWorld = driver.world
	var alive: Dictionary[int, bool] = {}
	for pickup: SimPickup in world.pickups:
		alive[pickup.id] = true
		var mesh: MeshInstance3D = _meshes.get(pickup.id, null)
		if mesh == null:
			var data: PickupData = world.pickup_data(pickup)
			if data == null:
				continue
			mesh = _build(pickup.id, data)
			_meshes[pickup.id] = mesh
		mesh.set_meta(&"base", Vector3(SimUnits.to_meters(pickup.x), SimUnits.to_meters(pickup.y) + 0.28, 0.2))
		# Blink in the last 3 seconds before it vanishes.
		mesh.visible = pickup.ticks_left > 180 or (pickup.ticks_left / 8) % 2 == 0
	for id: int in _meshes.keys():
		if not alive.has(id):
			_meshes[id].queue_free()
			_meshes.erase(id)


func _process(delta: float) -> void:
	_time += delta
	for id: int in _meshes:
		var mesh: MeshInstance3D = _meshes[id]
		var base: Vector3 = mesh.get_meta(&"base", mesh.position)
		mesh.position = base + Vector3(0.0, BOB_METERS * sin(_time * BOB_SPEED + float(id)), 0.0)
		mesh.rotation.y = _time * 1.5


func _build(id: int, data: PickupData) -> MeshInstance3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = data.color
	material.emission_enabled = true
	material.emission = data.color
	material.emission_energy_multiplier = 0.35
	material.roughness = 0.5
	var sphere: SphereMesh = SphereMesh.new()
	if data.kind == PickupData.Kind.HP_PERCENT:
		sphere.radius = 0.17
		sphere.height = 0.44  # egg-like food
	else:
		sphere.radius = 0.2
		sphere.height = 0.4  # round fruit
	sphere.material = material
	var mesh: MeshInstance3D = MeshInstance3D.new()
	mesh.name = "Pickup%d" % id
	mesh.mesh = sphere
	add_child(mesh)
	return mesh
