extends Node3D
const StatsScript = preload("res://scripts/player_stats.gd")
const World = preload("res://scripts/world_builder.gd")
const Rig = preload("res://scripts/player_rig.gd")
const UI = preload("res://scripts/system_ui.gd")
const Enemy = preload("res://scripts/test_enemy.gd")
const Workout = preload("res://scripts/models/workout.gd")
const Practice = preload("res://scripts/models/practice.gd")
const Penalty = preload("res://scripts/models/penalty.gd")
const Gestures = preload("res://scripts/models/gesture_detector.gd")
const Audio = preload("res://scripts/system_audio.gd")
const DUNGEON_ENVIRONMENT = preload("res://assets/environment/black_hall.tres")
const Rules = preload("res://scripts/models/combat_rules.gd")
const Encounter = preload("res://scripts/models/encounter.gd")
const Weapons = preload("res://scripts/weapons.gd")
const ArmoryRack = preload("res://scripts/armory_rack.gd")
const ManaArrow = preload("res://scripts/mana_arrow.gd")
const WarrenRecap = preload("res://scenes/warren_recap.tscn")
const ShadowExtraction = preload("res://scripts/shadow_extraction.gd")
const ShadowDrill = preload("res://scripts/shadow_drill.gd")
const HubCheckpoint = preload("res://scripts/hub_checkpoint.gd")
const ShadowCompanion = preload("res://scenes/shadow_companion.tscn")
const ShadowRules = preload("res://scripts/shadow_companion.gd")
const Campaign = preload("res://scripts/campaign.gd")
const WarrenGate = preload("res://scripts/warren_gate.gd")
## Added to an enemy's body radius when checking whether a mana arrow hit it.
const ARROW_RADIUS := 0.03
const XR_PANEL_SIZE := Vector2(1.0, 0.5625)
const XR_PANEL_DISTANCE := 0.75
## GDD 2.1: a VR blade hits each target at most once every 0.25 s.
const XR_HIT_COOLDOWN := 0.25
## Half the blade's thickness plus a little forgiveness, added to the body capsule.
const BLADE_MARGIN := 0.04
## Steps between last tick's blade and this tick's, so fast swings cannot pass through a body.
const XR_SWEEP_STEPS := 3
## How close the player's blade must come to an enemy's weapon to block or parry it.
const PARRY_CONTACT := 0.12
var room: String = "hub"
var player: CharacterBody3D
var world: Node3D
var ui: Control
var audio: Node
var workout := Workout.new()
var practice := Practice.new()
var penalty := Penalty.new()
var gestures := Gestures.new()
var enemies: Array[CharacterBody3D] = []
var now: float = 0.0
var next_attack_id: int = 0
var last_grade: String = "Watch the wind-up"
var menu_open: bool = false
var xr_enabled: bool = false
var simulated_xr: bool = false
var test_modified: bool = false
var awake_override: bool = false
var swing_hit: bool = false
var heart_at: float = 0.0
var beat_index: int = -1
var pending_return: bool = false
var xr_view: SubViewport
var xr_panel: MeshInstance3D
var xr_feedback: Label3D
var xr_pointer: MeshInstance3D
var xr_pressed: bool = false
var xr_previous_poke: bool = false
var lunge_samples: Array = []
## Instance id -> time the blade may hit that enemy again.
var next_hit_at: Dictionary = {}
var armory_rack: Node3D
## Mana arrows in flight, moved by update_arrows().
var arrows: Array = []
var bow_ready_at: float = 0.0
var xr_error: String = ""
var xr_scroll_at: float = 0.0
var xr_wall_time: float = 0.0
var xr_was_tracked: bool = false
var world_environment: WorldEnvironment
var hub_environment: Environment
var sun: DirectionalLight3D
var player_light: OmniLight3D
var encounter := Encounter.new()
var warren_recap: Label
var shadow_extraction: Node3D
var shadow_drill: Node
var companion: CharacterBody3D
var warren_gate: Node3D
var hub_gate_sign: Label3D
var shadow_order_taught := false
var selected_shadow := ""
var checkpoint := HubCheckpoint.new()
var checkpoint_writes_allowed := false
var rng := RandomNumberGenerator.new()
## Rank of the gate being played; sets kill XP (E x1, D x3).
var gate_rank: String = "E"

func _ready() -> void:
	preload("res://scripts/input_bindings.gd").install()
	var args := OS.get_cmdline_user_args()
	simulated_xr = "--simulate-xr" in args
	var openxr := XRServer.find_interface("OpenXR")
	# --xr from tools/run.ps1, the Quest itself, or any launch that already started OpenXR
	# (for example Godot's --xr-mode on).
	var xr_requested := "--xr" in args or OS.get_name() == "Android" or (openxr != null and openxr.is_initialized())
	if xr_requested:
		var interface := openxr
		xr_enabled = interface != null and (interface.is_initialized() or interface.initialize())
		if xr_enabled:
			get_viewport().use_xr = true
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
			Engine.physics_ticks_per_second = 72
		else:
			xr_error = "OpenXR unavailable. Start Quest Link or connect your headset. Desktop controls are active."
	setup_environment()
	player = Rig.new()
	player.xr = xr_enabled
	add_child(player)
	player.equip(PlayerStats.weapon())
	PlayerStats.weapon_changed.connect(func(_id: String): player.equip(PlayerStats.weapon()))
	player.intent.connect(handle_intent)
	player.arrow_released.connect(fire_arrow)
	player.recentered.connect(func():
		gestures.clear_history()
		lunge_samples.clear()
		if is_instance_valid(shadow_extraction): shadow_extraction.cancel_hold()
	)
	audio = Audio.new()
	add_child(audio)
	ui = UI.new()
	ui.game = self
	if xr_enabled:
		setup_xr_ui()
	else:
		var canvas := CanvasLayer.new()
		add_child(canvas)
		canvas.add_child(ui)
	ui.action.connect(handle_ui)
	warren_recap = WarrenRecap.instantiate()
	ui.add_child(warren_recap)
	if OS.has_feature("web"):
		var browser_input := preload("res://scripts/browser_input.gd").new()
		add_child(browser_input)
		browser_input.pause_requested.connect(func():
			if not menu_open: set_menu("pause")
		)
	if xr_enabled:
		var interface := XRServer.find_interface("OpenXR")
		if interface and interface.has_signal("session_visible"):
			interface.connect("session_visible", func(): set_menu("pause"))
	PlayerStats.died.connect(on_death)
	PlayerStats.notice.connect(ui.notify)
	PlayerStats.leveled_up.connect(func(level: int): ui.notify("LEVEL %d  /  +5 POINTS  /  HP RESTORED" % level); audio.play_cue("reward"))
	Progress.reward.connect(func(message: String): ui.notify(message); audio.play_cue("reward"))
	Progress.changed.connect(update_hub_gate)
	workout.finished.connect(finish_workout)
	workout.rep_completed.connect(func(_count: int): audio.play_cue("good"))
	gestures.gesture.connect(func(kind: String): workout.submit(kind, true))
	penalty.spawn_requested.connect(spawn_centipede)
	encounter.spawn_requested.connect(spawn_from_dark)
	encounter.wave_started.connect(func(_index: int, title: String): ui.notify("GOBLIN WARREN  /  %s" % title); audio.play_cue("warning"))
	encounter.wave_cleared.connect(func(index: int, title: String):
		if is_instance_valid(warren_gate): warren_gate.room_cleared(index)
		ui.notify("%s CLEARED" % title)
		audio.play_cue("good")
	)
	encounter.cleared.connect(finish_gate)
	penalty.finished.connect(func(): finish_penalty(true))
	practice.round_completed.connect(func(_perfect: int, _total: int, enemy_type: String):
		if not enemy_type.is_empty(): Progress.award_mastery(enemy_type)
		ui.notify(practice.last_report)
	)
	change_room("hub")
	set_menu("welcome" if checkpoint.read().is_empty() else "checkpoint_title")
	if not xr_error.is_empty():
		ui.notify(xr_error)
	if "--smoke" in args:
		set_menu("")
		print("SMOKE: main scene ready; mode=", "XR" if xr_enabled else "desktop")

