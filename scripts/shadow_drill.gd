extends Node

const Stats = preload("res://scripts/player_stats.gd")
enum Step { DEFEAT, EXTRACT, SELECT, SUMMON, ATTACK, WAIT_FOR_HIT, REGROUP, COMPLETE }
var step := Step.DEFEAT
var stats := Stats.new()

func _ready() -> void:
	add_child(stats)

func instruction(can_extract: bool) -> String:
	match step:
		Step.DEFEAT: return "Defeat the practice Goblin with left click."
		Step.EXTRACT:
			return "Aim at the body and hold F. You have six seconds." if can_extract else "The corpse window closed. Press E to retry."
		Step.SELECT: return "Press Q to select the stored practice Goblin."
		Step.SUMMON: return "Press G to summon for 10 practice MP. You have %d MP." % int(stats.mp)
		Step.ATTACK: return "Aim at the practice Kobold and press Z to attack."
		Step.WAIT_FOR_HIT: return "Watch for the SHADOW damage number."
		Step.REGROUP: return "Press X to regroup and make the shadow follow you."
		Step.COMPLETE: return "Shadow Training complete. Press Esc to return to the hub."
	return ""
