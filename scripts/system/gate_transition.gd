class_name GateTransition
extends Node3D
## Stepping into the gate: the swirl scales to fill the view over 0.6 s, the room changes, then a
## fade-in of 0.4 s. Real time throughout (slow motion and pauses do not stretch it). It rides on
## the camera, a quad just in front of the eyes, so it works in a headset and on the desktop.

const SWIRL_TIME := 0.6
const FADE_TIME := 0.4
const DISTANCE := 0.25
const START_SIZE := 0.08
## Wide enough to cover any field of view at DISTANCE.
const FULL_SIZE := 4.0
const TEAR_SHADER = preload("res://scripts/system/gate_tear.gdshader")

var auto_tick := true
var elapsed := 0.0
## Called once, when the swirl fills the view.
var on_swirl_done: Callable
var _material: ShaderMaterial
var _quad: MeshInstance3D
var _done_called := false


func _ready() -> void:
	_quad = MeshInstance3D.new()
	_quad.name = "Swirl"
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE
	_quad.mesh = mesh
	_material = ShaderMaterial.new()
	_material.shader = TEAR_SHADER
	_material.set_shader_parameter("rim_color", GatePortal.RIM)
	_material.set_shader_parameter("churn", 0.2)
	_material.set_shader_parameter("twist", 6.0)
	_material.set_shader_parameter("halo", 0.0)
	_quad.material_override = _material
	_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_quad.position = Vector3(0, 0, -DISTANCE)
	add_child(_quad)
	_apply()


func _process(_delta: float) -> void:
	if auto_tick:
		tick(SystemWindow.real_delta())


func tick(real_delta: float) -> void:
	if is_queued_for_deletion():
		return
	elapsed += real_delta
	if elapsed >= SWIRL_TIME and not _done_called:
		_done_called = true
		if on_swirl_done.is_valid():
			on_swirl_done.call()
	if elapsed >= SWIRL_TIME + FADE_TIME:
		queue_free()
		return
	_apply()


## 0..1 over the swirl, eased: how much of the full size the swirl has reached.
func scale_now() -> float:
	return smoothstep(0.0, 1.0, clampf(elapsed / SWIRL_TIME, 0.0, 1.0))


## Opaque until the swirl is done, then 1 -> 0 over the fade.
func alpha_now() -> float:
	if elapsed <= SWIRL_TIME:
		return 1.0
	return 1.0 - clampf((elapsed - SWIRL_TIME) / FADE_TIME, 0.0, 1.0)


func _apply() -> void:
	if _quad == null:
		return
	var size := lerpf(START_SIZE, FULL_SIZE, scale_now())
	_quad.scale = Vector3(size, size, 1.0)
	_material.set_shader_parameter("t", elapsed * 2.0)
	_material.set_shader_parameter("alpha", alpha_now())
