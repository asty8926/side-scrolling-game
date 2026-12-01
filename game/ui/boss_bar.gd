class_name BossBar
extends CanvasLayer
## Boss HP gauge (docs/systems/09-dungeons.md): a wide bar at the top while a
## boss (a monster with a Stoic threshold) is alive. Like Elsword, its HP is
## split into stacked layers of different colors with an "x N" count of the
## layers left. View-only; reads the sim each tick.

@export var driver: SimDriver

## HP per layer. The Phoru King (30000 HP) shows 10 layers. # ours
const LAYER_HP: int = 3000
## Layer colors, cycling from the bottom layer up. # ours
const LAYER_COLORS: Array[Color] = [
	Color(0.85, 0.2, 0.2), Color(0.95, 0.55, 0.15), Color(0.9, 0.8, 0.2),
	Color(0.35, 0.8, 0.3), Color(0.25, 0.6, 0.95), Color(0.65, 0.35, 0.9),
]
const BAR_WIDTH: float = 640.0
const BAR_HEIGHT: float = 18.0

var _panel: Control
var _name: Label
var _count: Label
var _back: ColorRect
var _fill: ColorRect


func _ready() -> void:
	layer = 4
	_panel = Control.new()
	_panel.name = "Panel"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.offset_left = -BAR_WIDTH / 2.0
	_panel.offset_right = BAR_WIDTH / 2.0
	_panel.offset_top = 112.0
	_panel.offset_bottom = 112.0 + 26.0 + BAR_HEIGHT
	add_child(_panel)
	_name = Label.new()
	_name.name = "Name"
	_name.add_theme_font_size_override("font_size", 18)
	_name.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_name.add_theme_constant_override("outline_size", 6)
	_panel.add_child(_name)
	_count = Label.new()
	_count.name = "Count"
	_count.add_theme_font_size_override("font_size", 18)
	_count.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_count.add_theme_constant_override("outline_size", 6)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_count.size = Vector2(BAR_WIDTH, 24.0)
	_panel.add_child(_count)
	_back = ColorRect.new()
	_back.name = "Back"
	_back.position = Vector2(0.0, 26.0)
	_back.size = Vector2(BAR_WIDTH, BAR_HEIGHT)
	_panel.add_child(_back)
	_fill = ColorRect.new()
	_fill.name = "Fill"
	_fill.size = Vector2(BAR_WIDTH, BAR_HEIGHT)
	_back.add_child(_fill)
	visible = false
	if driver == null:
		return
	if not driver.is_node_ready():
		await driver.ready
	driver.ticked.connect(_on_ticked)
	_on_ticked(driver.world.tick)


## The boss fighter shown, or null (public for tests).
func boss() -> SimFighter:
	if driver == null or driver.world == null:
		return null
	for f: SimFighter in driver.world.fighters:
		if driver.world.is_monster(f) and not f.is_dead() and driver.world.characters[f.character].stoic_hits > 0:
			return f
	return null


## Layers left for `hp` (a partly full top layer counts), at least 0.
static func layers_left(hp: int) -> int:
	return ceili(float(maxi(hp, 0)) / LAYER_HP)


## Fill of the top layer, 0..1.
static func top_fill(hp: int) -> float:
	if hp <= 0:
		return 0.0
	var rest: int = hp % LAYER_HP
	return 1.0 if rest == 0 else float(rest) / LAYER_HP


## Color of layer `n` (1 = bottom).
static func layer_color(n: int) -> Color:
	return LAYER_COLORS[(maxi(n, 1) - 1) % LAYER_COLORS.size()]


## The text of the "x N" counter (public for tests).
func count_text() -> String:
	return _count.text


func _on_ticked(_tick: int) -> void:
	var f: SimFighter = boss()
	visible = f != null
	if f == null:
		return
	var data: CharacterData = driver.world.characters[f.character]
	var layers: int = layers_left(f.hp)
	_name.text = String(data.id).capitalize()
	_count.text = "x%d" % layers
	_fill.color = layer_color(layers)
	_fill.size.x = BAR_WIDTH * top_fill(f.hp)
	# The layer under the top one shows behind it; the last layer has a dark back.
	_back.color = layer_color(layers - 1) if layers > 1 else Color(0.1, 0.06, 0.06, 0.9)
