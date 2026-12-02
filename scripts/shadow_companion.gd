extends CharacterBody3D

signal struck(enemy: CharacterBody3D, damage: float)

const COST := 10.0
const TYPES := ["goblin", "kobold", "lizardman", "spitter"]
const PROFILES := {
	"goblin": {"model": preload("res://assets/models/enemies/goblin/goblin.tscn"), "reach": 1.35, "damage": 12.0},
	"kobold": {"model": preload("res://assets/models/enemies/kobold/kobold.tscn"), "reach": 2.65, "damage": 10.0},
	"lizardman": {"model": preload("res://assets/models/enemies/kobold/kobold.tscn"), "reach": 1.55, "damage": 14.0, "color": Color("33c9b8"), "scale": Vector3(1.2, 1.35, 1.2)},
	"spitter": {"model": preload("res://assets/models/enemies/kobold/kobold.tscn"), "reach": 4.5, "damage": 7.0, "color": Color("d36cdf"), "scale": Vector3(1.2, 0.72, 1.15)},
}
const World = preload("res://scripts/world_builder.gd")
var enemy_type: String
var order := "Follow"
var target: CharacterBody3D
var cooldown := 0.0
var model: Node3D
var animation: AnimationPlayer
var target_marker: Label3D

func display_name() -> String:
	return enemy_type.capitalize() + " Shadow"

func configure(type: String) -> void:
	enemy_type = type
	model = PROFILES[type].model.instantiate()
	model.scale = PROFILES[type].get("scale", Vector3.ONE)
	add_child(model)
	animation = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var aura := StandardMaterial3D.new()
	var tint: Color = PROFILES[type].get("color", Color("7a47ff"))
	aura.albedo_color = Color(tint, 0.48)
	aura.emission_enabled = true
	aura.emission = tint * 0.65
	aura.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for visual in model.find_children("*", "MeshInstance3D", true, false):
		visual.material_overlay = aura
	var title := World.label(self, display_name(), Vector3(0, 1.65, 0), 18, Color("c49cff"))
	title.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	title.pixel_size = 0.003
	title.visibility_range_begin = 1.2

func set_order(value: String, enemy: CharacterBody3D = null) -> void:
	if order == value and target == enemy:
		return
	if is_instance_valid(target_marker):
		target_marker.hide()
		target_marker.queue_free()
	target_marker = null
	order = value
	target = enemy
	if order == "Attack" and is_instance_valid(target):
		target_marker = World.label(target, "▼ TARGET", Vector3(0, target.body_height + 0.75, 0), 19, Color("e3caff"))
		target_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		target_marker.pixel_size = 0.0035

func _exit_tree() -> void:
	if is_instance_valid(target_marker):
		target_marker.queue_free()

func advance(delta: float, player: Node3D, waypoint: Vector3 = Vector3.INF) -> void:
	cooldown = maxf(0.0, cooldown - delta)
	if order == "Attack" and (not is_instance_valid(target) or target.state == "dying"):
		set_order("Follow")
	var direction := Vector3.ZERO
	if order != "Hold":
		var destination: Vector3 = target.global_position if order == "Attack" else player.global_position
		var stop_range := float(PROFILES[enemy_type].reach) if order == "Attack" else 1.3
		var offset := destination - global_position
		offset.y = 0
		if order == "Attack" and offset.length() <= stop_range and _clear_path(destination):
			if cooldown <= 0.0:
				cooldown = 1.0
				var victim := target
				_play(&"attack")
				if enemy_type == "spitter":
					_spit_effect(victim.global_position + Vector3.UP * 0.7)
				struck.emit(victim, PROFILES[enemy_type].damage)
		elif offset.length() > stop_range or not _clear_path(destination):
			if not _clear_path(destination) and waypoint.is_finite():
				offset = waypoint - global_position
				offset.y = 0
			direction = _steer(offset.normalized())
		if offset.length_squared() > 0.05:
			model.rotation.y = atan2(offset.x, offset.z)
	if cooldown < 0.65:
		_play(&"walk" if direction != Vector3.ZERO else &"idle")
	velocity = direction * 4.1
	velocity.y = -2.0
	move_and_slide()

func _clear_path(destination: Vector3) -> bool:
	var from := global_position + Vector3.UP * 0.55
	var to := Vector3(destination.x, from.y, destination.z)
	var ray := PhysicsRayQueryParameters3D.create(from, to, 1)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _steer(direction: Vector3) -> Vector3:
	for angle in [0.0, 0.65, -0.65, 1.3, -1.3]:
		var step := direction.rotated(Vector3.UP, angle)
		if not test_move(global_transform, step * 0.45):
			return step
	return Vector3.ZERO

func _play(clip: StringName) -> void:
	if animation != null and animation.has_animation(clip) and animation.current_animation != clip:
		animation.play(clip)

func _spit_effect(destination: Vector3) -> void:
	var start := global_position + Vector3.UP * 0.7
	var streak := World.box(get_parent(), (start + destination) * 0.5, Vector3(0.035, 0.035, start.distance_to(destination)), Color("d36cdf"))
	streak.material_override = World.material(Color("d36cdf"), true)
	if not start.is_equal_approx(destination):
		streak.look_at(destination)
	get_tree().create_timer(0.14).timeout.connect(streak.queue_free)
