class_name JobTrial
extends RefCounted
## The job-change trial (M5): at level 10 the System offers a trial once (the QUEST notice and a
## special gate at home, red rim with a gold core). Inside, three waves of 30 s each come out of
## the dark; surviving all 90 s wins (nobody has to be killed). The win gives the job Necromancer
## and the title One Who Rose, which unlocks ARISE (Progress.job).
##
## Nothing here can be failed into a stuck state: dying, leaving through the pause menu or quitting
## just stops the run (main.gd calls stop() whenever a room is torn down). The offer is only
## consumed by a win, so the gate is at home again with the trial available.
##
##   check(game)        every frame at home: makes the offer once the level is reached
##   pending()          offered and the job not yet given: the special gate shows at home
##   start(game)        the arena was built: wave 1 begins
##   advance(game, dt)  every simulated frame in the arena
##   stop()             the run ends quietly (death, leaving)

const LEVEL := 10
const JOB := "Necromancer"
const TITLE := "One Who Rose"
const WAVES := 3
const DURATION := 90.0
const WAVE_TIME := DURATION / WAVES
## Stat multiplier for the trial's enemies (rank D's: a level 10 player is seated and one-handed).
const MULTIPLIER := 1.4
## The wave plan: who comes (cycling), seconds between arrivals, and how many may be alive at once
## (spawning waits when the arena is at the limit; every limit is under the cap of 8).
const PLAN := [
	{"title": "WAVE 1", "types": ["goblin", "kobold"], "gap": 3.0, "limit": 3},
	{"title": "WAVE 2", "types": ["goblin", "kobold", "goblin"], "gap": 2.5, "limit": 4},
	{"title": "WAVE 3", "types": ["hobgoblin", "kobold", "goblin"], "gap": 2.2, "limit": 5},
]
## First arrival of a wave comes this long after the wave begins.
const FIRST_DELAY := 1.5

## The offer has been made this session (it never repeats after that).
var offered := false
var running := false
var won := false
var elapsed := 0.0
var wave := -1
var _timer := 0.0
var _slot := 0


## The autoloads, looked up by path so this class compiles in --script test runs.
func _node(autoload: String) -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node(autoload)


## True while the trial can still be played: offered, job not given.
func pending() -> bool:
	return offered and _node("Progress").job == ""


## At home, at level 10 or more, with no job: offer the trial once.
func check(game: Node) -> void:
	if offered or _node("Progress").job != "" or int(_node("PlayerStats").level) < LEVEL:
		return
	if game.room != "hub" or game.menu_open or (game.opening != null and game.opening.active()):
		return
	offered = true
	game.announce_job_change()


func start(game: Node) -> void:
	running = true
	won = false
	elapsed = 0.0
	wave = -1
	_slot = 0
	_enter_wave(game, 0)


func stop() -> void:
	running = false


func wave_title() -> String:
	return String(PLAN[clampi(wave, 0, WAVES - 1)]["title"])


func time_left() -> float:
	return maxf(0.0, DURATION - elapsed)


func advance(game: Node, delta: float) -> void:
	if not running:
		return
	elapsed += delta
	if elapsed >= DURATION:
		running = false
		won = true
		game.finish_trial()
		return
	var index := mini(int(elapsed / WAVE_TIME), WAVES - 1)
	if index != wave:
		_enter_wave(game, index)
	_timer -= delta
	var plan: Dictionary = PLAN[wave]
	if _timer <= 0.0 and game.enemies.size() < mini(int(plan["limit"]), 8):
		var types: Array = plan["types"]
		game.spawn_trial_enemy(String(types[_slot % types.size()]), _slot)
		_slot += 1
		_timer = float(plan["gap"])


func _enter_wave(game: Node, index: int) -> void:
	wave = index
	_timer = FIRST_DELAY
	game.announce_trial_wave(index, wave_title())
