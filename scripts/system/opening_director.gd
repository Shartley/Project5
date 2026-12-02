class_name OpeningDirector
extends Node

## CONTINUE found yesterday's Daily Quest unfinished: the Penalty Zone opens after the wake.
var penalty_due := false
## The opening, end to end: the title card, the tutorial hall (six lessons), the practice dungeon (three
## slow goblins, then the System NOTIFICATION; both run by TutorialDirector), a white fade of
## WHITE_TIME, the wake in the AR room at full brightness, the Status window blinking in, and when it
## closes the first Daily Quest offer. state: "title", "tutorial", "practice", "white", "wake" or "done".
## The temple stays in the project but the opening no longer enters it.
##
## CONTINUE (when a save exists) loads it and goes home to the wake with the state restored; NEW GAME
## (after a confirm when there is a save) erases the save, resets the state and starts the tutorial.
##
## SKIP OPENING (or Rocky's set_menu("") at startup) goes straight to the wake. Rocky's welcome menu
## state stays open but hidden during the title; the wake never darkens passthrough or AR lighting.
## A System window with the standard contract: priority 40, interactive only on the title card.

const WHITE_TIME := 1.2
## Light scale at wake 0 (see Main.set_wake). The opening itself never goes below 1.0.
const DARK := 0.08

var game: Node
var window: TitleCard
var state := "done"
## Times the opening ended on the Daily Quest offer.
var finished_count := 0
## The opening has been played, skipped or loaded from a save. Nothing is saved before it is true.
var tutorial_done := false

var _t := 0.0
var _entered := false
var _backdrop: MeshInstance3D
var _white: MeshInstance3D
var _pending_start := false


func _ready() -> void:
	window = TitleCard.new()
	window.name = "TitleCard"
	add_child(window)
	window.skip_pressed.connect(skip)
	window.continue_pressed.connect(continue_game)
	window.new_game_confirmed.connect(new_game)
	window.chime = func(): game.audio.play_cue("system_chime", window.global_position)


func _process(_delta: float) -> void:
	advance(SystemWindow.real_delta())


func _exit_tree() -> void:
	for q in [_backdrop, _white]:
		if is_instance_valid(q):
			q.queue_free()


## True when the command line runs the scripted visual playtest, which drives Rocky's own
## pages directly and so skips the opening.
static func scripted_run() -> bool:
	for a in OS.get_cmdline_args():
		if a.ends_with("visual_playtest.gd") or a.ends_with("campaign_playtest.gd"):
			return true
	return false


## The title card: UI hidden, Rocky's welcome held open, the card up (once tracking is valid in XR).
func show_title() -> void:
	if state != "done":
		dismiss_now()
	if not game.menu_open or game.ui.page != "welcome":
		game.set_menu("welcome")
	if game.daily_quest:
		game.daily_quest.reset()
	state = "title"
	_t = 0.0
	_pending_start = false
	_hold_ui()
	game.set_wake(1.0)
	_hide_room(true)
	_make_backdrop()
	_close_window()
	window.follow_up_deg = 0.0
	window.follow_left_deg = 0.0
	window.follow_distance = Follow.distance_for(game.xr_enabled)
	var save_state := SaveGame.status()
	window.show_card(save_state == "ok", SaveGame.notice_for(save_state))
	if save_state == "version" or save_state == "corrupt":
		game.notify(SaveGame.notice_for(save_state))
	if not game.xr_enabled:
		window.open(_head())


func active() -> bool:
	return state != "done"


func in_title() -> bool:
	return state == "title"


## The System window contract (see SystemWindows).
func window_node() -> SystemWindow:
	return window


func priority() -> int:
	return 40


func interactive() -> bool:
	return state == "title"


func on_accept() -> void:
	request_start()


## Esc is swallowed while the title card is up (and answers NO to "Start over?").
func on_cancel() -> bool:
	window.answer_no()
	return true


