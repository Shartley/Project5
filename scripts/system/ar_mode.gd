class_name ArMode
extends Node
## Passthrough in the hub: on Quest the hub is the player's real room. The virtual shell (floor,
## walls, pillars, strips, wall text) is hidden, the background is transparent, fog is off and the
## blend mode is alpha-blend. Every other room, and any device without passthrough, stays virtual.
## Passthrough is never dimmed: there is no dark sphere, and the title's wake leaves AR alone.

const SHELL_GROUP := "room_shell"
var game: Node
## -1 = ask the XR interface, 0 = not supported, 1 = supported (tests).
var supported_override: int = -1
## Tests: 1 = pretend the runtime rejected alpha-blend on read-back, 0 = accepted, -1 = read the real interface.
var blend_rejected_override: int = -1
var active := false
var _warned := false
## The blend mode apply() asked for (recorded instead of sent when supported_override is set).
var requested_blend_mode: int = XRInterface.XR_ENV_BLEND_MODE_OPAQUE

var _fog_was := false
var _fog_saved := false


static func wants_passthrough(xr: bool, supported: bool, room: String) -> bool:
	return xr and supported and room == "hub"


func supported() -> bool:
	if supported_override >= 0:
		return supported_override == 1
	var interface := XRServer.primary_interface
	return interface != null and XRInterface.XR_ENV_BLEND_MODE_ALPHA_BLEND in interface.get_supported_environment_blend_modes()


## Call after the room is built and its mood applied.
func apply(room: String) -> void:
	var on := wants_passthrough(game.xr_enabled, supported(), room)
	if on and _blend_rejected():
		on = false
		if not _warned:
			_warned = true
			push_warning("ArMode: the runtime did not accept alpha-blend; passthrough is off for this run")
	active = on
	requested_blend_mode = XRInterface.XR_ENV_BLEND_MODE_ALPHA_BLEND if on else XRInterface.XR_ENV_BLEND_MODE_OPAQUE
	if game.xr_enabled and supported_override < 0 and XRServer.primary_interface != null:
		XRServer.primary_interface.environment_blend_mode = requested_blend_mode
	game.get_viewport().transparent_bg = on
	for node in game.get_tree().get_nodes_in_group(SHELL_GROUP):
		if node is CanvasItem or node is Node3D:
			node.visible = not on
	# Only the hub's own Environment is ever changed here; the shared Black Hall resource is never touched.
	var hub_env: Environment = game.hub_environment
	if on:
		if not _fog_saved:
			_fog_was = hub_env.fog_enabled
			_fog_saved = true
		hub_env.fog_enabled = false
	else:
		if _fog_saved:
			hub_env.fog_enabled = _fog_was
			_fog_saved = false
		hub_env.background_color.a = 1.0
	_set_shell_collision(not on)
	# The old hub portal gives way to the gate on your wall.
	var old_portal: Node3D = game.world.portal if is_instance_valid(game.world) and game.world.get("portal") != null else null
	if old_portal != null:
		old_portal.visible = false  # the old hub frame is never shown; gates open in front of you or on your wall
		var entrance := old_portal.get_node_or_null("EnterArea") as Area3D
		if entrance:
			entrance.monitoring = not on
	keep_clear()
	game.set_wake(game.wake)


## Asks the real interface for alpha-blend and reads it back. True when it was not kept.
func _blend_rejected() -> bool:
	if blend_rejected_override >= 0:
		return blend_rejected_override == 1
	if supported_override >= 0 or XRServer.primary_interface == null:
		return false
	var interface := XRServer.primary_interface
	interface.environment_blend_mode = XRInterface.XR_ENV_BLEND_MODE_ALPHA_BLEND
	return interface.environment_blend_mode != XRInterface.XR_ENV_BLEND_MODE_ALPHA_BLEND


## The OpenXR session began or became visible again (headset sleep, Meta menu): re-send the blend mode.
func on_session() -> void:
	if is_instance_valid(game) and game.xr_enabled:
		apply(game.room)


## The background keeps alpha 0 in the AR hub whatever the wake scaling did to its colour.
func keep_clear() -> void:
	if active and is_instance_valid(game.world_environment):
		game.hub_environment.background_color.a = 0.0


## The hidden shell must not block the real room: its walls stop colliding while it is hidden.
## The floor (meta "keep_collision") stays, since the real floor is at y = 0 under the player.
## Original layers and masks are kept in meta and restored exactly.
func _set_shell_collision(enabled: bool) -> void:
	for node in game.get_tree().get_nodes_in_group(SHELL_GROUP):
		if node.has_meta("keep_collision"):
			continue
		for body: StaticBody3D in node.find_children("*", "StaticBody3D", true, false):
			if enabled:
				if body.has_meta("ar_layers"):
					var saved: Array = body.get_meta("ar_layers")
					body.collision_layer = saved[0]
					body.collision_mask = saved[1]
					body.remove_meta("ar_layers")
			elif not body.has_meta("ar_layers"):
				body.set_meta("ar_layers", [body.collision_layer, body.collision_mask])
				body.collision_layer = 0
				body.collision_mask = 0
