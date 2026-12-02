extends Node3D
## Each marker is a child of its corpse and disappears with the combat despawn.

signal feedback(message: String)

const World = preload("res://scripts/world_builder.gd")
const Rules = preload("res://scripts/models/combat_rules.gd")
const Campaign = preload("res://scripts/campaign.gd")
const RANGE := 3.0
const AIM_RADIUS := 0.55
const HOLD_SECONDS := 0.5
const LIFT_METERS := 0.4
const MAX_ATTEMPTS := 3
const GOBLIN_CHANCE := 0.60
const PROFILES := {
	"goblin": {"name": "Goblin", "chance": GOBLIN_CHANCE},
	"kobold": {"name": "Kobold", "chance": 0.60},
	"lizardman": {"name": "Lizardman", "rank": "D"},
	"spitter": {"name": "Spitter", "rank": "D"},
}

var rng := RandomNumberGenerator.new()
var candidates: Array[Dictionary] = []
var target: Label3D
var held := 0.0
var needs_release := true
var start_height := 0.0
var xr_mode := false
## One controller in VR: look at the marker and hold grip + trigger.
var look_mode := false
var pinch_mode := false
var practice_only := false
var practice_shadows: Array[String] = []

func stored_types() -> Array[String]:
	return practice_shadows if practice_only else Progress.stored_shadow_types

func offer(corpse: Node3D, enemy_type: String) -> void:
	if not Campaign.ELIGIBLE.get(enemy_type, false) or not PROFILES.has(enemy_type) or enemy_type in stored_types():
		return
	var marker := World.label(corpse, "", Vector3.ZERO, 22, Color("ecd7ff"))
	# Tilted or animated corpses must not pull the marker into the floor.
	marker.top_level = true
	var height := 0.15 if absf(corpse.global_basis.y.y) < 0.5 else 0.45
	marker.global_position = corpse.global_position + Vector3.UP * height
	marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	candidates.append({"type": enemy_type, "marker": marker, "timer": get_tree().create_timer(Rules.BODY_STAYS), "attempts": 0})
	_update_marker(candidates.back(), false)

func cancel_hold() -> void:
	target = null
	held = 0.0
	needs_release = true

func _prune_candidates() -> void:
	for index in range(candidates.size() - 1, -1, -1):
		var candidate := candidates[index]
		if not is_instance_valid(candidate.marker):
			candidates.remove_at(index)
		elif candidate.timer.time_left <= 0.0 or candidate.type in stored_types():
			if candidate.marker == target:
				cancel_hold()
			candidate.marker.hide()
			candidates.remove_at(index)

func advance(delta: float, camera: Camera3D, pressing: bool, enabled: bool) -> void:
	_prune_candidates()
	var selected: Dictionary = {}
	var nearest := RANGE
	var origin := camera.global_position
	var forward := -camera.global_basis.z
	for candidate in candidates:
		var marker: Label3D = candidate.marker
		var offset := marker.global_position - origin
		var depth := offset.dot(forward)
		if not enabled or candidate.attempts >= MAX_ATTEMPTS or depth <= 0.0 or depth >= nearest:
			continue
		if offset.length() > RANGE or (offset - forward * depth).length() > AIM_RADIUS:
			continue
		var ray := PhysicsRayQueryParameters3D.create(origin, marker.global_position, 1)
		if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			selected = candidate
			nearest = depth
	var next_target: Label3D = selected.get("marker")
	if target != next_target:
		held = 0.0
		target = next_target
	if not enabled:
		cancel_hold()
	elif not pressing:
		held = 0.0
		needs_release = false
	elif not needs_release and is_instance_valid(target):
		held += delta
		if held >= HOLD_SECONDS:
			_attempt(selected)
			cancel_hold()
	for candidate in candidates:
		_update_marker(candidate, candidate == selected)

