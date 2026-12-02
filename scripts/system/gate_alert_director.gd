class_name GateAlertDirector
extends Node
## Announces the gate the first time the portals open in a session. It waits (pending) until the
## hub is free of other windows and menus, and closes and waits again if one of them comes back.
## Not a Rocky menu: the game keeps running behind the window.

var game: Node
var window: GateAlertWindow
## The portals opened and the alert has not been dismissed yet.
var pending := false
## The alert has been shown this session (it never re-pends after that).
var shown := false


func _ready() -> void:
	window = GateAlertWindow.new()
	window.name = "GateAlertWindow"
	add_child(window)
	window.ok_pressed.connect(dismiss)
	window.chime = func(): game.audio.play_cue("system_chime", window.global_position)


func _process(_delta: float) -> void:
	advance(SystemWindow.real_delta())


func showing() -> bool:
	return window.state == "opening" or window.state == "open"


## The System window contract (see SystemWindows).
func window_node() -> SystemWindow:
	return window


func priority() -> int:
	return 10


func interactive() -> bool:
	return showing() and not game.menu_open


func on_accept() -> void:
	dismiss()


## Esc dismisses on desktop; in XR it falls through to the pause menu as before.
func on_cancel() -> bool:
	if game.xr_enabled:
		return false
	dismiss()
	return true


func blocks_notices() -> bool:
	return false


func swallows_input() -> bool:
	return false


## Picks up the portals opening, opens the alert once the hub is free, and closes it again
## (staying pending) if a menu, another window or another room takes over.
func advance(_delta: float) -> void:
	if Progress.portals_open and not shown and not pending:
		pending = true
	if showing():
		if game.in_gate_room():
			dismiss()  # walking into the gate counts as having read the alert
		elif not _clear(false):
			_interrupt()
	elif pending and _clear(true):
		_open()


## OK or Esc: the alert is done for this session.
func dismiss() -> void:
	if not showing():
		return
	pending = false
	shown = true
	game.windows.release_pointer()
	window.close()
	game.spawn_gate()  # OK leads into the portal


func reset() -> void:
	pending = false
	shown = false
	game.windows.release_pointer()
	window.close()
	window.tick(window.BLINK_OUT + 0.1, _head())


## Left clicks are swallowed while the alert shows (the mouse is free then, so a click must
## never swing the sword). Only an open window takes them. True = consumed.
func handle_desktop_click(screen_pos: Vector2, pressed: bool) -> bool:
	if not showing():
		return false
	if window.state != "open":
		return true
	game.windows.pointer.desktop_click(window, game.player.camera, screen_pos, pressed)
	return true


## Nothing else is up. `opening` also needs valid tracking in XR.
func _clear(opening: bool) -> bool:
	if game.room != "hub" or game.menu_open:
		return false
	if game.opening and game.opening.active():
		return false
	if game.status and game.status.showing():
		return false
	if game.daily_quest and game.daily_quest.window.state != "closed":
		return false
	if opening and game.xr_enabled and not game.player.valid_tracking:
		return false
	return true


func _open() -> void:
	pending = false
	shown = true
	window.follow_up_deg = 0.0
	window.follow_left_deg = 0.0
	window.follow_distance = Follow.distance_for(game.xr_enabled)
	window.show_alert(game.current_gate()["rank"], str(game.current_gate().get("campaign", "")))
	window.open(_head())


func _interrupt() -> void:
	pending = true
	game.windows.release_pointer()
	window.close()
	window.tick(window.BLINK_OUT + 0.1, _head())


func _head() -> Transform3D:
	return game.player.camera.global_transform
