class_name TipDirector
extends Node
## One-time tips ("Push the stick to move") and first-time slow motion. A tip shows once per
## session (game.settings.tips_seen) and can be replayed from the pause page. Everything here runs
## on real time (Time.get_ticks_msec deltas) because Engine.time_scale is 0.25 during slow motion.
## A System window with the standard contract: priority 3, never interactive.

const TIPS := [
	["move", "Push the stick to move"],
	["select", "Pull the trigger to select"],
	["grip", "Grip to pick up"],
	["dodge", "Move your head to dodge"],
	["continue", "Press A to continue"],
]
const SHOW_TIME := 4.0
const XR_UP_DEG := -22.0
const DESKTOP_UP_DEG := -8.0

var game: Node
var window: TipWindow
var slowmo := SlowMo.new()
var queue: Array = []

var _current := ""
var _current_item: Dictionary = {}
var _hold_left := 0.0
var _slow := false


func _ready() -> void:
	window = TipWindow.new()
	window.name = "TipWindow"
	add_child(window)
	window.chime = func(): if game.audio: game.audio.play_cue("system_chime", window.global_position)


func _process(_delta: float) -> void:
	advance(SystemWindow.real_delta())


func _exit_tree() -> void:
	slowmo.force_normal()


# The System window contract
func window_node() -> SystemWindow:
	return window


func priority() -> int:
	return 3


func interactive() -> bool:
	return false


func on_accept() -> void:
	pass


func on_cancel() -> bool:
	return false


func blocks_notices() -> bool:
	return false


func swallows_input() -> bool:
	return false


func handle_desktop_click(_screen_pos: Vector2, _pressed: bool) -> bool:
	return false


## Tips waiting or showing.
func pending() -> int:
	return queue.size() + (1 if _current != "" else 0)


## Shows a tip once per session. False if it was seen already. `slow` slows the world while it shows.
func show_tip(id: String, text: String, slow := false) -> bool:
	if game.settings.tips_seen.has(id):
		return false
	game.settings.tips_seen[id] = true
	queue.append({"id": id, "text": text, "slow": slow})
	if not _paused():
		_next()
	return true


## The action the tip asks for is done: fold the tip away and let the world go back to full speed.
func done(id: String) -> void:
	for i in range(queue.size() - 1, -1, -1):
		if queue[i]["id"] == id:
			queue.remove_at(i)
	if _current == id:
		_finish()


## Shows every tip again, in order, without slow motion.
func replay_all() -> void:
	for t in TIPS:
		game.settings.tips_seen.erase(t[0])
	for t in TIPS:
		show_tip(t[0], t[1], false)


func advance(real_delta: float) -> void:
	# Slow motion never outlives a pause, a lost headset or a removed one.
	var paused := _paused()
	if paused:
		slowmo.force_normal()
		if _current != "":
			# A tip on screen when the pause starts comes back after it, not lost.
			queue.push_front(_current_item)
			_current = ""
			_slow = false
			window.close()
	else:
		slowmo.tick(real_delta)
	_auto_move_tip()
	var head: Transform3D = game.player.camera.global_transform
	if _current != "" and not paused:
		if window.state == "open":
			_hold_left -= real_delta
			if _hold_left <= 0.0:
				_finish()
		if _slow and not slowmo.active() and window.state != "closing":
			_finish()
	window.tick(real_delta, head)
	if _current == "" and window.state == "closed" and not paused:
		_next()


func _paused() -> bool:
	# The wake's Status window is a System window, not a pause page: its tip ("Press A to continue") shows over it.
	var status_up: bool = game.status != null and game.status.showing()
	return (game.menu_open and not status_up) or (game.xr_enabled and not game.player.valid_tracking)


func reset() -> void:
	queue.clear()
	_current = ""
	_slow = false
	slowmo.force_normal()
	window.close()
	window.tick(window.BLINK_OUT + 0.1, game.player.camera.global_transform)


## The first thing in the headset: tell the player how to walk, until they do.
func _auto_move_tip() -> void:
	if not game.xr_enabled or game.opening.active() or game.menu_open:
		return
	if _current == "move" and game.player.movement_input.length() > 0.1:
		done("move")
	elif not game.settings.tips_seen.has("move"):
		show_tip("move", "Push the stick up or down to walk" if game.player.one_controller() else TIPS[0][1])


func _finish() -> void:
	if _current == "":
		return
	_current = ""
	if _slow:
		slowmo.end()
	_slow = false
	window.close()


func _next() -> void:
	if _current != "" or queue.is_empty() or window.state != "closed":
		return
	var item: Dictionary = queue.pop_front()
	_current_item = item
	_current = item["id"]
	_slow = item["slow"]
	_hold_left = SHOW_TIME
	# Below eye level in XR; just under the crosshair on a flat screen, clear of the HUD hint at the bottom.
	window.follow_up_deg = XR_UP_DEG if game.xr_enabled else DESKTOP_UP_DEG
	window.follow_distance = Follow.distance_for(game.xr_enabled)
	window.square_to_gaze = not game.xr_enabled
	window.show_tip(item["text"])
	window.open(game.player.camera.global_transform)
	if _slow:
		slowmo.begin()