func setup_environment() -> void:
	var environment := WorldEnvironment.new()
	var data := Environment.new()
	data.background_mode = Environment.BG_COLOR
	data.background_color = Color("101e30")
	data.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	data.ambient_light_color = Color("bcc9df")
	data.ambient_light_energy = 0.7
	data.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	environment.environment = data
	add_child(environment)
	world_environment = environment
	hub_environment = data
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -25, 0)
	sun.light_energy = 1.0
	add_child(sun)

## The hub keeps its bright System look; dungeon rooms use the dark Black Hall fog and a dim,
## cool light from above so the crystals do most of the lighting.
func apply_room_mood(kind: String) -> void:
	if not is_instance_valid(world_environment):
		return
	var dungeon := kind != "hub"
	world_environment.environment = DUNGEON_ENVIRONMENT if dungeon else hub_environment
	sun.rotation_degrees = Vector3(-78, -25, 0) if dungeon else Vector3(-50, -25, 0)
	sun.light_energy = 0.5 if dungeon else 1.0
	sun.light_color = Color(0.74, 0.78, 0.86) if dungeon else Color.WHITE
	sun.shadow_enabled = dungeon
	# A dim light carried with the player so enemies walking toward you are not black silhouettes.
	if not is_instance_valid(player_light) and is_instance_valid(player) and is_instance_valid(player.camera):
		player_light = OmniLight3D.new()
		player_light.position = Vector3(0, 0.35, 0.25)
		player_light.light_color = Color(0.75, 0.82, 1.0)
		player_light.light_energy = 0.7
		player_light.omni_range = 7.0
		player_light.omni_attenuation = 1.4
		player_light.light_specular = 0.8
		player.camera.add_child(player_light)
	if is_instance_valid(player_light):
		player_light.visible = dungeon

func change_room(kind: String) -> void:
	if is_instance_valid(shadow_drill):
		player.equip(PlayerStats.weapon())
		shadow_drill = null
	ui.shadow_notice_left = 0.0
	companion = null
	hub_gate_sign = null
	warren_gate = null
	selected_shadow = ""
	warren_recap.clear_run()
	shadow_extraction = null
	clear_enemies()
	arrows.clear()  # they belong to the room being replaced
	if is_instance_valid(world):
		remove_child(world)
		world.queue_free()
	room = kind
	world = World.new()
	world.name = "Content"
	add_child(world)
	if Campaign.GATES.has(kind):
		warren_gate = WarrenGate.new()
		world.add_child(warren_gate)
		warren_gate.build(kind)
		world.exit_portal = warren_gate.exit_portal
		warren_gate.shortcut_requested.connect(func(destination: Vector3):
			if not menu_open and not PlayerStats.dead:
				call_deferred("take_warren_shortcut", warren_gate, destination)
		)
	else:
		world.build("training" if kind == "shadow_drill" else kind)
	apply_room_mood(kind)
	world.set_portal_open(Progress.portals_open)
	player.in_hub = kind == "hub"
	player.place_at(WarrenGate.ENTRY if is_campaign_gate() else Vector3(0, 0.05, 1.9 if kind == "hub" else 2.5))
	if kind == "hub" and is_instance_valid(world.portal):
		var entrance: Area3D = world.portal.get_node("EnterArea")
		entrance.collision_mask = 4  # the player rig's layer
		entrance.body_entered.connect(_on_hub_portal_entered)
		hub_gate_sign = World.label(world, "", Vector3(0, 2.15, -2.28), 20, World.BLUE)
		hub_gate_sign.pixel_size = 0.003
		update_hub_gate()
	if Campaign.GATES.has(kind):
		gate_rank = Campaign.GATES[kind].rank
		encounter.start(Campaign.GATES[kind].rosters)
		warren_recap.start_run(Campaign.GATES[kind].objective)
		shadow_extraction = ShadowExtraction.new()
		shadow_extraction.xr_mode = xr_enabled
		world.add_child(shadow_extraction)
		shadow_extraction.feedback.connect(ui.notify)
		if xr_enabled:
			ui.notify(warren_recap.text)
	PlayerStats.set_sprinting(false)
	PlayerStats.set_awake_enemy_count(0)
	gestures.clear_history()
	lunge_samples.clear()
	if xr_enabled:
		xr_feedback = World.label(world, "", Vector3(0, 2.3, -1.5), 30, World.BLUE)
		xr_feedback.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	set_menu("")
	ui.refresh_stats()

func clear_enemies() -> void:
	for enemy in enemies:
		if is_instance_valid(enemy):
			enemy.get_parent().remove_child(enemy)
			enemy.queue_free()
	enemies.clear()
	next_hit_at.clear()
	encounter.stop()
	PlayerStats.set_awake_enemy_count(0)

func set_menu(id: String) -> void:
	menu_open = not id.is_empty()
	warren_recap.visible = is_campaign_gate() and not menu_open
	if menu_open and is_instance_valid(shadow_extraction):
		shadow_extraction.cancel_hold()
	player.controls_enabled = not menu_open
	PlayerStats.set_sprinting(false)
	ui.show_page(id)
	if xr_enabled:
		xr_panel.visible = menu_open
		if menu_open:
			xr_panel.global_transform = player.camera.global_transform
			xr_panel.global_position = player.camera.to_global(Vector3(0, 0, -XR_PANEL_DISTANCE))
		if is_instance_valid(armory_rack):
			if id == "armory":
				armory_rack.open(player.camera, player.xr_float("grip_value", false) > 0.6)
			else:
				armory_rack.close()
	else:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if menu_open else Input.MOUSE_MODE_CAPTURED
		if not menu_open:
			get_viewport().gui_release_focus()
	gestures.clear_history()
	lunge_samples.clear()
	player.reset_pose_history()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.echo:
		return
	for id in ["pause_game", "stats", "test_panel"]:
		if event.is_action_pressed(id):
			handle_intent(id)
			get_viewport().set_input_as_handled()
			return
	if menu_open or xr_enabled:
		return
	for id in ["shadow_select", "shadow_summon", "shadow_attack", "shadow_regroup", "shadow_hold"]:
		if shadow_commands_available() and event.is_action_pressed(id):
			handle_shadow_command(id)
			get_viewport().set_input_as_handled()
			return
	for id in ["interact", "health_potion", "mana_potion", "tonic_potion", "squat", "punch_left", "punch_right", "attack", "block"]:
		if event.is_action_pressed(id):
			handle_intent(id)
	if event.is_action_released("attack"):
		handle_intent("attack_release")

