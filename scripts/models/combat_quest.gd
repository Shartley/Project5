class_name CombatQuest
extends RefCounted
## The Daily Quest: three fight goals that track themselves. Kill N of the rank's enemy, parry a few
## attacks, clear a gate. Finishing all three gives Rocky's daily reward (Progress.complete_workout).

const GOALS := {
	"E": {"kill": "goblin", "kill_label": "Goblins", "kills": 5, "parries": 3},
	"D": {"kill": "kobold", "kill_label": "Kobolds", "kills": 10, "parries": 3},
	"C": {"kill": "hobgoblin", "kill_label": "Hobgoblins", "kills": 10, "parries": 3},
	"B": {"kill": "", "kill_label": "Enemies", "kills": 15, "parries": 5},
	"A": {"kill": "", "kill_label": "Enemies", "kills": 15, "parries": 5},
	"S": {"kill": "", "kill_label": "Enemies", "kills": 20, "parries": 5},
}

var rank := "E"
var kills := 0
var parries := 0
var gates := 0


func setup(for_rank: String) -> void:
	rank = for_rank if GOALS.has(for_rank) else "E"
	kills = 0
	parries = 0
	gates = 0


func goal() -> Dictionary:
	return GOALS[rank]


## True when it counted (and the quest was not already done).
func record_kill(enemy_kind: String) -> bool:
	if done():
		return false
	var want: String = goal()["kill"]
	if want != "" and not enemy_kind.begins_with(want):
		return false
	if kills >= int(goal()["kills"]):
		return false
	kills += 1
	return true


func record_parry() -> bool:
	if done() or parries >= int(goal()["parries"]):
		return false
	parries += 1
	return true


func record_gate() -> bool:
	if done() or gates >= 1:
		return false
	gates += 1
	return true


func done() -> bool:
	return kills >= int(goal()["kills"]) and parries >= int(goal()["parries"]) and gates >= 1


## [label, "n / target"] rows for the System windows.
func rows() -> Array:
	return [
		["Kill %s" % goal()["kill_label"].to_lower(), "%d / %d" % [kills, int(goal()["kills"])]],
		["Parry attacks", "%d / %d" % [parries, int(goal()["parries"])]],
		["Clear a gate", "%d / 1" % gates],
	]


func to_dict() -> Dictionary:
	return {"rank": rank, "kills": kills, "parries": parries, "gates": gates}


func from_dict(d: Dictionary) -> void:
	rank = String(d.get("rank", "E")) if GOALS.has(d.get("rank", "E")) else "E"
	kills = clampi(int(d.get("kills", 0)), 0, int(goal()["kills"]))
	parries = clampi(int(d.get("parries", 0)), 0, int(goal()["parries"]))
	gates = clampi(int(d.get("gates", 0)), 0, 1)
