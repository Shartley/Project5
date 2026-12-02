extends RefCounted

const Weapons = preload("res://scripts/weapons.gd")
const Stats = preload("res://scripts/player_stats.gd")
const Campaign = preload("res://scripts/campaign.gd")
const VERSION := 1
const STATS := ["level", "xp", "rank", "points", "stats", "potions", "return_stones", "hp", "mp", "fatigue", "exhausted", "owned_weapons", "equipped_weapon"]
const PROGRESS := ["workout_state", "portals_open", "cleared_gates", "unlocked_types", "stored_shadow_types", "mastered_types"]
var path := "user://hunter-checkpoint"

func read() -> Dictionary:
	var first := _read_slot(0)
	var second := _read_slot(1)
	return first if first.get("generation", -1) >= second.get("generation", -1) else second

## Alternate slots. A failed write can only affect the older slot.
func write(stats: Node, progress: Node) -> bool:
	var latest := read()
	var generation := int(latest.get("generation", 0)) + 1
	var slot := generation % 2
	var destination := _slot_path(slot)
	var temporary := destination + ".tmp"
	var config := ConfigFile.new()
	config.set_value("checkpoint", "version", VERSION)
	config.set_value("checkpoint", "generation", generation)
	config.set_value("checkpoint", "stats", _snapshot(stats, STATS))
	config.set_value("checkpoint", "progress", _snapshot(progress, PROGRESS))
	if config.save(temporary) != OK or _read_file(temporary).is_empty():
		return false
	if FileAccess.file_exists(destination) and DirAccess.remove_absolute(destination) != OK:
		return false
	return DirAccess.rename_absolute(temporary, destination) == OK

func restore(stats: Node, progress: Node) -> bool:
	var data := read()
	if data.is_empty():
		return false
	stats.dead = false
	stats.sprinting = false
	stats.awake_enemies = 0
	stats.rest_time = 0.0
	stats.healing_left = 0.0
	for key: String in STATS:
		if key == "owned_weapons":
			stats.owned_weapons.assign(data.stats[key])
		else:
			stats.set(key, data.stats[key])
	for key: String in PROGRESS:
		if data.progress[key] is Array:
			progress.get(key).assign(data.progress[key])
		else:
			progress.set(key, data.progress[key])
	stats.weapon_changed.emit(stats.equipped_weapon)
	stats.changed.emit()
	progress.changed.emit()
	return true

func _slot_path(slot: int) -> String:
	return "%s.%d.cfg" % [path, slot]

func _read_slot(slot: int) -> Dictionary:
	return _read_file(_slot_path(slot))

func _read_file(file: String) -> Dictionary:
	var config := ConfigFile.new()
	if config.load(file) != OK or config.get_value("checkpoint", "version", 0) != VERSION:
		return {}
	var generation: Variant = config.get_value("checkpoint", "generation", 0)
	var stats: Variant = config.get_value("checkpoint", "stats", {})
	var progress: Variant = config.get_value("checkpoint", "progress", {})
	if not generation is int or generation <= 0 or not stats is Dictionary or not progress is Dictionary:
		return {}
	if not _valid_stats(stats) or not _valid_progress(progress):
		return {}
	return {"generation": generation, "stats": stats, "progress": progress}

func _valid_stats(data: Dictionary) -> bool:
	for key in ["level", "xp", "points", "return_stones"]:
		if not _nonnegative_int(data.get(key)):
			return false
	if data.level < 1 or not data.get("rank") in ["E", "D", "C", "S"] or not data.get("exhausted") is bool:
		return false
	if not data.get("stats") is Dictionary or not data.get("potions") is Dictionary:
		return false
	for stat: String in Stats.STAT_NAMES:
		if not _nonnegative_int(data.stats.get(stat)) or data.stats[stat] < 10:
			return false
	for kind: String in Stats.POTION_CAPS:
		if not _nonnegative_int(data.potions.get(kind)) or data.potions[kind] > Stats.POTION_CAPS[kind]:
			return false
	for key in ["hp", "mp", "fatigue"]:
		var value: Variant = data.get(key)
		if not (value is float or value is int) or not is_finite(float(value)) or value < 0:
			return false
	return data.hp > 0 and _valid_ids(data.get("owned_weapons"), Weapons.IDS) and data.get("equipped_weapon") in data.owned_weapons

func _valid_progress(data: Dictionary) -> bool:
	if not data.get("workout_state") in ["completed", "resolved"] or data.get("portals_open") != true:
		return false
	if not _valid_ids(data.get("cleared_gates"), Campaign.ORDER) or data.cleared_gates.is_empty():
		return false
	for key in ["unlocked_types", "stored_shadow_types", "mastered_types"]:
		if not _valid_ids(data.get(key), Campaign.ELIGIBLE):
			return false
	return true

func _valid_ids(value: Variant, allowed: Variant) -> bool:
	if not value is Array:
		return false
	var seen := {}
	for id in value:
		if not id is String or id not in allowed or seen.has(id):
			return false
		seen[id] = true
	return true

func _nonnegative_int(value: Variant) -> bool:
	return value is int and value >= 0

func _snapshot(service: Node, keys: Array) -> Dictionary:
	var data := {}
	for key: String in keys:
		data[key] = service.get(key)
	return data
