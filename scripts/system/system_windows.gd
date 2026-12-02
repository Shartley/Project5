class_name SystemWindows
extends Node
## One manager for the floating System windows: the title, Status, the Daily Quest and the gate
## alert. It picks the top interactive window each frame and routes clicks, OK/cancel keys, the A
## intent and the XR ray to that window only. It owns the one WindowPointer and is the only writer
## of Input.mouse_mode for System windows (Rocky's set_menu still owns the menu cases).
##
## A director provides:
##   window_node() -> SystemWindow     its window
##   priority() -> int                 higher is on top
##   interactive() -> bool             buttons showing and the window accepting input
##   on_accept() -> void               E / Enter (not Space) / A
##   on_cancel() -> bool               Esc; true if it consumed the key
##   blocks_notices() -> bool          toasts are held while it shows
##   swallows_input() -> bool          consumes every key and click while it is on top (the title)
##   on_any_press() -> void            (optional) any key or button press while a swallowing window is on top
##   handle_desktop_click(pos, pressed) -> bool
## and optionally update_xr(delta) for per-frame XR work other than the pointer.

var game: Node
## Registered directors, highest priority first.
var directors: Array = []
var pointer: WindowPointer

var _mouse_freed := false


func _ready() -> void:
	pointer = WindowPointer.new()
	pointer.name = "WindowPointer"
	add_child(pointer)


func register(director) -> void:
	directors.append(director)
	directors.sort_custom(func(a, b): return a.priority() > b.priority())


## The highest-priority interactive window, or null.
func top() -> Variant:
	for d in directors:
		if d.interactive():
			return d
	return null


## True while a window wants Rocky's toasts held back.
func blocking() -> bool:
	for d in directors:
		if d.blocks_notices():
			return true
	return false


## Keys and left clicks for the top window. True = consumed.
func handle_event(event: InputEvent) -> bool:
	var t: Variant = top()
	if t == null:
		return false
	var swallow: bool = t.swallows_input()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if swallow or not game.xr_enabled:
			t.handle_desktop_click(event.position, event.pressed)
			return true
		return swallow
	if event.is_action_pressed("pause_game") and t.on_cancel():
		return true
	if swallow and t.has_method("on_any_press") and event.is_pressed() and not event.is_echo() and not (event is InputEventMouseMotion):
		t.on_any_press()
		return true
	if (swallow or not game.xr_enabled) and (event.is_action_pressed("interact") or (event.is_action_pressed("ui_accept") and not _is_space(event))):
		t.on_accept()
		return true
	return swallow


## The A intent ("interact") goes to the top window. The title swallows every intent.
func handle_intent(id: String) -> bool:
	var t: Variant = top()
	if t == null:
		return false
	if id == "interact":
		t.on_accept()
		return true
	return t.swallows_input()


## Per-frame XR work: each director's own prep, then the one pointer on the top window.
func update_xr(delta: float) -> void:
	for d in directors:
		if d.has_method("update_xr"):
			d.update_xr(delta)
	var t: Variant = top()
	if t == null:
		release_pointer()
	else:
		pointer.update_xr(t.window_node(), game.player, true)


## Lets go of a held XR button and hides the gold cube.
func release_pointer() -> void:
	if pointer:
		pointer.release()
		pointer.hide()


## Mouse ownership on desktop: free while an interactive window shows (and no Rocky menu is
## open), recaptured once when that ends.
func _process(_delta: float) -> void:
	if game == null:
		return
	if game.xr_enabled:
		return
	if top() != null and not game.menu_open:
		if not _mouse_freed or Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
			game.set_mouse_captured(false)
		_mouse_freed = true
	elif _mouse_freed:
		_mouse_freed = false
		if not game.menu_open:
			game.set_mouse_captured(true)


func _is_space(event: InputEvent) -> bool:
	return event is InputEventKey and (event.keycode == KEY_SPACE or event.physical_keycode == KEY_SPACE)
