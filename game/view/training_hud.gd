class_name TrainingHud
extends CanvasLayer
## View-only training-room chrome: title, player HP / MP / combo, KO banner,
## hint plate.
## Reads fighter state after each tick and never writes to the sim.

@export var driver: SimDriver

var _hp_fill: ColorRect
var _hp_label: Label
var _exp_label: Label
var _mp_fill: ColorRect
var _mana_break_fill: ColorRect
var _nf_label: Label
var _awk_label: Label
var _mp_label: Label
var _ko_label: Label
## One label per skill key in use: "SkillLabel" (A), "SkillLabel2" (S), ...
var _skill_labels: Array[Label] = []
var _skill_panel: ColorRect
## Skill slot (0..3) -> ticks left on its red "not enough MP / cooling down" flash.
var _denied_ticks: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
const DENIED_FLASH_TICKS: int = 30
var _enemy_panel: ColorRect
var _enemy_fill: ColorRect
var _enemy_label: Label
## Fighter id of the enemy shown in the top bar (the last one the player hit
## or was hit by), and the ticks it stays shown.
var _enemy_id: int = -1
var _enemy_ticks: int = 0

## Ticks the enemy HP bar stays after the last exchange (4 s). # ours
const ENEMY_BAR_TICKS: int = 240
var _combo_label: Label
var _built: bool = false


func _ready() -> void:
	_build()
	if driver == null:
		return
	if not driver.is_node_ready():
		await driver.ready
	driver.ticked.connect(_on_ticked)
	_refresh()


func _on_ticked(_tick: int) -> void:
	_refresh()


