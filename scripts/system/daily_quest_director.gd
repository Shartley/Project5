class_name DailyQuestDirector
extends Node
## Wakes the player with the Daily Quest window in the hub and keeps it in step with
## Rocky's workout. Not a Rocky menu: the game keeps running behind the window.

const COMPLETE_SHOW_TIME := 3.0
const WORKOUT_UP_DEG := 25.0
const WORKOUT_LEFT_DEG := 20.0
## Desktop and browser (window 0.8 m away): 4 deg below eye level and 30 deg left, so the whole window is on screen at 16:9 and clear of the stats, notify line, crosshair and punch prompt.
const DESKTOP_WORKOUT_UP_DEG := -4.0
const DESKTOP_WORKOUT_LEFT_DEG := 30.0

var game: Node
var woken := false
## The old exercise offer (Rocky's workout). Off in play: the Daily Quest is now fight goals
## (CombatQuest). Tests of the exercise flow switch it on.
var auto_offer := false
var window: DailyQuestWindow

## The strength part (push-ups, then sit-ups) runs before Rocky's workout.
var routine: DailyRoutine
var strength_active := false
var body := BodyActions.new()
## Tests set this instead of reading the device: {mode, head, buttons}.
var test_input := {}

var _close_in := -1.0
var _calib_t := 0.0
var _handoff_t := 0.0
var _handoff_warned := false


func _ready() -> void:
	window = DailyQuestWindow.new()
	window.name = "DailyQuestWindow"
	add_child(window)
	window.accepted.connect(accept)
	window.later.connect(later)
	window.chime = func(): game.audio.play_cue("system_chime", window.global_position)


func _process(delta: float) -> void:
	advance(SystemWindow.real_delta())
	if strength_active and not game.menu_open:
		update_strength(delta)


## Drives the complete-then-close timer.
func advance(delta: float) -> void:
	if _close_in < 0.0:
		return
	_close_in -= delta
	if _close_in <= 0.0:
		_close_in = -1.0
		window.close()


func showing_buttons() -> bool:
	return (window.state == "opening" or window.state == "open") and window.has_buttons()


## The System window contract (see SystemWindows).
func window_node() -> SystemWindow:
	return window


func priority() -> int:
	return 20


func interactive() -> bool:
	return showing_buttons() and not game.menu_open


func on_accept() -> void:
	accept()


## Esc is LATER, on desktop and in XR.
func on_cancel() -> bool:
	later()
	return true


func blocks_notices() -> bool:
	return false


func swallows_input() -> bool:
	return false


func on_menus_closed(room: String) -> void:
	if woken or room != "hub" or Progress.workout_state != "available":
		return
	if game.opening and game.opening.active():
		return  # the opening offers the first quest itself, after the Status window
	woken = true
	if auto_offer: open_offer()
	else:
		game.show_daily_goals()
		game.auto_gate()


func open_offer() -> void:
	if Progress.workout_state != "available":
		return
	_close_in = -1.0
	window.follow_up_deg = 0.0
	window.follow_left_deg = 0.0
	window.follow_distance = Follow.distance_for(game.xr_enabled)
	window.show_offer()
	window.open(_head())
	_sync_gate_alert()


## (up, left) in degrees for the progress and complete states: the spec's offset in XR, the desktop one otherwise.
func workout_offset() -> Vector2:
	if game.xr_enabled:
		return Vector2(WORKOUT_UP_DEG, WORKOUT_LEFT_DEG)
	return Vector2(DESKTOP_WORKOUT_UP_DEG, DESKTOP_WORKOUT_LEFT_DEG)


func accept() -> void:
	if showing_buttons():
		game.start_daily_quest()


func later() -> void:
	if showing_buttons():
		window.close()


## ACCEPT: the strength rows first. The standing height is read now, while the player is up.
func begin_strength() -> void:
	if strength_active or Progress.workout_state != "available":
		return
	routine = DailyRoutine.new()
	strength_active = true
	body = BodyActions.new()
	_calib_t = 0.5
	_handoff_t = 0.0
	_handoff_warned = false
	_try_calibrate()
	_close_in = -1.0
	var off := workout_offset()
	window.follow_up_deg = off.x
	window.follow_left_deg = off.y
	window.follow_distance = Follow.distance_for(game.xr_enabled)
	window.show_strength(0, 0)
	if window.state == "closed":
		window.open(_head())
		_sync_gate_alert()
	else:
		window.open(_head())
		window.move_to(_head())
	game.notify("Daily quest: 10 push-ups / 10 sit-ups, then Rocky's workout")


