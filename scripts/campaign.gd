extends RefCounted

const Encounter = preload("res://scripts/models/encounter.gd")
const ORDER := ["warren", "nest", "trial"]
const GATES := {
	"warren": {
		"name": "Goblin Warren", "rank": "E", "objective": "Defeat the Goblin Chieftain",
		"rosters": Encounter.WARREN,
	},
	"nest": {
		"name": "Kasaka's Nest", "rank": "D", "objective": "Defeat Kasaka",
		"rosters": [
			{"title": "NEST GUARD", "enemies": ["lizardman", "lizardman", "spitter"]},
			{"title": "SPITTER DEN", "enemies": ["spitter", "spitter", "lizardman"]},
			{"title": "BOSS / KASAKA", "enemies": ["kasaka"]},
		],
	},
	"trial": {
		"name": "Final Rank Challenge", "rank": "D", "objective": "Complete the Final Rank Challenge",
		"rosters": [
			{"title": "S-RANK TRIAL", "enemies": ["kobold", "spitter", "chieftain"]},
		],
	},
}

## Main-path eligibility is explicit. The optional Penalty Zone has no extraction.
const ELIGIBLE := {
	"goblin": true, "kobold": true, "lizardman": true, "spitter": true,
	"chieftain": false, "kasaka": false, "centipede": false,
}

static func unlocked(id: String, progress: Node) -> bool:
	match id:
		"warren": return true  # fights are the Daily Quest, so the first gate never waits for a workout
		"nest": return "warren" in progress.cleared_gates
		"trial": return "nest" in progress.cleared_gates
	return false

static func next_gate(progress: Node) -> String:
	for id: String in ORDER:
		if id not in progress.cleared_gates:
			return id
	return "trial"

static func lock_hint(id: String) -> String:
	match id:
		"warren": return "Complete the daily workout to open the Goblin Warren."
		"nest": return "Clear the Goblin Warren to unlock Kasaka's Nest."
		"trial": return "Clear Kasaka's Nest to unlock the Final Rank Challenge."
	return ""
