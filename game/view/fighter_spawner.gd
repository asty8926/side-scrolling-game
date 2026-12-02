class_name FighterSpawner
extends Node3D
## Builds a view for every non-player fighter in the world: a MonsterView for
## SimAI monsters, a DoorView for the stage door, a FighterView with the KD
## readout for training dummies.
## Rooms differ in how many monsters they hold, so these are not fixed in
## main.tscn. View only; never writes to the sim.

@export var driver: SimDriver
@export var dummy_color: Color = Color(0.6, 0.6, 0.62, 1)
@export var dummy_nose_color: Color = Color(0.3, 0.3, 0.32, 1)
@export var monster_color: Color = Color(0.95, 0.7, 0.25, 1)
@export var monster_nose_color: Color = Color(0.45, 0.25, 0.1, 1)

## View size per monster kind (bosses read bigger; the sim hurtbox is set in data). # ours
const MONSTER_SCALES: Dictionary[StringName, float] = {
	&"tree_knight": 1.25,
	&"phoru_chief": 1.45,
	&"phoru_king": 1.9,
}
## Body colors per monster kind (others use monster_color). # ours
const MONSTER_COLORS: Dictionary[StringName, Color] = {
	&"thief_phoru": Color(0.62, 0.42, 0.85),
	&"slinger_phoru": Color(0.45, 0.78, 0.38),
	&"tree_knight": Color(0.32, 0.55, 0.28),
	&"apple_mong": Color(0.85, 0.28, 0.22),
	&"phoru_chief": Color(0.78, 0.22, 0.18),
	&"phoru_king": Color(0.92, 0.72, 0.2),
}


func _ready() -> void:
	if driver == null:
		return
	if not driver.is_node_ready():
		await driver.ready
	spawn()


## Adds the views (once per fighter index; safe to call again).
func spawn() -> void:
	var world: SimWorld = driver.world
	for i: int in world.fighters.size():
		var fighter: SimFighter = world.fighters[i]
		if fighter.player != SimFighter.NO_PLAYER or get_node_or_null("Fighter%d" % i) != null:
			continue
		if world.is_door(fighter):
			var door: DoorView = DoorView.new()
			door.name = "Fighter%d" % i
			door.driver = driver
			door.fighter_index = i
			add_child(door)
			continue
		var view: FighterView
		if world.is_monster(fighter):
			view = MonsterView.new()
			var kind: StringName = world.characters[fighter.character].id
			view.body_color = monster_color_of(kind)
			view.scale = Vector3.ONE * MONSTER_SCALES.get(kind, 1.0)
			view.nose_color = monster_nose_color
		else:
			view = FighterView.new()
			view.show_readout = true
			view.body_color = dummy_color
			view.nose_color = dummy_nose_color
		view.name = "Fighter%d" % i
		view.driver = driver
		view.fighter_index = i
		add_child(view)


func monster_color_of(id: StringName) -> Color:
	return MONSTER_COLORS.get(id, monster_color)


## The door view, or null (public for tests).
func door_view() -> DoorView:
	for child: Node in get_children():
		if child is DoorView:
			return child as DoorView
	return null


## The views built so far, in fighter order (public for tests).
func views() -> Array[FighterView]:
	var out: Array[FighterView] = []
	for child: Node in get_children():
		if child is FighterView:
			out.append(child as FighterView)
	return out
