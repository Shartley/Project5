extends SceneTree
## Rendered campaign acceptance. Sends normal mouse and keyboard events from a
## fresh launch. Reads game state to time those inputs and assert the ending.
## godot --path . --fixed-fps 60 --xr-mode off --script res://tests/campaign_playtest.gd

var game: Node
var progress: Node
var stats: Node
var attempted: Dictionary = {}
var swings := 0
var last_hp := 100.0
var retries := 0
var frames := 0
var last_phase := ""
var active_corpse: Label3D
var buttons := {}

func _initialize() -> void:
	call_deferred("run")

func input_key(code: Key, pressed: bool) -> void:
	if buttons.get(code, false) == pressed: return
	buttons[code] = pressed
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)

func tap(code: Key) -> void:
	input_key(code, true)
	input_key(code, false)

func mouse_button(button: MouseButton, pressed: bool, point: Vector2 = Vector2(640, 360)) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.position = point
	event.pressed = pressed
	Input.parse_input_event(event)

func strike(button: MouseButton) -> void:
	mouse_button(button, true)
	mouse_button(button, false)

func aim(at: Vector3) -> void:
	var diff: Vector3 = at - game.player.camera.global_position
	var yaw := atan2(-diff.x, -diff.z)
	var pitch := atan2(diff.y, Vector2(diff.x, diff.z).length())
	var event := InputEventMouseMotion.new()
	event.position = Vector2(640, 360)
	event.relative = Vector2(-wrapf(yaw - game.player.rotation.y, -PI, PI), game.player.head.rotation.x - pitch) / 0.0023
	Input.parse_input_event(event)

func forward(at: Vector3) -> void:
	aim(Vector3(at.x, game.player.camera.global_position.y, at.z))
	input_key(KEY_W, true)

func click(button: Button) -> void:
	var point := button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	Input.parse_input_event(motion)
	await process_frame
	mouse_button(MOUSE_BUTTON_LEFT, true, point)
	await process_frame
	mouse_button(MOUSE_BUTTON_LEFT, false, point)
	await process_frame

func find_btn(label: String) -> Button:
	for button in game.ui.body.find_children("*", "Button", true, false):
		if button.text == label: return button
	return null

