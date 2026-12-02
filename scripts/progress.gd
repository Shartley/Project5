extends Node
## Shared progress, deliberately independent of production gate/extraction scenes.
signal changed
signal reward(message: String)
const Weapons = preload("res://scripts/weapons.gd")
var workout_state: String = "available"
var portals_open: bool = false
var cleared_gates: Array[String] = []
var unlocked_types: Array[String] = ["goblin"]
var stored_shadow_types: Array[String] = []
var mastered_types: Array[String] = []
## The job (set by the job change, M5 task 3); "" until then. ARISE needs a job.
var job: String = ""
## The title that comes with the job ("One Who Rose" for the Necromancer).
var title: String = ""
## The shadow army: the source kind of each extracted shadow (see ShadowArmy).
var shadows: Array[String] = []
var stats_service: Node

func _ready() -> void:
	if stats_service == null:
		stats_service = get_node_or_null("/root/PlayerStats")

func reset() -> void:
	workout_state = "available"
	portals_open = false
	cleared_gates.clear()
	unlocked_types.assign(["goblin"])
	stored_shadow_types.clear()
	mastered_types.clear()
	job = ""
	title = ""
	shadows.clear()
	changed.emit()

func set_job(value: String, title_value := "") -> void:
	job = value
	title = title_value
	changed.emit()

func start_workout() -> bool:
	if workout_state != "available":
		return false
	workout_state = "active"
	changed.emit()
	return true

func complete_workout() -> bool:
	if workout_state != "active":
		return false
	workout_state = "completed"
	portals_open = true
	stats_service.grant_points(3)
	stats_service.full_heal()
	changed.emit()
	reward.emit("WORKOUT COMPLETE  /  +3 points  /  HP restored")
	return true

func abandon_workout() -> bool:
	if workout_state != "active":
		return false
	workout_state = "penalty"
	changed.emit()
	return true

func resolve_penalty(survived: bool) -> bool:
	if workout_state != "penalty":
		return false
	workout_state = "resolved"
	portals_open = true
	if survived:
		stats_service.add_xp(50)
	changed.emit()
	reward.emit("PENALTY SURVIVED  /  +50 XP" if survived else "PENALTY ENDED  /  Portals unlocked")
	return true

func register_gate_clear(gate_id: String) -> void:
	if gate_id in cleared_gates or gate_id not in ["warren", "nest", "trial"]:
		return
	if gate_id == "trial" and "nest" not in cleared_gates:
		return
	cleared_gates.append(gate_id)
	var types: Array = {
		"warren": ["kobold", "goblin", "chieftain"],
		"nest": ["lizardman", "spitter", "kasaka"],
		"trial": [],
	}[gate_id]
	for enemy_type: String in types:
		if enemy_type not in unlocked_types:
			unlocked_types.append(enemy_type)
	stats_service.set_rank("S" if "trial" in cleared_gates else ("C" if "nest" in cleared_gates else "D"))
	if gate_id == "warren":
		var granted: Array[String] = []
		for weapon_id: String in Weapons.WARREN_REWARDS:
			if stats_service.add_weapon(weapon_id):
				granted.append(Weapons.find(weapon_id).display_name.to_upper())
		if not granted.is_empty():
			reward.emit("NEW WEAPONS  /  %s  /  OPEN THE ARMORY" % "  &  ".join(granted))
	changed.emit()

func register_stored_shadow_type(enemy_type: String) -> void:
	if enemy_type not in ["kobold", "goblin", "chieftain", "lizardman", "spitter", "kasaka"]:
		return
	if enemy_type not in stored_shadow_types:
		stored_shadow_types.append(enemy_type)
	if enemy_type not in unlocked_types:
		unlocked_types.append(enemy_type)
	changed.emit()

func award_mastery(enemy_type: String) -> bool:
	if enemy_type not in unlocked_types or enemy_type in mastered_types:
		return false
	mastered_types.append(enemy_type)
	stats_service.grant_points(1)
	changed.emit()
	reward.emit("MASTERED: %s  /  +1 point  /  +20 ms parry window" % enemy_type.capitalize())
	return true

func is_mastered(enemy_type: String) -> bool:
	return enemy_type in mastered_types
