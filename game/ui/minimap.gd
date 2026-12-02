class_name Minimap
extends CanvasLayer
## Dungeon minimap (docs/systems/09-dungeons.md), top right like Elsword's:
## the stage's floor and platforms, sub-room barriers (white while closed),
## the end door, monsters (red), drops (green) and the player (blue).
## View-only: it reads the sim each tick. Hidden outside dungeon stages.

@export var driver: SimDriver

## Map size on screen (pixels). # ours
const MAP_SIZE: Vector2 = Vector2(360.0, 90.0)
const MARGIN: float = 16.0
const PLAYER_COLOR: Color = Color(0.35, 0.7, 1.0)
const MONSTER_COLOR: Color = Color(1.0, 0.35, 0.3)
const BOSS_COLOR: Color = Color(1.0, 0.8, 0.2)
const PICKUP_COLOR: Color = Color(0.4, 1.0, 0.5)
const DOOR_COLOR: Color = Color(0.75, 0.5, 0.3)

var _map: Control


func _ready() -> void:
	layer = 4
	_map = Control.new()
	_map.name = "Map"
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map.anchor_left = 1.0
	_map.anchor_right = 1.0
	_map.offset_left = -MAP_SIZE.x - MARGIN
	_map.offset_right = -MARGIN
	_map.offset_top = MARGIN + 30.0
	_map.offset_bottom = MARGIN + 30.0 + MAP_SIZE.y
	_map.draw.connect(_draw_map)
	add_child(_map)
	visible = false
	if driver == null:
		return
	if not driver.is_node_ready():
		await driver.ready
	driver.ticked.connect(_on_ticked)
	_on_ticked(driver.world.tick)


func _on_ticked(_tick: int) -> void:
	visible = driver != null and SimSetup.is_dungeon(driver.setup) and driver.world.room != null
	if visible:
		_map.queue_redraw()


## Map position (pixels inside the map) of sim point (x, y).
func to_map(x: int, y: int) -> Vector2:
	var room: RoomLayout = driver.world.room
	var width: float = maxf(1.0, float(room.right - room.left))
	var height: float = maxf(1.0, float(room.top - room.floor_y))
	return Vector2((x - room.left) / width * MAP_SIZE.x, MAP_SIZE.y - (y - room.floor_y) / height * MAP_SIZE.y)


## What the map shows now, as [kind, sim x, sim y] (feet height; barriers sit
## on the floor) (public for tests):
## kinds are &"player", &"monster", &"boss", &"pickup", &"door", &"barrier".
func markers() -> Array[Array]:
	var out: Array[Array] = []
	var world: SimWorld = driver.world
	for i: int in world.room.barriers.size():
		if world.barrier_closed(i):
			out.append([&"barrier", world.room.barriers[i], world.room.floor_y])
	for f: SimFighter in world.fighters:
		if f.is_dead():
			continue
		var data: CharacterData = world.characters[f.character]
		if world.is_door(f):
			out.append([&"door", f.x, f.y])
		elif f.player != SimFighter.NO_PLAYER:
			out.append([&"player", f.x, f.y])
		elif data.stoic_hits > 0:
			out.append([&"boss", f.x, f.y])
		else:
			out.append([&"monster", f.x, f.y])
	for pickup: SimPickup in world.pickups:
		out.append([&"pickup", pickup.x, pickup.y])
	return out


func _draw_map() -> void:
	if driver == null or driver.world.room == null:
		return
	var world: SimWorld = driver.world
	var room: RoomLayout = world.room
	_map.draw_rect(Rect2(Vector2.ZERO, MAP_SIZE), Color(0.0, 0.0, 0.0, 0.45))
	_map.draw_rect(Rect2(Vector2.ZERO, MAP_SIZE), Color(1.0, 1.0, 1.0, 0.5), false, 1.0)
	_map.draw_line(to_map(room.left, room.floor_y), to_map(room.right, room.floor_y), Color(0.85, 0.85, 0.85), 2.0)
	var tier: int = room.tier_height(world.movement)
	for platform: RoomPlatform in room.platforms:
		var y: int = platform.top(room.floor_y, tier)
		_map.draw_line(to_map(platform.left(), y), to_map(platform.right(), y), Color(0.8, 0.6, 0.35), 2.0)
	for marker: Array in markers():
		var kind: StringName = marker[0]
		var x: int = marker[1]
		var y: int = marker[2]
		var at: Vector2 = to_map(x, y)
		match kind:
			&"barrier":
				_map.draw_line(Vector2(at.x, 4.0), Vector2(at.x, MAP_SIZE.y), Color(1.0, 1.0, 1.0, 0.9), 3.0)
			&"door":
				_map.draw_rect(Rect2(at.x - 4.0, at.y - 18.0, 8.0, 18.0), DOOR_COLOR)
			&"player":
				_map.draw_circle(at + Vector2(0.0, -5.0), 5.0, PLAYER_COLOR)
			&"boss":
				_map.draw_circle(at + Vector2(0.0, -7.0), 7.0, BOSS_COLOR)
			&"monster":
				_map.draw_circle(at + Vector2(0.0, -4.0), 4.0, MONSTER_COLOR)
			&"pickup":
				_map.draw_circle(at + Vector2(0.0, -3.0), 3.0, PICKUP_COLOR)