func run() -> void:
	Input.use_accumulated_input = false
	stats = root.get_node("PlayerStats")
	progress = root.get_node("Progress")
	game = load("res://scenes/main.tscn").instantiate()
	game.checkpoint.path = "user://campaign-playtest-" + str(Time.get_ticks_usec())
	root.add_child(game)
	await process_frame
	await process_frame
	var enter := find_btn("Enter chamber")
	if enter == null:
		push_error("The campaign welcome screen is missing its Enter chamber button.")
		quit(1)
		return
	await click(enter)
	for i in range(35000):
		await physics_frame
		frames = i
		if game.ui.page == "victory":
			input_key(KEY_W, false)
			input_key(KEY_F, false)
			print("VICTORY rank=", stats.rank, " clears=", progress.cleared_gates, " shadows=", progress.stored_shadow_types, " swings=", swings, " retries=", retries, " frames=", frames)
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://.godot/campaign-victory.png")
			var passed: bool = stats.rank == "S" and progress.cleared_gates == ["warren", "nest", "trial"] and not game.test_modified
			clean_playtest_checkpoints()
			quit(0 if passed else 1)
			return
		if game.menu_open: continue
		var phase := "%s/%d" % [game.room, game.encounter.wave]
		if phase != last_phase:
			if not last_phase.begins_with("hub") and game.room == "hub" and last_hp <= 5.0:
				retries += 1
			last_phase = phase
			print("PHASE ", phase, " rank=", stats.rank, " hp=", stats.hp, " stored=", progress.stored_shadow_types, " pos=", game.player.global_position)
		last_hp = stats.hp
		if game.room == "hub":
			input_key(KEY_F, false)
			if game.workout.active:
				input_key(KEY_W, false)
				if absf(game.workout.elapsed - game.workout.next_beat) < 0.03 and not game.workout.accepted_beat:
					tap(KEY_SPACE if game.workout.action() == "squat" else KEY_J)
			elif not progress.portals_open:
				var at: Vector3 = game.player.global_position
				if Vector2(at.x, at.z).length() < 1.15:
					input_key(KEY_W, false)
					tap(KEY_E)
				else:
					forward(Vector3.ZERO)
			else:
				forward(Vector3(0, 0, -2.85))
			continue
		if not game.is_campaign_gate():
			print("UNEXPECTED ", game.room)
			quit(1)
			return
		if game.world.exit_portal.active:
			forward(game.world.exit_portal.global_position)
			continue
		var at: Vector3 = game.player.global_position
		if is_instance_valid(game.shadow_extraction):
			var marker: Label3D
			for entry in game.shadow_extraction.candidates:
				if is_instance_valid(entry.marker) and entry.attempts < 3 and entry.timer.time_left > 0.55 and entry.marker.global_position.distance_to(at) < 2.75 and not entry.type in progress.stored_shadow_types:
					marker = entry.marker
					break
			if is_instance_valid(marker) and stats.hp > 32:
				if active_corpse != marker:
					active_corpse = marker
					input_key(KEY_F, false)
				elif game.shadow_extraction.needs_release and buttons.get(KEY_F, false):
					input_key(KEY_F, false)
				else:
					input_key(KEY_F, true)
				input_key(KEY_W, false)
				aim(marker.global_position)
				continue
		active_corpse = null
		input_key(KEY_F, false)
		if stats.hp <= 66 and stats.healing_left <= 0.0 and stats.potions.health > 0:
			tap(KEY_1)
		if not is_instance_valid(game.companion) and stats.mp >= 10 and not progress.stored_shadow_types.is_empty():
			tap(KEY_G)
		var enemy: CharacterBody3D
		var distance := INF
		for candidate in game.enemies:
			var next_distance: float = candidate.global_position.distance_to(at)
			if next_distance < distance and game.gate_attack_visible(candidate):
				distance = next_distance
				enemy = candidate
		if not is_instance_valid(enemy):
			var wave: int = game.encounter.wave
			if game.warren_gate.entered_wave < wave:
				var next_z: float = [1.5, -8.5, -24.5][wave]
				forward(Vector3(0, 0, next_z))
			elif not game.enemies.is_empty():
				var destination: Vector3 = game.enemies[0].global_position
				var waypoint: Vector3 = game.warren_gate.waypoint(at, destination)
				forward(waypoint if waypoint.is_finite() else destination)
			else:
				input_key(KEY_W, false)
			continue
		aim(enemy.global_position + Vector3.UP * enemy.body_height * 0.89)
		input_key(KEY_W, distance > 1.83)
		if is_instance_valid(game.companion) and game.companion.target != enemy and frames % 7 == 0:
			tap(KEY_Z)
		if enemy.state == "windup" and enemy.impact_at - game.now <= 0.105 and not attempted.has(enemy.attack_id):
			attempted[enemy.attack_id] = true
			strike(MOUSE_BUTTON_RIGHT)
		if distance <= 2.20 and game.player.swing_time < 0.0 and game.player.charge < 0.0:
			swings += 1
			strike(MOUSE_BUTTON_LEFT)
		if i % 1500 == 0:
			print("FIGHT ", phase, " hp=", stats.hp, " enemy=", enemy.definition.id, " hp=", enemy.hp, " d=", distance, " pos=", at)
	print("TIMEOUT room=", game.room, " phase=", last_phase, " pos=", game.player.global_position, " rank=", stats.rank, " clears=", progress.cleared_gates, " hp=", stats.hp)
	clean_playtest_checkpoints()
	quit(1)

func clean_playtest_checkpoints() -> void:
	for suffix in [".0.cfg", ".1.cfg", ".0.cfg.tmp", ".1.cfg.tmp"]:
		var path: String = game.checkpoint.path + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