func handle_intent(id: String) -> void:
	if ui.page in ["new_game_confirm", "checkpoint_title"]:
		if id == "pause_game" and ui.page == "new_game_confirm":
			set_menu("checkpoint_title")
		return
	if is_instance_valid(shadow_drill):
		if id == "interact" and not menu_open and shadow_drill.step == ShadowDrill.Step.EXTRACT and not drill_corpse_available():
			retry_shadow_drill()
		if id not in ["pause_game", "attack", "attack_release"]:
			return
		if id != "pause_game" and shadow_drill.step != ShadowDrill.Step.DEFEAT:
			return
	match id:
		"pause_game":
			if ui.page == "welcome": begin_new_campaign()
			else: set_menu("pause" if OS.has_feature("web") else ("" if menu_open else "pause"))
		"stats": set_menu("" if ui.page == "stats" else "stats")
		"test_panel":
			if OS.is_debug_build(): set_menu("" if ui.page == "debug" else "debug")
		_:
			if menu_open: return
			match id:
				"interact":
					if room == "hub" and Progress.workout_state == "available":
						if player.global_position.distance_to(Vector3.ZERO) < 1.7 or xr_enabled:
							start_workout()
						else: ui.notify("Walk onto the blue workout pad, then press E.")
					elif room == "hub": ui.notify(hub_objective())
				"squat":
					if workout.active: workout.submit("squat")
					else: player.dash(PlayerStats)
				"punch_left", "punch_right": workout.submit("punch")
				"attack":
					# Light attack on a click, heavy when held 0.5 s and released (GDD 2.1).
					if not workout.active and player.swing_time < 0.0: player.charge = 0.0
				"attack_release":
					if player.charge >= 0.0 and player.weapon_is_bow:
						# Mana Bow: holding drew the string; let go to shoot at the crosshair.
						var fraction := minf(1.0, player.charge / Rules.BOW_DESKTOP_DRAW_TIME)
						player.charge = -1.0
						if fraction >= Rules.BOW_MIN_DRAW:
							var forward: Vector3 = -player.camera.global_basis.z
							fire_arrow(player.camera.global_position + forward * 0.6, forward, fraction)
					elif player.charge >= 0.0:
						var heavy: bool = player.charge >= Rules.HEAVY_HOLD
						if player.start_swing(heavy): swing_hit = false
				"block": record_defense_attempt()
				"health_potion", "drink_health": PlayerStats.use_potion("health")
				"mana_potion", "drink_mana": PlayerStats.use_potion("mana")
				"tonic_potion", "drink_tonic": PlayerStats.use_potion("tonic")

func handle_ui(id: String, payload: Variant) -> void:
	if is_instance_valid(shadow_drill) and id not in ["close", "hub"]:
		return
	match id:
		"continue_game": continue_campaign()
		"confirm_new_game": set_menu("new_game_confirm")
		"cancel_new_game": set_menu("checkpoint_title")
		"new_game": begin_new_campaign()
		"shadow_drill": start_shadow_drill()
		"close":
			if ui.page == "welcome": begin_new_campaign()
			elif ui.page not in ["checkpoint_title", "new_game_confirm"]: set_menu("")
		"stats": set_menu("stats")
		"armory": set_menu("armory")
		"equip": equip_weapon(payload)
		"debug_page": set_menu("debug")
		"workout": start_workout()
		"abandon":
			if Progress.abandon_workout():
				workout.active = false
				start_penalty()
		"training":
			change_room("training")
			set_menu("training")
		"configure":
			clear_enemies()
			set_menu("training")
		"start_training": start_training(payload.types, payload.speed)
		"hub":
			if is_campaign_gate() and world.exit_portal.active:
				leave_cleared_gate(room)
			else:
				change_room("hub")
		"enter_gate": enter_gate(str(payload))
		"warren": enter_gate("warren")
		"potion":
			if xr_enabled:
				player.bottle_kind = payload
				set_menu("")
				ui.notify("Hold left grip and bring the bottle to your mouth.")
			else:
				PlayerStats.use_potion(payload)
		"debug":
			if OS.is_debug_build(): debug_command(payload)

func start_workout() -> void:
	if ui.page == "welcome" and checkpoint.read().is_empty():
		checkpoint_writes_allowed = true
	if xr_enabled and not player.valid_tracking:
		ui.notify("Restore headset and controller tracking before starting the workout.")
		return
	if not Progress.start_workout():
		return
	player.place_at(Vector3(0, 0.05, 0.6))
	workout.start()
	beat_index = -1
	set_menu("")
	if xr_enabled:
		gestures.calibrate(player.camera.position.y)
		for i in range(world.punch_targets.size()):
			var target: Node3D = world.punch_targets[i]
			target.global_position = player.camera.to_global(Vector3(-0.3 if i == 0 else 0.3, -0.3, -0.55))
	ui.notify("Daily quest: 5 squats / 10 punches / 5 squats / 10 punches")

func finish_workout() -> void:
	Progress.complete_workout()
	for target in world.punch_targets:
		target.visible = false

func start_penalty() -> void:
	change_room("penalty")
	penalty.start()
	ui.notify("Survive 3 minutes. First Centipede in 15 seconds.")

func finish_penalty(survived: bool) -> void:
	if pending_return:
		return
	pending_return = true
	penalty.active = false
	Progress.resolve_penalty(survived)
	call_deferred("return_from_penalty")

func return_from_penalty() -> void:
	if PlayerStats.dead:
		PlayerStats.restore_after_death()
	change_room("hub")
	pending_return = false

func on_death() -> void:
	if room == "penalty":
		finish_penalty(false)
	else:
		call_deferred("respawn")

func respawn() -> void:
	var defeated_in := room
	PlayerStats.restore_after_death()
	change_room("hub")
	if Campaign.GATES.has(defeated_in):
		ui.notify("Gate reset. XP, equipment, rank, and stored shadows kept. Retry from the hub menu.")

func start_training(types: Array, speed: float) -> void:
	if types.is_empty() or types.size() > 2 or speed not in [1.0, 0.75, 0.5]:
		return
	var selected: Array[String] = []
	for enemy_type: String in types:
		if enemy_type not in Progress.unlocked_types: return
		selected.append(enemy_type)
	change_room("training")
	practice.configure(selected, speed)
	last_grade = "Watch the wind-up"
	for i in range(types.size()):
		spawn_enemy(types[i], Vector3(-0.9 if i == 0 and types.size() == 2 else (0.9 if i == 1 else 0.0), 0.0, -1.0), true)
	ui.notify("Right click just before impact. Hold to block. Esc to configure or leave.")

func spawn_enemy(enemy_type: String, position: Vector3, training: bool) -> CharacterBody3D:
	var enemy := Enemy.new()
	world.add_child(enemy)
	enemy.setup(load("res://resources/enemies/%s.tres" % enemy_type), training)
	enemy.position = position
	enemy.ready_at = now + 2.0 + enemies.size() * 0.6
	enemies.append(enemy)
	return enemy

func spawn_centipede() -> void:
	var index := int(penalty.next_spawn / 15.0) % 4
	var locations := [Vector3(-8, 0, -8), Vector3(8, 0, -8), Vector3(8, 0, 8), Vector3(-8, 0, 8)]
	spawn_enemy("centipede", locations[index], false)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(ui): return
	xr_wall_time += delta
	if xr_enabled:
		if menu_open: player.update_xr(delta, PlayerStats)
		if player.valid_tracking and not xr_was_tracked and menu_open:
			xr_panel.global_transform = player.camera.global_transform
			xr_panel.global_position = player.camera.to_global(Vector3(0, 0, -XR_PANEL_DISTANCE))
		elif not player.valid_tracking and xr_was_tracked:
			set_menu("pause")
		xr_was_tracked = player.valid_tracking
		update_xr_ui()
		update_armory_rack()
	if not menu_open and not pending_return:
		simulate(delta)
	if is_instance_valid(shadow_extraction):
		var enabled: bool = not menu_open and not PlayerStats.dead
		if xr_enabled:
			var squeeze: bool = player.xr_float("grip_value", true) > 0.6 and player.xr_float("trigger_value", true) > 0.6
			shadow_extraction.advance_xr(delta, player.left, squeeze, enabled and player.valid_tracking and not player.weapon_is_bow and player.bottle_kind.is_empty())
		else:
			shadow_extraction.advance(delta, player.camera, Input.is_action_pressed("extract_shadow"), enabled)
	ui.update_view(delta)
	if xr_enabled and is_instance_valid(xr_feedback):
		xr_feedback.text = ui.prompt.text + ("\n" + ui.toast_label.text if ui.toast_left > 0.0 else "")