func _build() -> void:
	if _built:
		return
	_built = true
	var title: Label = get_node_or_null("Title") as Label
	if title != null:
		title.text = room_title(driver.setup if driver != null else &"")
		title.add_theme_font_size_override("font_size", 28)
		title.add_theme_color_override("font_color", Color(0.93, 0.90, 0.82))
		title.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.04, 0.85))
		title.add_theme_constant_override("outline_size", 6)
	var hint: Label = get_node_or_null("InputHint") as Label
	if hint != null:
		var plate: StyleBoxFlat = StyleBoxFlat.new()
		plate.bg_color = Color(0.05, 0.06, 0.08, 0.62)
		plate.content_margin_left = 24
		plate.content_margin_right = 24
		plate.content_margin_top = 10
		plate.content_margin_bottom = 12
		hint.add_theme_stylebox_override("normal", plate)
		hint.add_theme_color_override("font_color", Color(0.86, 0.86, 0.82))
	var panel: ColorRect = ColorRect.new()
	panel.name = "PlayerPanel"
	panel.color = Color(0.05, 0.06, 0.08, 0.58)
	panel.position = Vector2(20, 56)
	panel.size = Vector2(320, 134)
	add_child(panel)
	var bar_back: ColorRect = ColorRect.new()
	bar_back.name = "HpBack"
	bar_back.color = Color(0.12, 0.10, 0.10, 0.9)
	bar_back.position = Vector2(10, 28)
	bar_back.size = Vector2(300, 14)
	panel.add_child(bar_back)
	_hp_fill = ColorRect.new()
	_hp_fill.name = "HpFill"
	_hp_fill.color = Color(0.30, 0.78, 0.45)
	_hp_fill.position = Vector2.ZERO
	_hp_fill.size = Vector2(300, 14)
	bar_back.add_child(_hp_fill)
	_hp_label = Label.new()
	_hp_label.name = "HpLabel"
	_hp_label.position = Vector2(10, 4)
	_hp_label.size = Vector2(300, 22)
	_hp_label.add_theme_font_size_override("font_size", 16)
	_hp_label.add_theme_color_override("font_color", Color(0.92, 0.92, 0.88))
	panel.add_child(_hp_label)
	var mp_back: ColorRect = ColorRect.new()
	mp_back.name = "MpBack"
	mp_back.color = Color(0.08, 0.09, 0.14, 0.9)
	mp_back.position = Vector2(10, 70)
	mp_back.size = Vector2(300, 10)
	panel.add_child(mp_back)
	_mp_fill = ColorRect.new()
	_mp_fill.name = "MpFill"
	_mp_fill.color = Color(0.30, 0.55, 1.0)
	_mp_fill.size = Vector2(0, 10)
	mp_back.add_child(_mp_fill)
	# Mana Break charge: a green bar inside the MP bar (ElWiki).
	_mana_break_fill = ColorRect.new()
	_mana_break_fill.name = "ManaBreakFill"
	_mana_break_fill.color = Color(0.35, 1.0, 0.45, 0.85)
	_mana_break_fill.size = Vector2(0, 10)
	mp_back.add_child(_mana_break_fill)
	# Classic look: the MP bar in 3 segments of 100 (docs/systems/08).
	for i: int in [1, 2]:
		var tick: ColorRect = ColorRect.new()
		tick.name = "MpTick%d" % i
		tick.color = Color(0.02, 0.02, 0.04, 0.9)
		tick.position = Vector2(100.0 * i - 1.0, 0)
		tick.size = Vector2(2, 10)
		mp_back.add_child(tick)
	_mp_label = Label.new()
	_mp_label.name = "MpLabel"
	_mp_label.position = Vector2(10, 46)
	_mp_label.size = Vector2(300, 22)
	_mp_label.add_theme_font_size_override("font_size", 14)
	_mp_label.add_theme_color_override("font_color", Color(0.75, 0.84, 1.0))
	panel.add_child(_mp_label)
	_exp_label = Label.new()
	_exp_label.name = "ExpLabel"
	_exp_label.position = Vector2(10, 82)
	_exp_label.size = Vector2(150, 22)
	_exp_label.add_theme_font_size_override("font_size", 14)
	_exp_label.add_theme_color_override("font_color", Color(0.9, 0.86, 0.7))
	panel.add_child(_exp_label)
	# Nature's Force orbs under the MP bar's right end (docs/systems/07).
	_nf_label = Label.new()
	_nf_label.name = "NfLabel"
	_nf_label.position = Vector2(160, 82)
	_nf_label.size = Vector2(150, 22)
	_nf_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_nf_label.add_theme_font_size_override("font_size", 14)
	_nf_label.add_theme_color_override("font_color", Color(0.55, 1.0, 0.55))
	panel.add_child(_nf_label)
	# Awakening beads and charge, or the time left (docs/systems/06).
	_awk_label = Label.new()
	_awk_label.name = "AwkLabel"
	_awk_label.position = Vector2(140, 4)
	_awk_label.size = Vector2(170, 22)
	_awk_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_awk_label.add_theme_font_size_override("font_size", 14)
	_awk_label.add_theme_color_override("font_color", Color(1.0, 0.75, 0.35))
	panel.add_child(_awk_label)
	_skill_panel = panel
	for slot: int in SimFighter.SKILL_SLOTS:
		var label: Label = Label.new()
		label.name = "SkillLabel" if slot == 0 else "SkillLabel%d" % (slot + 1)
		label.position = Vector2(10, 104 + 20 * slot)
		label.size = Vector2(300, 22)
		label.add_theme_font_size_override("font_size", 14)
		label.visible = false
		panel.add_child(label)
		_skill_labels.append(label)
	_ko_label = Label.new()
	_ko_label.name = "KoLabel"
	_ko_label.anchor_left = 0.5
	_ko_label.anchor_right = 0.5
	_ko_label.anchor_top = 0.35
	_ko_label.offset_left = -300
	_ko_label.offset_right = 300
	_ko_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ko_label.add_theme_font_size_override("font_size", 40)
	_ko_label.add_theme_color_override("font_color", Color(1.0, 0.42, 0.32))
	_ko_label.add_theme_color_override("font_outline_color", Color(0.1, 0.02, 0.02, 0.9))
	_ko_label.add_theme_constant_override("outline_size", 10)
	_ko_label.visible = false
	add_child(_ko_label)
	_enemy_panel = ColorRect.new()
	_enemy_panel.name = "EnemyPanel"
	_enemy_panel.color = Color(0.05, 0.06, 0.08, 0.58)
	_enemy_panel.anchor_left = 0.5
	_enemy_panel.anchor_right = 0.5
	_enemy_panel.offset_left = -220
	_enemy_panel.offset_right = 220
	_enemy_panel.offset_top = 16
	_enemy_panel.offset_bottom = 70
	_enemy_panel.visible = false
	add_child(_enemy_panel)
	_enemy_label = Label.new()
	_enemy_label.name = "EnemyLabel"
	_enemy_label.position = Vector2(10, 2)
	_enemy_label.size = Vector2(420, 22)
	_enemy_label.add_theme_font_size_override("font_size", 16)
	_enemy_label.add_theme_color_override("font_color", Color(0.95, 0.88, 0.80))
	_enemy_panel.add_child(_enemy_label)
	var enemy_back: ColorRect = ColorRect.new()
	enemy_back.name = "EnemyHpBack"
	enemy_back.color = Color(0.12, 0.08, 0.08, 0.9)
	enemy_back.position = Vector2(10, 28)
	enemy_back.size = Vector2(420, 16)
	_enemy_panel.add_child(enemy_back)
	_enemy_fill = ColorRect.new()
	_enemy_fill.name = "EnemyHpFill"
	_enemy_fill.color = Color(0.88, 0.25, 0.20)
	_enemy_fill.size = Vector2(420, 16)
	enemy_back.add_child(_enemy_fill)
	_combo_label = Label.new()
	_combo_label.name = "ComboLabel"
	_combo_label.position = Vector2(348, 56)
	_combo_label.size = Vector2(280, 36)
	_combo_label.add_theme_font_size_override("font_size", 26)
	_combo_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.35))
	_combo_label.add_theme_color_override("font_outline_color", Color(0.12, 0.06, 0.02, 0.9))
	_combo_label.add_theme_constant_override("outline_size", 8)
	_combo_label.visible = false
	add_child(_combo_label)


