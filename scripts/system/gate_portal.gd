class_name GatePortal
extends Node3D
## The gate that opens on a wall of your room: a churning tear with a dark core and a blue rim, sparks
## drifting off it, and a light spilling onto the wall and floor. It is facing +Z (into the room).
## You enter by crossing its plane or by pressing A within 2.5 m. Set rank and red before adding it.

signal entered

const SIZES := {
	"E": Vector2(0.9, 1.4), "D": Vector2(1.2, 1.8), "C": Vector2(1.5, 2.1),
	"B": Vector2(1.7, 2.3), "A": Vector2(2.0, 2.6), "S": Vector2(2.4, 3.0),
}
const SPILL_ENERGY := {"E": 1.2, "D": 1.8, "C": 2.6, "B": 3.2, "A": 3.8, "S": 4.4}
const RIM := Color("3FB8FF")
const RED_RIM := Color("FF3A30")
## The job-change trial gate: a red rim around a gold core.
const TRIAL_CORE := Color("FFC94A")
const TRIAL_MID := Color(0.42, 0.26, 0.02)
const DARK_CORE := Color(0.004, 0.012, 0.04)
## A works this far from the gate (a seated player cannot walk up to it); the tip uses the same range.
const ENTER_RANGE := 2.5
const SPILL_RANGE := 3.0
const MAX_SPARKS := 30
const TEAR_SHADER = preload("res://scripts/system/gate_tear.gdshader")
## The quad is this much larger than the gate so the halo has room.
const QUAD_SCALE := 1.25

var rank := "E"
var red := false
## The trial gate (job change): red rim, gold core. Set before adding it.
var trial := false
## True once the player has gone in; the gate then ignores everything.
var entering := false

var _tear: MeshInstance3D
var _material: ShaderMaterial
var _time := 0.0
var _last_side := 0.0
var _has_last := false


func _ready() -> void:
	_build()


func _process(_delta: float) -> void:
	_time += SystemWindow.real_delta()
	if _material:
		_material.set_shader_parameter("t", _time)


func size_m() -> Vector2:
	return SIZES.get(rank, SIZES["E"])


func rim_color() -> Color:
	return RED_RIM if (red or trial) else RIM


func core_color() -> Color:
	return TRIAL_CORE if trial else DARK_CORE


## Walking through: call every frame with the player's head position. Entering needs the head to
## go from the room side of the gate's plane to the far side, through the gate's opening.
func update(head_pos: Vector3) -> void:
	if entering:
		return
	var local := to_local(head_pos)
	var side := local.z
	if _has_last and _last_side > 0.0 and side <= 0.0:
		var half := size_m() / 2.0
		if absf(local.x) <= half.x + 0.15 and absf(local.y) <= half.y + 0.4:
			_enter()
	_last_side = side
	_has_last = true


## Keeps the side of the plane fresh without entering (paused, a window up), so a crossing made
## meanwhile does not enter on resume.
func track(head_pos: Vector3) -> void:
	_last_side = to_local(head_pos).z
	_has_last = true


## A within ENTER_RANGE (flat distance) of the gate.
func try_enter_by_button(player_pos: Vector3) -> bool:
	if entering:
		return false
	var here := global_position
	if Vector2(player_pos.x - here.x, player_pos.z - here.z).length() > ENTER_RANGE:
		return false
	_enter()
	return true


## The player is in range for the "Press A to enter" tip.
func near(player_pos: Vector3, metres := ENTER_RANGE) -> bool:
	var here := global_position
	return Vector2(player_pos.x - here.x, player_pos.z - here.z).length() <= metres


func _enter() -> void:
	entering = true
	entered.emit()


func _build() -> void:
	var size := size_m()
	var color := rim_color()
	_tear = MeshInstance3D.new()
	_tear.name = "Tear"
	var quad := QuadMesh.new()
	quad.size = size * QUAD_SCALE
	_tear.mesh = quad
	_material = ShaderMaterial.new()
	_material.shader = TEAR_SHADER
	_material.set_shader_parameter("rim_color", color)
	_material.set_shader_parameter("mid_color", TRIAL_MID if trial else (Color(0.25, 0.02, 0.02) if red else Color(0.05, 0.17, 0.4)))
	_material.set_shader_parameter("core_color", core_color())
	_material.set_shader_parameter("churn", 0.12)
	_tear.material_override = _material
	_tear.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_tear)

	var light := OmniLight3D.new()
	light.name = "Spill"
	light.light_color = color
	light.omni_range = QuestBudget.omni_range(SPILL_RANGE)
	light.light_energy = SPILL_ENERGY.get(rank, 1.2)
	light.omni_attenuation = 1.0
	light.shadow_enabled = false
	light.position = Vector3(0, -0.2, 0.5)  # in front of the tear, low, so wall and floor both catch it
	add_child(light)

	add_child(_sparks(size, color))


func _sparks(size: Vector2, color: Color) -> GPUParticles3D:
	var sparks := GPUParticles3D.new()
	sparks.name = "Sparks"
	sparks.amount = 16 if QuestBudget.cheap() else MAX_SPARKS
	sparks.lifetime = 3.0
	sparks.local_coords = false
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(size.x * 0.4, size.y * 0.45, 0.05)
	process.direction = Vector3(0, 1, 0.4)
	process.spread = 55.0
	process.initial_velocity_min = 0.08
	process.initial_velocity_max = 0.3
	process.gravity = Vector3(0, 0.05, 0)
	process.scale_min = 0.6
	process.scale_max = 1.4
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.25, Color(1, 1, 1, 1))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	process.color_ramp = ramp
	sparks.process_material = process
	var dot := QuadMesh.new()
	dot.size = Vector2(0.025, 0.025)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = color.lerp(Color.WHITE, 0.35)
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 2.0
	dot.material = mat
	sparks.draw_pass_1 = dot
	sparks.position = Vector3(0, 0, 0.08)
	sparks.visibility_aabb = AABB(Vector3(-1.5, -1.5, -1.0), Vector3(3, 3, 2))
	return sparks