func simulate(delta: float) -> void:
	now += delta
	if is_instance_valid(shadow_drill):
		player.advance(delta, shadow_drill.stats)
		if shadow_drill.step == ShadowDrill.Step.DEFEAT and Rules.attack_active(player.swing_heavy, player.swing_time) and not swing_hit:
			swing_hit = true
			desktop_hit()
		if is_instance_valid(companion):
			companion.advance(delta, player)
		if shadow_drill.step == ShadowDrill.Step.EXTRACT and not shadow_extraction.practice_shadows.is_empty():
			shadow_drill.step = ShadowDrill.Step.SELECT
		return
	player.advance(delta, PlayerStats)
	PlayerStats.set_awake_enemy_count(enemies.size() + (1 if awake_override else 0))
	PlayerStats.advance(delta)
	workout.advance(delta)
	if workout.active:
		var index := floori((workout.elapsed - 1.6) / 0.8)
		if index >= 0 and index != beat_index:
			beat_index = index
			audio.play_cue("beat")
		if xr_enabled: sample_xr_workout()
	penalty.advance(delta)
	if is_campaign_gate():
		var player_z: float = player.camera.global_position.z
		if warren_gate.visit(player_z):
			ui.notify("Antechamber shortcut unlocked. The boss room is open.")
		if warren_gate.can_advance(encounter.wave, player_z):
			encounter.advance(delta)
	if pending_return: return
	update_enemies(delta)
	update_arrows(delta)
	if xr_enabled:
		update_xr_combat()
	elif Rules.attack_active(player.swing_heavy, player.swing_time) and not swing_hit:
		swing_hit = true
		desktop_hit()
	if is_instance_valid(companion) and not PlayerStats.dead:
		var destination: Vector3 = companion.target.global_position if is_instance_valid(companion.target) else player.global_position
		companion.advance(delta, player, warren_gate.waypoint(companion.global_position, destination))
	if PlayerStats.hp < PlayerStats.max_hp() * 0.3 and now >= heart_at:
		heart_at = now + 0.85
		audio.play_cue("heart")

func update_enemies(delta: float) -> void:
	var tokens := 0
	for enemy in enemies:
		if enemy.state == "windup": tokens += 1
	for enemy in enemies.duplicate():
		if not is_instance_valid(enemy) or PlayerStats.dead: continue
		match enemy.state:
			"approach":
				var target: Vector3 = player.camera.global_position
				target.y = 0.0
				# Without a free attack token an enemy circles at 3 m and asks again every 2 s (GDD 2.2).
				var wants_attack: bool = room == "training" or (now >= enemy.ready_at and tokens < Rules.ATTACK_TOKENS)
				enemy.approach(player.camera.global_position, delta, wants_attack)
				if now >= enemy.ready_at and enemy.global_position.distance_to(target) <= enemy.definition.reach and gate_attack_visible(enemy):
					if tokens < Rules.ATTACK_TOKENS:
						next_attack_id += 1
						enemy.begin_attack(now, practice.speed if room == "training" else 1.0, next_attack_id, target)
						audio.play_cue("warning", enemy.global_position)
						tokens += 1
					else:
						enemy.ready_at = now + Rules.TOKEN_RETRY
			"windup":
				enemy.animate_windup(now)
				if now >= enemy.impact_at:
					resolve_attack(enemy)
			"recover":
				if now >= enemy.ready_at:
					enemy.state = "approach"
					enemy.ready_at = now + 1.0

func record_defense_attempt() -> void:
	for enemy in enemies:
		if enemy.state == "windup":
			enemy.attempts.append(now)

func faces_enemy(enemy: Node3D) -> bool:
	var direction: Vector3 = enemy.global_position - player.camera.global_position
	direction.y = 0
	var forward: Vector3 = -player.camera.global_basis.z
	forward.y = 0
	return forward.normalized().dot(direction.normalized()) >= 0.5

func resolve_attack(enemy: CharacterBody3D) -> void:
	var window: float = PlayerStats.parry_window(Progress.is_mastered(enemy.definition.id))
	var perfect: bool = enemy.parried
	if not xr_enabled and faces_enemy(enemy):
		for time: float in enemy.attempts:
			if time >= enemy.impact_at - window - 0.000001 and time <= enemy.impact_at + 0.000001:
				perfect = true
	var player_flat: Vector3 = player.camera.global_position
	player_flat.y = 0.0
	var delta_position: Vector3 = player_flat - enemy.attack_origin
	var in_range: bool = delta_position.length() <= enemy.definition.reach and delta_position.normalized().dot(enemy.attack_direction) >= 0.5
	var dodged: bool = player.invulnerable > 0.0 or not in_range or not gate_attack_visible(enemy)
	perfect = perfect and not dodged
	var blocked: bool = player.is_blocking and (xr_blade_contact(enemy) if xr_enabled else faces_enemy(enemy))
	var grade: String = Practice.grade_attempt(enemy.impact_at, window, enemy.attempts, perfect)
	if room == "training":
		practice.record(enemy.attack_id, grade)
		last_grade = grade
	if perfect:
		audio.play_cue("parry")
		if xr_enabled: player.buzz(player.right, 0.6, 0.08)
	elif not dodged:
		if blocked:
			PlayerStats.try_add_fatigue(10.0)
			if xr_enabled: player.buzz(player.right, 0.7, 0.1)
		if room != "training":
			PlayerStats.apply_incoming_damage(enemy.definition.damage * (0.2 if blocked else 1.0))
			audio.play_cue("hit")
	enemy.recover(now, perfect)

func gate_attack_visible(enemy: Node3D) -> bool:
	if not is_campaign_gate():
		return true
	var from := enemy.global_position + Vector3.UP * 0.7
	var to := Vector3(player.camera.global_position.x, from.y, player.camera.global_position.z)
	var ray := PhysicsRayQueryParameters3D.create(from, to, 1)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func desktop_hit() -> void:
	var from: Vector3 = player.camera.global_position
	var forward: Vector3 = -player.camera.global_basis.z
	var swing := float(Rules.attack_profile(player.swing_heavy).swing)
	var reach: float = combat_stats().weapon().desktop_reach  # 2.2 m for the daggers (GDD 2.1)
	var query := PhysicsRayQueryParameters3D.create(from, from + forward * reach, 3)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty() and hit.collider in enemies:
		hit_enemy(hit.collider, swing, hit.position)
		return
	# Forgiving aim: if the ray misses, take the nearest enemy whose body stands within
	# 0.45 m of the aim line (seen from above), so a short Kobold right in front still gets hit
	# without aiming at its feet. Aiming over its head counts as a torso hit, not a head hit.
	var flat := Vector2(forward.x, forward.z)
	if flat.length() < 0.2:
		return
	var direction := flat.normalized()
	var best: CharacterBody3D = null
	var best_along := INF
	for enemy in enemies:
		if not gate_attack_visible(enemy):
			continue
		var offset := Vector2(enemy.global_position.x - from.x, enemy.global_position.z - from.z)
		var along := offset.dot(direction)
		if along < 0.0 or along > reach + 0.3 or along >= best_along:
			continue
		if (offset - direction * along).length() <= 0.45:
			best = enemy
			best_along = along
	if best == null:
		return
	var aim_height: float = from.y + forward.y * best_along / flat.length() - best.global_position.y
	if aim_height > best.body_height or aim_height < 0.0:
		aim_height = best.body_height * 0.6
	hit_enemy(best, swing, best.global_position + Vector3(0, aim_height, 0))

