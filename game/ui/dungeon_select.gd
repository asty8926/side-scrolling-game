class_name DungeonSelectView
extends PanelContainer
## Town gate dungeon list (docs/systems/09, 11): pick a dungeon, confirm to
## enter its first stage, or leave with X. View only; the sim stays paused
## while this is open, like a shop or a talk.

var _dungeons: Array[DungeonData] = []
var _selected: int = 0
var _title: Label
var _list: Label
var _info: Label


func _init() -> void:
	name = "DungeonSelect"
	visible = false
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 0.5
	anchor_bottom = 0.5
	offset_left = -400.0
	offset_right = 400.0
	offset_top = -220.0
	offset_bottom = 180.0
	var rows: VBoxContainer = VBoxContainer.new()
	add_child(rows)
	_title = _label(rows, "Title", 28, Color(1.0, 0.86, 0.45))
	_title.text = "Dungeon Select"
	_list = _label(rows, "List", 22, Color(1, 1, 1))
	_info = _label(rows, "Info", 18, Color(0.8, 0.85, 0.9))
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.custom_minimum_size = Vector2(760, 40)
	var hint: Label = _label(rows, "Hint", 16, Color(0.75, 0.75, 0.8))
	hint.text = "%s / %s  -  choose     %s / Z  -  enter     X  -  leave" % [
		KeyLabel.for_action(&"up"), KeyLabel.for_action(&"down"), KeyLabel.for_action(&"interact")
	]


func is_open() -> bool:
	return visible


## The highlighted dungeon index (public for tests).
func selected() -> int:
	return _selected


## The highlighted dungeon, or null when closed.
func current() -> DungeonData:
	if not visible or _selected < 0 or _selected >= _dungeons.size():
		return null
	return _dungeons[_selected]


func open(dungeons: Array[DungeonData]) -> void:
	_dungeons = dungeons
	_selected = 0
	visible = true
	_refresh()


func close() -> void:
	visible = false
	_dungeons = []


## Moves the highlight by `step`, wrapping around.
func move(step: int) -> void:
	if not visible or _dungeons.is_empty():
		return
	_selected = posmod(_selected + step, _dungeons.size())
	_refresh()


func _refresh() -> void:
	if _dungeons.is_empty():
		_list.text = "(no dungeons)"
		_info.text = ""
		return
	var text: String = ""
	for i: int in _dungeons.size():
		var dungeon: DungeonData = _dungeons[i]
		text += "%s %s\n" % ["▶" if i == _selected else "  ", dungeon.display_name]
	_list.text = text.strip_edges()
	var shown: DungeonData = _dungeons[_selected]
	_info.text = "Recommended level %d     %d stages" % [shown.recommended_level, shown.stages.size()]


func _label(parent: Node, node_name: String, font_px: int, color: Color) -> Label:
	var label: Label = Label.new()
	label.name = node_name
	label.add_theme_font_size_override("font_size", font_px)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label
