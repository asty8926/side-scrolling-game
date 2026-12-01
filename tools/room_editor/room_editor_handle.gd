@tool
class_name RoomEditorHandle
extends Node2D
## One draggable piece in the room editor (platform, monster, barrier, door or
## spawn). Drag it in the 2D view; RoomEditor reads its position back.

enum Kind { PLATFORM, MONSTER, BARRIER, DOOR, SPAWN }

@export var kind: Kind = Kind.PLATFORM:
	set(value):
		kind = value
		queue_redraw()
## Width in sub-units (platforms only; others draw a fixed marker).
@export_range(100, 20000, 100, "suffix:sub") var width_sub: int = 4000:
	set(value):
		width_sub = value
		queue_redraw()
## Thickness in sub-units (platforms only), kept so Save does not reset it.
@export_range(50, 2000, 50, "suffix:sub") var thickness_sub: int = 300:
	set(value):
		thickness_sub = value
		queue_redraw()
## The door's data (door handles only). Load copies the room's door here; a
## duplicated or new door handle needs one set in the inspector.
@export var door: DoorData
## The monster's data (monsters only).
@export var character: CharacterData:
	set(value):
		character = value
		queue_redraw()


func _draw() -> void:
	var px: float = RoomEditor.PX_PER_SUB
	match kind:
		Kind.PLATFORM:
			var w: float = width_sub * px
			draw_rect(Rect2(-w / 2.0, 0.0, w, thickness_sub * px), Color(0.75, 0.55, 0.3))
		Kind.MONSTER:
			draw_circle(Vector2(0.0, -40.0), 40.0, Color(0.9, 0.3, 0.3))
			_label(String(character.id) if character != null else "?", Vector2(-40.0, -90.0))
		Kind.BARRIER:
			draw_rect(Rect2(-25.0, -850.0, 50.0, 850.0), Color(1.0, 1.0, 1.0, 0.7))
		Kind.DOOR:
			draw_rect(Rect2(-60.0, -300.0, 120.0, 300.0), Color(0.55, 0.35, 0.2))
			_label("door", Vector2(-40.0, -320.0))
		Kind.SPAWN:
			draw_circle(Vector2(0.0, -40.0), 30.0, Color(0.3, 0.6, 1.0))
			_label("spawn", Vector2(-40.0, -90.0))


func _label(text: String, at: Vector2) -> void:
	draw_string(ThemeDB.fallback_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28)