## Rickey's damage (GDD 2.1): base x swing x Strength x zone x crit - armor. `point` is where
## the blow landed; its height on the body picks head, torso or limb.
## `base` is the weapon's base damage; a mana arrow passes the bow's, otherwise the equipped
## weapon's is used.
func hit_enemy(enemy: CharacterBody3D, multiplier: float, point: Vector3 = Vector3.INF, base: float = -1.0, attacker: String = "") -> void:
	if not is_instance_valid(enemy) or enemy.state == "dying":
		return
	if not point.is_finite():
		point = enemy.global_position + Vector3(0, enemy.body_height * 0.6, 0)
	var zone := Rules.zone_for_height(point.y - enemy.global_position.y, enemy.body_height)
	var stats := combat_stats()
	var crit: bool = rng.randf() < stats.crit_chance()
	var raw := float(Rules.damage(base if base >= 0.0 else stats.weapon().base_damage, multiplier, stats.damage_multiplier(), zone, crit, 0.0))
	var result: Dictionary = enemy.receive_hit(raw, now)
	audio.play_cue("hit", point)
	spark(point, crit)
	if room == "training":
		ui.notify("%d damage / invulnerable training target" % maxi(0, int(raw - enemy.definition.armor)))
		return
	damage_number(point, int(result.dealt), crit, zone, attacker)
	if is_instance_valid(shadow_drill) and shadow_drill.step == ShadowDrill.Step.WAIT_FOR_HIT and not attacker.is_empty() and result.dealt > 0:
		shadow_drill.step = ShadowDrill.Step.REGROUP
	if result.killed:
		kill_enemy(enemy)
		if not attacker.is_empty():
			ui.notify_shadow("%s defeated %s." % [attacker, enemy.definition.display_name])
	elif enemy.definition.id == "chieftain" and not enemy.summoned and enemy.hp <= enemy.definition.health * 0.5 and is_campaign_gate():
		enemy.summoned = true
		encounter.add_reinforcements(["kobold", "kobold"])
		ui.notify("THE CHIEFTAIN CALLS FOR HELP")

func kill_enemy(enemy: CharacterBody3D) -> void:
	if not enemies.has(enemy):
		return
	if is_instance_valid(companion) and companion.target == enemy:
		companion.set_order("Follow")
	enemies.erase(enemy)
	enemy.die()
	if is_instance_valid(shadow_drill):
		if shadow_drill.step == ShadowDrill.Step.DEFEAT:
			shadow_extraction.offer(enemy, enemy.definition.id)
			shadow_drill.step = ShadowDrill.Step.EXTRACT
		return
	penalty.enemy_removed()
	if not is_campaign_gate():
		return
	if is_instance_valid(shadow_extraction):
		shadow_extraction.offer(enemy, enemy.definition.id)
	encounter.enemy_removed()
	if enemy.definition.id == "chieftain" and (encounter.active > 0 or not encounter.queue.is_empty()):
		warren_recap.show_boss_defeated()
	var xp := Rules.kill_xp(enemy.definition.base_xp, gate_rank)
	if xp > 0:
		PlayerStats.add_xp(xp)
		ui.notify("+%d XP" % xp)
	for kind in Rules.roll_drops(rng, enemy.definition.boss):
		if PlayerStats.add_potion(kind) > 0:
			ui.notify("%s potion found" % kind.capitalize())

func selected_shadow_type() -> String:
	var stored := available_shadows()
	if selected_shadow in stored:
		return selected_shadow
	for type: String in ShadowRules.TYPES:
		if type in stored:
			return type
	return ""

func shadow_controls() -> String:
	var choice := selected_shadow_type().capitalize()
	var active := "%s / %s" % [companion.enemy_type.capitalize(), companion.order] if is_instance_valid(companion) else "None"
	return "Shadow: %s  |  Active: %s  |  Q Select   G Summon (10 MP)   Z Attack   X Regroup   C Hold" % [choice if not choice.is_empty() else "None stored", active]

func handle_shadow_command(action: String) -> void:
	if not shadow_commands_available() or menu_open or PlayerStats.dead:
		return
	if is_instance_valid(shadow_drill) and not drill_accepts(action):
		ui.notify(shadow_drill.instruction(drill_corpse_available()))
		return
	match action:
		"shadow_select":
			var stored := available_shadows()
			var types := ShadowRules.TYPES.filter(func(type: String) -> bool: return type in stored)
			if types.is_empty():
				ui.notify("Extract an eligible monster first.")
			else:
				selected_shadow = types[(types.find(selected_shadow_type()) + 1) % types.size()]
				if is_instance_valid(shadow_drill): shadow_drill.step = ShadowDrill.Step.SUMMON
		"shadow_summon":
			summon_shadow()
		_:
			if not is_instance_valid(companion):
				ui.notify("Summon a shadow first.")
				return
			match action:
				"shadow_attack":
					var origin: Vector3 = player.camera.global_position
					var ray := PhysicsRayQueryParameters3D.create(origin, player.camera.to_global(Vector3(0, 0, -15)), 3)
					var hit := get_world_3d().direct_space_state.intersect_ray(ray)
					var target: CharacterBody3D = hit.get("collider") as CharacterBody3D
					if target == null or not enemies.has(target):
						ui.notify("Aim at a living enemy to order an attack.")
					else:
						companion.set_order("Attack", target)
						ui.notify("%s is attacking %s." % [companion.display_name(), target.definition.display_name])
						if is_instance_valid(shadow_drill): shadow_drill.step = ShadowDrill.Step.WAIT_FOR_HIT
				"shadow_regroup":
					companion.set_order("Follow")
					if is_instance_valid(shadow_drill): shadow_drill.step = ShadowDrill.Step.COMPLETE
				"shadow_hold": companion.set_order("Hold")

func summon_shadow() -> bool:
	if not shadow_commands_available() or menu_open or PlayerStats.dead:
		return false
	if is_instance_valid(shadow_drill) and shadow_drill.step != ShadowDrill.Step.SUMMON:
		return false
	var type := selected_shadow_type()
	if is_instance_valid(companion):
		ui.notify("A shadow is already active.")
	elif type.is_empty():
		ui.notify("Extract an eligible monster first.")
	elif not combat_stats().try_spend_mp(ShadowRules.COST):
		ui.notify("Summoning requires 10 MP.")
	else:
		companion = ShadowCompanion.instantiate()
		world.add_child(companion)
		companion.global_position = player.global_position
		companion.configure(type)
		companion.struck.connect(func(enemy: CharacterBody3D, damage: float):
			if enemies.has(enemy): hit_enemy(enemy, 1.0, Vector3.INF, damage, companion.display_name())
		)
		if is_instance_valid(shadow_drill):
			shadow_drill.step = ShadowDrill.Step.ATTACK
			spawn_enemy("kobold", Vector3(0, 0, -0.9), false)
			ui.notify("Practice Goblin summoned for 10 MP.")
		elif shadow_order_taught:
			ui.notify("%s Shadow summoned  /  10 MP" % type.capitalize())
		else:
			shadow_order_taught = true
			ui.notify("%s summoned. Aim at a foe: Z attack, X regroup, C hold." % type.capitalize())
		return true
	return false

func combat_stats() -> Node:
	return shadow_drill.stats if is_instance_valid(shadow_drill) else PlayerStats

func available_shadows() -> Array[String]:
	return shadow_extraction.practice_shadows if is_instance_valid(shadow_drill) else Progress.stored_shadow_types