func _refresh() -> void:
	if driver == null or _hp_fill == null:
		return
	var fighters: Array[SimFighter] = driver.world.fighters
	if fighters.is_empty():
		return
	var fighter: SimFighter = fighters[0]
	var max_hp: int = _max_hp(driver.world, fighter)
	var ratio: float = clampf(float(fighter.hp) / float(maxi(max_hp, 1)), 0.0, 1.0)
	_hp_fill.size = Vector2(300.0 * ratio, 14.0)
	if ratio <= 0.25:
		_hp_fill.color = Color(0.86, 0.28, 0.22)
	elif ratio <= 0.5:
		_hp_fill.color = Color(0.90, 0.72, 0.22)
	else:
		_hp_fill.color = Color(0.30, 0.78, 0.45)
	_hp_label.text = "HP  %d / %d" % [fighter.hp, max_hp]
	_refresh_exp()
	var max_mp: int = _max_mp(driver.world, fighter)
	_mp_fill.size = Vector2(300.0 * clampf(float(fighter.mp_points()) / float(maxi(max_mp, 1)), 0.0, 1.0), 10.0)
	_mana_break_fill.size = Vector2(300.0 * clampf(float(fighter.mana_break) / float(maxi(max_mp * SimFighter.MP_UNIT, 1)), 0.0, 1.0), 10.0)
	_nf_label.text = nf_text(fighter.nf, _nf_max(driver.world, fighter))
	if fighter.character >= 0 and fighter.character < driver.world.characters.size():
		_awk_label.text = awk_text(fighter, driver.world.characters[fighter.character])
	_mp_label.text = "MP  %d / %d" % [fighter.mp_points(), max_mp]
	_refresh_skill(driver.world, fighter)
	_ko_label.visible = fighter.is_dead()
	if fighter.is_dead():
		_ko_label.text = ko_text(fighter)
	_refresh_enemy(driver.world, fighter)
	# Combo counts received hits, so the dummy holds the training combo, not the player.
	var combo: int = _target_combo(driver.world)
	if combo >= 2:
		_combo_label.text = "COMBO  %d" % combo
		_combo_label.visible = true
	else:
		_combo_label.visible = false


