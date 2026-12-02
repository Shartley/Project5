class_name GateRanks
extends RefCounted
## Gate ranks E to S (M5): the rank follows the player's level, and each rank has a roster, a stat
## multiplier, a kill-XP scale, a gate size and a boss. Red gates (rank C and up, 1 in 5) add x1.25
## to the stats and seal the exit until the boss dies. Pure functions, so tests and main.gd agree.

const RANKS := ["E", "D", "C", "B", "A", "S"]
## The first level of each rank.
const FROM_LEVEL := {"E": 1, "D": 5, "C": 10, "B": 15, "A": 20, "S": 30}
const MULTIPLIER := {"E": 1.0, "D": 1.4, "C": 2.0, "B": 2.8, "A": 4.0, "S": 6.0}
const XP_SCALE := {"E": 1, "D": 3, "C": 6, "B": 10, "A": 16, "S": 25}
const BOSS := {
	"E": "goblin_chief", "D": "kobold_warlord", "C": "hobgoblin_captain",
	"B": "shaman_elder", "A": "iron_warden", "S": "gate_sovereign",
}
const RED_CHANCE := 0.2
const RED_FROM := "C"
const RED_MULTIPLIER := 1.25
const RED_NOTICE := "No exit until the gate is cleared."
const INSIDE := {
	"E": "Goblins · Kobolds", "D": "Goblins · Kobolds", "C": "Hobgoblins · Kobolds",
	"B": "Hobgoblins · Shamans", "A": "Goblins · Hobgoblins · Shamans", "S": "Every kind",
}

const ROOMS := {
	"E": [
		["kobold", "kobold", "kobold", "goblin"],
		["goblin", "goblin", "goblin", "kobold", "kobold"],
	],
	"D": [
		["kobold", "kobold", "goblin", "goblin", "goblin"],
		["goblin", "goblin", "kobold", "kobold", "kobold", "goblin"],
	],
	"C": [
		["kobold", "hobgoblin", "kobold", "hobgoblin"],
		["hobgoblin", "hobgoblin", "kobold", "kobold", "hobgoblin"],
	],
	"B": [
		["hobgoblin", "kobold_shaman", "hobgoblin", "kobold_shaman"],
		["kobold_shaman", "hobgoblin", "hobgoblin", "kobold_shaman", "hobgoblin", "kobold_shaman"],
	],
	"A": [
		["goblin", "kobold", "hobgoblin", "kobold_shaman", "hobgoblin", "goblin"],
		["hobgoblin", "kobold_shaman", "kobold", "goblin", "hobgoblin", "kobold_shaman", "kobold"],
	],
	"S": [
		["hobgoblin", "kobold_shaman", "goblin", "kobold", "hobgoblin", "kobold_shaman", "goblin", "kobold", "hobgoblin"],
		["hobgoblin", "hobgoblin", "kobold_shaman", "kobold_shaman", "goblin", "kobold", "hobgoblin", "kobold_shaman", "goblin", "kobold"],
	],
}


static func rank_for_level(level: int) -> String:
	var out := "E"
	for rank: String in RANKS:
		if level >= int(FROM_LEVEL[rank]):
			out = rank
	return out


static func multiplier(rank: String, red := false) -> float:
	return float(MULTIPLIER.get(rank, 1.0)) * (RED_MULTIPLIER if red else 1.0)


static func xp_scale(rank: String) -> int:
	return int(XP_SCALE.get(rank, 1))


static func boss_id(rank: String) -> String:
	return String(BOSS.get(rank, "goblin_chief"))


static func can_be_red(rank: String) -> bool:
	return RANKS.find(rank) >= RANKS.find(RED_FROM)


## 20 % per gate from rank C up; E, D and unknown ranks never roll red (and never consume a draw).
static func roll_red(rng: RandomNumberGenerator, rank: String) -> bool:
	return can_be_red(rank) and rng.randf() < RED_CHANCE


## The waves of a gate: two rooms from the roster, then the boss.
static func waves(rank: String) -> Array:
	var out: Array = []
	var rooms: Array = ROOMS.get(rank, ROOMS["E"])
	for i in range(rooms.size()):
		out.append({"title": "ROOM %d" % (i + 1), "enemies": (rooms[i] as Array).duplicate()})
	var boss := boss_id(rank)
	out.append({"title": "BOSS / %s" % boss.replace("_", " ").to_upper(), "enemies": [boss]})
	return out


const GATE_NAMES := {
	"E": "Goblin Warren", "D": "Kobold Den", "C": "Hobgoblin Stronghold",
	"B": "Shaman Sanctum", "A": "Iron Citadel", "S": "Sovereign's Throne",
}


static func gate_name(rank: String) -> String:
	return String(GATE_NAMES.get(rank, "Goblin Warren"))


## The HUD's room title inside a gate: its name, its rank and, for a red gate, RED.
static func room_title(rank: String, red: bool) -> String:
	return "%s  /  RANK %s%s" % [gate_name(rank).to_upper(), rank, "  /  RED GATE" if red else ""]