func shadow_commands_available() -> bool:
	return is_campaign_gate() or is_instance_valid(shadow_drill)

func start_shadow_drill() -> void:
	if room != "hub" or workout.active or xr_enabled:
		return
	change_room("shadow_drill")
	shadow_drill = ShadowDrill.new()
	world.add_child(shadow_drill)
	shadow_drill.stats.changed.connect(ui.refresh_stats)
	player.equip(shadow_drill.stats.weapon())
	shadow_extraction = ShadowExtraction.new()
	shadow_extraction.practice_only = true
	world.add_child(shadow_extraction)
	shadow_extraction.feedback.connect(ui.notify)
	retry_shadow_drill()
	ui.refresh_stats()

func retry_shadow_drill() -> void:
	shadow_drill.step = ShadowDrill.Step.DEFEAT
	player.place_at(Vector3(0, 0.05, 1.5))
	spawn_enemy("goblin", Vector3(0, 0, -0.35), false)

func drill_corpse_available() -> bool:
	for candidate in shadow_extraction.candidates:
		if is_instance_valid(candidate.marker) and candidate.timer.time_left > 0.0:
			return true
	return false

func drill_accepts(action: String) -> bool:
	match shadow_drill.step:
		ShadowDrill.Step.SELECT: return action == "shadow_select"
		ShadowDrill.Step.SUMMON: return action == "shadow_summon"
		ShadowDrill.Step.ATTACK: return action == "shadow_attack"
		ShadowDrill.Step.REGROUP: return action == "shadow_regroup"
	return false

## Floating damage number: white, gold for a crit, with the zone for head hits.
func damage_number(point: Vector3, amount: int, crit: bool, zone: String, attacker: String = "") -> void:
	var value := ("%d!" if crit else "%d") % amount + ("  HEAD" if zone == "head" else "")
	var shadow := not attacker.is_empty()
	var label := World.label(world, "SHADOW  " + value if shadow else value, point + Vector3(0, 0.15, 0), 33 if shadow else (64 if crit else 48), Color("e3caff") if shadow else (World.GOLD if crit else Color("dadada")))
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	var tween := label.create_tween().set_parallel()
	tween.tween_property(label, "position:y", label.position.y + 0.6, 0.8)
	tween.tween_property(label, "modulate:a", 0.0, 0.8).set_delay(0.25)
	tween.chain().tween_callback(label.queue_free)

## A short burst of System Blue sparks (gold on a crit) where a blow lands.
func spark(point: Vector3, crit: bool) -> void:
	var burst := CPUParticles3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.025, 0.025)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.albedo_color = (World.GOLD if crit else World.BLUE) * 1.8
	mesh.material = material
	burst.mesh = mesh
	burst.amount = 18
	burst.lifetime = 0.35
	burst.one_shot = true
	burst.explosiveness = 1.0
	burst.spread = 180.0
	burst.initial_velocity_min = 1.5
	burst.initial_velocity_max = 3.5
	burst.gravity = Vector3(0, -4, 0)
	world.add_child(burst)
	burst.global_position = point
	burst.emitting = true
	get_tree().create_timer(1.0).timeout.connect(burst.queue_free)

## The encounter asks for the next enemy: it appears at the dark far end of the room and walks in.
func spawn_from_dark(enemy_type: String, slot: int) -> void:
	var point: Vector3 = warren_gate.spawn_point(encounter.wave, slot, enemy_type)
	point.x += rng.randf_range(-0.5, 0.5)
	var enemy := spawn_enemy(enemy_type, point, false)
	enemy.ready_at = now + 1.5

func take_warren_shortcut(gate: Node3D, destination: Vector3) -> void:
	if gate != warren_gate or not is_instance_valid(gate) or menu_open or PlayerStats.dead:
		return
	player.place_at(destination)
	if is_instance_valid(companion):
		companion.global_position = destination + Vector3.LEFT * 0.65
		companion.velocity = Vector3.ZERO
		companion.set_order("Follow")

func warren_prompt() -> String:
	if not encounter.running:
		return "Walk through the portal to finish the campaign" if room == "trial" else "Walk through the marked portal to return to the hub"
	if warren_gate.entered_wave < encounter.wave:
		if room == "trial":
			return "Enter the trial arena and defeat the final roster"
		if room == "nest":
			match encounter.wave:
				0: return "Safe entrance\nEnter the Nest Guard room"
				1: return "Nest Guard defeated\nContinue to the Spitter Den"
				2: return "Enter Kasaka's lair" if warren_gate.shortcut_open else "Enter the antechamber to unlock Kasaka's lair"
		match encounter.wave:
			0: return "Safe entrance\nWalk through the doorway to the First Burrow"
			1: return "First Burrow cleared\nContinue to the Second Burrow"
			2:
				return "Enter the Chieftain's Hall" if warren_gate.shortcut_open else "Enter the antechamber to unlock the shortcut"
	var left := encounter.queue.size() + encounter.active
	return "%s\n%d ENEMIES LEFT" % [encounter.title(), left]

## Looses a mana arrow from the Mana Bow if there is enough MP. Its tip starts at `origin`;
## `fraction` is how far the string was drawn (0 to 1), which sets speed and damage.
func fire_arrow(origin: Vector3, direction: Vector3, fraction: float) -> bool:
	var bow: Resource = PlayerStats.weapon()
	if not Weapons.is_bow(bow) or menu_open or PlayerStats.dead or now < bow_ready_at or not is_instance_valid(world):
		return false
	if not PlayerStats.try_spend_mp(bow.mana_cost):
		ui.notify("Not enough MP for a mana arrow (%d MP)." % int(bow.mana_cost))
		if xr_enabled: player.buzz(player.left, 0.15, 0.05)
		return false
	bow_ready_at = now + Rules.BOW_COOLDOWN
	var arrow := ManaArrow.new()
	world.add_child(arrow)
	arrow.launch(origin, direction, Rules.arrow_speed(bow.arrow_speed, fraction), Rules.bow_draw(fraction), bow.base_damage)
	arrows.append(arrow)
	audio.play_cue("shoot", origin)
	return true

## Moves every mana arrow, then checks this tick's path against enemy bodies and the room
## (walls and floor); the nearest thing along the path takes the hit.
func update_arrows(delta: float) -> void:
	var space := get_world_3d().direct_space_state
	for arrow in arrows.duplicate():
		if not is_instance_valid(arrow):
			arrows.erase(arrow)
			continue
		var from: Vector3 = arrow.global_position
		var to: Vector3 = from + arrow.velocity * delta
		var path := maxf(from.distance_to(to), 0.00001)
		var best_enemy: CharacterBody3D = null
		var best_point := Vector3.INF
		var best_t := INF
		for enemy in enemies:
			if not is_instance_valid(enemy) or enemy.state == "dying":
				continue
			var capsule: Array = enemy.hit_capsule()
			var pair := Geometry3D.get_closest_points_between_segments(from, to, capsule[0], capsule[1])
			if pair[0].distance_to(pair[1]) <= float(capsule[2]) + ARROW_RADIUS:
				var t := from.distance_to(pair[0]) / path
				if t < best_t:
					best_t = t
					best_enemy = enemy
					best_point = pair[0]
		var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))
		var wall_t := from.distance_to(wall.position) / path if not wall.is_empty() else INF
		if best_enemy != null and best_t <= wall_t:
			hit_enemy(best_enemy, arrow.multiplier, best_point, arrow.base_damage)
			if xr_enabled: player.buzz(player.right, 0.2, 0.03)
			remove_arrow(arrow)
		elif not wall.is_empty():
			spark(wall.position, false)
			remove_arrow(arrow)
		else:
			arrow.advance_to(to, delta)
			if arrow.age >= Rules.ARROW_LIFETIME:
				remove_arrow(arrow)

