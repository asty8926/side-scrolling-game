class_name InputHistory
extends RefCounted
## Recent input frames of one player (ring buffer), part of the sim state.
##
## Queries:
## - double_tap(button, window): `>>` / `<<` detection.
## - buffered_press(button, buffer): a press up to `buffer` ticks old, reported
##   once then consumed.

## Frames kept. Windows and buffers must stay below this.
const CAPACITY: int = 64
## Longest single freeze (hit-stop or the Awakening freeze) the data may ask
## for. Press-free frozen frames fold together (mark_frozen), so this is a
## design bound, and MAX_FREEZE_TICKS + buffer_ticks stays below CAPACITY.
const MAX_FREEZE_TICKS: int = 32
## High bit of a frame's `_consumed` word (never a button bit): the frame
## was recorded on a frozen (hit-stop) tick. Frozen frames do not count
## toward a buffer's age, so a press made during a pause stays buffered with
## the ↑ / ↓ it was made with. Stored in the existing word, so the snapshot
## format does not change.
const FROZEN: int = 1 << 62
## Bits 48..57 of `_consumed`: how many more frozen ticks were folded into
## this frame (mark_frozen), so double_tap still measures real ticks.
const FOLD_SHIFT: int = 48
const FOLD_MAX: int = 1023
const FOLD_MASK: int = FOLD_MAX << FOLD_SHIFT
const _DIRECTIONS: int = InputFrame.LEFT | InputFrame.RIGHT | InputFrame.UP | InputFrame.DOWN

var _held: PackedInt64Array = PackedInt64Array()
var _pressed: PackedInt64Array = PackedInt64Array()
var _consumed: PackedInt64Array = PackedInt64Array()
## Index of the newest frame; -1 when empty.
var _head: int = -1
## Number of frames stored (<= CAPACITY).
var _count: int = 0


func _init() -> void:
	_held.resize(CAPACITY)
	_pressed.resize(CAPACITY)
	_consumed.resize(CAPACITY)


## Appends this tick's frame (one per tick, empty frames included).
func push(frame: InputFrame) -> void:
	_head = (_head + 1) % CAPACITY
	_held[_head] = frame.held
	_pressed[_head] = frame.pressed
	_consumed[_head] = 0
	_count = mini(_count + 1, CAPACITY)


## Buttons held in the newest frame.
## Frames stored (at most CAPACITY).
func size() -> int:
	return _count


func held_now() -> int:
	return _held[_head] if _count > 0 else 0


## Buttons pressed `ago` ticks back (0 = this tick). 0 outside the history.
func pressed_ago(ago: int) -> int:
	if ago < 0 or ago >= _count:
		return 0
	return _pressed[(_head - ago + CAPACITY) % CAPACITY]


## True on the tick where `button` is pressed for the 2nd time within
## `window_ticks` of the previous press. Holding never retriggers (no new press
## edge), and a 3rd quick press does not count again: presses pair up
## (2nd, 4th... in a chain of presses each within the window).
func double_tap(button: int, window_ticks: int) -> bool:
	if (pressed_ago(0) & button) == 0:
		return false
	var chain: int = 1
	var last: int = 0  # ticks back to the last press in the chain
	var ticks: int = 0  # ticks back to the frame at `ago`
	var ago: int = 1
	while ago < _count:
		ticks += _span(ago - 1)
		if ticks - last > window_ticks:
			break
		if (pressed_ago(ago) & button) != 0:
			chain += 1
			last = ticks
		ago += 1
	return chain % 2 == 0


## Sim ticks covered by the frame `ago` ticks back: 1, plus the frozen ticks
## folded into it. 0 when `ago` is outside the history. Public so the input
## strip can draw one column per simulation tick.
func span_ago(ago: int) -> int:
	if ago < 0 or ago >= _count:
		return 0
	return _span(ago)


func _span(ago: int) -> int:
	var index: int = (_head - ago + CAPACITY) % CAPACITY
	return 1 + ((_consumed[index] & FOLD_MASK) >> FOLD_SHIFT)


## True once if `button` was pressed within the last `buffer_ticks` ticks
## (0 = this tick only; frozen ticks do not count) and that press was not
## consumed yet. Consumes it.
func buffered_press(button: int, buffer_ticks: int) -> bool:
	return buffered_press_holding(button, 0, buffer_ticks)


## Like buffered_press, but only a press made while `held` was also held
## counts (↑ + Z for ZZZ↑Z). Consumes it.
func buffered_press_holding(button: int, held: int, buffer_ticks: int) -> bool:
	var ago: int = 0
	var age: int = 0  # live (not frozen) frames newer than the one looked at
	while age <= buffer_ticks and ago < _count:
		var index: int = (_head - ago + CAPACITY) % CAPACITY
		if (_pressed[index] & button) != 0 and (_consumed[index] & button) == 0 and (_held[index] & held) == held:
			_consumed[index] |= button
			return true
		if (_consumed[index] & FROZEN) == 0:
			age += 1
		ago += 1
	return false


## Marks the newest frame as recorded on a frozen (hit-stop) tick: it does
## not age buffered presses. A frozen frame whose presses are only
## directions folds into the previous frozen frame when that one has no
## attack or skill press either (newest held buttons kept, direction presses
## and consumes merged, folded ticks counted for double_tap). So a freeze of
## any length, or several in a row, only uses a history slot for frames with
## attack or skill presses, and an earlier press is never pushed out by
## direction input. Call it after this tick's input was read.
func mark_frozen() -> void:
	if _count == 0:
		return
	_consumed[_head] |= FROZEN
	if _count < 2 or (_pressed[_head] & ~_DIRECTIONS) != 0:
		return
	var previous: int = (_head - 1 + CAPACITY) % CAPACITY
	if (_consumed[previous] & FROZEN) == 0 or (_pressed[previous] & ~_DIRECTIONS) != 0:
		return
	_held[previous] = _held[_head]
	_pressed[previous] |= _pressed[_head]
	var folds: int = mini(FOLD_MAX, ((_consumed[previous] & FOLD_MASK) >> FOLD_SHIFT) + 1 + ((_consumed[_head] & FOLD_MASK) >> FOLD_SHIFT))
	_consumed[previous] = (_consumed[previous] & ~FOLD_MASK) | (_consumed[_head] & InputFrame.ALL_BUTTONS) | (folds << FOLD_SHIFT)
	_pressed[_head] = 0
	_held[_head] = 0
	_consumed[_head] = 0
	_head = previous
	_count -= 1


## Appends the state in a fixed order (oldest frame first) to `buf`.
func write_to(buf: StreamPeerBuffer) -> void:
	buf.put_32(_count)
	for i: int in _count:
		var index: int = (_head - (_count - 1 - i) + CAPACITY) % CAPACITY
		buf.put_64(_held[index])
		buf.put_64(_pressed[index])
		buf.put_64(_consumed[index])


## Reads what write_to wrote. Returns null on invalid data.
static func read_from(buf: StreamPeerBuffer) -> InputHistory:
	if buf.get_available_bytes() < 4:
		return null
	var count: int = buf.get_32()
	if count < 0 or count > CAPACITY or buf.get_available_bytes() < count * 3 * 8:
		return null
	var history: InputHistory = InputHistory.new()
	for i: int in count:
		history._head = i
		history._held[i] = buf.get_64()
		history._pressed[i] = buf.get_64()
		history._consumed[i] = buf.get_64()
	history._count = count
	return history
