extends CharacterBody3D
## Replaceable desktop/OpenXR test rig. Game rules stay in shared models.
const Art = preload("res://scripts/world_builder.gd")
const Rules = preload("res://scripts/models/combat_rules.gd")
const Weapons = preload("res://scripts/weapons.gd")
## GDD 2.1: in VR a touch only counts as a swing after the blade moved 0.3 m within 0.25 s.
const SWING_DISTANCE := 0.3
const SWING_WINDOW := 0.25
## The swing trail keeps this many recent blade positions while a swing is armed.
const TRAIL_FRAMES := 9
const LOW_HP_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, blend_mix, shadows_disabled;
uniform vec4 glow_color : source_color = vec4(0.898, 0.22, 0.231, 0.6);
void fragment() {
	float edge = smoothstep(0.55, 1.0, length(UV - vec2(0.5)) * 2.0);
	ALBEDO = glow_color.rgb;
	ALPHA = glow_color.a * edge;
}
"""
signal intent(action: String)
signal recentered
var xr: bool = false
var simulated: bool = false
var xr_interface: XRInterface
var controls_enabled: bool = true
var in_hub: bool = true
## The Quest hub is meant to be your real room in passthrough (Samaii's work, not built yet), where
## stick movement is off. Until passthrough is on, the hub is a virtual room you can walk around.
var passthrough_active: bool = false
var camera: Camera3D
var head: Node3D
var origin: XROrigin3D
var left: XRController3D
var right: XRController3D
## Holds the equipped weapon's model: a child of the camera (desktop) or right hand (VR).
var weapon: Node3D
var weapon_model: Node3D
var weapon_definition: Resource
var blade_base_local := Vector3(0, 0, -0.062)
var blade_tip_local := Vector3(0, 0, -0.262)
var desktop_weapon_rotation := Vector3.ZERO
var wrist: Label3D
var bottle: Node3D
var bottle_kind: String = ""
var turn_armed: bool = true
## Speed of the blade tip in m/s, measured in tracking space so walking and snap turns add nothing.
var right_speed: float = 0.0
var previous_right: Vector3
var right_history: bool = false
var valid_tracking: bool = false
## World-space blade this tick and last tick; hit checks sweep between them.
var blade_base: Vector3
var blade_position: Vector3
var previous_blade_base: Vector3
var previous_blade_tip: Vector3
var blade_world_valid: bool = false
## Recent tip positions in tracking space: [{time, tip}] covering the last SWING_WINDOW seconds.
var blade_samples: Array = []
var blade_clock: float = 0.0
var trail: MeshInstance3D
var trail_points: Array = []
var low_hp_glow: MeshInstance3D
var xr_grip: bool = false
var bottle_near: bool = false
var dash_remaining: float = 0.0
var invulnerable: float = 0.0
var swing_time: float = -1.0
var swing_heavy: bool = false
var charge: float = -1.0  # seconds the attack button has been held; -1 when not charging
var movement_input: Vector2
var is_blocking: bool = false
var simulated_valid: bool = false
var simulated_inputs: Dictionary = {}
## Haptic pulses requested while simulated: [{hand, amplitude, seconds}], for tests.
var haptic_log: Array = []
var right_aim: XRController3D

func _ready() -> void:
	name = "PlayerRig"
	collision_layer = 4
	collision_mask = 1
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.25
	capsule.height = 1.7
	shape.shape = capsule
	shape.position.y = 0.85
	add_child(shape)
	if xr:
		build_xr()
	else:
		head = Node3D.new()
		add_child(head)
		head.position.y = 1.65
		camera = Camera3D.new()
		head.add_child(camera)
		camera.fov = 78
		weapon = make_weapon(camera)
	camera.current = true
	camera.near = 0.03
	equip(Weapons.find(Weapons.DEFAULT))

func make_weapon(parent: Node3D) -> Node3D:
	var root := Node3D.new()
	root.name = "Weapon"
	parent.add_child(root)
	return root

## Puts a weapon in the hand. Weapon models have their origin at the grip centre and the blade
## along -Z; their BladeBase and Tip markers define the blade used for hits, blocks and parries.
func equip(definition: Resource) -> void:
	if definition == null or definition.scene == null or weapon == null:
		return
	weapon_definition = definition
	if is_instance_valid(weapon_model):
		weapon.remove_child(weapon_model)
		weapon_model.queue_free()
	weapon_model = definition.scene.instantiate()
	weapon.add_child(weapon_model)
	var ends: Array = Weapons.blade(definition.id)
	blade_base_local = ends[0]
	blade_tip_local = ends[1]
	if xr:
		weapon.position = Vector3.ZERO
		weapon.rotation_degrees = definition.vr_grip_rotation_degrees
	else:
		weapon.position = definition.desktop_position
		desktop_weapon_rotation = definition.desktop_rotation_degrees * PI / 180.0
		weapon.rotation = desktop_weapon_rotation
	if is_node_ready():
		reset_pose_history()

func build_xr() -> void:
	origin = XROrigin3D.new()
	add_child(origin)
	camera = XRCamera3D.new()
	origin.add_child(camera)
	head = camera
	left = XRController3D.new()
	left.tracker = &"left_hand"
	left.pose = &"grip"
	origin.add_child(left)
	right = XRController3D.new()
	right.tracker = &"right_hand"
	right.pose = &"grip"
	origin.add_child(right)
	right_aim = XRController3D.new()
	right_aim.tracker = &"right_hand"
	right_aim.pose = &"aim"
	origin.add_child(right_aim)
	# Only the left hand shows a controller stand-in; the right hand holds the weapon.
	Art.box(left, Vector3.ZERO, Vector3(0.06, 0.05, 0.12), Art.BLUE)
	for controller in [left, right]:
		controller.button_pressed.connect(_xr_button)
	weapon = make_weapon(right)
	wrist = Art.label(left, "SYSTEM", Vector3(0, 0.09, 0.06), 24, Art.BLUE)
	wrist.pixel_size = 0.001
	wrist.rotation.x = -PI / 3.0
	bottle = Node3D.new()
	left.add_child(bottle)
	Art.box(bottle, Vector3(0, 0, -0.1), Vector3(0.07, 0.14, 0.07), Color("e5383b"))
	Art.box(bottle, Vector3(0, 0.09, -0.1), Vector3(0.03, 0.05, 0.03), Art.GOLD)
	bottle.visible = false
	build_trail()
	build_low_hp_glow()
	xr_interface = XRServer.find_interface("OpenXR")
	if xr_interface and xr_interface.has_signal("pose_recentered"):
		xr_interface.connect("pose_recentered", reset_pose_history)

## A faint System-blue ribbon behind the blade while a swing is armed.
func build_trail() -> void:
	trail = MeshInstance3D.new()
	trail.top_level = true
	trail.mesh = ImmediateMesh.new()
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.vertex_color_use_as_albedo = true
	trail.material_override = material
	add_child(trail)
	trail.global_transform = Transform3D.IDENTITY

## Below 30% HP the edge of your view glows red (GDD 2.5), head-locked because the 2D HUD
## is not drawn in the headset.
func build_low_hp_glow() -> void:
	low_hp_glow = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.9, 0.9)
	low_hp_glow.mesh = quad
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = LOW_HP_SHADER
	low_hp_glow.material_override = material
	low_hp_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	low_hp_glow.position = Vector3(0, 0, -0.25)
	low_hp_glow.visible = false
	camera.add_child(low_hp_glow)

func _xr_button(action: String) -> void:
	if action == "menu":
		intent.emit("pause_game")
	elif action == "stats":
		intent.emit("stats")
	elif action == "interact":
		intent.emit("interact")

func reset_pose_history() -> void:
	right_history = false
	right_speed = 0.0
	bottle_near = false
	blade_samples.clear()
	blade_world_valid = false
	trail_points.clear()
	recentered.emit()

func _unhandled_input(event: InputEvent) -> void:
	if xr or not controls_enabled:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * 0.0023)
		head.rotation.x = clampf(head.rotation.x - event.relative.y * 0.0023, -1.35, 1.35)

func advance(delta: float, stats: Node) -> void:
	dash_remaining = maxf(0.0, dash_remaining - delta)
	invulnerable = maxf(0.0, invulnerable - delta)
	if swing_time >= 0.0:
		swing_time += delta
		if swing_time > Rules.attack_length(swing_heavy):
			swing_time = -1.0
	if charge >= 0.0:
		charge += delta
	if xr:
		update_xr(delta, stats)
	else:
		movement_input = Input.get_vector("move_left", "move_right", "move_forward", "move_back") if controls_enabled else Vector2.ZERO
		is_blocking = controls_enabled and Input.is_action_pressed("block")
		weapon.rotation = desktop_weapon_rotation + Vector3(0, 0, -0.8 if is_blocking else 0.0)
		if swing_time >= 0.0:
			weapon.rotation.x = desktop_weapon_rotation.x - sin(swing_time / Rules.attack_length(swing_heavy) * PI) * (1.8 if swing_heavy else 1.5)
		elif charge >= 0.0:
			weapon.rotation.x = desktop_weapon_rotation.x + 0.6 * minf(1.0, charge / Rules.HEAVY_HOLD)  # draw the blade back while charging a heavy attack
	if not controls_enabled:
		stats.set_sprinting(false)
		if xr:
			capture_blade()
		return
	var sprint_requested := xr_button("sprint") if xr else Input.is_action_pressed("sprint")
	stats.set_sprinting(sprint_requested and movement_input.length() > 0.1 and not (xr and hub_locked()))
	var speed: float = (3.0 if stats.sprinting else 1.5) if xr else (5.0 if stats.sprinting else 3.0)
	var basis_yaw := Basis(Vector3.UP, camera.global_rotation.y)
	var direction := basis_yaw * Vector3(movement_input.x, 0, movement_input.y)
	velocity = direction * speed
	velocity.y = -1.0
	move_and_slide()
	if xr:
		capture_blade()

## Stick movement is off only in the passthrough hub (your real room).
func hub_locked() -> bool:
	return in_hub and passthrough_active

func update_xr(delta: float, stats: Node) -> void:
	valid_tracking = simulated_valid if simulated else (left.get_has_tracking_data() and right.get_has_tracking_data() and xr_interface != null and xr_interface.get_tracking_status() == XRInterface.XR_NORMAL_TRACKING)
	if not valid_tracking:
		reset_pose_history()
	else:
		blade_clock += delta
		# The tip in tracking space (relative to the XR origin), so locomotion is not swing speed.
		var current := right.transform * (weapon.transform * blade_tip_local)
		right_speed = current.distance_to(previous_right) / maxf(delta, 0.0001) if right_history else 0.0
		previous_right = current
		right_history = true
		blade_samples.append({"time": blade_clock, "tip": current})
		while blade_samples.size() > 2 and blade_clock - float(blade_samples[1].time) >= SWING_WINDOW:
			blade_samples.pop_front()
	# The world-space blade is captured once per tick by advance(), after the body has moved.
	xr_grip = xr_float("grip_value", false) > 0.6
	is_blocking = valid_tracking and xr_grip
	movement_input = xr_vector("move", true) if controls_enabled and not hub_locked() and valid_tracking else Vector2.ZERO
	# OpenXR thumbstick Y points up; Godot forward is negative Z.
	movement_input.y *= -1.0
	var turn := xr_vector("turn", false).x
	if absf(turn) < 0.25:
		turn_armed = true
	if controls_enabled and valid_tracking and absf(turn) > 0.7 and turn_armed:
		var pivot := camera.global_position
		rotate_y(-signf(turn) * PI / 4.0)
		global_position += pivot - camera.global_position
		turn_armed = false
		reset_pose_history()
	var weapon_name: String = weapon_definition.display_name.to_upper() if weapon_definition else ""
	wrist.text = "HP %d/%d\nMP %d/%d\nFATIGUE %d\n%s\nX : STATUS" % [ceili(stats.hp), int(stats.max_hp()), ceili(stats.mp), int(stats.max_mp()), int(stats.fatigue), weapon_name]
	low_hp_glow.visible = stats.hp < stats.max_hp() * 0.3 and not stats.dead
	bottle.visible = valid_tracking and not bottle_kind.is_empty() and xr_float("grip_value", true) > 0.6
	var mouth := camera.to_global(Vector3(0, -0.08, -0.08))
	var near_mouth := valid_tracking and bottle.visible and bottle.to_global(Vector3(0, 0.09, -0.1)).distance_to(mouth) < 0.15
	if near_mouth and not bottle_near and controls_enabled:
		intent.emit("drink_" + bottle_kind)
		bottle_kind = ""
	bottle_near = near_mouth
	update_trail()

## Records the blade's world position for this tick, keeping last tick's for swept hit checks.
func capture_blade() -> void:
	if weapon == null:
		return
	var base := weapon.to_global(blade_base_local)
	var tip := weapon.to_global(blade_tip_local)
	if blade_world_valid:
		previous_blade_base = blade_base
		previous_blade_tip = blade_position
	else:
		previous_blade_base = base
		previous_blade_tip = tip
	blade_base = base
	blade_position = tip
	blade_world_valid = valid_tracking

## Distance the blade tip travelled (in tracking space) during the last SWING_WINDOW seconds.
func swing_distance() -> float:
	var total := 0.0
	for i in range(1, blade_samples.size()):
		if blade_clock - float(blade_samples[i].time) < SWING_WINDOW:
			total += (blade_samples[i].tip as Vector3).distance_to(blade_samples[i - 1].tip)
	return total

## True when a touch counts as a swing (GDD 2.1): the blade moved 0.3 m in the last 0.25 s.
func swing_armed() -> bool:
	return valid_tracking and swing_distance() >= SWING_DISTANCE

func update_trail() -> void:
	if trail == null:
		return
	var showing := valid_tracking and xr_grip and right_speed > 1.5 and swing_armed()
	if showing and blade_world_valid:
		trail_points.append([blade_base.lerp(blade_position, 0.35), blade_position])
		while trail_points.size() > TRAIL_FRAMES:
			trail_points.pop_front()
	elif not trail_points.is_empty():
		trail_points.pop_front()
	var mesh: ImmediateMesh = trail.mesh
	mesh.clear_surfaces()
	if trail_points.size() < 2:
		return
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in range(trail_points.size()):
		var fade := float(i + 1) / trail_points.size()
		mesh.surface_set_color(Color(Art.BLUE, 0.0))
		mesh.surface_add_vertex(trail_points[i][0])
		mesh.surface_set_color(Color(Art.BLUE, 0.45 * fade))
		mesh.surface_add_vertex(trail_points[i][1])
	mesh.surface_end()

## Controller vibration (GDD 2.1: hits buzz the controller).
func buzz(hand: XRController3D, amplitude: float, seconds: float) -> void:
	if hand == null:
		return
	if simulated:
		haptic_log.append({"hand": "left" if hand == left else "right", "amplitude": amplitude, "seconds": seconds})
		return
	hand.trigger_haptic_pulse("haptic", 0.0, clampf(amplitude, 0.0, 1.0), seconds, 0.0)

func xr_float(action: String, left_hand: bool) -> float:
	if simulated:
		return float(simulated_inputs.get(("left_" if left_hand else "right_") + action, 0.0))
	return left.get_float(action) if left_hand else right.get_float(action)

func xr_vector(action: String, left_hand: bool) -> Vector2:
	if simulated:
		return simulated_inputs.get(action, Vector2.ZERO)
	return left.get_vector2(action) if left_hand else right.get_vector2(action)

func xr_button(action: String) -> bool:
	return bool(simulated_inputs.get(action, false)) if simulated else left.is_button_pressed(action)

func feed_simulated_pose(head_pose: Transform3D, left_pose: Transform3D, right_pose: Transform3D, valid: bool, inputs: Dictionary = {}) -> void:
	if not simulated: return
	camera.transform = head_pose
	left.transform = left_pose
	right.transform = right_pose
	right_aim.transform = right_pose
	simulated_valid = valid
	simulated_inputs = inputs.duplicate()

func dash(stats: Node) -> bool:
	if dash_remaining > 0.0 or not controls_enabled or is_blocking:
		return false
	if not stats.try_add_fatigue(15.0, true):
		return false
	var input := movement_input if movement_input.length() > 0.1 else Vector2(0, 1)
	var direction := Basis(Vector3.UP, camera.global_rotation.y) * Vector3(input.x, 0, input.y).normalized()
	var collision := move_and_collide(direction * 3.0, true)
	var distance := maxf(0.0, collision.get_travel().length() - 0.3) if collision else 3.0
	move_and_collide(direction * distance)
	dash_remaining = stats.dash_cooldown()
	invulnerable = 0.2
	reset_pose_history()
	return true

func start_swing(heavy: bool = false) -> bool:
	charge = -1.0
	if swing_time >= 0.0 or is_blocking or invulnerable > 0.0:
		return false
	swing_time = 0.0
	swing_heavy = heavy
	return true

func place_at(location: Vector3) -> void:
	global_position = location
	rotation = Vector3.ZERO
	if not xr:
		head.rotation = Vector3.ZERO
	else:
		# Place physical head above the requested spawn without changing floor height.
		var offset := camera.global_position - global_position
		global_position.x -= offset.x
		global_position.z -= offset.z
	velocity = Vector3.ZERO
	dash_remaining = 0.0
	invulnerable = 0.0
	swing_time = -1.0
	charge = -1.0
	bottle_kind = ""
	reset_pose_history()
