class_name SimPickup
extends RefCounted
## A dropped recovery item on the floor (integer state only). Its effect is
## read from the dropping monster's data: characters[character].drops[index].

## Ints in snapshot order.
const FIELD_COUNT: int = 6

var id: int = 0
var character: int = 0
var index: int = 0
## Center x and bottom y.
var x: int = 0
var y: int = 0
var ticks_left: int = 0


func write_to(buf: StreamPeerBuffer) -> void:
	for value: int in [id, character, index, x, y, ticks_left]:
		buf.put_64(value)


static func read_from(buf: StreamPeerBuffer) -> SimPickup:
	if buf.get_available_bytes() < FIELD_COUNT * 8:
		return null
	var p: SimPickup = SimPickup.new()
	p.id = buf.get_64()
	p.character = buf.get_64()
	p.index = buf.get_64()
	p.x = buf.get_64()
	p.y = buf.get_64()
	p.ticks_left = buf.get_64()
	if p.id <= 0 or p.character < 0 or p.index < 0 or p.ticks_left < 1:
		return null
	return p
