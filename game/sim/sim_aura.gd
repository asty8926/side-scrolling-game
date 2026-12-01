class_name SimAura
extends RefCounted
## A healing area left on the floor (integer state only): Perfect Storm's
## Aura of Nature. Its size and healing are read from the projectile that left
## it: characters[character].moveset.moves[move].projectiles[index].

## Ints in snapshot order.
const FIELD_COUNT: int = 8

var id: int = 0
## Fighter id of the caster.
var owner: int = 0
var character: int = 0
var move: int = 0
var index: int = 0
## Center x and floor y.
var x: int = 0
var y: int = 0
var ticks_left: int = 0


func write_to(buf: StreamPeerBuffer) -> void:
	for value: int in [id, owner, character, move, index, x, y, ticks_left]:
		buf.put_64(value)


static func read_from(buf: StreamPeerBuffer) -> SimAura:
	if buf.get_available_bytes() < FIELD_COUNT * 8:
		return null
	var a: SimAura = SimAura.new()
	a.id = buf.get_64()
	a.owner = buf.get_64()
	a.character = buf.get_64()
	a.move = buf.get_64()
	a.index = buf.get_64()
	a.x = buf.get_64()
	a.y = buf.get_64()
	a.ticks_left = buf.get_64()
	if a.id <= 0 or a.character < 0 or a.move < 0 or a.index < 0 or a.ticks_left < 1:
		return null
	return a
