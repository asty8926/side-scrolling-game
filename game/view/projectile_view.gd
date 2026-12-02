class_name ProjectileView
extends Node3D
## Draws the projectiles (arrows) in flight as thin boxes, interpolated between
## the last two sim ticks by projectile id. Never writes to the sim.

@export var driver: SimDriver
@export var arrow_color: Color = Color(1.0, 0.2, 0.6)
## Skill arrows (Rail Stinger): bigger, glowing.
@export var skill_color: Color = Color(0.15, 0.7, 1.0)
## Monster shots (Slinger Phoru stones).
@export var stone_color: Color = Color(0.5, 0.47, 0.42)
## Apple Mong throws.
@export var apple_color: Color = Color(0.82, 0.18, 0.16)

## Projectile id -> [previous, current] positions in meters.
var _tracks: Dictionary[int, PackedVector3Array] = {}
var _meshes: Dictionary[int, MeshInstance3D] = {}
var _material: StandardMaterial3D
var _skill_material: StandardMaterial3D
var _stone_material: StandardMaterial3D
var _apple_material: StandardMaterial3D
## Projectile id -> look (&"arrow", &"skill", &"stone" or &"apple").
var _styles: Dictionary[int, StringName] = {}


func _ready() -> void:
	_material = StandardMaterial3D.new()
	_material.albedo_color = arrow_color
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_skill_material = StandardMaterial3D.new()
	_skill_material.albedo_color = skill_color
	_skill_material.emission_enabled = true
	_skill_material.emission = skill_color
	_skill_material.emission_energy_multiplier = 2.2
	_stone_material = StandardMaterial3D.new()
	_stone_material.albedo_color = stone_color
	_stone_material.roughness = 1.0
	_apple_material = StandardMaterial3D.new()
	_apple_material.albedo_color = apple_color
	_apple_material.roughness = 0.7
	if driver == null:
		return
	if not driver.is_node_ready():
		await driver.ready
	driver.ticked.connect(_on_ticked)
	_on_ticked(0)


## Number of arrows currently drawn.
func drawn_count() -> int:
	return _meshes.size()


## Multi-hit projectiles at least this fast are drawn as wind crescents.
const CRESCENT_MIN_SPEED: int = 20


## Look of a projectile in flight (public for tests): a monster's stone, a
## multi-hit tornado (Perfect Storm), a skill's big arrow, or a plain arrow.
static func style_of(world: SimWorld, projectile: SimProjectile) -> StringName:
	var shot: ProjectileData = SimCombat.projectile_data(world, projectile)
	if shot != null and shot.is_multi_hit():
		# A fast multi-hit wave is a wind crescent (Crescent Kick); a slow one
		# is a lingering tornado (Perfect Storm).
		return &"crescent" if shot.speed >= CRESCENT_MIN_SPEED else &"storm"
	for f: SimFighter in world.fighters:
		if f.id == projectile.owner and f.player == SimFighter.NO_PLAYER:
			var kind: StringName = world.characters[f.character].id if f.character < world.characters.size() else &""
			return &"apple" if kind == &"apple_mong" else &"stone"
	var moves: MoveSet = world.characters[projectile.character].moveset if projectile.character < world.characters.size() else null
	if moves != null and projectile.move >= 0 and projectile.move < moves.moves.size() and moves.moves[projectile.move].start == MoveData.Start.SKILL:
		return &"skill"
	return &"arrow"


## Looks of the projectiles drawn now, by id (public for tests).
func styles() -> Dictionary[int, StringName]:
	return _styles


func _process(delta: float) -> void:
	var fraction: float = SimDriver.view_fraction(driver)
	for id: int in _meshes:
		var track: PackedVector3Array = _tracks[id]
		_meshes[id].position = track[0].lerp(track[1], fraction)
		if _styles.get(id, &"arrow") in [&"stone", &"apple"]:
			_meshes[id].rotation.z -= delta * 14.0
		elif _styles.get(id, &"arrow") == &"storm":
			_meshes[id].rotation.y += delta * 9.0


func _on_ticked(_tick: int) -> void:
	var alive: Dictionary[int, bool] = {}
	for projectile: SimProjectile in driver.world.projectiles:
		var shot: ProjectileData = SimCombat.projectile_data(driver.world, projectile)
		if shot == null:
			continue
		alive[projectile.id] = true
		var now: Vector3 = SimUnits.to_vector3(projectile.x, projectile.y + shot.height / 2)
		if _meshes.has(projectile.id):
			_tracks[projectile.id] = PackedVector3Array([_tracks[projectile.id][1], now])
		else:
			var style: StringName = style_of(driver.world, projectile)
			var mesh: MeshInstance3D = _make_mesh(style, shot, projectile.dir)
			mesh.position = now
			_styles[projectile.id] = style
			add_child(mesh)
			_meshes[projectile.id] = mesh
			_tracks[projectile.id] = PackedVector3Array([now, now])
	for id: int in _meshes.keys():
		if not alive.has(id):
			_meshes[id].queue_free()
			_meshes.erase(id)
			_tracks.erase(id)
			_styles.erase(id)


