class_name ResultsScreen
extends Control
## End-of-dungeon results (docs/systems/09-dungeons.md "Rank"): clear time,
## max combo, technique and hits taken, each with a letter, and the overall
## rank. Physical Z, Enter or Space continues. View only.

signal continued

const RULES_PATH: String = "res://data/rank/dungeon_rank.tres"
const LETTER_COLORS: Array[Color] = [
	Color(1.0, 0.82, 0.25), Color(1.0, 0.9, 0.45), Color(0.6, 0.9, 1.0),
	Color(0.7, 1.0, 0.7), Color(0.85, 0.85, 0.85), Color(0.75, 0.6, 0.6),
]

var rules: RankRules
## Where the progress is saved ("" = do not save, e.g. tests that only look).
var save_path: String = SaveGame.default_path
## Whether this run beat the saved best rank or time.
var new_best: bool = false
var letters: Array[int] = []
var overall: int = RankRules.LETTERS.size() - 1
var _rows: VBoxContainer


## Fills the screen from `run` (null = an empty run).
func show_run(run: DungeonRun) -> void:
	if rules == null:
		rules = load(RULES_PATH) as RankRules
	if rules == null:
		push_error("ResultsScreen: cannot load %s" % RULES_PATH)
		return
	if run == null:
		run = DungeonRun.new()
	letters = rules.grade(run)
	overall = rules.overall(letters)
	_build()
	_row("Clear time", "%d:%02d" % [run.seconds() / 60, run.seconds() % 60], letters[3])
	_row("Max combo", str(run.max_combo), letters[0])
	_row("Technique", str(run.technique), letters[1])
	_row("Hits taken", str(run.hits_taken), letters[2])
	var rank: Label = _label("RANK  %s" % RankRules.LETTERS[overall], 56, LETTER_COLORS[overall])
	rank.name = "Rank"
	_rows.add_child(rank)
	if save_path != "":
		var save: SaveGame = SaveGame.load_from(save_path)
		var payout: int = rules.clear_payout(overall)
		new_best = save.record_clear(overall, run.ticks, payout)
		var clear_gain: int = Progression.clear_exp(overall)
		var start_level: int = save.level
		var kill_gain: int = 0
		if ProgressTracker.has_run():
			start_level = ProgressTracker.run_start_level
			kill_gain = ProgressTracker.run_kill_exp
		var exp_gain: int = kill_gain + clear_gain
		Progression.grant(save, clear_gain)
		var levels: int = save.level - start_level
		var saved: bool = save.save_to(save_path) == OK
		if not saved:
			push_warning("ResultsScreen: cannot write %s" % save_path)
		var best_text: String = ("NEW BEST!  " if new_best else "Best  ") + save.best_text() + "   (clears: %d)" % save.clears
		if not saved:
			best_text += "  -  NOT SAVED (could not write the save file)"
		var best: Label = _label(best_text, 22, (Color(1.0, 0.86, 0.38) if new_best else Color(0.85, 0.85, 0.9)) if saved else Color(1.0, 0.45, 0.4))
		best.name = "Best"
		_rows.add_child(best)
		var earned_text: String = "+%d ED   (wallet %d)" % [payout, save.ed] if saved else "+%d ED  -  NOT SAVED (could not write the save file)" % payout
		var earned: Label = _label(earned_text, 20, Color(0.95, 0.9, 0.6) if saved else Color(1.0, 0.45, 0.4))
		earned.name = "Earned"
		_rows.add_child(earned)
		var exp_text: String = "+%d EXP    Lv. %d" % [exp_gain, save.level]
		if levels > 0:
			exp_text += "  (level up!)"
		if not saved:
			exp_text += "  -  NOT SAVED (could not write the save file)"
		var exp_line: Label = _label(exp_text, 20, Color(0.9, 0.86, 0.7) if saved else Color(1.0, 0.45, 0.4))
		exp_line.name = "ExpGained"
		_rows.add_child(exp_line)
		ProgressTracker.reset_run()
	var hint: Label = _label("Z  -  continue", 20, Color(0.85, 0.85, 0.9))
	hint.name = "Hint"
	_rows.add_child(hint)
	visible = true


func overall_letter() -> String:
	return RankRules.LETTERS[overall]


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.physical_keycode in [KEY_Z, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		get_viewport().set_input_as_handled()
		visible = false
		continued.emit()


func _build() -> void:
	for child: Node in get_children():
		child.queue_free()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shade: ColorRect = ColorRect.new()
	shade.name = "Shade"
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.02, 0.02, 0.05, 0.72)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	_rows = VBoxContainer.new()
	_rows.name = "Rows"
	_rows.set_anchors_preset(Control.PRESET_CENTER)
	_rows.offset_left = -260
	_rows.offset_right = 260
	_rows.offset_top = -220
	_rows.offset_bottom = 220
	_rows.alignment = BoxContainer.ALIGNMENT_CENTER
	_rows.add_theme_constant_override("separation", 10)
	add_child(_rows)
	var title: Label = _label("DUNGEON CLEAR", 48, Color(1.0, 0.86, 0.38))
	title.name = "Title"
	_rows.add_child(title)


func _row(caption: String, value: String, letter: int) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = caption.replace(" ", "")
	var left: Label = _label(caption, 26, Color(0.92, 0.92, 0.95))
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.add_child(left)
	var middle: Label = _label(value, 26, Color(0.92, 0.92, 0.95))
	middle.custom_minimum_size = Vector2(120, 0)
	row.add_child(middle)
	var right: Label = _label(RankRules.LETTERS[letter], 30, LETTER_COLORS[letter])
	right.name = "Letter"
	right.custom_minimum_size = Vector2(70, 0)
	row.add_child(right)
	_rows.add_child(row)


func _label(text: String, font_size: int, color: Color) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.03, 0.03, 0.06, 0.95))
	label.add_theme_constant_override("outline_size", 8)
	return label