## "AWAKENED x3  27 s" while awakened, else "◆◆◇  40%" (beads, then the
## charge toward the next one); "" for characters that cannot awaken.
static func awk_text(f: SimFighter, data: CharacterData) -> String:
	if data.awk_max_beads <= 0:
		return ""
	if f.is_awakened():
		return "AWAKENED x%d  %d s" % [f.awk_stacks, ceili(f.awk_ticks / 60.0)]
	var beads: String = "◆".repeat(f.awk_beads) + "◇".repeat(maxi(0, data.awk_max_beads - f.awk_beads))
	if f.awk_beads >= data.awk_max_beads:
		return beads + "  Ctrl!"
	return "%s  %d%%" % [beads, f.awk_charge * 100 / data.awk_charge_per_bead]


## "NF  ●●○○○" (filled orbs first); "" for characters without NF.
static func nf_text(nf: int, nf_max: int) -> String:
	if nf_max <= 0:
		return ""
	return "NF  " + "●".repeat(clampi(nf, 0, nf_max)) + "○".repeat(nf_max - clampi(nf, 0, nf_max))


static func _nf_max(world: SimWorld, fighter: SimFighter) -> int:
	if fighter.character >= 0 and fighter.character < world.characters.size():
		return world.characters[fighter.character].nf_max
	return 0


static func _max_hp(world: SimWorld, fighter: SimFighter) -> int:
	if fighter.character >= 0 and fighter.character < world.characters.size():
		return world.characters[fighter.character].max_hp
	return maxi(fighter.hp, 1)


## Top bar: the enemy the player last hit (or was hit by), like Elsword's
## monster HP bar; it fades out ENEMY_BAR_TICKS after the last exchange.
func _refresh_exp() -> void:
	if _exp_label == null:
		return
	var save: SaveGame = SaveGame.current()
	var need: int = Progression.exp_to_next(save.level)
	var job: String = ""
	if ClassBook.is_first_job(save.class_id):
		job = "%s    " % ClassBook.label(save.class_id)
	if need <= 0:
		_exp_label.text = "%sLv. %d    MAX" % [job, save.level]
	else:
		_exp_label.text = "%sLv. %d    EXP  %d / %d" % [job, save.level, save.exp, need]


func _refresh_enemy(world: SimWorld, player: SimFighter) -> void:
	for event: SimEvent in world.events:
		if event.type != &"hit":
			continue
		var other: int = event.target if event.actor == player.id else (event.actor if event.target == player.id else -1)
		if other >= 0:
			_enemy_id = other
			_enemy_ticks = ENEMY_BAR_TICKS
	if _enemy_ticks > 0:
		_enemy_ticks -= 1
	var enemy: SimFighter = null
	for f: SimFighter in world.fighters:
		if f.id == _enemy_id:
			enemy = f
	_enemy_panel.visible = enemy != null and _enemy_ticks > 0
	if not _enemy_panel.visible:
		return
	var max_hp: int = _max_hp(world, enemy)
	_enemy_fill.size = Vector2(420.0 * clampf(float(enemy.hp) / float(maxi(max_hp, 1)), 0.0, 1.0), 16.0)
	_enemy_label.text = enemy_text(world, enemy)


## "Phoru   HP 3700 / 4000" (public for tests).
static func enemy_text(world: SimWorld, enemy: SimFighter) -> String:
	var enemy_name: String = String(world.characters[enemy.character].id).capitalize() if enemy.character < world.characters.size() else "?"
	if enemy.is_dead():
		return "%s   defeated" % enemy_name
	return "%s   HP %d / %d" % [enemy_name, enemy.hp, _max_hp(world, enemy)]


