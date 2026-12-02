class_name GearBook
extends RefCounted
## Equipment catalog and loadout (docs/systems/14). View and app only; the
## sim reads only SimSetup.bonus_attack and bonus_max_hp, applied when the
## character is selected. Stats and drop chances are [ours].

const WEAPON: StringName = &"weapon"
const ARMOR: StringName = &"armor"
const ACCESSORY: StringName = &"accessory"
const SLOTS: Array[StringName] = [WEAPON, ARMOR, ACCESSORY]

const PINE_BOW: StringName = &"pine_bow"
const FOREST_VEST: StringName = &"forest_vest"
const WIND_BAND: StringName = &"wind_band"
const CHIEF_FANG: StringName = &"chief_fang"
const KING_CROWN: StringName = &"king_crown"


class Entry:
	var id: StringName
	var display_name: String
	var kind: ItemData.Kind
	var slot: StringName
	var attack: int
	var max_hp: int
	var description: String

	func _init(
		item_id: StringName,
		item_name: String,
		item_kind: ItemData.Kind,
		item_slot: StringName,
		item_attack: int,
		item_hp: int,
		item_description: String
	) -> void:
		id = item_id
		display_name = item_name
		kind = item_kind
		slot = item_slot
		attack = item_attack
		max_hp = item_hp
		description = item_description


static func _catalog() -> Dictionary[StringName, Entry]:
	var catalog: Dictionary[StringName, Entry] = {
		PINE_BOW: Entry.new(PINE_BOW, "Pine Bow", ItemData.Kind.WEAPON, WEAPON, 12, 0, "A light wooden bow."),
		FOREST_VEST: Entry.new(FOREST_VEST, "Forest Vest", ItemData.Kind.ARMOR, ARMOR, 0, 800, "Padded leather from the woods."),
		WIND_BAND: Entry.new(WIND_BAND, "Wind Band", ItemData.Kind.ACCESSORY, ACCESSORY, 6, 200, "A ribbon that catches the breeze."),
		CHIEF_FANG: Entry.new(CHIEF_FANG, "Chief Fang", ItemData.Kind.ACCESSORY, ACCESSORY, 10, 0, "A fang taken from a Phoru Chief."),
		KING_CROWN: Entry.new(KING_CROWN, "King Crown", ItemData.Kind.ACCESSORY, ACCESSORY, 16, 400, "A crude crown from the Phoru King."),
	}
	return catalog


static func is_known(id: StringName) -> bool:
	return _catalog().has(id)


static func entry(id: StringName) -> Entry:
	if not is_known(id):
		return null
	return _catalog()[id]


static func slot_of(id: StringName) -> StringName:
	var item: Entry = entry(id)
	return item.slot if item != null else &""


static func label(id: StringName) -> String:
	var item: Entry = entry(id)
	return item.display_name if item != null else String(id)


static func stats_text(id: StringName) -> String:
	var item: Entry = entry(id)
	if item == null:
		return ""
	var parts: PackedStringArray = PackedStringArray()
	if item.attack > 0:
		parts.append("+%d ATK" % item.attack)
	if item.max_hp > 0:
		parts.append("+%d HP" % item.max_hp)
	return ", ".join(parts)


## Attack and max HP from the three equipped ids.
static func bonuses(weapon: StringName, armor: StringName, accessory: StringName) -> Vector2i:
	var attack: int = 0
	var hp: int = 0
	var equipped: Array[StringName] = [weapon, armor, accessory]
	for i: int in SLOTS.size():
		var item: Entry = entry(equipped[i])
		if item != null and item.slot == SLOTS[i]:
			attack += item.attack
			hp += item.max_hp
	return Vector2i(attack, hp)


## A drop for this monster, or empty. `roll` is 0-99 (tests pass a fixed roll).
static func roll_drop(monster_id: StringName, roll: int) -> StringName:
	# [ours] drop chances: regular 20%, chief 40%, king 60%.
	match monster_id:
		&"phoru", &"thief_phoru", &"slinger_phoru", &"tree_knight", &"apple_mong":
			if roll < 20:
				var pool: Array[StringName] = [PINE_BOW, FOREST_VEST, WIND_BAND]
				return pool[roll % pool.size()]
		&"phoru_chief":
			if roll < 40:
				return CHIEF_FANG if roll < 20 else PINE_BOW
		&"phoru_king":
			if roll < 60:
				return KING_CROWN if roll < 25 else CHIEF_FANG
	return &""


static func apply_save(save: SaveGame) -> void:
	var bonus: Vector2i = bonuses(save.equipped_weapon, save.equipped_armor, save.equipped_accessory)
	SimSetup.set_gear_bonus(bonus.x, bonus.y)