func _mode() -> String:
	return "full" if game.xr_enabled and game.settings.body_moves != "buttons" else "buttons"


func _try_calibrate() -> void:
	if _mode() == "full" and body.standing_height <= 0.0:
		body.calibrate(game.player.camera.position.y)


## One rep of `kind` from any source. Fills the current row; hands over to Rocky's workout when both are full.
func submit_rep(kind: String) -> bool:
	if not strength_active or not routine.submit(kind):
		return false
	game.audio.play_cue("good")
	if routine.strength_done():
		_hand_off()
	elif window.state == "opening" or window.state == "open":
		window.show_strength(int(routine.counts["pushup"]), int(routine.counts["situp"]))
	return true


## A in Buttons mode: one rep of whatever is next.
func press_a() -> void:
	if strength_active:
		submit_rep(routine.current())


## on_workout_started() ends the strength part. With tracking lost it retries at most every 0.5 s and warns once per drop.
func _hand_off() -> void:
	if _handoff_t > 0.0:
		return
	_handoff_t = 0.5
	if game.xr_enabled and not game.player.valid_tracking:
		if not _handoff_warned:
			_handoff_warned = true
			game.notify("Restore headset and controller tracking before starting the workout.")
		return
	_handoff_warned = false
	game.start_workout()


func update_strength(delta: float) -> void:
	if not strength_active:
		return
	_handoff_t = maxf(_handoff_t - delta, 0.0)
	if routine.strength_done():
		_hand_off()
		return
	_calib_t -= delta
	if _calib_t <= 0.0:
		_calib_t = 0.5
		_try_calibrate()
	var s := _input_sample()
	body.only = routine.current()
	for kind in body.rep_events(delta, s["head"], s["mode"], s["buttons"]):
		submit_rep(kind)
		if not strength_active:
			return


func _input_sample() -> Dictionary:
	if not test_input.is_empty():
		return {"mode": test_input.get("mode", "buttons"), "head": test_input.get("head", Transform3D.IDENTITY), "buttons": test_input.get("buttons", {})}
	if _mode() == "full":
		return {"mode": "full", "head": game.player.camera.transform, "buttons": {}}
	# Desktop has no body to read: U is a push-up, I a sit-up. On Quest Buttons mode A comes in as press_a().
	return {"mode": "buttons", "head": Transform3D.IDENTITY, "buttons": {
		"pushup": Input.is_physical_key_pressed(KEY_U), "situp": Input.is_physical_key_pressed(KEY_I)}}


func on_workout_started() -> void:
	strength_active = false
	_close_in = -1.0
	var off := workout_offset()
	window.follow_up_deg = off.x
	window.follow_left_deg = off.y
	window.follow_distance = Follow.distance_for(game.xr_enabled)
	window.show_progress(0)
	if window.state == "closed":
		window.open(_head())
		_sync_gate_alert()
	else:
		# Already up, or closing: bring it back and glide aside (no second chime or unfold).
		# move_to replaces any follow glide in progress, so that cannot undo the move.
		window.open(_head())
		window.move_to(_head())


func on_rep(reps: int) -> void:
	if window.state == "opening" or window.state == "open":
		window.show_progress(reps)


func on_workout_finished() -> void:
	window.follow_distance = Follow.distance_for(game.xr_enabled)
	if window.state == "closed" or window.state == "closing":
		window.open(_head())
	window.show_complete()
	_close_in = COMPLETE_SHOW_TIME


func close_now() -> void:
	strength_active = false
	_close_in = -1.0
	_release_xr()
	window.close()
	window.tick(window.BLINK_OUT + 0.1, _head())


func reset() -> void:
	woken = false
	close_now()


## Left clicks are swallowed while the buttons show (the mouse is free then, so a click
## must never swing the sword). Only an open window takes them. True = consumed.
func handle_desktop_click(screen_pos: Vector2, pressed: bool) -> bool:
	if not showing_buttons():
		return false
	if window.state != "open":
		return true
	game.windows.pointer.desktop_click(window, game.player.camera, screen_pos, pressed)
	return true


## An open Daily Quest window takes the hub from the gate alert at once, not on the alert's next frame.
func _sync_gate_alert() -> void:
	if game.gate_alert:
		game.gate_alert.advance(0.0)


func _release_xr() -> void:
	game.windows.release_pointer()


func _head() -> Transform3D:
	return game.player.camera.global_transform