func blocks_notices() -> bool:
	return state == "title" or state == "white" or state == "wake"


## While the title card is on top the manager consumes every key and click.
func swallows_input() -> bool:
	return true


## Any key or button (SystemWindows calls this for each press while the card is on top).
func on_any_press() -> void:
	request_start()


## Desktop starts at once. In XR the tutorial starts when the buttons are let go, so a held A is not
## read as the first kneel.
func request_start() -> void:
	if state != "title" or window.confirming:
		return
	if game.xr_enabled:
		_pending_start = true
	else:
		start()


## Title card to the tutorial hall.
func start() -> void:
	if state != "title":
		return
	if SaveGame.exists():
		continue_game()  # with a save, "press any button" is CONTINUE; a new game needs NEW GAME + YES
		return
	_leave_title()
	state = "tutorial"
	game.change_room("tutorial")


## CONTINUE: the save is loaded, home is rebuilt from it (a save made in a gate restores at home), and
## the wake plays as usual with the Status window.
func continue_game() -> void:
	if state != "title":
		return
	var loaded := SaveGame.load_into(game.settings)
	if loaded["status"] != "ok":
		game.notify(SaveGame.notice_for(loaded["status"]))
		return
	_leave_title()
	state = "continuing"  # not the title any more, so rebuilding the room does not end the opening
	tutorial_done = true
	game.after_load(bool(loaded["trial_offered"]))
	game.combat_quest.setup(GateRanks.rank_for_level(game.player_level()))
	if not loaded.get("quest", {}).is_empty():
		game.combat_quest.from_dict(loaded["quest"])
	penalty_due = bool(loaded.get("penalty_due", false))
	game.sync_rank()  # older saves may hold rank D from a first clear at level 1
	_wake()


## NEW GAME (confirmed, or there was no save): the save is erased, the state is reset, the tutorial starts.
func new_game() -> void:
	if state != "title":
		return
	SaveGame.erase()
	tutorial_done = false
	game.reset_progress()
	start()


## SKIP OPENING (or any other end of the title): straight to the wake.
func skip() -> void:
	if state == "done" or state == "wake":
		return
	tutorial_done = true
	_leave_title()
	_wake()


## Ends the opening at once: card closed, overlays gone, Rocky's UI back. The caller closes the menu.
func dismiss_now() -> void:
	if state == "done":
		return
	_leave_title()
	state = "done"
	_free_quad(_white)
	_white = null
	game.set_wake(1.0)
	game.ui.visible = true
	game.release_notices()


## The gate at the end of the hall: on to the practice dungeon.
func on_hall_left() -> void:
	if state != "tutorial":
		return
	state = "practice"
	game.change_room("practice")


## The NOTIFICATION was accepted and the view is white.
func on_practice_finished() -> void:
	if state != "practice":
		return
	tutorial_done = true
	state = "white"
	_t = 0.0
	_entered = false
	_white = _quad(Color.WHITE, 100, 0.2)
	_set_alpha(_white, 1.0)


func advance(delta: float) -> void:
	match state:
		"white":
			if not _entered:
				_entered = true
				game.change_room("hub")  # the practice room's own fade goes with the room; ours covers the cut
				return
			_t += delta
			_set_alpha(_white, 1.0 - clampf(_t / WHITE_TIME, 0.0, 1.0))
			if _t >= WHITE_TIME:
				_free_quad(_white)
				_white = null
				_wake()


## Wake in the hub at full brightness; Status blinks in. Closing it ends the opening.
func _wake() -> void:
	if game.room != "hub":
		game.change_room("hub")
	state = "wake"
	game.set_wake(1.0)
	game.ui.visible = true
	game.set_menu("stats")


