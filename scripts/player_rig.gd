extends CharacterBody3D
## Replaceable desktop/OpenXR test rig. Game rules stay in shared models.
const Art = preload("res://scripts/world_builder.gd")
const Rules = preload("res://scripts/models/combat_rules.gd")
const Weapons = preload("res://scripts/weapons.gd")
const ManaArrow = preload("res://scripts/mana_arrow.gd")
## How close (m) the drawing hand must be to the bowstring to take hold of it.
const NOCK_RADIUS := 0.15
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
## The bowstring was let go after a long enough draw: the arrow starts at `origin` (the arrow
## rest) and flies along `direction`; `fraction` is how far the string was drawn (0 to 1).
signal arrow_released(origin: Vector3, direction: Vector3, fraction: float)
var xr: bool = false
var simulated: bool = false
## Hand tracking is giving the hands (set by the hand-tracking code).
var hands_active: bool = false
## Per hand ("left"/"right"): the joints (HandInput data, origin space; {} when untracked) and what they say.
var hand_data: Dictionary = {"left": {}, "right": {}}
var hand_state: Dictionary = {"left": HandInput.state({}), "right": HandInput.state({})}
var simulated_hands: Dictionary = {"left": {}, "right": {}}
## Nodes that follow the tracked hands: the palm, the index fingertip, and the aim pose (pinch point).
var hand_grip: Dictionary = {}
var hand_tip: Dictionary = {}
var hand_aim: Dictionary = {}
var _teleport_hand := ""
## Where each hand's aim ray came from last frame: "pose" (the runtime's aim pose) or "shoulder" (estimated).
var aim_source: Dictionary = {"left": "shoulder", "right": "shoulder"}
var simulated_aim: Dictionary = {}
## Seconds each hand has been closed. A closed hand grips (dash, potion) only after GRIP_HOLD.
var closed_time: Dictionary = {"left": 0.0, "right": 0.0}
const GRIP_HOLD := 0.4
var hand_render: Dictionary = {}
## False in AR passthrough, where the real hands are visible (main sets it).
var hands_visible := true
## True while a window or menu wants the pinch (main sets it): a pinch-flick must not turn then.
var hand_turn_blocked := false
var _flick_yaw := NAN
var _flick_done := false
## The palm joint's origin is the middle of the palm, -Y into the palm, -Z toward the fingers: the grip sits in the closed fist.
const DAGGER_IN_PALM := Vector3(0, -0.03, -0.04)
## The vendors plugin's hand-aim trackers (XR_FB_hand_tracking_aim), tried in this order of pose names.
const HAND_AIM_TRACKERS := {"left": &"/user/fbhandaim/left", "right": &"/user/fbhandaim/right"}
const HAND_AIM_POSES := [&"default", &"aim"]
var hand_aim_pose: Dictionary = {}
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
## Holds the equipped weapon's model: a child of the camera (desktop), or of the right hand in VR
## (the left hand for a bow).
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
## The head is tracked (the interface reports normal tracking). Says nothing about the hands.
var valid_tracking: bool = false
## Each controller has tracking data. One dead controller must never stop the game.
var left_valid: bool = false
var right_valid: bool = false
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
## False in the temple until the dagger is picked up: no swings, no blade.
var armed: bool = true
var simulated_valid: bool = false
var simulated_left_valid: bool = false
var simulated_right_valid: bool = false
## B (the stats action): held time, whether the hold already paused, and last frame's state.
var b_down: bool = false
var b_time: float = 0.0
var b_paused: bool = false
const B_HOLD_PAUSE := 0.8
## Hands: how long a pinch is held (away from windows and the floor) to send A.
const HAND_INTERACT_HOLD := 0.4
var pinch_time := 0.0
var pinch_sent := false
var simulated_inputs: Dictionary = {}
## Haptic pulses requested while simulated: [{hand, amplitude, seconds}], for tests.
var haptic_log: Array = []
var right_aim: XRController3D
var left_aim: XRController3D
## game.settings (GameSettings): which stick moves. Without it the right stick moves.
var settings: GameSettings
## Stick movement in the hub. passthrough_active (Rocky's switch) also turns it off; nothing sets that yet.
var hub_movement: bool = true
var teleport_aiming: bool = false
var teleport_target: Variant = null
var teleport_marker: MeshInstance3D
const SNAP_DEGREES := 30.0
const TELEPORT_RANGE := 8.0
## Rotation from each hand's grip pose to its aim pose. The grip pose's -Z runs up through the
## fist, so a weapon held along it points at the ceiling; held along the aim pose it points where
## the controller points, like a real sword. Measured from the runtime, so it suits any controller.
var right_aim_offset := Basis.IDENTITY
var left_aim_offset := Basis.IDENTITY
## Mana Bow state.
var weapon_is_bow: bool = false
var bow_markers: Dictionary = {}  # LimbTop, LimbBottom, StringRest, ArrowRest in weapon space
var bow_string: Array[MeshInstance3D] = []
var nocked_arrow: Node3D
var bow_nocked: bool = false
## Metres the string is pulled back (on the keyboard, a scaled-down look of the draw).
var bow_draw: float = 0.0
var draw_was_held: bool = true
var draw_haptic_step: int = 0
## Shows where the empty right hand is while it draws the bow.
var right_stub: MeshInstance3D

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
	_make_shield(root)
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
	weapon_is_bow = Weapons.is_bow(definition)
	bow_string.clear()
	nocked_arrow = null
	bow_nocked = false
	bow_draw = 0.0
	if weapon_is_bow:
		build_bow_parts()
	if xr:
		# A bow is held in the left hand and drawn with the right; everything else in the right.
		var hand: XRController3D = left if weapon_is_bow and not bow_one_hand() else right
		if weapon.get_parent() != hand:
			weapon.reparent(hand, false)
		weapon.position = Vector3.ZERO
		right_stub.visible = weapon_is_bow
		apply_weapon_orientation()
	else:
		weapon.position = definition.desktop_position
		desktop_weapon_rotation = definition.desktop_rotation_degrees * PI / 180.0
		weapon.rotation = desktop_weapon_rotation
	if is_node_ready():
		reset_pose_history()

