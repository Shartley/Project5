class_name PauseDirector
extends Node
## Shows the System pause menu (and its settings panel) whenever Rocky's menu page is "pause"
## (Esc, the left menu button, holding B, the pause row of another page) and hides Rocky's flat page
## meanwhile. Rocky's menu code still owns every open and close; this follows set_menu, as
## StatusDirector does. A System window with the standard contract (see SystemWindows): priority 35.

var game: Node
var pause_window: PauseWindow
var settings_window: SettingsWindow
var gate_board: GateBoardWindow
## "" (the pause menu) or "settings".
var sub := ""
## True in the scripted visual playtest, where Rocky's flat pause page must stay visible.
var off := OpeningDirector.scripted_run()

var _wanted := false
var _hiding := false


func _ready() -> void:
	pause_window = PauseWindow.new()
	pause_window.name = "PauseWindow"
	add_child(pause_window)
	pause_window.chosen.connect(_on_row)
	settings_window = SettingsWindow.new()
	settings_window.name = "SettingsWindow"
	settings_window.settings = game.settings
	settings_window.refresh()
	add_child(settings_window)
	settings_window.toggled.connect(_on_toggle)
	settings_window.back_pressed.connect(back)
	gate_board = GateBoardWindow.new()
	gate_board.name = "GateBoardWindow"
	add_child(gate_board)
	gate_board.back_pressed.connect(back)
	gate_board.picked.connect(func(rank: String): game.choose_gate(rank))
	gate_board.campaign_picked.connect(func(id: String): game.choose_campaign(id))
	for w in [pause_window, settings_window, gate_board]:
		w.chime = func(): game.audio.play_cue("system_chime", w.global_position)


## Called by main.gd at the end of set_menu.
func on_menu_changed(id: String) -> void:
	if off:
		return
	_wanted = id == "pause"
	if _wanted:
		if _hiding and sub != "":
			back()  # pausing again from settings: the settings window must not be left behind
			return
		sub = ""
		# In XR the next update_xr tick opens it once tracking is valid; until then Rocky's panel stays.
		if not game.xr_enabled:
			_open()
	elif _hiding:
		_close()


## The menu owns the flat UI: opened (or opening) and not yet closed.
func holds() -> bool:
	return _hiding


func showing() -> bool:
	var w := active_window()
	return _hiding and (w.state == "opening" or w.state == "open")


func active_window() -> SystemWindow:
	return settings_window if sub == "settings" else (gate_board if sub == "gates" else pause_window)


## The System window contract (see SystemWindows).
func window_node() -> SystemWindow:
	return active_window()


func priority() -> int:
	return 35


func interactive() -> bool:
	return showing()


## A / E / Enter resumes, or goes back from settings.
func on_accept() -> void:
	if not showing() or active_window().state != "open":
		return
	if sub != "":
		back()
	else:
		game.set_menu("")


## Esc backs out of settings; in the pause menu it falls through to Rocky's menu, which resumes.
func on_cancel() -> bool:
	if showing() and sub != "":
		back()
		return true
	return false


func blocks_notices() -> bool:
	return showing()


func swallows_input() -> bool:
	return false


## Left clicks go to the window while it shows. True = consumed.
func handle_desktop_click(screen_pos: Vector2, pressed: bool) -> bool:
	if not showing():
		return false
	var w := active_window()
	if w.state == "open":
		game.windows.pointer.desktop_click(w, game.player.camera, screen_pos, pressed)
	return true


func update_xr(_delta: float) -> void:
	if not _wanted:
		return
	if not _hiding:
		_open()
	if _hiding:
		_hold_ui()


func _head() -> Transform3D:
	return game.player.camera.global_transform


func _place(w: SystemWindow) -> void:
	w.follow_up_deg = 0.0
	w.follow_left_deg = 0.0
	w.follow_distance = Follow.distance_for(game.xr_enabled)
	w.open(_head())


func _open() -> void:
	if game.xr_enabled and not game.player.valid_tracking:
		return
	_hiding = true
	pause_window.set_xr(game.xr_enabled)
	pause_window.set_gate(_gate_mode())
	pause_window.set_armory(game.room == "hub")
	pause_window.set_drill(game.room == "hub" and not game.xr_enabled)
	_set_quest_visible(false)
	_place(pause_window)
	_hold_ui()


func _close() -> void:
	_hiding = false
	sub = ""
	game.windows.release_pointer()
	pause_window.close()
	settings_window.close()
	gate_board.close()
	_set_quest_visible(true)
	if not (game.status and game.status.holds()):
		game.ui.visible = true
	game.release_notices()


func _hold_ui() -> void:
	game.ui.visible = false
	if is_instance_valid(game.xr_panel):
		game.xr_panel.visible = false
	if is_instance_valid(game.xr_pointer):
		game.xr_pointer.visible = false


## The Daily Quest window is hidden (not closed) behind the menu; its state and timers keep running.
func _set_quest_visible(on: bool) -> void:
	if on and game.status and game.status.holds():
		return
	if game.daily_quest and is_instance_valid(game.daily_quest.window):
		game.daily_quest.window.visible = on and game.daily_quest.window.state != "closed"


## SETTINGS and BACK: swap the two windows in the same place.
func open_settings() -> void:
	if not _hiding or sub == "settings":
		return
	sub = "settings"
	game.windows.release_pointer()
	settings_window.settings = game.settings
	settings_window.refresh()
	pause_window.close()
	_place(settings_window)


func open_gates() -> void:
	if not _hiding or sub != "":
		return
	sub = "gates"
	game.windows.release_pointer()
	gate_board.show_options(GateRanks.rank_for_level(game.player_level()), game.get_node("/root/Progress"))
	pause_window.close()
	_place(gate_board)


func back() -> void:
	if not _hiding or sub == "":
		return
	var was := sub
	sub = ""
	game.windows.release_pointer()
	(gate_board if was == "gates" else settings_window).close()
	pause_window.set_gate(_gate_mode())
	pause_window.set_armory(game.room == "hub")
	pause_window.set_drill(game.room == "hub" and not game.xr_enabled)
	_place(pause_window)


## The LEAVE GATE row: only in a gate, and sealed in a red one until its boss dies.
func _gate_mode() -> String:
	if game.room == "shadow_drill":
		return "drill"
	if not game.in_gate_room():
		return "board" if game.can_choose_gate() else ""
	return "sealed" if game.sealed_gate() else "leave"


func _on_row(id: String) -> void:
	match id:
		"leave_gate": game.handle_ui("hub", null)
		"resume": game.set_menu("")
		"status": game.handle_ui("stats", null)
		"settings": open_settings()
		"gates": open_gates()
		"armory": game.handle_ui("armory", null)
		"drill": game.handle_ui("shadow_drill", null)
		"tips": game.handle_ui("tips", null)
		"quit": game.handle_ui("quit_to_title", null)


func _on_toggle(id: String) -> void:
	game.handle_ui("setting", id)
	settings_window.refresh()
