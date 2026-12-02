class_name WindowPointer
extends Node
## Pointer input for a world-space SystemWindow: desktop mouse clicks and the XR ray, trigger and poke.
## One instance per owner; the gold cube shows where the XR ray lands.

const TRIGGER_PRESS := 0.6

var _pointer: MeshInstance3D
var _window: SystemWindow
var _xr_pressed := false
var _xr_pixel := Vector2.ZERO


## Sends a desktop mouse press or release at `screen_pos` into the window. A press that
## misses the window sends nothing; a release that misses lets go of the button.
func desktop_click(window: SystemWindow, cam: Camera3D, screen_pos: Vector2, pressed: bool) -> void:
	var hit: Variant = window.ray_hit(cam.project_ray_origin(screen_pos), cam.project_ray_normal(screen_pos))
	if hit != null:
		window.push_pointer(hit, pressed)
	elif not pressed:
		window.push_pointer(Vector2(-1, -1), false)


## Ray from the right controller (the left if only it is tracked) plus trigger, or a poke with the fingertip. `active` false
## (or a window that is not fully open, or lost tracking) hides the cube and releases the button.
func update_xr(window: SystemWindow, player: Node, active: bool) -> void:
	_ensure_pointer()
	if window != _window:
		_release_xr()
		_window = window
	if not active or window.state != "open" or not player.hand_available():
		hide()
		_release_xr()
		return
	var aim: Node3D = player.pointer_aim()
	var origin := aim.global_position
	var pixel: Variant = null
	# Only the face of the window counts, not a ray arriving from behind it.
	if (window.global_transform.affine_inverse() * origin).z > 0.0:
		pixel = window.ray_hit(origin, -aim.global_basis.z)
	var poke: Variant = null
	for point: Vector3 in player.poke_points():
		poke = window.poke_hit(point)
		if poke != null:
			break
	if poke != null:
		pixel = poke
	if pixel == null:
		hide()
		_release_xr()
		return
	var pressed: bool = poke != null or player.xr_float("trigger_value", player.pointer_hand_is_left()) > TRIGGER_PRESS
	window.push_pointer(pixel, pressed)
	_xr_pressed = pressed
	_xr_pixel = pixel
	var local := Vector3((pixel.x / window.pixels.x - 0.5) * window.size_m.x, (0.5 - pixel.y / window.pixels.y) * window.size_m.y, 0.01)
	_pointer.global_position = window.global_transform * local
	_pointer.visible = true


func hide() -> void:
	if _pointer:
		_pointer.visible = false


## Lets go of a button the XR pointer is holding down.
func release() -> void:
	_release_xr()


func _release_xr() -> void:
	if _xr_pressed and is_instance_valid(_window):
		_window.push_pointer(_xr_pixel, false)
	_xr_pressed = false


func _ensure_pointer() -> void:
	if _pointer:
		return
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.012, 0.012, 0.012)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = SystemStyle.GOLD
	mesh.material = material
	_pointer = MeshInstance3D.new()
	_pointer.mesh = mesh
	_pointer.top_level = true
	_pointer.visible = false
	add_child(_pointer)