## Points the weapon along the holding hand's aim direction, plus the weapon's own tuning.
func apply_weapon_orientation() -> void:
	if not xr or weapon == null:
		return
	if hands_active:
		return  # a tracked palm already points the weapon
	var tune := Basis.from_euler(weapon_definition.vr_grip_rotation_degrees * PI / 180.0) if weapon_definition else Basis.IDENTITY
	weapon.basis = (left_aim_offset if weapon_is_bow else right_aim_offset) * tune

## The aim pose's rotation seen from the grip pose. It is fixed for a controller, so it is
## smoothed a little to keep tracking noise out of the weapon.
static func aim_offset(grip: Node3D, aim: Node3D, current: Basis) -> Basis:
	var target := grip.transform.basis.orthonormalized().inverse() * aim.transform.basis.orthonormalized()
	return current.orthonormalized().slerp(target.orthonormalized(), 0.25).orthonormalized()

## The bowstring (two glowing segments that follow the drawing hand) and the nocked arrow.
func build_bow_parts() -> void:
	for marker in ["LimbTop", "LimbBottom", "StringRest", "ArrowRest"]:
		var node := weapon_model.get_node_or_null(marker) as Node3D
		bow_markers[marker] = node.position if node else Vector3.ZERO
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Art.BLUE.lightened(0.3)
	for i in range(2):
		var segment := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.0035, 0.0035, 1.0)
		segment.mesh = box
		segment.material_override = material
		segment.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		segment.top_level = true
		weapon_model.add_child(segment)
		bow_string.append(segment)
	nocked_arrow = Node3D.new()
	nocked_arrow.top_level = true
	nocked_arrow.visible = false
	weapon_model.add_child(nocked_arrow)
	ManaArrow.build_visual(nocked_arrow)


## A see-through blue shield on the weapon hand while you block: cyan when it covers your head,
## a gold flash on a perfect parry, white on a plain block.
var shield: MeshInstance3D
var shield_material: StandardMaterial3D
var shield_flash := 0.0
var shield_flash_color := Color.WHITE
var shield_covers := false
const SHIELD_IDLE := Color(0.25, 0.55, 1.0, 0.22)
const SHIELD_COVERS := Color(0.3, 0.9, 1.0, 0.42)

func _make_shield(parent: Node3D) -> void:
	shield = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.24
	disc.bottom_radius = 0.24
	disc.height = 0.008
	disc.radial_segments = 32
	shield.mesh = disc
	shield_material = StandardMaterial3D.new()
	shield_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shield_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shield_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	shield_material.no_depth_test = false
	shield_material.albedo_color = SHIELD_IDLE
	shield.material_override = shield_material
	shield.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shield.rotation = Vector3(PI / 2, 0, 0)  # faces along the blade, out from the hand
	shield.position = Vector3(0, 0, -0.18)
	shield.visible = false
	parent.add_child(shield)

func flash_shield(perfect: bool) -> void:
	shield_flash = 0.35
	shield_flash_color = Color(1.0, 0.8, 0.3, 0.75) if perfect else Color(1, 1, 1, 0.6)

