class_name SystemWindow
extends Node3D
## A world-space System window: blinks open, lazily follows the head, takes pointer clicks.
## Callers add controls to `content` (a Panel PIXELS minus the glow margin in size inside the SubViewport).

signal opened
signal closed

const SIZE := Vector2(0.62, 0.5)
const PIXELS := Vector2i(744, 600)
const BLINK_IN := 0.6
const BLINK_OUT := 0.3
const POKE_RANGE := 0.025
## Transparent margin (viewport pixels) around the styled panel so its glow is not clipped.
const GLOW_MARGIN := 32

var state := "closed" # closed | opening | open | closing
var progress := 0.0
var content: Control
var auto_tick := true
var follow_up_deg := 0.0
var follow_left_deg := 0.0
## Side notices square to the gaze (parallel to the view plane) off XR, so rows do not skew in perspective.
var square_to_gaze := false
var follow_distance := Follow.DISTANCE
## The rails and their glow (System Blue unless a window asks for another: ARISE violet, quest gold).
var accent := Color("2FB6FF")
## Per-instance size: quad metres and viewport pixels. Change both with set_window_size().
var size_m := SIZE
var pixels := PIXELS
## Called with no arguments when an opening starts from closed.
var chime: Callable

static var _glass: Texture2D

## Seconds between looks at the content when the Quest budget stops redrawing it.
const CONTENT_CHECK := 0.1
## Frames the viewport keeps drawing after something changed (layout settles over a pass or two).
const REDRAW_FRAMES := 3

var _viewport: SubViewport
var _redraw := 0
var _content_sig := 0
var _check_t := 0.0
var _mesh: MeshInstance3D
var _material: ShaderMaterial
var _out_timer := 0.0
var _gliding := false
var _glide_t := 0.0
var _glide_from := Transform3D.IDENTITY
var _glide_to := Transform3D.IDENTITY


func _init() -> void:
	_viewport = SubViewport.new()
	_viewport.size = pixels
	_viewport.transparent_bg = true
	_viewport.disable_3d = true
	_viewport.gui_embed_subwindows = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)

	content = Panel.new()
	content.name = "Content"
	content.position = Vector2(GLOW_MARGIN, GLOW_MARGIN)
	content.size = Vector2(pixels) - Vector2(GLOW_MARGIN, GLOW_MARGIN) * 2.0
	content.add_theme_stylebox_override("panel", SystemStyle.panel_style())
	_viewport.add_child(content)

	var quad := QuadMesh.new()
	quad.size = size_m
	_material = ShaderMaterial.new()
	_material.shader = load("res://scripts/system/blink.gdshader")
	_material.set_shader_parameter("content", _viewport.get_texture())
	_material.set_shader_parameter("progress", 0.0)
	_material.set_shader_parameter("glass_noise", _glass_texture())
	_material.set_shader_parameter("pixels", Vector2(pixels))
	_material.set_shader_parameter("margin", float(GLOW_MARGIN))
	_mesh = MeshInstance3D.new()
	_mesh.mesh = quad
	_mesh.material_override = _material
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)
	visible = false


## The cracked-glass noise, baked once (cell-edge cracks, seamless) and shared by every window.
static func _glass_texture() -> Texture2D:
	if _glass == null:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_CELLULAR
		n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		n.cellular_jitter = 1.0
		n.fractal_type = FastNoiseLite.FRACTAL_NONE
		n.frequency = 0.02
		n.seed = 5
		_glass = ImageTexture.create_from_image(n.get_seamless_image(256, 256, false, false, 0.1, true))
	return _glass


## Recolours the rails and their glow.
func set_accent(color: Color) -> void:
	accent = color
	_material.set_shader_parameter("accent", color)


## Resizes the quad, the viewport and the content panel. Call from a subclass _init.
func set_window_size(metres: Vector2, px: Vector2i) -> void:
	size_m = metres
	pixels = px
	_viewport.size = px
	content.size = Vector2(px) - Vector2(GLOW_MARGIN, GLOW_MARGIN) * 2.0
	(_mesh.mesh as QuadMesh).size = metres
	_material.set_shader_parameter("pixels", Vector2(px))


## Seconds of real time since the last frame, the same for every System window and director this
## frame. Engine.time_scale slows _process deltas (first-time slow motion), but System windows
## must blink and time out at full speed.
static var _real_frame := -1
static var _real_msec := 0
static var _real_dt := 0.0


static func real_delta() -> float:
	var frame := Engine.get_process_frames()
	if frame != _real_frame:
		var now := Time.get_ticks_msec()
		_real_dt = 0.0 if _real_frame < 0 else minf((now - _real_msec) / 1000.0, 0.25)
		_real_msec = now
		_real_frame = frame
	return _real_dt


func _process(_delta: float) -> void:
	if not auto_tick or state == "closed":
		return
	var cam := get_viewport().get_camera_3d()
	if cam:
		tick(real_delta(), cam.global_transform)


func open(head: Transform3D) -> void:
	match state:
		"closed":
			global_transform = _slot(head)
			progress = 0.0
			_out_timer = 0.0
			_gliding = false
			state = "opening"
			_set_shown(true)
			_apply_progress()
			if chime.is_valid():
				chime.call()
		"closing":
			state = "opening"