func advance_xr(delta: float, hand: Node3D, squeezing: bool, enabled: bool) -> void:
	_prune_candidates()
	if not enabled:
		cancel_hold()
	elif not squeezing:
		cancel_hold()
		needs_release = false
	elif not needs_release:
		var selected: Dictionary = {}
		for candidate in candidates:
			if candidate.marker == target:
				selected = candidate
				break
		if selected.is_empty():
			if held == 0.0:
				_start_lift(hand)
			else:
				cancel_hold()
		else:
			held += delta
			if held > HOLD_SECONDS:
				feedback.emit("Lift faster. Release grip and trigger to retry.")
				cancel_hold()
			elif hand.position.y - start_height >= LIFT_METERS:
				_attempt(selected)
				cancel_hold()
	for candidate in candidates:
		_update_marker(candidate, false)

func _start_lift(hand: Node3D) -> void:
	var nearest := AIM_RADIUS
	for candidate in candidates:
		var offset: Vector3 = hand.global_position - candidate.marker.global_position
		var distance := offset.length()
		if candidate.attempts < MAX_ATTEMPTS and offset.y >= -0.15 and distance < nearest:
			nearest = distance
			target = candidate.marker
	if is_instance_valid(target):
		start_height = hand.position.y
	else:
		cancel_hold()

func _attempt(candidate: Dictionary) -> void:
	candidate.attempts += 1
	if practice_only or rng.randf() < chance_for(candidate.type, PlayerStats.rank):
		if practice_only:
			if candidate.type not in practice_shadows:
				practice_shadows.append(candidate.type)
		else:
			Progress.register_stored_shadow_type(candidate.type)
		candidate.marker.hide()
		var next := "Press Q to select it." if practice_only else ("Press A to summon it for 10 MP." if xr_mode else "Q selects. G summons for 10 MP.")
		feedback.emit("%s shadow stored. %s" % [PROFILES[candidate.type].name, next])
	elif candidate.attempts >= MAX_ATTEMPTS:
		feedback.emit("Extraction failed. No attempts left on this corpse.")
	else:
		var release := "your pinch" if pinch_mode else ("grip and trigger" if xr_mode else "F")
		feedback.emit("Extraction failed. Release %s and try again." % release)

static func chance_for(type: String, hunter_rank: String) -> float:
	var profile: Dictionary = PROFILES[type]
	if profile.has("chance"):
		return profile.chance
	var ranks := ["E", "D", "C", "B", "A", "S"]
	var difference := ranks.find(hunter_rank) - ranks.find(profile.rank)
	return 0.9 if difference > 0 else (0.6 if difference == 0 else 0.3)

func input_hint() -> String:
	if not xr_mode:
		return "Hold F to extract"
	if pinch_mode:
		return "Look at the marker and hold a pinch"
	return "Look here, hold grip + trigger" if look_mode else "Left grip + trigger, then lift"

func nearby_hint(camera: Camera3D) -> String:
	var origin := camera.global_position
	var forward := -camera.global_basis.z
	var nearest := RANGE + 0.5
	var hint := ""
	for candidate in candidates:
		if not is_instance_valid(candidate.marker) or not candidate.marker.visible or candidate.timer.time_left <= 0.0:
			continue
		var location: Vector3 = candidate.marker.global_position
		var offset := location - origin
		var distance := offset.length()
		if distance >= nearest or offset.dot(forward) <= 0.0:
			continue
		var ray := PhysicsRayQueryParameters3D.create(origin, location, 1)
		if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			continue
		nearest = distance
		hint = "%s extraction  /  %s  /  %.1f s" % [PROFILES[candidate.type].name, input_hint(), candidate.timer.time_left]
	return hint

func _update_marker(candidate: Dictionary, aiming: bool) -> void:
	var marker: Label3D = candidate.marker
	if candidate.attempts >= MAX_ATTEMPTS:
		marker.hide()
		return
	# Keep the aiming prompt readable over the corpse once the wall check passes.
	marker.no_depth_test = aiming
	var remaining: float = candidate.timer.time_left
	marker.text = "%s  /  %s  /  %.1f s" % [PROFILES[candidate.type].name, input_hint(), remaining]
	if xr_mode and not look_mode and marker == target:
		marker.text = "Lift your left hand  /  %.1f s" % remaining
	elif aiming and held > 0.0:
		marker.text += "\nExtracting %d%%" % mini(100, int(100.0 * held / HOLD_SECONDS))