func _update_shield(delta: float) -> void:
	if shield == null:
		return
	shield_flash = maxf(0.0, shield_flash - delta)
	shield.visible = (is_blocking and armed) or shield_flash > 0.0
	var base := SHIELD_COVERS if shield_covers else SHIELD_IDLE
	shield_material.albedo_color = base.lerp(shield_flash_color, clampf(shield_flash / 0.35, 0.0, 1.0))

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
	left_aim = XRController3D.new()
	left_aim.tracker = &"left_hand"
	left_aim.pose = &"aim"
	origin.add_child(left_aim)
	for side in ["left", "right"]:
		var palm := Node3D.new()
		origin.add_child(palm)
		var tip := Node3D.new()
		origin.add_child(tip)
		var render := HandRender.new()
		origin.add_child(render)
		hand_render[side] = render
		var poses: Array = []
		for pose_name in HAND_AIM_POSES:
			var tracked_aim := XRController3D.new()
			tracked_aim.tracker = HAND_AIM_TRACKERS[side]
			tracked_aim.pose = pose_name
			origin.add_child(tracked_aim)
			poses.append(tracked_aim)
		hand_aim_pose[side] = poses
		var aim := Node3D.new()
		origin.add_child(aim)
		# The palm holds the dagger and the bottle, so it stays visible (it has no mesh of its own).
		tip.visible = false
		hand_grip[side] = palm
		hand_tip[side] = tip
		hand_aim[side] = aim
	for controller in [left, right]:
		var stand_in := Art.box(controller, Vector3.ZERO, Vector3(0.06, 0.05, 0.12), Art.BLUE)
		if controller == right:
			right_stub = stand_in  # shown only while the right hand draws the bow
			right_stub.visible = false
		# "stats" (B) is timed by _update_b: a short press is Status, a long one is pause.
		controller.button_pressed.connect(func(action: String): if action != "stats": _xr_button(action))
	weapon = make_weapon(right)
	# Rocky's wrist text is replaced by the System wrist HUD (WristHud); the node stays for old callers but is never shown.
	wrist = Art.label(left, "SYSTEM", Vector3(0, 0.09, 0.06), 24, Art.BLUE)
	wrist.pixel_size = 0.001
	wrist.rotation.x = -PI / 3.0
	wrist.visible = false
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
		intent.emit("stats")  # a direct short press; the controller's own B goes through _update_b
	elif action == "interact":
		intent.emit("interact")

func reset_pose_history() -> void:
	right_history = false
	right_speed = 0.0
	bottle_near = false
	blade_samples.clear()
	blade_world_valid = false
	trail_points.clear()
	# Losing tracking, a snap turn or a dash lets go of the bowstring; a new squeeze is needed.
	bow_nocked = false
	bow_draw = 0.0
	draw_was_held = true
	recentered.emit()

func _unhandled_input(event: InputEvent) -> void:
	if xr or not controls_enabled:
		return
	if event is InputEventMouseMotion and (look_free or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED):
		rotate_y(-event.relative.x * 0.0023)
		head.rotation.x = clampf(head.rotation.x - event.relative.y * 0.0023, -1.35, 1.35)

## Browser play wants the mouse: plain movement turns the view even while pointer lock is refused or pending.
var look_free := false

## Arrow keys look around too: a browser that refuses pointer lock (an embedded page) still lets you turn.
func look_keys(delta: float) -> void:
	if xr or not controls_enabled:
		return
	var yaw := float(Input.is_physical_key_pressed(KEY_LEFT)) - float(Input.is_physical_key_pressed(KEY_RIGHT))
	var pitch := float(Input.is_physical_key_pressed(KEY_UP)) - float(Input.is_physical_key_pressed(KEY_DOWN))
	if yaw != 0.0:
		rotate_y(yaw * 2.2 * delta)
	if pitch != 0.0:
		head.rotation.x = clampf(head.rotation.x + pitch * 1.6 * delta, -1.35, 1.35)

