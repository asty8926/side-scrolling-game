class_name ShopView
extends PanelContainer
## The shop window (docs/systems/11 "Shops"): the stock with prices, the ED
## counter, ↑/↓ to choose, Interact/Z to buy, the last row (or X) leaves.
## Every purchase is written to the save at once.

## Emitted when a visible shop closes (including an automatic slot-change close).
signal closed

## Empty: use SaveGame.default_path at open/buy time (so a character
## switch in town charges the new slot). Tests set a scratch path.
var save_path: String = ""
var shop: ShopData = null
var save: SaveGame = null
## Path the open shop loaded; if the active slot changes, the shop closes.
var _loaded_path: String = ""
var _selected: int = 0
var _title: Label
var _wallet: Label
var _list: Label
var _info: Label


func _init() -> void:
	name = "Shop"
	visible = false
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 0.5
	anchor_bottom = 0.5
	offset_left = -360.0
	offset_right = 360.0
	offset_top = -240.0
	offset_bottom = 200.0
	var rows: VBoxContainer = VBoxContainer.new()
	add_child(rows)
	_title = _label(rows, "Title", 28, Color(1.0, 0.86, 0.45))
	_wallet = _label(rows, "Wallet", 20, Color(0.95, 0.9, 0.6))
	_list = _label(rows, "Items", 22, Color(1, 1, 1))
	_info = _label(rows, "Info", 18, Color(0.8, 0.85, 0.9))
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.custom_minimum_size = Vector2(680, 50)
	var hint: Label = _label(rows, "Hint", 16, Color(0.75, 0.75, 0.8))
	hint.text = "%s / %s  -  choose     %s / Z  -  buy     X  -  leave" % [KeyLabel.for_action(&"up"), KeyLabel.for_action(&"down"), KeyLabel.for_action(&"interact")]



func _active_path() -> String:
	return save_path if save_path != "" else SaveGame.default_path


func is_open() -> bool:
	return visible


## The highlighted row: an item index, or items.size() for "Leave".
func selected() -> int:
	return _selected


func open(stock: ShopData) -> void:
	shop = stock
	_loaded_path = _active_path()
	save = SaveGame.load_from(_loaded_path)
	_selected = 0
	visible = true
	_refresh()


func close() -> void:
	var was_open: bool = visible
	visible = false
	shop = null
	_loaded_path = ""
	if was_open:
		closed.emit()


## Moves the highlight by `step`, wrapping over the items and "Leave".
func move(step: int) -> void:
	if not visible:
		return
	_selected = posmod(_selected + step, shop.items.size() + 1)
	_refresh()


## Buys the highlighted item, or leaves on the last row. Returns true when an
## item was bought (and saved).
func confirm() -> bool:
	if not visible:
		return false
	if _active_path() != _loaded_path:
		close()
		return false
	if _selected >= shop.items.size():
		close()
		return false
	# Reload so a hunt write that landed while the shop was open is kept.
	var latest: SaveGame = SaveGame.load_from(_active_path())
	if not latest.rejected:
		save = latest
	var item: ItemData = shop.items[_selected]
	var ed_before: int = save.ed
	var items_before: Dictionary[StringName, int] = save.items.duplicate()
	if not save.buy(item):
		_info.text = "Not enough ED for %s." % item.display_name
		return false
	var error: Error = save.save_to(_active_path())
	if error != OK:
		# Not saved, not bought: undo it so the window matches the save.
		save.ed = ed_before
		save.items = items_before
		push_warning("ShopView: cannot write %s (error %d)" % [_active_path(), error])
		_refresh()
		_info.text = "Could not save - %s was not bought." % item.display_name
		return false
	_refresh()
	_info.text = "Bought %s.  (you have %d)" % [item.display_name, save.items[item.id]]
	return true


## The list as shown, one row per line ("▶" marks the highlight).
func list_text() -> String:
	return _list.text


func _refresh() -> void:
	_title.text = shop.title
	_wallet.text = "ED  %d" % save.ed
	var rows: PackedStringArray = PackedStringArray()
	for i: int in shop.items.size():
		var item: ItemData = shop.items[i]
		rows.append("%s %-22s %6d ED" % ["▶" if i == _selected else "  ", item.display_name, item.price])
	rows.append("%s Leave" % ("▶" if _selected == shop.items.size() else "  "))
	_list.text = "\n".join(rows)
	_info.text = shop.items[_selected].description if _selected < shop.items.size() else ""


static func _label(parent: Control, id: String, font_size: int, color: Color) -> Label:
	var label: Label = Label.new()
	label.name = id
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _process(_delta: float) -> void:
	if visible and _loaded_path != "" and _active_path() != _loaded_path:
		close()