## Glides from the current pose to the slot for `head`, replacing any glide in progress.
func move_to(head: Transform3D) -> void:
	_gliding = true
	_glide_t = 0.0
	_out_timer = 0.0
	_glide_from = global_transform
	_glide_to = _slot(head)


func _slot(head: Transform3D) -> Transform3D:
	var t := Follow.placement(head, follow_distance, follow_up_deg, follow_left_deg)
	if square_to_gaze:
		var f := Follow.placement(head, follow_distance)
		t.basis = f.basis
	return t


func close() -> void:
	if state == "opening" or state == "open":
		state = "closing"
		_gliding = false


func tick(delta: float, head: Transform3D) -> void:
	match state:
		"opening":
			progress = minf(1.0, progress + delta / BLINK_IN)
			_apply_progress()
			if progress >= 1.0:
				state = "open"
				opened.emit()
		"closing":
			progress = maxf(0.0, progress - delta / BLINK_OUT)
			_apply_progress()
			if progress <= 0.0:
				state = "closed"
				_set_shown(false)
				closed.emit()
	if state == "opening" or state == "open":
		_follow(delta, head)
	_update_render(delta)


## True while the SubViewport is being redrawn.
func rendering() -> bool:
	return _viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS


## Ask for a few more redraws (content changed from outside the window).
func mark_dirty() -> void:
	_redraw = REDRAW_FRAMES


## Quest budget: the content is drawn while the window opens or closes, a few frames after
## anything in it changed, and not at all in between. Elsewhere it redraws every frame.
func _update_render(delta: float) -> void:
	if not visible:
		return
	if not QuestBudget.cheap():
		_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		return
	if state == "opening" or state == "closing":
		_redraw = REDRAW_FRAMES
	else:
		_check_t += delta
		if _check_t >= CONTENT_CHECK:
			_check_t = 0.0
			var sig := _signature(content)
			if sig != _content_sig:
				_content_sig = sig
				_redraw = REDRAW_FRAMES
	if _redraw > 0:
		_redraw -= 1
		_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	else:
		_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED


## A cheap fingerprint of what the content shows: texts, values, states and the tree shape.
func _signature(n: Node) -> int:
	var h := n.get_child_count() + 7
	if n is Label:
		h = h * 31 + n.text.hash()
	elif n is Range:
		h = h * 31 + int(n.value * 100.0)
	if n is BaseButton:
		h = h * 31 + (1 if n.disabled else 0) + (2 if n.button_pressed else 0) + (4 if n.is_hovered() else 0)
	if n is CanvasItem:
		h = h * 31 + (1 if n.visible else 0) + int(n.modulate.a * 100.0)
	if n is Control:
		h = h * 31 + int(n.size.x) * 7 + int(n.size.y)
	for c in n.get_children():
		h = h * 31 + _signature(c)
	return h


func _follow(delta: float, head: Transform3D) -> void:
	if _gliding:
		_glide_t += delta
		global_transform = Follow.glide(_glide_from, _glide_to, _glide_t / Follow.GLIDE_TIME)
		if _glide_t >= Follow.GLIDE_TIME:
			_gliding = false
			_out_timer = 0.0
		return
	var p := global_transform.origin
	if Follow.out_of_slot(head, p, follow_distance, follow_up_deg, follow_left_deg) or Follow.too_far(head, p):
		_out_timer += delta
		if _out_timer >= Follow.FOLLOW_DELAY:
			_gliding = true
			_glide_t = 0.0
			_glide_from = global_transform
			_glide_to = _slot(head)
	else:
		_out_timer = 0.0


func _set_shown(on: bool) -> void:
	visible = on
	_redraw = REDRAW_FRAMES
	_check_t = 0.0
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED


func _apply_progress() -> void:
	_material.set_shader_parameter("progress", progress)


## Local point on the quad plane for a world-space ray, as viewport pixels, or null.
func ray_hit(origin: Vector3, direction: Vector3) -> Variant:
	if state == "closed":
		return null
	var inv := global_transform.affine_inverse()
	var o := inv * origin
	var d := inv.basis * direction
	if absf(d.z) < 0.00001:
		return null
	var t := -o.z / d.z
	if t < 0.0:
		return null
	return _to_pixel(o + d * t)


## Pixel under `point` if it is within 2.5 cm of the face and inside the quad, else null.
func poke_hit(point: Vector3) -> Variant:
	if state == "closed":
		return null
	var l := global_transform.affine_inverse() * point
	if absf(l.z) > POKE_RANGE:
		return null
	return _to_pixel(l)


func _to_pixel(l: Vector3) -> Variant:
	if absf(l.x) > size_m.x * 0.5 or absf(l.y) > size_m.y * 0.5:
		return null
	return Vector2((l.x / size_m.x + 0.5) * pixels.x, (0.5 - l.y / size_m.y) * pixels.y)


var _last_pixel := Vector2.ZERO


## Sends pointer motion and the left button state into the SubViewport.
func push_pointer(pixel: Vector2, pressed: bool) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = pixel
	motion.global_position = pixel
	motion.relative = pixel - _last_pixel
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	_viewport.push_input(motion)
	mark_dirty()
	_last_pixel = pixel
	if pressed != _button_down:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = pixel
		click.global_position = pixel
		click.pressed = pressed
		click.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		_viewport.push_input(click)
		_button_down = pressed


var _button_down := false