func advance(delta: float, stats: Node) -> void:
	look_keys(delta)
	_update_shield(delta)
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
		weapon.rotation = desktop_weapon_rotation + Vector3(0, 0, -0.8 if is_blocking and not weapon_is_bow else 0.0)
		if weapon_is_bow:
			# Holding the attack button draws the string back (shown at a smaller scale so the
			# arrow stays in view); main.gd shoots on release.
			bow_nocked = charge >= 0.0
			bow_draw = minf(1.0, charge / Rules.BOW_DESKTOP_DRAW_TIME) * weapon_definition.max_draw * 0.4 if bow_nocked else 0.0
		elif swing_time >= 0.0:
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
	if simulated:
		valid_tracking = simulated_valid
		left_valid = simulated_left_valid
		right_valid = simulated_right_valid
	else:
		# OpenXR does not report XRInterface.get_tracking_status() as NORMAL on Quest, so read the
		# head pose itself: tracking is valid while the headset pose has tracking data.
		var head_tracker := XRServer.get_tracker(&"head") as XRPositionalTracker
		var head_pose: XRPose = head_tracker.get_pose(&"default") if head_tracker != null and head_tracker.has_pose(&"default") else null
		valid_tracking = head_pose != null and head_pose.has_tracking_data
		left_valid = left.get_has_tracking_data()
		right_valid = right.get_has_tracking_data()
	_update_hands(delta)
	_update_b(delta)
	_update_hand_interact(delta)
	if not valid_tracking:
		reset_pose_history()
	else:
		right_aim_offset = aim_offset(right, right_aim, right_aim_offset)
		left_aim_offset = aim_offset(left, left_aim, left_aim_offset)
		apply_weapon_orientation()
		blade_clock += delta
		# The tip in tracking space (relative to the XR origin), so locomotion is not swing speed.
		var holder: Node3D = weapon.get_parent()
		var current := holder.transform * (Vector3.ZERO if weapon_is_bow else weapon.transform * blade_tip_local) if holder is Node3D else Vector3.ZERO
		right_speed = current.distance_to(previous_right) / maxf(delta, 0.0001) if right_history else 0.0
		previous_right = current
		right_history = true
		blade_samples.append({"time": blade_clock, "tip": current})
		while blade_samples.size() > 2 and blade_clock - float(blade_samples[1].time) >= SWING_WINDOW:
			blade_samples.pop_front()
		blade_position = weapon.to_global(blade_tip_local)
	xr_grip = xr_float("grip_value", pointer_hand_is_left()) > 0.6
	# A bow cannot block; it is drawn instead.
	is_blocking = valid_tracking and xr_grip and not weapon_is_bow
	if weapon_is_bow and valid_tracking:
		if bow_one_hand(): update_bow_one_hand(delta)
		else: update_bow()
	var move_left := move_hand_is_left()
	var single := one_controller()
	var may_walk := controls_enabled and valid_tracking and (not in_hub or (hub_movement and not hub_locked()))
	var stick := xr_vector("move", move_left) if controls_enabled and valid_tracking else Vector2.ZERO
	if single:
		# One controller: Y walks, X turns, and grip + forward is the teleport.
		stick.x = 0.0
		if teleport_aiming or xr_float("grip_value", move_left) > 0.6:
			stick = Vector2.ZERO
	var teleport_left := move_left if single else not move_left
	var teleport_grip_ok: bool = xr_float("grip_value", move_left) > 0.6 if single else true
	if hands_active:
		stick = Vector2.ZERO
	movement_input = stick if may_walk else Vector2.ZERO
	# OpenXR thumbstick Y points up; Godot forward is negative Z. Pulling back walks backwards.
	movement_input.y *= -1.0
	var turn_stick := turn_vector() if controls_enabled and valid_tracking else Vector2.ZERO
	if hands_active:
		turn_stick = _hand_teleport_stick()
		if turn_stick == Vector2.ZERO:
			turn_stick = Vector2(_hand_flick(), 0.0)
		teleport_left = _teleport_hand == "left"
		teleport_grip_ok = true
	update_teleport(turn_stick, teleport_left, may_walk, teleport_grip_ok)
	var turn := turn_stick.x
	if absf(turn) < 0.25:
		turn_armed = true
	if controls_enabled and valid_tracking and absf(turn) > 0.7 and turn_armed:
		var pivot := camera.global_position
		rotate_y(-signf(turn) * deg_to_rad(SNAP_DEGREES))
		global_position += pivot - camera.global_position
		turn_armed = false
		reset_pose_history()
	var bottle_left := move_left if single else true
	var holder: Node3D = grip_node(bottle_left)
	if bottle.get_parent() != holder:
		bottle.reparent(holder, false)
	bottle.visible = valid_tracking and not bottle_kind.is_empty() and xr_held(bottle_left) > 0.6
	low_hp_glow.visible = stats.hp < stats.max_hp() * 0.3 and not stats.dead
	var mouth := camera.to_global(Vector3(0, -0.08, -0.08))
	var near_mouth := valid_tracking and bottle.visible and bottle.to_global(Vector3(0, 0.09, -0.1)).distance_to(mouth) < 0.15
	if near_mouth and not bottle_near and controls_enabled:
		intent.emit("drink_" + bottle_kind)
		bottle_kind = ""
	bottle_near = near_mouth
	update_trail()

## VR archery: bring the right hand to the string and squeeze the trigger (or grip) to take hold,
## pull back, and let go to loose a mana arrow along the line from the hand through the bow.
## One controller (or hands): the bow stays in that hand; hold the trigger (or pinch) to draw,
## let go to loose the arrow where the bow points. Two controllers use the real string draw.
func bow_one_hand() -> bool:
	return one_controller() or hands_active

