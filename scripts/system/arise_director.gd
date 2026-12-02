class_name AriseDirector
extends Node
## The ARISE prompt: after a boss dies in a gate, and only once the player has a job, a System
## window asks "Extract a shadow?". ARISE adds the boss's shadow (the rise effect plays, then it
## joins the army); LEAVE does nothing. It waits (pending) while a menu is open and is dropped
## when the gate is left. Not a Rocky menu: the game keeps running behind the window.

var game: Node
var window: AriseWindow
## A boss died and the prompt has not been answered yet.
var pending := false
## What the prompt is about: the boss's kind and where it fell.
var kind := ""
var at := Vector3.ZERO


func _ready() -> void:
	window = AriseWindow.new()
	window.name = "AriseWindow"
	add_child(window)
	window.arise_pressed.connect(arise)
	window.leave_pressed.connect(leave)
	window.chime = func(): game.audio.play_cue("system_chime", window.global_position)


func _process(_delta: float) -> void:
	advance(SystemWindow.real_delta())


func showing() -> bool:
	return window.state == "opening" or window.state == "open"


## The System window contract (see SystemWindows).
func window_node() -> SystemWindow:
	return window


func priority() -> int:
	return 12


func interactive() -> bool:
	return showing() and not game.menu_open


## E / A is ARISE.
func on_accept() -> void:
	arise()


## Esc is LEAVE on the desktop; in XR it falls through to the pause menu.
func on_cancel() -> bool:
	if game.xr_enabled:
		return false
	leave()
	return true


func blocks_notices() -> bool:
	return showing()


func swallows_input() -> bool:
	return false


## A boss died. Before the job change nothing happens.
func offer(boss_kind: String, position: Vector3) -> void:
	if Progress.job == "" or game.room != "warren":
		return
	kind = boss_kind
	at = position
	pending = true
	window.show_prompt()
	advance(0.0)


## Opens a pending prompt once nothing blocks it, closes it when the gate is left.
func advance(_delta: float) -> void:
	if game.room != "warren":
		if pending or showing():
			_drop()
		return
	if pending and not showing() and not game.menu_open:
		_open()


func arise() -> void:
	if not showing():
		return
	if game.shadow_army.full():
		window.show_refusal()
		return
	var shadow_at := at
	game.shadow_army.extract(game, kind, shadow_at)
	game.save_game()
	_finish()


func leave() -> void:
	if not showing():
		return
	_finish()


## Left clicks while the prompt shows go to its window (the mouse is free then). True = consumed.
func handle_desktop_click(screen_pos: Vector2, pressed: bool) -> bool:
	if not showing():
		return false
	if window.state != "open":
		return true
	game.windows.pointer.desktop_click(window, game.player.camera, screen_pos, pressed)
	return true


func _finish() -> void:
	pending = false
	game.windows.release_pointer()
	window.close()


func _drop() -> void:
	pending = false
	game.windows.release_pointer()
	window.close()
	window.tick(window.BLINK_OUT + 0.1, game.player.camera.global_transform)


func _open() -> void:
	window.follow_up_deg = 0.0
	window.follow_left_deg = 0.0
	window.follow_distance = Follow.distance_for(game.xr_enabled)
	window.open(game.player.camera.global_transform)