## Called by main.set_menu at its end. Closing the Status window (menu back to nothing) finishes.
func on_menu_changed(id: String) -> void:
	if state != "wake" or id != "":
		return
	state = "done"
	finished_count += 1
	game.ui.visible = true
	game.release_notices()
	if game.daily_quest:
		game.daily_quest.woken = true
		if penalty_due:
			penalty_due = false
			game.notify("Yesterday's Daily Quest was left unfinished.")
			game.get_node("/root/Progress").workout_state = "penalty"
			game.start_penalty()
		elif game.daily_quest.auto_offer: game.daily_quest.open_offer()
		else:
			game.show_daily_goals()
			game.auto_gate()


## Left clicks are swallowed for the whole title. A click that is not on SKIP OPENING starts the
## tutorial when it is released. True = consumed.
func handle_desktop_click(screen_pos: Vector2, pressed: bool) -> bool:
	if state != "title":
		return false
	if window.state == "open":
		if pressed:
			window.button_hit = false
		game.windows.pointer.desktop_click(window, game.player.camera, screen_pos, pressed)
		if not pressed and state == "title" and not window.button_hit and not window.confirming:
			start()
	return true


func update_xr(_delta: float) -> void:
	if state != "title":
		return
	if window.state == "closed" and game.player.valid_tracking:
		window.open(_head())
	_hold_ui()
	var down := _xr_any_down()
	if window.confirming:
		_pending_start = false
	elif down:
		_pending_start = true
	elif _pending_start and game.player.valid_tracking:
		start()


## Grips, A and B count as "any button". The trigger is the pointer for SKIP OPENING.
func _xr_any_down() -> bool:
	var p: Node = game.player
	if p.xr_float("grip_value", true) > 0.6 or p.xr_float("grip_value", false) > 0.6:
		return true
	return _xr_button("interact", false) or _xr_button("stats", false)


func _xr_button(action: String, left_hand: bool) -> bool:
	var p: Node = game.player
	if p.simulated:
		return bool(p.simulated_inputs.get(action, false))
	var c: XRController3D = p.left if left_hand else p.right
	return c.is_button_pressed(action)


func _leave_title() -> void:
	if state == "title":
		_hide_room(false)
	_pending_start = false
	game.windows.release_pointer()
	_close_window()
	_free_quad(_backdrop)
	_backdrop = null
	game.ui.visible = true


## Rocky's flat UI and the XR panel stay hidden for as long as the title card is up.
func _hold_ui() -> void:
	game.ui.visible = false
	if is_instance_valid(game.xr_panel):
		game.xr_panel.visible = false
	if is_instance_valid(game.xr_pointer):
		game.xr_pointer.visible = false


func _close_window() -> void:
	window.close()
	window.tick(window.BLINK_OUT + 0.1, _head())


func _head() -> Transform3D:
	return game.player.camera.global_transform


## The room (wall text included) and the dagger are hidden behind the card, and shown again after.
func _hide_room(hidden: bool) -> void:
	if is_instance_valid(game.world):
		game.world.visible = not hidden
	game.player.set_armed(not hidden)


## Black behind the card. Drawn before the window, over the room and the passthrough.
func _make_backdrop() -> void:
	_free_quad(_backdrop)
	_backdrop = _quad(Color.BLACK, -100, 0.3)
	_set_alpha(_backdrop, 1.0)


func _quad(color: Color, priority_: int, distance: float) -> MeshInstance3D:
	var quad := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2(4, 4)
	quad.mesh = mesh
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.no_depth_test = true
	m.render_priority = priority_
	m.albedo_color = color
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material_override = m
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.player.camera.add_child(quad)
	quad.position = Vector3(0, 0, -distance)
	return quad


func _set_alpha(quad: MeshInstance3D, alpha: float) -> void:
	if not is_instance_valid(quad):
		return
	quad.visible = alpha > 0.001
	var m: StandardMaterial3D = quad.material_override
	m.albedo_color.a = alpha


func _free_quad(quad: MeshInstance3D) -> void:
	if is_instance_valid(quad):
		quad.get_parent().remove_child(quad)
		quad.queue_free()