func update_bow_one_hand(delta: float) -> void:
	var left_hand := pointer_hand_is_left()
	var held := xr_float("trigger_value", left_hand) > 0.6 and controls_enabled
	var max_draw: float = weapon_definition.max_draw
	var rest := weapon.to_global(bow_markers.ArrowRest)
	var forward := -weapon.global_basis.z.normalized()
	if held:
		if not bow_nocked and not draw_was_held:
			bow_nocked = true
			bow_draw = 0.0
			draw_haptic_step = 0
		if bow_nocked:
			bow_draw = minf(max_draw, bow_draw + max_draw * delta / 0.8)  # full draw in 0.8 s
			var step := int(bow_draw / max_draw * 5.0)
			if step > draw_haptic_step:
				draw_haptic_step = step
				buzz(left if left_hand else right, 0.08 + 0.04 * step, 0.02)
	elif bow_nocked:
		var fraction := bow_draw / max_draw
		if fraction >= Rules.BOW_MIN_DRAW:
			arrow_released.emit(rest, forward, fraction)
			buzz(left if left_hand else right, 0.5, 0.06)
		bow_nocked = false
		bow_draw = 0.0
	draw_was_held = held

func update_bow() -> void:
	var held := maxf(xr_float("trigger_value", false), xr_float("grip_value", false)) > 0.6
	var hand := right.global_position
	var rest := weapon.to_global(bow_markers.ArrowRest)
	var string_rest := weapon.to_global(bow_markers.StringRest)
	var brace := rest.distance_to(string_rest)
	var max_draw: float = weapon_definition.max_draw
	if not bow_nocked:
		if held and not draw_was_held and controls_enabled and hand.distance_to(string_rest) <= NOCK_RADIUS:
			bow_nocked = true
			bow_draw = 0.0
			draw_haptic_step = 0
			buzz(right, 0.25, 0.04)
	else:
		# Only a hand behind the bow (on the archer's side) draws it.
		var behind := (hand - rest).dot((string_rest - rest).normalized())
		bow_draw = clampf(hand.distance_to(rest) - brace, 0.0, max_draw) if behind > 0.0 else 0.0
		var step := int(bow_draw / max_draw * 5.0)
		if step > draw_haptic_step:
			draw_haptic_step = step
			buzz(right, 0.08 + 0.04 * step, 0.02)  # the string creaks tighter as it is drawn
		if not held or not controls_enabled:
			var fraction := bow_draw / max_draw
			if not held and controls_enabled and fraction >= Rules.BOW_MIN_DRAW:
				arrow_released.emit(rest, (rest - hand).normalized(), fraction)
				buzz(left, 0.5, 0.06)
				buzz(right, 0.3, 0.04)
			bow_nocked = false
			bow_draw = 0.0
	draw_was_held = held

## Keeps the bowstring and nocked arrow on the drawing hand every rendered frame.
func _process(_delta: float) -> void:
	if weapon_is_bow and is_instance_valid(weapon_model) and bow_string.size() == 2:
		update_bow_visuals()

func update_bow_visuals() -> void:
	var top := weapon.to_global(bow_markers.LimbTop)
	var bottom := weapon.to_global(bow_markers.LimbBottom)
	var rest := weapon.to_global(bow_markers.ArrowRest)
	var nock := weapon.to_global(bow_markers.StringRest)
	if bow_nocked:
		if xr and not bow_one_hand():
			nock = right.global_position if bow_draw > 0.0 else nock.lerp(right.global_position, 0.5)
		else:
			nock = weapon.to_global(bow_markers.StringRest + Vector3(0, 0, bow_draw))
	stretch(bow_string[0], top, nock)
	stretch(bow_string[1], bottom, nock)
	nocked_arrow.visible = bow_nocked
	if bow_nocked and nock.distance_to(rest) > 0.01:
		var direction := (rest - nock).normalized()
		var up := weapon.global_basis.y.normalized()
		if absf(direction.dot(up)) > 0.99:
			up = weapon.global_basis.x.normalized()
		nocked_arrow.global_transform = Transform3D(Basis.looking_at(direction, up), nock + direction * ManaArrow.LENGTH)

