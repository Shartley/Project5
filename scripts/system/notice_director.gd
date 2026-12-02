class_name NoticeDirector
extends Node
## Level-up and gate-cleared notices: small floating windows, one at a time, off to the side.
## They have no buttons and take no input. A notice waits while a menu, the title, a System
## window that takes input or the Daily Quest window (offer, progress or QUEST COMPLETE) is up,
## and one that is open when that starts folds away and goes back to the front of the queue.

const NOTICE_TIME := 3.0
const GATE_TIME := 4.0

var game: Node
var window: SystemNoticeWindow
var queue: Array = []

var _current: Dictionary = {}
var _hold_left := 0.0


func _ready() -> void:
	window = SystemNoticeWindow.new()
	window.name = "NoticeWindow"
	add_child(window)
	window.chime = func(): game.audio.play_cue("system_chime", window.global_position)


func _process(_delta: float) -> void:
	advance(SystemWindow.real_delta())


func showing() -> bool:
	return window.state != "closed"


## The System window contract (see SystemWindows): never interactive, never blocks toasts.
func window_node() -> SystemWindow:
	return window


func priority() -> int:
	return 5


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


## Queues a notice. A level-up merges into the newest level notice while that one has not
## started opening (still queued, or opened this instant at progress 0); otherwise it is new.
func push(kind: String, data: Dictionary) -> void:
	if kind == "level":
		var target: Dictionary = {}
		if not queue.is_empty():
			if queue.back()["kind"] == "level":
				target = queue.back()
		elif not _current.is_empty() and _current["kind"] == "level" and window.state == "opening" and window.progress <= 0.0:
			target = _current
		if not target.is_empty():
			target["data"]["to"] = data["to"]
			target["data"]["points"] = int(target["data"]["points"]) + int(data["points"])
			if target == _current:
				window.show_notice("level", _current["data"])
			return
	queue.append({"kind": kind, "data": data.duplicate(true)})


func advance(delta: float) -> void:
	if not _current.is_empty():
		if _held(false):
			queue.push_front(_current)
			_current = {}
			window.close()
		elif window.state == "open":
			_hold_left -= delta
			if _hold_left <= 0.0:
				_current = {}
				window.close()
		return
	if window.state == "closed" and not queue.is_empty() and not _held(true):
		_open(queue.pop_front())


func reset() -> void:
	queue.clear()
	_current = {}
	window.close()
	window.tick(window.BLINK_OUT + 0.1, _head())


func _held(opening: bool) -> bool:
	if game.menu_open:
		return true
	if game.opening and game.opening.active():
		return true
	if game.windows.top() != null:
		return true
	if game.daily_quest and game.daily_quest.window.state != "closed":
		return true
	if opening and game.xr_enabled and not game.player.valid_tracking:
		return true
	return false


func _open(item: Dictionary) -> void:
	_current = item
	_hold_left = GATE_TIME if item["kind"] in ["gate", "job_change", "job_acquired"] else NOTICE_TIME
	var off: Vector2 = game.daily_quest.workout_offset()
	window.follow_up_deg = off.x
	window.follow_left_deg = off.y
	window.follow_distance = Follow.distance_for(game.xr_enabled)
	# Off XR the notice squares to the gaze so its rows stay aligned on a flat screen;
	# in the headset it faces the head like every System window.
	window.square_to_gaze = not game.xr_enabled
	window.show_notice(item["kind"], item["data"])
	window.open(_head())


func _head() -> Transform3D:
	return game.player.camera.global_transform