func remove_arrow(arrow: Node3D) -> void:
	arrows.erase(arrow)
	arrow.queue_free()

## Equips a weapon from the Armory page (mouse, ray or poke).
func equip_weapon(id: String) -> bool:
	if not PlayerStats.equip_weapon(id):
		if xr_enabled: player.buzz(player.right, 0.2, 0.04)
		return false
	audio.play_cue("good")
	if xr_enabled: player.buzz(player.right, 0.45, 0.06)
	return true

## While the Armory is open in VR, squeezing the right grip on a hilt takes that weapon.
func update_armory_rack() -> void:
	if not is_instance_valid(armory_rack) or not armory_rack.visible or not menu_open or ui.page != "armory" or not player.valid_tracking:
		return
	var picked: String = armory_rack.update_hand(player.right.global_position, player.xr_float("grip_value", false) > 0.6)
	if picked.is_empty():
		return
	if equip_weapon(picked):
		if player.weapon_is_bow:
			ui.notify("Mana Bow in your left hand. Right trigger on the string, pull back and let go.")
		else:
			ui.notify("%s in hand. Hold right grip and swing." % PlayerStats.weapon().display_name)
		set_menu("")

func finish_warren() -> void:
	finish_gate()

func finish_gate() -> void:
	if not is_campaign_gate() or world.exit_portal.active:
		return
	var weapons_before: Array[String] = PlayerStats.owned_weapons.duplicate()
	Progress.register_gate_clear(room)
	var rewards := PackedStringArray()
	for weapon_id: String in Weapons.WARREN_REWARDS:
		if PlayerStats.owns_weapon(weapon_id) and weapon_id not in weapons_before:
			rewards.append(Weapons.find(weapon_id).display_name)
	var next: String = "" if "trial" in Progress.cleared_gates else Campaign.GATES[Campaign.next_gate(Progress)].name
	warren_recap.show_clear(PlayerStats.rank, rewards, next)
	ui.toast_left = 0.0
	audio.play_cue("reward")
	var exit_area: Area3D = world.open_exit()
	var sign := World.label(exit_area, "FINISH TRIAL" if room == "trial" else "EXIT TO HUB", Vector3(0, 2.5, 0.5), 32, Color("b0deff"))
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.pixel_size = 0.008
	exit_area.collision_mask = 4
	exit_area.body_entered.connect(func(body: Node3D): if body == player: call_deferred("leave_cleared_gate", room))

func is_campaign_gate() -> bool:
	return Campaign.GATES.has(room)

func gate_status(id: String) -> String:
	return Campaign.lock_hint(id) if not Campaign.unlocked(id, Progress) else ""

func enter_gate(id: String) -> void:
	if room != "hub" or not Campaign.GATES.has(id):
		return
	if not Campaign.unlocked(id, Progress):
		ui.notify(Campaign.lock_hint(id))
		return
	change_room(id)

func hub_objective() -> String:
	if "trial" in Progress.cleared_gates:
		return "Campaign complete. Use the hub menu to revisit gates."
	var next := Campaign.next_gate(Progress)
	if Campaign.unlocked(next, Progress):
		return "Enter the portal to " + Campaign.GATES[next].name
	return "Walk to the blue pad and press E to begin the daily workout."

func update_hub_gate() -> void:
	if room != "hub" or not is_instance_valid(world):
		return
	var next := Campaign.next_gate(Progress)
	world.set_portal_open(Campaign.unlocked(next, Progress))
	if is_instance_valid(hub_gate_sign):
		hub_gate_sign.text = Campaign.GATES[next].name if Campaign.unlocked(next, Progress) else "LOCKED / DAILY WORKOUT"

func leave_cleared_gate(id: String) -> void:
	if id != room or id not in Progress.cleared_gates:
		return
	change_room("hub")
	var save_failed := checkpoint_writes_allowed and not test_modified and not checkpoint.write(PlayerStats, Progress)
	if id == "trial":
		set_menu("victory")
	else:
		ui.notify(hub_objective())
	if save_failed:
		ui.notify_shadow("Checkpoint could not be saved. Any previous checkpoint is still available.")

func continue_campaign() -> bool:
	if ui.page not in ["welcome", "checkpoint_title"]:
		return false
	if not checkpoint.restore(PlayerStats, Progress):
		set_menu("welcome")
		ui.notify("No valid checkpoint can be loaded.")
		return false
	checkpoint_writes_allowed = true
	change_room("hub")
	ui.notify("Checkpoint loaded. " + hub_objective())
	return true

func begin_new_campaign() -> void:
	if ui.page not in ["welcome", "new_game_confirm"]:
		return
	if ui.page != "new_game_confirm" and not checkpoint.read().is_empty():
		set_menu("new_game_confirm")
		return
	checkpoint_writes_allowed = true
	test_modified = false
	change_room("hub")
	PlayerStats.reset()
	Progress.reset()
	shadow_order_taught = false

func _on_hub_portal_entered(body: Node3D) -> void:
	if body == player and room == "hub" and Progress.portals_open and not menu_open:
		call_deferred("enter_gate", Campaign.next_gate(Progress))

## True when the player's weapon (guard to tip) touches the enemy's weapon (butt to tip).
func xr_blade_contact(enemy: CharacterBody3D) -> bool:
	var pair := Geometry3D.get_closest_points_between_segments(player.weapon.global_position, player.blade_position, enemy.blade_base(), enemy.blade_tip())
	return pair[0].distance_to(pair[1]) < PARRY_CONTACT

## Where the blade touched the enemy's body this tick, or Vector3.INF. The blade is swept from
## last tick's position to this tick's and tested against the body capsule.
func blade_body_contact(enemy: CharacterBody3D) -> Vector3:
	var capsule: Array = enemy.hit_capsule()
	var reach: float = float(capsule[2]) + BLADE_MARGIN
	for i in range(XR_SWEEP_STEPS + 1):
		var t := float(i) / XR_SWEEP_STEPS
		var base: Vector3 = player.previous_blade_base.lerp(player.blade_base, t)
		var tip: Vector3 = player.previous_blade_tip.lerp(player.blade_position, t)
		var pair := Geometry3D.get_closest_points_between_segments(base, tip, capsule[0], capsule[1])
		if pair[0].distance_to(pair[1]) <= reach:
			return pair[0]
	return Vector3.INF

## VR sword combat (GDD 2.1): hold right grip and swing. A touch counts once the blade moved
## 0.3 m in 0.25 s, at most once per target every 0.25 s; faster blades hit harder. Touching an
## enemy's weapon during its wind-up records a defence, and a 2 m/s touch in the window parries.
func update_xr_combat() -> void:
	if not player.valid_tracking:
		lunge_samples.clear()
		return
	var armed: bool = player.xr_grip and player.blade_world_valid and player.swing_armed()
	for enemy in enemies.duplicate():
		if player.weapon_is_bow:
			break  # the bow cannot hit, block or parry up close; its arrows do the work
		if not is_instance_valid(enemy) or enemy.state == "dying":
			continue
		if enemy.state == "windup" and xr_blade_contact(enemy):
			enemy.attempts.append(now)
			if player.xr_grip and player.right_speed >= 2.0 and now >= enemy.impact_at - PlayerStats.parry_window(Progress.is_mastered(enemy.definition.id)) and now <= enemy.impact_at:
				enemy.parried = true
		var key: int = enemy.get_instance_id()
		if armed and now >= float(next_hit_at.get(key, -1.0)):
			var contact := blade_body_contact(enemy)
			if contact.is_finite():
				next_hit_at[key] = now + XR_HIT_COOLDOWN
				var swing := Rules.vr_swing(player.right_speed)
				hit_enemy(enemy, swing, contact)
				player.buzz(player.right, clampf(0.3 + 0.45 * swing, 0.3, 0.85), 0.06)
	lunge_samples.append({"time": now, "position": player.camera.position})
	while not lunge_samples.is_empty() and now - float(lunge_samples[0].time) > 0.2:
		lunge_samples.pop_front()
	if not workout.active and not lunge_samples.is_empty() and player.xr_float("grip_value", true) > 0.6:
		var movement: Vector3 = player.camera.position - lunge_samples[0].position
		movement.y = 0
		if movement.length() >= 0.25:
			if not is_instance_valid(shadow_extraction) or not is_instance_valid(shadow_extraction.target):
				player.dash(PlayerStats)
			lunge_samples.clear()