## Places a unit-length box so it spans from a to b.
static func stretch(segment: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var length := a.distance_to(b)
	segment.visible = length > 0.001
	if not segment.visible:
		return
	var direction := (b - a) / length
	var up := Vector3.UP if absf(direction.y) < 0.99 else Vector3.RIGHT
	segment.global_transform = Transform3D(Basis.looking_at(direction, up) * Basis.from_scale(Vector3(1, 1, length)), (a + b) * 0.5)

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
	var showing := valid_tracking and xr_grip and right_speed > 1.5 and swing_armed() and not weapon_is_bow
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

## Teleport: push the turn stick forward to aim a ray from that hand at the floor, release to go.
## Sideways on that stick still snap-turns. The floor point must be within TELEPORT_RANGE and no
## wall may lie between the head and it.
func update_teleport(stick: Vector2, aim_left: bool, allowed: bool, grip_ok: bool = true) -> void:
	if not allowed:
		_end_teleport()
		return
	if stick.y > 0.7 and not teleport_aiming and absf(stick.x) < 0.5 and grip_ok:
		teleport_aiming = true
	if teleport_aiming:
		if stick.length() < 0.3 or not grip_ok:
			var target: Variant = teleport_target
			_end_teleport()
			if target != null and not path_blocked(target):
				var offset: Vector3 = target - camera.global_position
				global_position += Vector3(offset.x, target.y - global_position.y, offset.z)
				reset_pose_history()
		else:
			var hand: Node3D = aim_node(aim_left)
			var from := hand.global_position
			var direction := -hand.global_transform.basis.z
			teleport_target = null
			if direction.y < -0.05:
				var t := (global_position.y - from.y) / direction.y
				if t > 0.0 and t <= TELEPORT_RANGE:
					teleport_target = from + direction * t
			_show_teleport_marker()

## True if a room collider lies between the head and the target.
func path_blocked(target: Vector3) -> bool:
	if not is_inside_tree():
		return false
	var from := camera.global_position
	var to := Vector3(target.x, from.y, target.z)
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	query.exclude = [get_rid()]
	if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		return true
	query = PhysicsRayQueryParameters3D.create(from, target + Vector3(0, 0.1, 0), 1)
	query.exclude = [get_rid()]
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func _end_teleport() -> void:
	teleport_aiming = false
	teleport_target = null
	if teleport_marker:
		teleport_marker.visible = false

func _show_teleport_marker() -> void:
	if teleport_marker == null:
		teleport_marker = MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = 0.25
		disc.bottom_radius = 0.25
		disc.height = 0.01
		teleport_marker.mesh = disc
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(Art.BLUE, 0.6)
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		teleport_marker.material_override = material
		teleport_marker.top_level = true
		add_child(teleport_marker)
	teleport_marker.visible = teleport_target != null
	if teleport_target != null:
		teleport_marker.global_position = teleport_target + Vector3(0, 0.01, 0)

func xr_float(action: String, left_hand: bool) -> float:
	if hands_active and (action == "grip_value" or action == "trigger_value"):
		var hand: Dictionary = hand_state["left" if left_hand else "right"]
		if action == "grip_value":
			return 1.0 if hand.closed else 0.0
		var side := "left" if left_hand else "right"
		return 1.0 if hand.pinch and not hand.closed and not hand.palm_up and not _floor_pinch(side) else 0.0
	if simulated:
		return float(simulated_inputs.get(("left_" if left_hand else "right_") + action, 0.0))
	return left.get_float(action) if left_hand else right.get_float(action)

func move_hand_is_left() -> bool:
	if one_controller():
		return pointer_hand_is_left()
	return settings != null and settings.move_stick == "left"

## The one-controller layout: automatic while exactly one controller is tracked, or forced by
## the pause toggle "Controllers: One".
func one_controller() -> bool:
	if settings != null and settings.controllers == "one":
		return true
	return valid_tracking and left_valid != right_valid

## The hand that points at System windows and does the one-controller work: the right if it is
## tracked, otherwise the left.
func pointer_hand_is_left() -> bool:
	if hands_active:
		# The hand that is pinching, else the right if it is tracked, else the left.
		var l: Dictionary = hand_state.left
		var r: Dictionary = hand_state.right
		if l.tracked and l.pinch and not (r.tracked and r.pinch):
			return true
		return not r.tracked and l.tracked
	return not right_valid and left_valid

## True when the head and at least one hand are tracked.
func hand_available() -> bool:
	return valid_tracking and (right_valid or left_valid)

func pointer_aim() -> Node3D:
	return aim_node(pointer_hand_is_left())

func pointer_grip() -> Node3D:
	return grip_node(pointer_hand_is_left())

## The aim pose of a hand: the hand ray with hands, the controller's aim pose otherwise.
func aim_node(left_hand: bool) -> Node3D:
	if hands_active:
		return hand_aim["left" if left_hand else "right"]
	return left_aim if left_hand else right_aim

## The node that follows a hand: its palm with hands, the controller's grip pose otherwise.
func grip_node(left_hand: bool) -> Node3D:
	if hands_active:
		return hand_grip["left" if left_hand else "right"]
	return left if left_hand else right

## The far end of the seated hit and block checks: the blade tip, but never under 0.45 m from the
## grip, so a short dagger still reaches from a chair.
func reach_tip() -> Vector3:
	return weapon.to_global(blade_tip_local.normalized() * maxf(blade_tip_local.length(), 0.45))

## The hand that holds the dagger: the right, or the left if only it is tracked.
func weapon_hand() -> Node3D:
	return grip_node(not right_valid and left_valid) if hands_active else right

## Fingertips (or the controller's reach point) that poke a System panel.
func poke_points() -> Array[Vector3]:
	var out: Array[Vector3] = []
	if hands_active:
		for side in ["right", "left"]:
			if hand_state[side].tracked:
				out.append((hand_tip[side] as Node3D).global_position)
		return out
	out.append(pointer_grip().to_global(Vector3(0, 0, -0.08)))
	return out

## The pointer hand's poke point.
func poke_point() -> Vector3:
	if hands_active:
		return (hand_tip["left" if pointer_hand_is_left() else "right"] as Node3D).global_position
	return pointer_grip().to_global(Vector3(0, 0, -0.08))

## Hands are in use (tracked, controllers put down) and the setting allows them.
func is_hands_active() -> bool:
	return hands_active and (settings == null or settings.hands == "on")

## Reads the hands, decides between controllers and hands, and poses the hand nodes. Hands are used when
## the Hands setting is on, a hand is tracked and no controller is. Controllers win as soon as one is tracked.
func _update_hands(delta: float) -> void:
	var raw: Dictionary = simulated_hands
	if not simulated:
		raw = {"left": HandTracking.read("left"), "right": HandTracking.read("right")} if valid_tracking and (settings == null or settings.hands == "on") else {"left": {}, "right": {}}
	hand_data = raw
	hand_state = {"left": HandInput.state(raw.left), "right": HandInput.state(raw.right)}
	var on := settings == null or settings.hands == "on"
	var was := hands_active
	hands_active = on and valid_tracking and (hand_state.left.tracked or hand_state.right.tracked) and not (left_valid or right_valid)
	if hands_active:
		left_valid = hand_state.left.tracked
		right_valid = hand_state.right.tracked
		var yaw := Basis(Vector3.UP, camera.rotation.y)
		for side in ["left", "right"]:
			var data: Dictionary = hand_data[side]
			var tracked: bool = hand_state[side].tracked
			closed_time[side] = closed_time[side] + delta if hand_state[side].closed else 0.0
			var render: HandRender = hand_render[side]
			if tracked and hands_visible:
				render.show_hand(data["pos"])
			else:
				render.hide_hand()
			if not tracked:
				continue
			var pos: PackedVector3Array = data["pos"]
			(hand_grip[side] as Node3D).transform = Transform3D(data["palm"], pos[HandInput.PALM])
			(hand_tip[side] as Node3D).transform = Transform3D(Basis.IDENTITY, pos[HandInput.INDEX_TIP])
			var aim := _aim_pose(side)
			if aim.is_empty():
				var ray := HandInput.aim_ray(camera.position, yaw, hand_state[side].point, side == "left")
				var up := Vector3.UP if absf(ray.dir.y) < 0.99 else Vector3.FORWARD
				(hand_aim[side] as Node3D).transform = Transform3D(Basis.looking_at(ray.dir, up), ray.origin)
				aim_source[side] = "shoulder"
			else:
				(hand_aim[side] as Node3D).transform = aim["transform"]
				aim_source[side] = "pose"
	else:
		closed_time = {"left": 0.0, "right": 0.0}
		for side in ["left", "right"]:
			(hand_render[side] as HandRender).hide_hand()
	var holder: Node3D = weapon_hand() if hands_active else (left if weapon_is_bow and not bow_one_hand() else right)
	if weapon != null and weapon.get_parent() != holder:
		weapon.reparent(holder, false)
		weapon.position = DAGGER_IN_PALM if hands_active else Vector3.ZERO

## The runtime's aim pose for a hand (the Meta hand-tracking-aim extension), as {"transform": Transform3D}, or {}.
func _aim_pose(side: String) -> Dictionary:
	if simulated:
		return {"transform": simulated_aim[side]} if simulated_aim.has(side) else {}
	for source: XRController3D in hand_aim_pose.get(side, []):
		if source.get_has_tracking_data():
			return {"transform": source.transform}
	return {}

## A pinch flicked sideways with the pointer hand turns the player: +1 right, -1 left, once per pinch.
func _hand_flick() -> float:
	var side := "left" if pointer_hand_is_left() else "right"
	var s: Dictionary = hand_state[side]
	var aim: Node3D = hand_aim[side]
	var pinching: bool = s.tracked and s.pinch and not s.closed and not s.palm_up and not hand_turn_blocked and not teleport_aiming and not _floor_pinch(side)
	if not pinching:
		_flick_yaw = NAN
		_flick_done = false
		return 0.0
	var yaw := HandInput.yaw_of(-aim.basis.z)
	if is_nan(_flick_yaw):
		_flick_yaw = yaw
		return 0.0
	if _flick_done:
		return 0.0
	var direction := HandInput.flick(_flick_yaw, yaw)
	if direction != 0:
		_flick_done = true
	return float(direction)

## This hand is pinching with its ray at the floor: it aims a teleport, so it is not a click.
func _floor_pinch(side: String) -> bool:
	var s: Dictionary = hand_state[side]
	if teleport_aiming and _teleport_hand == side:
		return true
	return s.tracked and HandInput.floor_aim(s.pinch and not s.closed, s.palm_up, -(hand_aim[side] as Node3D).global_basis.z)

## The grip for dash and potions: a controller's grip at once, a closed hand only after GRIP_HOLD.
func xr_held(left_hand: bool) -> float:
	if hands_active:
		return 1.0 if closed_time["left" if left_hand else "right"] >= GRIP_HOLD else 0.0
	return xr_float("grip_value", left_hand)

## The stick value the teleport code reads for the hands: forward while a palm-down pinch aims at the floor
## (the ray may then rise a little), nothing otherwise. Remembers which hand aims.
func _hand_teleport_stick() -> Vector2:
	if teleport_aiming and _teleport_hand != "":
		var s: Dictionary = hand_state[_teleport_hand]
		return Vector2(0, 1) if s.tracked and s.pinch and not s.palm_up and not s.closed else Vector2.ZERO
	for side in ["right", "left"]:
		var s: Dictionary = hand_state[side]
		if s.tracked and HandInput.floor_aim(s.pinch and not s.closed, s.palm_up, -(hand_aim[side] as Node3D).global_basis.z):
			_teleport_hand = side
			return Vector2(0, 1)
	_teleport_hand = ""
	return Vector2.ZERO

## The turn (and menu scroll) stick: the one that does not move you. With one controller it is
## the same stick.
func turn_vector() -> Vector2:
	if one_controller():
		return xr_vector("move", pointer_hand_is_left())
	return xr_vector("move", not move_hand_is_left())

## Hands: a pinch held HAND_INTERACT_HOLD (not at a window or the floor, not a turning flick) is A, once per pinch.
func _update_hand_interact(delta: float) -> void:
	var side := "left" if pointer_hand_is_left() else "right"
	var s: Dictionary = hand_state[side]
	var pinching: bool = hands_active and valid_tracking and s.tracked and s.pinch and not s.closed and not s.palm_up \
		and not hand_turn_blocked and not teleport_aiming and not _floor_pinch(side) and not _flick_done
	if not pinching:
		pinch_time = 0.0
		pinch_sent = false
		return
	pinch_time += delta
	if pinch_time >= HAND_INTERACT_HOLD and not pinch_sent:
		pinch_sent = true
		intent.emit("interact")


## B on the right controller or Y on the left: a short press opens Status (on release), holding
## it for B_HOLD_PAUSE opens the pause menu.
func _update_b(delta: float) -> void:
	var down := xr_button("stats")
	if down and not b_down:
		b_time = 0.0
		b_paused = false
	if down:
		b_time += delta
		if b_time >= B_HOLD_PAUSE and not b_paused:
			b_paused = true
			intent.emit("pause_hold")
	elif b_down and not b_paused:
		intent.emit("stats")
	b_down = down

## Both thumbsticks are the one "move" action; the setting picks which does what. Simulated
## inputs name the stick ("left_stick"/"right_stick") or its job ("move"/"turn").
func xr_vector(action: String, left_hand: bool) -> Vector2:
	if simulated:
		var physical := ("left" if left_hand else "right") + "_stick"
		if simulated_inputs.has(physical):
			return simulated_inputs[physical]
		return simulated_inputs.get("move" if left_hand == move_hand_is_left() else "turn", Vector2.ZERO)
	return left.get_vector2(action) if left_hand else right.get_vector2(action)

func xr_button(action: String) -> bool:
	# Palm up and pinch with either hand is B: a tap is Status, held 0.8 s is pause.
	if hands_active and action == "stats" and (hand_state.left.palm_pinch or hand_state.right.palm_pinch):
		return true
	if simulated:
		return bool(simulated_inputs.get(action, false)) or (action == "stats" and bool(simulated_inputs.get("left_stats", false)))
	if action == "stats":
		# B on the right controller, or Y on the left: with one controller either is the only one there is.
		return right.is_button_pressed(action) or left.is_button_pressed(action)
	if action == "interact":
		return right.is_button_pressed(action)
	return left.is_button_pressed(action)

## Joints for the simulated hands (HandInput data, or {} for an untracked hand).
func feed_simulated_hands(left_hand: Dictionary, right_hand: Dictionary, aim: Dictionary = {}) -> void:
	simulated_hands = {"left": left_hand, "right": right_hand}
	simulated_aim = aim

## `valid` is the head and, unless `hands` says otherwise ({"left": bool, "right": bool}), both hands.
func feed_simulated_pose(head_pose: Transform3D, left_pose: Transform3D, right_pose: Transform3D, valid: bool, inputs: Dictionary = {}, hands: Dictionary = {}) -> void:
	if not simulated: return
	camera.transform = head_pose
	left.transform = left_pose
	right.transform = right_pose
	right_aim.transform = right_pose
	left_aim.transform = left_pose
	simulated_valid = valid
	simulated_left_valid = bool(hands.get("left", valid))
	simulated_right_valid = bool(hands.get("right", valid))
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

func set_armed(value: bool) -> void:
	armed = value
	if weapon:
		weapon.visible = value

func start_swing(heavy: bool = false) -> bool:
	charge = -1.0
	if not armed or swing_time >= 0.0 or is_blocking or invulnerable > 0.0:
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