func _refresh_skill(world: SimWorld, fighter: SimFighter) -> void:
	var skills: Array[MoveData] = skills_of(world, fighter)
	for event: SimEvent in world.events:
		if event.type == &"skill_denied" and event.actor == fighter.id:
			for skill: MoveData in skills:
				if skill.id == event.move_id:
					_denied_ticks[SimCombat.skill_slot_for(skill)] = DENIED_FLASH_TICKS
	var shown: int = 0
	for label: Label in _skill_labels:
		label.visible = false
	for skill: MoveData in skills:
		var slot: int = SimCombat.skill_slot_for(skill)
		if slot < 0 or slot >= _skill_labels.size():
			continue
		var label: Label = _skill_labels[slot]
		label.visible = true
		shown = maxi(shown, slot + 1)
		label.text = skill_text(skill, fighter)
		var usable: bool = fighter.skill_cooldown(slot) == 0 and fighter.mp_points() >= skill.mp_cost
		if _denied_ticks[slot] > 0:
			_denied_ticks[slot] -= 1
			label.add_theme_color_override("font_color", Color(1.0, 0.36, 0.30))
		elif usable:
			label.add_theme_color_override("font_color", Color(0.98, 0.88, 0.45))
		else:
			label.add_theme_color_override("font_color", Color(0.55, 0.58, 0.64))
	_skill_panel.size = Vector2(320, 112 + 20 * shown)


## The fighter's skill-key moves (one per slot), in move order.
static func skills_of(world: SimWorld, fighter: SimFighter) -> Array[MoveData]:
	var out: Array[MoveData] = []
	if fighter.character < 0 or fighter.character >= world.characters.size():
		return out
	var moveset: MoveSet = world.characters[fighter.character].moveset
	if moveset == null:
		return out
	for move: MoveData in moveset.moves:
		if move.start == MoveData.Start.SKILL:
			out.append(move)
	return out


## Label of the key bound to a skill's slot (A on QWERTY, Q on AZERTY).
static func skill_key(skill: MoveData) -> String:
	var action: StringName = StringName("skill_%d" % (SimCombat.skill_slot_for(skill) + 1))
	return KeyLabel.for_action(action) if InputMap.has_action(action) else "?"


## Slot text: key, name, MP cost, and the cooldown while it runs.
static func skill_text(skill: MoveData, fighter: SimFighter) -> String:
	var skill_name: String = String(skill.id).trim_prefix("ranger_").capitalize()
	var cooldown: int = fighter.skill_cooldown(SimCombat.skill_slot_for(skill))
	var text: String = "[%s]  %s  %d MP" % [skill_key(skill), skill_name, skill.mp_cost]
	if cooldown > 0:
		text += "  -  %.1f s" % (float(cooldown) / 60.0)
	return text


## Top-left room name for a SimSetup.
static func room_title(setup: StringName) -> String:
	if setup == &"town":
		var town: TownData = load(SimSetup.TOWN) as TownData
		return town.title if town != null else "Town"
	var dungeon: DungeonData = SimSetup.dungeon_for(setup)
	var stage: int = SimSetup.stage_index(setup)
	if stage < 0:
		return "Training Room"
	var title: String = dungeon.display_name if dungeon != null else "Dungeon"
	if dungeon != null and dungeon.is_last_stage(setup):
		return "%s  -  Boss" % title
	if dungeon == null and stage == SimSetup.STAGES.size() - 1:
		return "Dungeon  -  Boss"
	return "%s  -  Stage %d" % [title, stage + 1]


## "KO" banner while the player is dead, with the respawn countdown.
static func ko_text(fighter: SimFighter) -> String:
	return "KO  -  back in %.1f s" % (float(fighter.down_ticks) / 60.0)


static func _max_mp(world: SimWorld, fighter: SimFighter) -> int:
	if fighter.character >= 0 and fighter.character < world.characters.size():
		return world.characters[fighter.character].max_mp
	return 0


static func _target_combo(world: SimWorld) -> int:
	var best: int = 0
	for fighter: SimFighter in world.fighters:
		if fighter.player == SimFighter.NO_PLAYER:
			best = maxi(best, fighter.combo)
	return best