func sample_xr_workout() -> void:
	var contacts: Array[bool] = []
	for i in range(2):
		var target: Node3D = world.punch_targets[i]
		target.visible = workout.action() == "punch"
		var hand: Node3D = player.left if i == 0 else player.right
		contacts.append(target.visible and target.global_position.distance_to(hand.global_position) < 0.18)
	gestures.sample(now, player.camera.position, player.left.position, player.right.position, player.valid_tracking, contacts[0], contacts[1])

func debug_command(command: String) -> void:
	test_modified = true
	match command:
		"xp": PlayerStats.add_xp(200)
		"points": PlayerStats.grant_points(5)
		"damage": PlayerStats.apply_incoming_damage(25)
		"low_hp":
			while PlayerStats.level < 5: PlayerStats.add_xp(PlayerStats.xp_cost() - PlayerStats.xp)
			PlayerStats.hp = PlayerStats.max_hp() * 0.25
			PlayerStats.changed.emit()
		"mp": PlayerStats.try_spend_mp(PlayerStats.mp)
		"fatigue": PlayerStats.try_add_fatigue(100)
		"rest":
			PlayerStats.set_sprinting(false)
			PlayerStats.advance(5.0)
		"potions":
			for kind: String in PlayerStats.POTION_CAPS: PlayerStats.add_potion(kind, 5)
		"awake": awake_override = not awake_override
		"portals":
			Progress.portals_open = true
			Progress.changed.emit()
		"warren", "nest": Progress.register_gate_clear(command)
		"shadow": Progress.register_stored_shadow_type("spitter")
		"weapons":
			for weapon_id: String in Weapons.IDS: PlayerStats.add_weapon(weapon_id)
			ui.notify("All weapons unlocked. Strength requirements still apply.")
		"penalty":
			workout.active = false
			Progress.workout_state = "penalty"
			start_penalty()
		"advance_penalty":
			if room == "penalty": penalty.advance(30.0)
			else: ui.notify("Enter the Penalty Zone first.")
		"mastery":
			start_training(["goblin"], 1.0)
			for i in range(9): practice.record(-100 - i, "Perfect." if i < 6 else "Too late.")
			ui.notify("6 Perfect / 3 late. Parry the next attack to earn mastery.")
		"simulate_squat", "simulate_punch": replay_gesture(command == "simulate_squat")
		"reset":
			workout.active = false
			penalty.active = false
			PlayerStats.reset()
			Progress.reset()
			shadow_order_taught = false
			practice.configure(["goblin"], 1.0)
			awake_override = false
			test_modified = false
			change_room("hub")
			ui.notify("Fresh session. All progress reset.")
	if menu_open: ui.refresh_stats()

func replay_gesture(squat: bool) -> void:
	gestures.calibrate(1.7)
	if squat:
		gestures.sample(0.0, Vector3(0, 1.7, 0), Vector3.ZERO, Vector3.ZERO, true, false, false)
		gestures.sample(0.2, Vector3(0, 1.2, 0), Vector3.ZERO, Vector3.ZERO, true, false, false)
		gestures.sample(1.1, Vector3(0, 1.7, 0), Vector3.ZERO, Vector3.ZERO, true, false, false)
	else:
		gestures.sample(0.0, Vector3(0, 1.7, 0), Vector3.ZERO, Vector3.ZERO, true, false, false)
		gestures.sample(0.1, Vector3(0, 1.7, 0), Vector3(0, 0, -0.3), Vector3.ZERO, true, true, false)
	gestures.clear_history()
	ui.notify("Replayed XR %s through the shared gesture detector.%s" % ["squat" if squat else "punch", "" if workout.active else " Begin a workout to count reps."])

func setup_xr_ui() -> void:
	xr_view = SubViewport.new()
	xr_view.size = Vector2i(1280, 720)
	xr_view.transparent_bg = true
	xr_view.gui_embed_subwindows = true
	xr_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(xr_view)
	xr_view.add_child(ui)
	xr_panel = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = XR_PANEL_SIZE
	xr_panel.mesh = quad
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_texture = xr_view.get_texture()
	xr_panel.material_override = material
	add_child(xr_panel)
	xr_pointer = World.box(self, Vector3.ZERO, Vector3(0.012, 0.012, 0.012), World.GOLD)
	armory_rack = ArmoryRack.new()
	add_child(armory_rack)
	armory_rack.hovered_slot.connect(func(_id: String): player.buzz(player.right, 0.12, 0.03))
	PlayerStats.changed.connect(func(): if armory_rack.visible: armory_rack.refresh())

func update_xr_ui() -> void:
	xr_pointer.visible = menu_open
	if not menu_open or not player.valid_tracking:
		return
	var start: Vector3 = xr_panel.to_local(player.right_aim.global_position)
	var end: Vector3 = xr_panel.to_local(player.right_aim.to_global(Vector3(0, 0, -5)))
	var direction := end - start
	if absf(direction.z) < 0.00001: return
	var fraction := -start.z / direction.z
	var point := start + direction * fraction
	var poke_point: Vector3 = xr_panel.to_local(player.right.to_global(Vector3(0, 0, -0.08)))
	var poke := absf(poke_point.z) < 0.025 and absf(poke_point.x) < XR_PANEL_SIZE.x * 0.5 and absf(poke_point.y) < XR_PANEL_SIZE.y * 0.5
	if poke: point = poke_point
	if (fraction < 0.0 and not poke) or absf(point.x) > XR_PANEL_SIZE.x * 0.5 or absf(point.y) > XR_PANEL_SIZE.y * 0.5:
		if xr_pressed: send_xr_click(Vector2(-1, -1), false)
		xr_pressed = false
		return
	xr_pointer.global_position = xr_panel.to_global(Vector3(point.x, point.y, 0.01))
	var uv := Vector2((point.x / XR_PANEL_SIZE.x + 0.5) * 1280, (0.5 - point.y / XR_PANEL_SIZE.y) * 720)
	var motion := InputEventMouseMotion.new()
	motion.position = uv
	xr_view.push_input(motion, true)
	var pressed: bool = player.xr_float("trigger_value", false) > 0.6 or poke
	if pressed != xr_pressed: send_xr_click(uv, pressed)
	xr_pressed = pressed
	var scroll: float = player.xr_vector("turn", false).y
	if absf(scroll) > 0.5 and xr_wall_time > xr_scroll_at:
		xr_scroll_at = xr_wall_time + 0.12
		var wheel := InputEventMouseButton.new()
		wheel.position = uv
		wheel.button_index = MOUSE_BUTTON_WHEEL_UP if scroll > 0 else MOUSE_BUTTON_WHEEL_DOWN
		wheel.pressed = true
		xr_view.push_input(wheel, true)

func send_xr_click(position: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = position
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	xr_view.push_input(event, true)
