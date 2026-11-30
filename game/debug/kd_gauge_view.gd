class_name KdGaugeView
extends Node3D
## Debug builds only, F5: a KD gauge above every fighter that has one (read
## only). The bar fills with KD toward the current limit (the cap plus any
## fading launch bonus, shown as a lighter extension); it turns red when the
## next hit will knock down, and reads DOWN / GETTING UP while knocked down.

const BAR_WIDTH: float = 1.0
const BAR_HEIGHT: float = 0.09
const BACK_COLOR: Color = Color(0.05, 0.05, 0.07, 0.75)
const FILL_COLOR: Color = Color(1.0, 0.82, 0.3)
const FULL_COLOR: Color = Color(1.0, 0.25, 0.18)
const BONUS_COLOR: Color = Color(0.55, 0.85, 1.0, 0.7)

@export var driver: SimDriver

var _gauges: Array[Gauge] = []


func _ready() -> void:
	set_gauges_visible(false)


func _unhandled_input(event: InputEvent) -> void:
	if OS.is_debug_build() and event.is_action_pressed(&"debug_kd_gauge") and not event.is_echo():
		set_gauges_visible(not visible)


func set_gauges_visible(on: bool) -> void:
	visible = on and OS.is_debug_build()


func _process(_delta: float) -> void:
	if not visible or driver == null or driver.world == null:
		return
	refresh(driver.world)


## Fill ratio of `f`'s KD toward its current limit (0..1, public for tests).
static func fill_ratio(world: SimWorld, f: SimFighter) -> float:
	if f.character >= world.characters.size():
		return 0.0
	var limit: int = SimCombat.kd_limit(world.characters[f.character], f)
	return clampf(float(f.kd) / float(maxi(limit, 1)), 0.0, 1.0)


## The text under a fighter's gauge (public for tests).
static func caption(world: SimWorld, f: SimFighter) -> String:
	if f.character >= world.characters.size():
		return ""
	var data: CharacterData = world.characters[f.character]
	match f.down_state:
		SimFighter.DOWN_FALLING, SimFighter.DOWN_LYING:
			return "DOWN"
		SimFighter.GETTING_UP:
			return "GETTING UP"
		SimFighter.DEAD:
			return ""
	var limit: int = SimCombat.kd_limit(data, f)
	var text: String = "KD %d / %d" % [f.kd, limit]
	if limit > data.kd_cap:
		text += "  (+%d launch)" % (limit - data.kd_cap)
	if f.kd >= limit:
		text += "  NEXT HIT DOWN"
	return text


## Rebuilds the gauges from `world` (public for tests).
func refresh(world: SimWorld) -> void:
	while _gauges.size() < world.fighters.size():
		_gauges.append(Gauge.new(self))
	var height: float = SimUnits.to_meters(world.movement.height) if world.movement != null else 1.4
	for i: int in _gauges.size():
		var gauge: Gauge = _gauges[i]
		if i >= world.fighters.size() or world.fighters[i].is_dead():
			gauge.root.visible = false
			continue
		var f: SimFighter = world.fighters[i]
		gauge.root.visible = true
		gauge.root.position = SimUnits.to_vector3(f.x, f.y) + Vector3(0.0, height + 0.12, 0.4)
		var data: CharacterData = world.characters[f.character] if f.character < world.characters.size() else null
		var limit: int = SimCombat.kd_limit(data, f) if data != null else 1
		var cap_share: float = float(data.kd_cap) / float(maxi(limit, 1)) if data != null else 1.0
		var ratio: float = fill_ratio(world, f)
		gauge.set_fill(ratio, cap_share, f.kd >= limit or f.is_down())
		gauge.label.text = caption(world, f)


func gauge_count() -> int:
	return _gauges.size()


func gauge_label(index: int) -> Label3D:
	return _gauges[index].label


class Gauge extends RefCounted:
	var root: Node3D
	var fill: MeshInstance3D
	var bonus: MeshInstance3D
	var label: Label3D
	var _fill_material: StandardMaterial3D

	func _init(parent: Node3D) -> void:
		root = Node3D.new()
		root.name = "KdGauge"
		parent.add_child(root)
		root.add_child(_bar("Back", BAR_WIDTH + 0.04, BAR_HEIGHT + 0.04, BACK_COLOR, 0.0))
		bonus = _bar("Bonus", BAR_WIDTH, BAR_HEIGHT, BONUS_COLOR, 0.01)
		root.add_child(bonus)
		fill = _bar("Fill", BAR_WIDTH, BAR_HEIGHT, FILL_COLOR, 0.02)
		_fill_material = fill.mesh.surface_get_material(0) as StandardMaterial3D
		root.add_child(fill)
		label = Label3D.new()
		label.name = "Caption"
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.pixel_size = 0.006
		label.font_size = 26
		label.outline_size = 10
		label.position = Vector3(0.0, 0.16, 0.0)
		root.add_child(label)

	## `ratio` of the whole limit filled; the cap is `cap_share` of the bar
	## (the rest is the launch bonus).
	func set_fill(ratio: float, cap_share: float, full: bool) -> void:
		_place(fill, ratio)
		bonus.visible = cap_share < 0.999
		if bonus.visible:
			bonus.scale.x = maxf(0.001, 1.0 - cap_share)
			bonus.position.x = BAR_WIDTH * (cap_share - 0.5) + BAR_WIDTH * (1.0 - cap_share) * 0.5
		_fill_material.albedo_color = FULL_COLOR if full else FILL_COLOR

	static func _place(bar: MeshInstance3D, ratio: float) -> void:
		bar.visible = ratio > 0.0
		bar.scale.x = maxf(0.001, ratio)
		bar.position.x = -BAR_WIDTH * 0.5 + BAR_WIDTH * ratio * 0.5

	static func _bar(bar_name: String, width: float, height: float, color: Color, z: float) -> MeshInstance3D:
		var mesh: QuadMesh = QuadMesh.new()
		mesh.size = Vector2(width, height)
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.albedo_color = color
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.no_depth_test = true
		mesh.material = material
		var instance: MeshInstance3D = MeshInstance3D.new()
		instance.name = bar_name
		instance.mesh = mesh
		instance.position = Vector3(0.0, 0.0, z)
		return instance