## An open half-ring in the camera plane (XY), bulging toward `dir`: the
## crescent is thickest in front and tapers to points at the top and bottom.
static func crescent_mesh(reach: float, half_height: float, dir: int) -> ArrayMesh:
	var segments: int = 16
	var vertices: PackedVector3Array = PackedVector3Array()
	for i: int in segments + 1:
		var angle: float = -PI * 0.5 + PI * float(i) / float(segments)
		var taper: float = cos(angle)
		var outer: Vector3 = Vector3(cos(angle) * reach * float(dir), sin(angle) * half_height, 0.0)
		vertices.append(outer)
		vertices.append(outer * (1.0 - 0.35 * taper))
	var indices: PackedInt32Array = PackedInt32Array()
	for i: int in segments:
		var a: int = i * 2
		indices.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	var arc: ArrayMesh = ArrayMesh.new()
	arc.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return arc


func _make_mesh(style: StringName, shot: ProjectileData, dir: int) -> MeshInstance3D:
	var mesh: MeshInstance3D = MeshInstance3D.new()
	var width: float = SimUnits.to_meters(shot.width)
	var height: float = SimUnits.to_meters(shot.height)
	match style:
		&"stone", &"apple":
			var ball: SphereMesh = SphereMesh.new()
			ball.radius = minf(width, height) * 0.5
			ball.height = ball.radius * 2.0
			ball.radial_segments = 8
			ball.rings = 4
			mesh.mesh = ball
			mesh.material_override = _apple_material if style == &"apple" else _stone_material
		&"crescent":
			# A cutting wind crescent: a thin translucent arc standing upright,
			# facing the camera.
			mesh.mesh = crescent_mesh(width * 0.5, height * 0.5, dir)
			var cut: StandardMaterial3D = StandardMaterial3D.new()
			cut.albedo_color = Color(0.85, 1.0, 0.9, 0.6)
			cut.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			cut.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			cut.cull_mode = BaseMaterial3D.CULL_DISABLED
			mesh.material_override = cut
		&"storm":
			# A spinning funnel of wind: a translucent green cone, wide at the
			# top, with two brighter rings.
			var funnel: CylinderMesh = CylinderMesh.new()
			funnel.top_radius = width * 0.5
			funnel.bottom_radius = width * 0.15
			funnel.height = height
			funnel.radial_segments = 12
			mesh.mesh = funnel
			var wind: StandardMaterial3D = StandardMaterial3D.new()
			wind.albedo_color = Color(0.45, 1.0, 0.55, 0.5)
			wind.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			wind.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			wind.cull_mode = BaseMaterial3D.CULL_DISABLED
			mesh.material_override = wind
			for i: int in 2:
				var ring: MeshInstance3D = MeshInstance3D.new()
				ring.name = "Ring%d" % i
				var torus: TorusMesh = TorusMesh.new()
				var r: float = lerpf(width * 0.2, width * 0.45, float(i + 1) / 3.0)
				torus.inner_radius = r * 0.85
				torus.outer_radius = r
				ring.mesh = torus
				var glow: StandardMaterial3D = StandardMaterial3D.new()
				glow.albedo_color = Color(0.85, 1.0, 0.85, 0.7)
				glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				ring.material_override = glow
				ring.position = Vector3(0.0, height * (-0.1 + 0.35 * float(i)), 0.0)
				mesh.add_child(ring)
		&"skill":
			# A thick glowing shaft with a fading trail behind it.
			var shaft: BoxMesh = BoxMesh.new()
			shaft.size = Vector3(width, height * 0.7, 0.2)
			mesh.mesh = shaft
			mesh.material_override = _skill_material
			var trail: MeshInstance3D = MeshInstance3D.new()
			trail.name = "Trail"
			var ribbon: BoxMesh = BoxMesh.new()
			ribbon.size = Vector3(width * 1.6, height * 0.25, 0.06)
			trail.mesh = ribbon
			var fade: StandardMaterial3D = StandardMaterial3D.new()
			fade.albedo_color = Color(skill_color, 0.35)
			fade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			fade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			trail.material_override = fade
			trail.position = Vector3(-float(dir) * width * 1.2, 0.0, 0.0)
			mesh.add_child(trail)
		_:
			var box: BoxMesh = BoxMesh.new()
			box.size = Vector3(width, height, 0.08)
			mesh.mesh = box
			mesh.material_override = _material
	return mesh
