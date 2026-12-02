class_name GateRun
extends Node
## One run through a gate of any rank (E to S): two rooms of waves from the rank's roster, then its boss
## (rank E: Rickey's rooms and the Goblin Chief).
## It wraps encounter.gd (the wave logic stays Rickey's) and adds the boss: its spawn announces
## boss_spawned, and its death, the last of the roster, announces finished. main.gd wires finished
## to finish_warren (GATE CLEARED and the exit portal). stop() ends the run quietly: leaving
## mid-run (pause to hub, or death) never emits finished.

const Encounter = preload("res://scripts/models/encounter.gd")
## The rank E boss; `boss_id` follows the rank (GateRanks).
const BOSS := "goblin_chief"

signal boss_spawned
signal spawn_requested(enemy_type: String, slot: int)
signal finished

var rank := "E"
var red := false
var boss_id := BOSS
var encounter := Encounter.new()
var running := false
var boss_out := false


func _init() -> void:
	encounter.spawn_requested.connect(_on_spawn)
	encounter.cleared.connect(_on_cleared)


func start() -> void:
	boss_out = false
	running = true
	boss_id = GateRanks.boss_id(rank)
	encounter.start(GateRanks.waves(rank))


func stop() -> void:
	running = false
	encounter.stop()


## Driven by main.gd's simulate(): paused and tracking-lost frames never reach it.
func advance(delta: float) -> void:
	if running:
		encounter.advance(delta)


func _on_spawn(enemy_type: String, slot: int) -> void:
	spawn_requested.emit(enemy_type, slot)
	if enemy_type == boss_id:
		boss_out = true
		boss_spawned.emit()


func _on_cleared() -> void:
	if not running:
		return
	running = false
	finished.emit()
