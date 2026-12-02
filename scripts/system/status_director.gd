class_name StatusDirector
extends Node
## Shows the floating Status window whenever Rocky's menu page is "stats" (Tab, X, or the
## pause-menu button) and hides Rocky's flat page and the XR panel meanwhile. Rocky's menu
## code still owns every open and close; this only follows set_menu.

var game: Node
var window: StatusWindow
## True in the scripted visual playtest, where Rocky's flat stats page must stay visible.
var off := OpeningDirector.scripted_run()

## The stats page is the current Rocky menu page. In XR the window waits for valid tracking.
var _wanted := false
var _hiding := false


func _ready() -> void:
	window = StatusWindow.new()
	window.name = "StatusWindow"
	window.game = game
	add_child(window)
	window.close_pressed.connect(func(): game.set_menu(""))
	window.chime = func(): game.audio.play_cue("system_chime", window.global_position)


## Called by main.gd at the end of set_menu.
func on_menu_changed(id: String) -> void:
	if off:
		return
	_wanted = id == "stats"
	if _wanted:
		# In XR the next update_xr tick opens it (once tracking is valid); until then Rocky's panel stays.
		if not game.xr_enabled:
			_open()
	elif _hiding:
		_close()


## The window owns the flat UI: opened (or opening) and not yet closed.
func holds() -> bool:
	return _hiding


func showing() -> bool:
	return _hiding and (window.state == "opening" or window.state == "open")


## The System window contract (see SystemWindows).
func window_node() -> SystemWindow:
	return window


func priority() -> int:
	return 30


func interactive() -> bool:
	return showing()


## A closes the window, like the CLOSE button.
func on_accept() -> void:
	if showing() and window.state == "open":
		game.set_menu("")


## Esc is not consumed here: it falls through to Rocky's menu, which closes the page.
func on_cancel() -> bool:
	return false


func blocks_notices() -> bool:
	return showing()


func swallows_input() -> bool:
	return false


## Left clicks go to the window while it shows. True = consumed.
func handle_desktop_click(screen_pos: Vector2, pressed: bool) -> bool:
	if not showing():
		return false
	if window.state == "open":
		game.windows.pointer.desktop_click(window, game.player.camera, screen_pos, pressed)
	return true


func update_xr(_delta: float) -> void:
	if not _wanted:
		return
	if not _hiding:
		_open()
	if _hiding:
		_hold_ui()


func _open() -> void:
	if game.xr_enabled and not game.player.valid_tracking:
		return
	_hiding = true
	_set_quest_visible(false)
	window.game = game
	window.show_status()
	window.follow_up_deg = 0.0
	window.follow_left_deg = 0.0
	window.follow_distance = Follow.distance_for(game.xr_enabled)
	window.open(game.player.camera.global_transform)
	_hold_ui()
	# The wake Status is the first thing A does: say so once.
	if game.xr_enabled and game.opening and game.opening.state == "wake" and game.tips:
		game.tips.show_tip("continue", TipDirector.TIPS[4][1])


func _close() -> void:
	_hiding = false
	if game.tips:
		game.tips.done("continue")
	game.windows.release_pointer()
	window.close()
	var pause_up: bool = game.pause != null and game.pause.holds()
	if not pause_up:
		_set_quest_visible(true)
		game.ui.visible = true
	game.release_notices()


func _hold_ui() -> void:
	game.ui.visible = false
	if is_instance_valid(game.xr_panel):
		game.xr_panel.visible = false
	if is_instance_valid(game.xr_pointer):
		game.xr_pointer.visible = false


## The Daily Quest window is hidden (not closed) while Status shows; its state and timers keep running.
func _set_quest_visible(on: bool) -> void:
	if game.daily_quest and is_instance_valid(game.daily_quest.window):
		game.daily_quest.window.visible = on and game.daily_quest.window.state != "closed"
