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
const TEMPLE_ENVIRONMENT = preload("res://assets/environment/temple.tres")
const Rules = preload("res://scripts/models/combat_rules.gd")
const Encounter = preload("res://scripts/models/encounter.gd")
const Weapons = preload("res://scripts/weapons.gd")
const ArmoryRack = preload("res://scripts/armory_rack.gd")
const ManaArrow = preload("res://scripts/mana_arrow.gd")
const WarrenRecap = preload("res://scenes/warren_recap.tscn")
const ShadowExtraction = preload("res://scripts/shadow_extraction.gd")
const ShadowDrill = preload("res://scripts/shadow_drill.gd")
const ShadowCompanion = preload("res://scenes/shadow_companion.tscn")
const ShadowRules = preload("res://scripts/shadow_companion.gd")
const Campaign = preload("res://scripts/campaign.gd")
const WarrenGate = preload("res://scripts/warren_gate.gd")
## Added to an enemy's body radius when checking whether a mana arrow hit it.
const ARROW_RADIUS := 0.03
const XR_PANEL_SIZE := Vector2(1.0, 0.5625)
const XR_PANEL_DISTANCE := 0.75
const XR_BLOCK_RANGE := 0.8  # seated players block at arm's length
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
var web_input: Node  # browser only: pointer-lock retry and Esc-to-pause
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
## The lit training hall: warm ambient, no fog.
var tutorial_environment: Environment
## The practice dungeon: the Black Hall with enough ambient light to read the floor, walls and goblins.
var practice_environment: Environment
var sun: DirectionalLight3D
var player_light: OmniLight3D
var gate_run := GateRun.new()
## The job-change trial (level 10, once): offer, special gate, arena, win.
var job_trial := JobTrial.new()
var encounter: Encounter = gate_run.encounter
var settings := GameSettings.new()
var warren_recap: Label
var shadow_extraction: Node3D
var shadow_drill: Node
var companion: CharacterBody3D
var warren_gate: Node3D
var shadow_order_taught := false
var selected_shadow := ""
var rng := RandomNumberGenerator.new()
var daily_quest: DailyQuestDirector
var opening: OpeningDirector
var status: StatusDirector
var pause: PauseDirector
## XR: the System HUD on the wrist (HP, MP, level).
var wrist_hud: WristHud
var gate_alert: GateAlertDirector
var arise: AriseDirector
## The shadow army: the one class that owns extraction, capacity and the soldiers (Samaii can replace it).
var shadow_army := ShadowArmy.new()
## The gate on your wall (hub only), the swirl while stepping in, and the scanned room.
var gate: GatePortal
## Where the player stood when the hub was built (the no-play-area radius is measured from it).
var hub_start := Vector3.ZERO
var gate_transition: GateTransition
var room_scan: RoomWalls
## Tests: walls and play area to use instead of the headset's.
const EXIT_STAY := 1.0
var exit_node: Area3D
var exit_inside := 0.0
var room_walls_override: Variant = null
var play_area_override: Variant = null
var notices: NoticeDirector
## The Daily Quest (fight goals), tracked automatically.
var combat_quest := CombatQuest.new()
var tips: TipDirector
var temple: TempleDirector
## The tutorial hall and the practice dungeon (the opening's middle).
var tutorial: TutorialDirector
## Routes input, the mouse and the XR pointer to the top System window.
var windows: SystemWindows
## Passthrough in the hub on Quest; does nothing on desktop and in the browser.
var ar: ArMode
## 1 = today's look; lower values dim the room. See set_wake.
var wake: float = 1.0
## Original light energies and colours of each Environment, so set_wake can always return to them.
var env_base: Dictionary = {}
## Rank of the gate being played; sets kill XP (E x1, D x3).
var gate_rank: String = "E"
## The gate waiting in the hub (or being played): {"rank": "E".."S", "red": bool}. Rolled once per
## Daily Quest, kept until it is cleared or the portals close.
var gate_info: Dictionary = {}
var gate_red := false
## Boss and shaman projectiles in flight.
var orbs: Array[BossOrb] = []
const XR_ORB_BLOCK := 0.3
const ORB_CAP := 12
## A boss's melee reach is shortened by this (m): a 0.25 m back lean from the 1.2 m the bosses close to clears it.
const MELEE_MARGIN := 0.05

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
	QuestBudget.xr = xr_enabled
	setup_environment()
	player = Rig.new()
	player.xr = xr_enabled
	player.settings = settings
	assert(settings != null)
	player.hub_movement = true  # the AR hub is walked with the stick too; only a bare rig keeps hub walk-only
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
		web_input = preload("res://scripts/browser_input.gd").new()
		add_child(web_input)
		web_input.pause_requested.connect(on_browser_pause)
	if xr_enabled:
		var interface := XRServer.find_interface("OpenXR")
		if interface and interface.has_signal("session_visible"):
			interface.connect("session_visible", func(): if opening and not opening.in_title(): set_menu("pause"))
	PlayerStats.died.connect(on_death)
	PlayerStats.leveled_up.connect(func(_l: int): sync_rank())
	PlayerStats.notice.connect(notify)
	PlayerStats.leveled_up.connect(on_level_up)
	Progress.reward.connect(func(message: String): notify(message); audio.play_cue("reward"))
	Progress.changed.connect(func():
		if is_instance_valid(world): world.set_portal_open(Progress.portals_open)
		if not Progress.portals_open and not job_trial.pending(): remove_gate())
	workout.finished.connect(finish_workout)
	workout.rep_completed.connect(func(_count: int): audio.play_cue("good"))
	gestures.gesture.connect(func(kind: String): workout.submit(kind, true))
	penalty.spawn_requested.connect(spawn_centipede)
	add_child(gate_run)
	gate_run.spawn_requested.connect(spawn_from_dark)
	encounter.wave_started.connect(func(_index: int, title: String): notify("%s  /  %s" % [gate_title(), title]); audio.play_cue("warning"))
	# No potions: every cleared room fills HP and MP at once.
	encounter.wave_cleared.connect(func(index: int, title: String):
		if is_instance_valid(warren_gate): warren_gate.room_cleared(index)
		refill()
		notify("%s CLEARED  /  HP AND MP RESTORED" % title)
		audio.play_cue("good")
	)
	gate_run.finished.connect(finish_warren)
	encounter.cleared.connect(func(): if is_campaign_gate(): finish_gate())
	penalty.finished.connect(func(): finish_penalty(true))
	practice.round_completed.connect(func(_perfect: int, _total: int, enemy_type: String):
		if not enemy_type.is_empty(): Progress.award_mastery(enemy_type)
		notify(practice.last_report)
	)
	ar = ArMode.new()
	ar.game = self
	add_child(ar)
	if xr_enabled:
		var xr_interface := XRServer.find_interface("OpenXR")
		if xr_interface:
			for signal_name in ["session_begun", "session_visible"]:
				if xr_interface.has_signal(signal_name):
					xr_interface.connect(signal_name, ar.on_session)
	change_room("hub")
	set_menu("welcome")
	daily_quest = DailyQuestDirector.new()
	daily_quest.game = self
	add_child(daily_quest)
	workout.rep_completed.connect(daily_quest.on_rep)
	opening = OpeningDirector.new()
	opening.game = self
	add_child(opening)
	status = StatusDirector.new()
	status.game = self
	add_child(status)
	pause = PauseDirector.new()
	pause.game = self
	add_child(pause)
	wrist_hud = WristHud.new()
	wrist_hud.name = "WristHud"
	add_child(wrist_hud)
	gate_alert = GateAlertDirector.new()
	gate_alert.game = self
	add_child(gate_alert)
	arise = AriseDirector.new()
	arise.game = self
	add_child(arise)
	notices = NoticeDirector.new()
	notices.game = self
	add_child(notices)
	tips = TipDirector.new()
	tips.game = self
	add_child(tips)
	temple = TempleDirector.new()
	temple.game = self
	add_child(temple)
	windows = SystemWindows.new()
	windows.game = self
	windows.name = "SystemWindows"
	add_child(windows)
	windows.register(opening)
	windows.register(status)
	windows.register(pause)
	windows.register(daily_quest)
	windows.register(arise)
	windows.register(gate_alert)
	windows.register(notices)
	windows.register(tips)
	windows.register(temple)
	tutorial = TutorialDirector.new()
	tutorial.game = self
	add_child(tutorial)
	windows.register(tutorial)
	tutorial.hall_left.connect(opening.on_hall_left)
	tutorial.finished.connect(opening.on_practice_finished)
	# The scripted visual playtest drives Rocky's welcome directly, so it skips the opening.
	if not OpeningDirector.scripted_run():
		opening.show_title()
	if not xr_error.is_empty():
		notify(xr_error)
	if "--smoke" in args:
		set_menu("")
		print("SMOKE: main scene ready; mode=", "XR" if xr_enabled else "desktop")

var _held_notices: Array[String] = []

## Every toast goes through here. While the opening or the Status window hides Rocky's UI the notice is held and shown when it comes back.
func notify(message: String) -> void:
	if windows and windows.blocking(): _held_notices.append(message)
	else: ui.notify(message)

## Shows the held notices once Rocky's UI is visible again (the opening or Status ending).
func release_notices() -> void:
	if windows and windows.blocking(): return
	var held := _held_notices.duplicate()
	_held_notices.clear()
	for message in held:
		ui.notify(message)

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
	tutorial_environment = Environment.new()
	tutorial_environment.background_mode = Environment.BG_COLOR
	tutorial_environment.background_color = Color("2b2621")
	tutorial_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	tutorial_environment.ambient_light_color = Color("f0e0c8")
	tutorial_environment.ambient_light_energy = 0.85
	tutorial_environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	practice_environment = DUNGEON_ENVIRONMENT.duplicate()
	practice_environment.ambient_light_color = Color("7f93b8")
	practice_environment.ambient_light_energy = 1.4
	practice_environment.fog_density = 0.02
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
	var hall := kind == "tutorial"
	world_environment.environment = TEMPLE_ENVIRONMENT if kind == "temple" else (tutorial_environment if hall else (practice_environment if kind == "practice" else (DUNGEON_ENVIRONMENT if dungeon else hub_environment)))
	# The temple's one key light comes from above and in front, so the colossus is lit from the player's side.
	sun.rotation_degrees = Vector3(-62, 12, 0) if kind == "temple" else (Vector3(-58, 20, 0) if hall else (Vector3(-78, -25, 0) if dungeon else Vector3(-50, -25, 0)))
	sun.light_energy = 0.9 if kind == "temple" else (1.1 if hall else (0.9 if kind == "practice" else (0.5 if dungeon else 1.0)))
	sun.set_meta("wake_base", sun.light_energy)
	sun.light_color = Color(1.0, 0.9, 0.74) if hall else (Color(0.74, 0.78, 0.86) if dungeon else Color.WHITE)
	sun.shadow_enabled = dungeon and not hall
	# The Quest budget: no glow, two shadow splits instead of four.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if QuestBudget.cheap() else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	if QuestBudget.cheap() and world_environment.environment.glow_enabled:
		var cheap_env: Environment = world_environment.environment.duplicate()  # never edit the shared resource
		cheap_env.glow_enabled = false
		world_environment.environment = cheap_env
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
	set_wake(wake)

## Scales the current room mood's lights (ambient, background, fog, the sun, the carried light
## and any light in the room) by lerp(OpeningDirector.DARK, 1.0, amount). 1.0 is exactly the normal look.
func set_wake(amount: float) -> void:
	wake = amount
	var k := lerpf(OpeningDirector.DARK, 1.0, amount)
	if is_instance_valid(ar) and ar.active:
		k = 1.0  # AR is never dark: the wake only lights the virtual stand-in
	var env: Environment = world_environment.environment if is_instance_valid(world_environment) else null
	if env:
		var key := env.get_instance_id()
		if not env_base.has(key):
			env_base[key] = [env.ambient_light_energy, env.background_color, env.fog_light_energy]
		var base: Array = env_base[key]
		env.ambient_light_energy = base[0] * k
		env.background_color = Color(base[1].r * k, base[1].g * k, base[1].b * k, base[1].a)
		env.fog_light_energy = base[2] * k
	var lights: Array = []
	if is_instance_valid(sun): lights.append(sun)
	if is_instance_valid(player_light): lights.append(player_light)
	if is_instance_valid(world): lights.append_array(world.find_children("*", "Light3D", true, false))
	for light: Light3D in lights:
		if not light.has_meta("wake_base"):
			light.set_meta("wake_base", light.light_energy)
		light.light_energy = float(light.get_meta("wake_base")) * k
	# The room's wall text is part of the room, so it goes dark with it (colour only, alpha kept).
	if is_instance_valid(world):
		for text: Label3D in world.find_children("*", "Label3D", true, false):
			if not text.has_meta("wake_base"):
				text.set_meta("wake_base", [text.modulate, text.outline_modulate])
			var base_colors: Array = text.get_meta("wake_base")
			text.modulate = Color(base_colors[0].r * k, base_colors[0].g * k, base_colors[0].b * k, base_colors[0].a)
			text.outline_modulate = Color(base_colors[1].r * k, base_colors[1].g * k, base_colors[1].b * k, base_colors[1].a)
	if is_instance_valid(ar): ar.keep_clear()

## Once today's Daily Quest is done, a new gate opens each time you are home for GATE_REST seconds.
const GATE_REST := 30.0
var gate_rest := -1.0

func advance_gate_rest(delta: float) -> void:
	if gate_rest > 0.0 and room == "hub" and not menu_open:
		gate_rest -= delta
		if gate_rest <= 0.0:
			gate_rest = -1.0
			Progress.portals_open = true
			Progress.changed.emit()

func change_room(kind: String) -> void:
	if kind == "hub":
		refill()  # home always fills you back up
		# At home, never mid-fight: a tip there would hold back the boss's parry tip.
		if tips and PlayerStats.points > 0 and opening and not opening.active() and not OpeningDirector.scripted_run():
			tips.show_tip("points", "Spend points in Status")
	gate_rest = GATE_REST if (kind == "hub" and Progress.workout_state == "completed" and not Progress.portals_open) else -1.0
	if tips: tips.slowmo.force_normal()
	if daily_quest: daily_quest.close_now()
	if is_instance_valid(shadow_drill):
		player.equip(PlayerStats.weapon())
		shadow_drill = null
	ui.shadow_notice_left = 0.0
	companion = null
	warren_gate = null
	selected_shadow = ""
	warren_recap.clear_run()
	shadow_extraction = null
	clear_enemies()
	gate = null  # it belongs to the room that is about to go
	arrows.clear()  # they belong to the room being replaced
	if is_instance_valid(world):
		remove_child(world)
		world.queue_free()
	room = kind
	world = World.new()
	world.name = "Content"
	add_child(world)
	if is_campaign_gate():
		warren_gate = WarrenGate.new()
		world.add_child(warren_gate)
		warren_gate.build(campaign_id())
		world.exit_portal = warren_gate.exit_portal
		warren_gate.shortcut_requested.connect(func(destination: Vector3):
			if not menu_open and not PlayerStats.dead:
				call_deferred("take_warren_shortcut", warren_gate, destination)
		)
	else:
		world.build("training" if kind == "shadow_drill" else kind)
	apply_room_mood(kind)
	if is_instance_valid(ar): ar.apply(kind)
	world.set_portal_open(Progress.portals_open)
	player.in_hub = kind == "hub"
	var spawn_z: float = {"hub": 1.9, "warren": 7.5, "trial": 7.5, "tutorial": World.RING_FIRST_Z, "practice": 4.0}.get(kind, 2.5)
	player.place_at(WarrenGate.ENTRY if is_campaign_gate() else Vector3(0, 0.05, spawn_z))
	if kind == "hub" and is_instance_valid(world.portal):
		var entrance: Area3D = world.portal.get_node("EnterArea")
		entrance.collision_mask = 4  # the player rig's layer
		entrance.body_entered.connect(_on_hub_portal_entered)
	if kind == "hub": hub_start = player.global_position
	if kind == "hub" and is_instance_valid(ar) and ar.active and xr_enabled and room_scan == null and RoomWalls.available():
		room_scan = RoomWalls.new()
		add_child(room_scan)
		room_scan.start(player.origin)
	if kind == "hub" and ((Progress.portals_open and gate_alert != null and gate_alert.shown) or job_trial.pending()):
		spawn_gate()
	if kind == "trial":
		job_trial.start(self)
	if kind == "warren":
		var info := current_gate()
		gate_rank = info["rank"]
		gate_red = info["red"]
		gate_run.rank = gate_rank
		gate_run.red = gate_red
		gate_run.start()
	shadow_army.enter(self)
	if is_campaign_gate():
		gate_rank = Campaign.GATES[campaign_id()].rank
		encounter.start(Campaign.GATES[campaign_id()].rosters)
		warren_recap.start_run(Campaign.GATES[campaign_id()].objective)
	if room == "warren" or is_campaign_gate():
		shadow_extraction = ShadowExtraction.new()
		shadow_extraction.xr_mode = xr_enabled
		world.add_child(shadow_extraction)
		shadow_extraction.feedback.connect(notify)
		if xr_enabled and is_campaign_gate():
			notify(warren_recap.text)
	PlayerStats.set_sprinting(false)
	PlayerStats.set_awake_enemy_count(0)
	gestures.clear_history()
	lunge_samples.clear()
	if temple: temple.on_room(kind)
	if tutorial: tutorial.on_room(kind)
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
	for orb in orbs:
		if is_instance_valid(orb):
			orb.queue_free()
	orbs.clear()
	gate_run.stop()
	job_trial.stop()
	next_hit_at.clear()
	encounter.stop()
	PlayerStats.set_awake_enemy_count(0)

func set_menu(id: String) -> void:
	# Anything else closing Rocky's welcome menu ends the title card at once (the opening starts the temple and the wake with its own state set first).
	if opening and opening.in_title(): opening.dismiss_now()
	menu_open = not id.is_empty()
	warren_recap.visible = is_campaign_gate() and not menu_open
	if menu_open and is_instance_valid(shadow_extraction):
		shadow_extraction.cancel_hold()
	player.controls_enabled = not menu_open
	PlayerStats.set_sprinting(false)
	ui.show_page(id)
	if xr_enabled:
		# The System pause menu owns the "pause" page in XR: Rocky's flat panel never shows for it, even before tracking is valid.
		xr_panel.visible = menu_open and not (id == "pause" and pause != null and not pause.off)
		if menu_open:
			xr_panel.global_transform = player.camera.global_transform
			xr_panel.global_position = player.camera.to_global(Vector3(0, 0, -XR_PANEL_DISTANCE))
		sync_xr_view()
		if is_instance_valid(armory_rack):
			if id == "armory":
				armory_rack.open(player.camera, player.xr_float("grip_value", false) > 0.6)
			else:
				armory_rack.close()
	else:
		set_mouse_captured(not menu_open)
		if not menu_open:
			get_viewport().gui_release_focus()
	gestures.clear_history()
	lunge_samples.clear()
	player.reset_pose_history()
	if status: status.on_menu_changed(id)
	if pause: pause.on_menu_changed(id)
	if id.is_empty() and daily_quest: daily_quest.on_menus_closed(room)
	if opening: opening.on_menu_changed(id)
	if tutorial: tutorial.on_menu_changed(id)
	if gate_alert: gate_alert.advance(0.0)

## Desktop mouse: captured for play, free for menus. In a browser the page also re-asks on the next press.
func set_mouse_captured(on: bool) -> void:
	if web_input != null:
		web_input.set_want_lock(on)
		player.look_free = on
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.echo:
		return
	if windows.handle_event(event):
		get_viewport().set_input_as_handled()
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

## Browser pointer-lock loss or tab hide. Ignored while any interactive System window shows,
## because the manager frees the mouse itself and that must not look like Esc.
func on_browser_pause() -> void:
	if not menu_open and windows.top() == null: set_menu("pause")

func handle_intent(id: String) -> void:
	if windows.handle_intent(id): return
	if is_instance_valid(shadow_drill):
		if id == "interact" and not menu_open and shadow_drill.step == ShadowDrill.Step.EXTRACT and not drill_corpse_available():
			retry_shadow_drill()
		if id not in ["pause_game", "attack", "attack_release"]:
			return
		if id != "pause_game" and shadow_drill.step != ShadowDrill.Step.DEFEAT:
			return
	match id:
		"pause_hold":
			if xr_enabled and room == "temple" and temple.phase != "": return  # B is held to bow in the temple
			if not menu_open: set_menu("pause")
		"pause_game": set_menu("pause" if OS.has_feature("web") else ("" if menu_open else "pause"))
		"stats":
			if xr_enabled and room == "temple" and temple.phase != "": return  # B is the bow in the temple
			set_menu("" if ui.page == "stats" else "stats")
		"test_panel":
			if OS.is_debug_build(): set_menu("" if ui.page == "debug" else "debug")
		_:
			if menu_open: return
			match id:
				"interact":
					if daily_quest.strength_active:
						if settings.body_moves == "buttons": daily_quest.press_a()  # Buttons mode: A is one rep
					elif workout.active and settings.body_moves == "buttons":
						workout.submit(workout.action())  # Buttons mode: each rep is A on the beat
					elif exit_in_reach(): leave_by_exit()
					elif shadow_commands_available() and xr_enabled: shadow_button()
					elif room == "tutorial" and tutorial.press_a(): pass
					elif room == "tutorial" and tutorial.desktop_pickup(): pass
					elif room == "hub" and Progress.workout_state == "available" and daily_quest.auto_offer:
						if player.global_position.distance_to(Vector3.ZERO) < 1.7 or xr_enabled:
							start_daily_quest()
						else: notify("Walk onto the blue workout pad, then press E.")
					elif room == "hub" and gate_can_enter() and gate.try_enter_by_button(player.global_position): pass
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

func handle_ui(id: String, payload: Variant) -> void:
	if is_instance_valid(shadow_drill) and id not in ["close", "hub"]:
		return
	match id:
		"close": set_menu("")
		"tips":
			set_menu("")
			tips.replay_all()
		"shadow_drill": start_shadow_drill()
		"stats": set_menu("stats")
		"quit_to_title":
			save_game()  # the state is saved as it is: a save never remembers a gate, so this is the home state
			change_room("hub")
			opening.show_title()
		"setting":
			if payload == "body_moves":
				settings.body_moves = "full" if settings.body_moves == "buttons" else "buttons"
			elif payload == "controllers":
				settings.controllers = "one" if settings.controllers == "both" else "both"
			elif payload == "move_stick":
				settings.move_stick = "left" if settings.move_stick == "right" else "right"
			elif payload == "hands":
				settings.hands = "off" if settings.hands == "on" else "on"
			save_game()
			ui.show_page(ui.page)  # same page, new labels; takes effect at once
		"leave_temple":
			set_menu("")
			change_room("hub")
		"armory": set_menu("armory")
		"equip": equip_weapon(payload)
		"debug_page": set_menu("debug")
		"workout": start_daily_quest()
		"daily_quest":
			set_menu("")
			if daily_quest.auto_offer: daily_quest.open_offer()
			else: show_daily_goals()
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
			if room == "warren" and sealed_gate(): notify("RED GATE  /  %s" % GateRanks.RED_NOTICE)
			elif is_campaign_gate() and is_instance_valid(world.exit_portal) and world.exit_portal.active: leave_by_exit()
			else: change_room("hub")
		"warren":
			if Progress.portals_open: change_room("warren")
		"enter_gate": choose_campaign(str(payload))
		"debug":
			if OS.is_debug_build(): debug_command(payload)

## A fight goal moved: a short notice, and the reward when all three are done.
func quest_progress() -> void:
	if combat_quest.done() and Progress.workout_state == "available":
		Progress.workout_state = "active"
		Progress.complete_workout()
		notices.push("daily", {"rows": combat_quest.rows(), "done": true})
		save_game()
	elif not combat_quest.done():
		# progress is a short line, not a window, so it never stacks up in a fight
		var r: Array = combat_quest.rows()
		notify("DAILY QUEST  /  %s %s  /  %s %s  /  %s %s" % [r[0][0], r[0][1], r[1][0], r[1][1], r[2][0], r[2][1]])

func player_level() -> int:
	return PlayerStats.level

## Shows today's goals (on waking, and from the pause menu).
func show_daily_goals() -> void:
	if Progress.workout_state == "available" and combat_quest.rank != GateRanks.rank_for_level(PlayerStats.level) and combat_quest.kills + combat_quest.parries + combat_quest.gates == 0:
		combat_quest.setup(GateRanks.rank_for_level(PlayerStats.level))
	notices.push("daily", {"rows": combat_quest.rows(), "done": combat_quest.done()})

## ACCEPT: push-ups and sit-ups first; Rocky's workout starts when both rows are full.
func start_daily_quest() -> void:
	if xr_enabled and not player.valid_tracking:
		notify("Restore headset and controller tracking before starting the workout.")
		return
	if Progress.workout_state == "available":
		daily_quest.begin_strength()

func start_workout() -> void:
	if xr_enabled and not player.valid_tracking:
		notify("Restore headset and controller tracking before starting the workout.")
		return
	if not Progress.start_workout():
		return
	player.place_at(Vector3(0, 0.05, 0.6))
	workout.start()
	beat_index = -1
	set_menu("")
	daily_quest.on_workout_started()
	if xr_enabled:
		gestures.calibrate(player.camera.position.y)
		for i in range(world.punch_targets.size()):
			var target: Node3D = world.punch_targets[i]
			target.global_position = player.camera.to_global(Vector3(-0.3 if i == 0 else 0.3, -0.3, -0.55))
	notify("Daily quest: 5 squats / 10 punches / 5 squats / 10 punches")

func finish_workout() -> void:
	Progress.complete_workout()
	daily_quest.on_workout_finished()
	for target in world.punch_targets:
		target.visible = false

func start_penalty() -> void:
	change_room("penalty")
	penalty.start()
	notify("Survive 3 minutes. First Centipede in 15 seconds.")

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
	if tips: tips.slowmo.force_normal()
	if room == "penalty":
		finish_penalty(false)
	else:
		call_deferred("respawn")

func respawn() -> void:
	var defeated_in := room
	PlayerStats.restore_after_death()
	change_room("hub")
	if defeated_in.begins_with("c_"):
		notify("Gate reset. XP, weapons, rank and stored shadows kept.")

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
	notify("Hold grip just before impact to parry. Hold B for the menu." if xr_enabled else "Right click just before impact. Hold to block. Esc to configure or leave.")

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
	advance_gate_rest(delta)
	xr_wall_time += delta
	if xr_enabled:
		if menu_open: player.update_xr(delta, PlayerStats)
		if player.valid_tracking and not xr_was_tracked and menu_open:
			xr_panel.global_transform = player.camera.global_transform
			xr_panel.global_position = player.camera.to_global(Vector3(0, 0, -XR_PANEL_DISTANCE))
		elif not player.valid_tracking and xr_was_tracked and not opening.in_title():
			set_menu("pause")
		xr_was_tracked = player.valid_tracking
		windows.update_xr(delta)
		player.hands_visible = not (is_instance_valid(ar) and ar.active)
		player.hand_turn_blocked = windows.top() != null or menu_open
		update_armory_rack()
		if not opening.in_title() and not status.showing() and not pause.holds() and not (ui.page == "pause" and not pause.off): update_xr_ui()
		elif ui.page == "pause" and not pause.off:
			xr_panel.visible = false
			xr_pointer.visible = false
	update_gate(delta)
	job_trial.check(self)
	update_exit(SystemWindow.real_delta())
	if not menu_open and not pending_return:
		simulate(delta)
	if is_instance_valid(shadow_extraction):
		var enabled: bool = not menu_open and not PlayerStats.dead
		if xr_enabled:
			var one_hand: bool = player.one_controller() and not player.hands_active
			var squeeze: bool = player.xr_float("grip_value", true) > 0.6 and player.xr_float("trigger_value", true) > 0.6
			shadow_extraction.look_mode = one_hand or player.hands_active
			shadow_extraction.pinch_mode = player.hands_active
			if player.hands_active:
				var pinching: bool = player.hand_state.left.pinch or player.hand_state.right.pinch
				shadow_extraction.advance(delta, player.camera, pinching, enabled and player.valid_tracking)
			elif one_hand:  # no left hand: look at the marker and hold grip + trigger, like F on the keyboard
				var hand_left: bool = player.pointer_hand_is_left()
				var both: bool = player.xr_float("grip_value", hand_left) > 0.6 and player.xr_float("trigger_value", hand_left) > 0.6
				shadow_extraction.advance(delta, player.camera, both, enabled and player.valid_tracking)
			else: shadow_extraction.advance_xr(delta, player.left, squeeze, enabled and player.valid_tracking and not player.weapon_is_bow and player.bottle_kind.is_empty())
		else:
			shadow_extraction.advance(delta, player.camera, Input.is_action_pressed("extract_shadow"), enabled)
	if xr_enabled:
		# A Status opened by an intent in this very tick takes over before anything is drawn: no one-frame flash of Rocky's Stats page.
		if status != null and ui.page == "stats": status.update_xr(delta)
		wrist_hud.drive(self, SystemWindow.real_delta())
	ui.update_view(delta)
	if is_instance_valid(shadow_extraction) and not menu_open and room != "shadow_drill":
		var hint: String = shadow_extraction.nearby_hint(player.camera)
		if not hint.is_empty():
			ui.prompt.text += "\n" + hint
	if xr_enabled and is_instance_valid(xr_feedback):
		xr_feedback.text = ui.prompt.text + ("\n" + ui.toast_label.text if ui.toast_left > 0.0 else "")
		# The lesson panel already says it: no floating copy in the tutorial hall.
		xr_feedback.visible = room != "tutorial" and not (tutorial != null and tutorial.panel_showing())
	sync_xr_view()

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
		if xr_enabled and settings.body_moves != "buttons": sample_xr_workout()
	penalty.advance(delta)
	encounter.reserved = shadow_army.active_count() if room == "warren" else 0
	if room == "warren": gate_run.advance(delta)
	if room == "trial": job_trial.advance(self, delta)
	shadow_army.advance(self, delta)
	if is_campaign_gate():
		var player_z: float = player.camera.global_position.z
		if warren_gate.visit(player_z):
			ui.notify("Antechamber shortcut unlocked. The boss room is open.")
		if warren_gate.can_advance(encounter.wave, player_z):
			encounter.advance(delta)
	if pending_return: return
	update_enemies(delta)
	update_orbs(delta)
	update_arrows(delta)
	update_shield_covers()
	if xr_enabled:
		update_xr_combat()
	elif Rules.attack_active(player.swing_heavy, player.swing_time) and not swing_hit:
		swing_hit = true
		desktop_hit()
	if is_instance_valid(companion) and not PlayerStats.dead:
		var destination: Vector3 = companion.target.global_position if is_instance_valid(companion.target) else player.global_position
		var waypoint: Vector3 = warren_gate.waypoint(companion.global_position, destination) if is_instance_valid(warren_gate) else Vector3.INF
		companion.advance(delta, player, waypoint)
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
						if enemy.is_boss() and tips:
							# The first heavy attack slows the world and says how to answer it.
							tips.show_tip("parry", "Raise the dagger to parry, or dodge" if xr_enabled else "Right click to parry, or dodge", true)
					else:
						enemy.ready_at = now + Rules.TOKEN_RETRY
			"windup":
				enemy.animate_windup(now)
				if now >= enemy.impact_at:
					resolve_attack(enemy)
			"recover":
				if now >= enemy.ready_at:
					enemy.state = "approach"
					enemy.ready_at = now + (0.0 if enemy.combo_left > 0 else 1.0)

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
	var in_range: bool = attack_connects(enemy, delta_position)
	var dodged: bool = player.invulnerable > 0.0 or not in_range or not gate_attack_visible(enemy)
	perfect = perfect and not dodged
	var blocked: bool = player.is_blocking and (xr_block_covers(enemy) if xr_enabled else faces_enemy(enemy))
	if enemy.is_boss() and tips: tips.done("parry")
	if tutorial: tutorial.on_attack_resolved(enemy, blocked and not dodged, perfect)
	if (blocked or perfect) and not dodged: player.flash_shield(perfect)
	if perfect and (room == "warren" or is_campaign_gate()) and combat_quest.record_parry(): quest_progress()
	var grade: String = Practice.grade_attempt(enemy.impact_at, window, enemy.attempts, perfect)
	if room == "training":
		practice.record(enemy.attack_id, grade)
		last_grade = grade
	if perfect:
		audio.play_cue("parry")
		if xr_enabled: player.buzz(player.right, 0.6, 0.08)
	elif enemy.attack_kind() == "orb":
		if room != "training": fire_orbs(enemy)  # the orbs are the attack: lean away or raise the dagger
	elif not dodged:
		if blocked:
			PlayerStats.try_add_fatigue(10.0)
			if xr_enabled: player.buzz(player.right, 0.7, 0.1)
		if room != "training":
			PlayerStats.apply_incoming_damage(0.0 if blocked and enemy.is_boss() else enemy.attack_damage() * (0.2 if blocked else 1.0))
			audio.play_cue("hit")
	enemy.recover(now, perfect)

## A blow lands inside its reach less a small margin (so a 0.25 m back lean from 1.2 m clears it), and in front
## of the attacker unless it is a ring (a slam, dodge:false), which a sideways step does not escape.
func attack_connects(enemy: CharacterBody3D, offset: Vector3) -> bool:
	if offset.length() > enemy.attack_reach() - (MELEE_MARGIN if enemy.is_boss() else 0.0):
		return false
	if enemy.attack.has("dodge") and not enemy.attack["dodge"]:
		return true
	return offset.normalized().dot(enemy.attack_direction) >= 0.5

## A boss is alive and wearing its name tag and HP bar at the top of the view.
func boss_tag_showing() -> bool:
	for enemy in enemies:
		if is_instance_valid(enemy) and enemy.is_boss() and enemy.state != "dying":
			return true
	return false

## A volley leaves the enemy's chest aimed at where the head is now; the later orbs wait their turn on the same line.
func fire_orbs(enemy: CharacterBody3D) -> void:
	var origin: Vector3 = enemy.global_position + Vector3(0, enemy.body_height * 0.75, 0)
	var head: Vector3 = player.camera.global_position
	var direction := (head - origin).normalized()
	var count := int(enemy.attack.get("orbs", 1))
	var gap := float(enemy.attack.get("gap", 0.0))
	var speed := float(enemy.attack.get("speed", 2.2))
	var damage: float = enemy.attack_damage()
	for i in range(count):
		if orbs.size() >= ORB_CAP:
			break
		var orb := BossOrb.make(origin, direction, speed, damage, gap * i)
		world.add_child(orb)
		orb.global_position = origin
		orbs.append(orb)
	audio.play_cue("warning", origin)

## Moves every orb: a hit costs HP unless the dagger is up or the head has leaned clear; a swing or a block breaks it.
func update_orbs(delta: float) -> void:
	var head: Vector3 = player.camera.global_position
	for orb in orbs.duplicate():
		if not is_instance_valid(orb):
			orbs.erase(orb)
			continue
		if orb.delay > 0.0:
			orb.delay -= delta
			if orb.delay <= 0.0:
				orb.visible = true
			continue
		var from: Vector3 = orb.global_position
		orb.global_position = from + orb.velocity * delta
		orb.life -= delta
		var to: Vector3 = orb.global_position
		var outcome := ""
		if orb_blocked(from, to):
			outcome = "blocked"
		elif Geometry3D.get_closest_point_to_segment(head, from, to).distance_to(head) < AttackPatterns.ORB_HIT_RADIUS:
			outcome = "hit"
		elif orb.life <= 0.0:
			outcome = "gone"
		if outcome.is_empty():
			continue
		orbs.erase(orb)
		orb.queue_free()
		if outcome == "hit" and player.invulnerable <= 0.0 and room != "training":
			PlayerStats.apply_incoming_damage(orb.damage)
			audio.play_cue("hit", to)
		elif outcome == "blocked":
			PlayerStats.try_add_fatigue(5.0)
			audio.play_cue("parry", to)
			spark(to, false)

## The raised dagger (grip held, near the head) or a swing through the orb stops it.
func orb_blocked(from: Vector3, to: Vector3) -> bool:
	if xr_enabled:
		if not player.armed:
			return false
		var tip: Vector3 = player.blade_position
		var mid := (from + to) * 0.5
		var near := Geometry3D.get_closest_point_to_segment(mid, player.weapon.global_position, tip)
		if near.distance_to(mid) > XR_ORB_BLOCK:
			return false
		var head: Vector3 = player.camera.global_position
		var near_head := Geometry3D.get_closest_point_to_segment(head, player.weapon.global_position, tip)
		return (player.is_blocking and near_head.distance_to(head) <= XR_BLOCK_RANGE) or player.right_speed > 1.5
	var head2: Vector3 = player.camera.global_position
	var forward: Vector3 = -player.camera.global_basis.z
	var to_orb := (to - head2)
	return player.is_blocking and to_orb.length() < 0.9 and forward.dot(to_orb.normalized()) >= 0.5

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
## raw_damage: a shadow's own blow. base: the weapon's base damage (a mana arrow passes the bow's;
## otherwise the equipped weapon's is used).
func hit_enemy(enemy: CharacterBody3D, multiplier: float, point: Vector3 = Vector3.INF, raw_damage := -1.0, base: float = -1.0, attacker: String = "") -> void:
	if not is_instance_valid(enemy) or enemy.state == "dying":
		return
	if not point.is_finite():
		point = enemy.global_position + Vector3(0, enemy.body_height * 0.6, 0)
	var zone := Rules.zone_for_height(point.y - enemy.global_position.y, enemy.body_height)
	if enemy.definition.boss and float(Rules.ZONES.get(zone, 1.0)) < 1.0:
		zone = "torso"  # bosses are big: a hit on a limb counts as the body, so seated swings are not wasted
	var stats := combat_stats()
	var crit: bool = rng.randf() < stats.crit_chance()
	var raw := float(Rules.damage(base if base >= 0.0 else stats.weapon().base_damage, multiplier, stats.damage_multiplier(), zone, crit, 0.0))
	if raw_damage >= 0.0:  # a shadow's blow: its own damage, never a crit
		raw = raw_damage
		crit = false
	var result: Dictionary = enemy.receive_hit(raw, now)
	audio.play_cue("hit", point)
	spark(point, crit)
	if tutorial and raw_damage < 0.0: tutorial.on_player_hit(enemy)
	if room == "training":
		notify("%d damage / invulnerable training target" % maxi(0, int(raw - enemy.definition.armor)))
		return
	damage_number(point, int(result.dealt), crit, zone, attacker)
	if is_instance_valid(shadow_drill) and shadow_drill.step == ShadowDrill.Step.WAIT_FOR_HIT and not attacker.is_empty() and result.dealt > 0:
		shadow_drill.step = ShadowDrill.Step.REGROUP
	if result.killed:
		kill_enemy(enemy)
		if not attacker.is_empty():
			shadow_say("%s defeated %s." % [attacker, enemy.definition.display_name])
	elif enemy.definition.id == "chieftain" and not enemy.summoned and enemy.hp <= enemy.definition.health * 0.5 and (room == "warren" or is_campaign_gate()):
		enemy.summoned = true
		encounter.add_reinforcements(["kobold", "kobold"])
		notify("THE CHIEFTAIN CALLS FOR HELP")

## A shadow's blow on an enemy: `damage` is half the source's base. Kills count as the player's.
func shadow_strike(_shadow: Node3D, enemy: CharacterBody3D, damage: float) -> void:
	if is_instance_valid(enemy) and enemies.has(enemy):
		hit_enemy(enemy, 1.0, Vector3.INF, damage)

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
	if room != "warren" and not is_campaign_gate():
		return
	if combat_quest.record_kill(enemy.definition.id): quest_progress()
	if is_instance_valid(shadow_extraction):
		shadow_extraction.offer(enemy, enemy.definition.id)
	encounter.enemy_removed()
	if enemy.definition.id == "chieftain" and (encounter.active > 0 or not encounter.queue.is_empty()):
		warren_recap.show_boss_defeated()
	var xp := Rules.kill_xp(enemy.definition.base_xp, gate_rank)
	if xp > 0:
		PlayerStats.add_xp(xp)
		notify("+%d XP" % xp)
	if enemy.is_boss():
		arise.offer(enemy.definition.id, enemy.global_position)  # only once the player has a job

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
				notify("Extract an eligible monster first.")
			else:
				selected_shadow = types[(types.find(selected_shadow_type()) + 1) % types.size()]
				if is_instance_valid(shadow_drill): shadow_drill.step = ShadowDrill.Step.SUMMON
		"shadow_summon":
			summon_shadow()
		_:
			if not is_instance_valid(companion):
				notify("Summon a shadow first.")
				return
			match action:
				"shadow_attack":
					var origin: Vector3 = player.camera.global_position
					var ray := PhysicsRayQueryParameters3D.create(origin, player.camera.to_global(Vector3(0, 0, -15)), 3)
					var hit := get_world_3d().direct_space_state.intersect_ray(ray)
					var target: CharacterBody3D = hit.get("collider") as CharacterBody3D
					if target == null or not enemies.has(target):
						notify("Aim at a living enemy to order an attack.")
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
		notify("A shadow is already active.")
	elif type.is_empty():
		notify("Extract an eligible monster first.")
	elif not combat_stats().try_spend_mp(ShadowRules.COST):
		notify("Summoning requires 10 MP.")
	else:
		companion = ShadowCompanion.instantiate()
		world.add_child(companion)
		companion.global_position = player.global_position
		companion.configure(type)
		companion.struck.connect(func(enemy: CharacterBody3D, damage: float):
			if enemies.has(enemy): hit_enemy(enemy, 1.0, Vector3.INF, -1.0, damage, companion.display_name())
		)
		if is_instance_valid(shadow_drill):
			shadow_drill.step = ShadowDrill.Step.ATTACK
			spawn_enemy("kobold", Vector3(0, 0, -0.9), false)
			notify("Practice Goblin summoned for 10 MP.")
		elif shadow_order_taught:
			notify("%s Shadow summoned  /  10 MP" % type.capitalize())
		else:
			shadow_order_taught = true
			notify(("%s summoned. Press A: attack the nearest foe, A again: come back." if xr_enabled else "%s summoned. Aim at a foe: Z attack, X regroup, C hold.") % type.capitalize())
		return true
	return false

func combat_stats() -> Node:
	return shadow_drill.stats if is_instance_valid(shadow_drill) else PlayerStats

func available_shadows() -> Array[String]:
	return shadow_extraction.practice_shadows if is_instance_valid(shadow_drill) else Progress.stored_shadow_types

func shadow_commands_available() -> bool:
	return room == "warren" or is_campaign_gate() or is_instance_valid(shadow_drill)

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
	if is_campaign_gate():
		var point: Vector3 = warren_gate.spawn_point(encounter.wave, slot, enemy_type)
		point.x += rng.randf_range(-0.5, 0.5)
		spawn_enemy(enemy_type, point, false).ready_at = now + 1.5
		return
	var lanes := [-6.0, 2.0, -2.0, 6.0]
	var x: float = lanes[slot % lanes.size()] + rng.randf_range(-0.8, 0.8)
	if enemy_type == gate_run.boss_id: x = 0.0  # the boss walks in down the middle
	var enemy := spawn_enemy(enemy_type, Vector3(x, 0.0, -9.0), false)
	enemy.apply_rank(GateRanks.multiplier(gate_rank, gate_red))
	enemy.ready_at = now + 1.5

func take_warren_shortcut(gate: Node3D, destination: Vector3) -> void:
	if gate != warren_gate or not is_instance_valid(gate) or menu_open or PlayerStats.dead:
		return
	player.place_at(destination)
	if is_instance_valid(companion):
		companion.global_position = destination + Vector3.LEFT * 0.65
		companion.velocity = Vector3.ZERO
		companion.set_order("Follow")

## VR has no Q/G/Z/X/C: A summons the shadow, then sends it at the nearest enemy, then calls it back.
func shadow_button() -> void:
	if not is_instance_valid(companion):
		summon_shadow()
		return
	if companion.order == "Attack":
		companion.set_order("Follow")
		notify("Shadow: come back")
		return
	var nearest: CharacterBody3D = null
	for enemy in enemies:
		if is_instance_valid(enemy) and enemy.state != "dying" and (nearest == null or flat_distance(enemy.global_position, player.global_position) < flat_distance(nearest.global_position, player.global_position)):
			nearest = enemy
	if nearest == null: notify("No enemy to attack yet.")
	else:
		companion.set_order("Attack", nearest)
		notify("Shadow: attack")

func warren_prompt() -> String:
	if not encounter.running:
		return "Walk through the portal to finish the campaign" if campaign_id() == "trial" else "Walk through the marked portal to return to the hub"
	if warren_gate.entered_wave < encounter.wave:
		if campaign_id() == "trial":
			return "Enter the trial arena and defeat the final roster"
		if campaign_id() == "nest":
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
			hit_enemy(best_enemy, arrow.multiplier, best_point, -1.0, arrow.base_damage)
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

## A level gained: the System notice (the old toast in the scripted playtest, which has no notice window).
func on_level_up(level: int) -> void:
	if OpeningDirector.scripted_run(): notify("LEVEL %d  /  +5 POINTS  /  HP RESTORED" % level)
	else: notices.push("level", {"from": level - 1, "to": level, "points": 5})
	audio.play_cue("reward")
	save_game()

## A save point: writes user://save.cfg (level-up, gate clear, job change, settings change, ARISE, quit to title).
## Nothing is written while the opening is still being played, and tests and scripted runs never write the real file.
func save_game() -> bool:
	if opening == null or not opening.tutorial_done:
		return false
	return SaveGame.write({"trial_offered": job_trial.offered, "tutorial_done": true, "settings": settings, "quest": combat_quest.to_dict()})

## CONTINUE loaded a save: home is rebuilt from it, and the day's loose ends (the daily quest, the gate
## alert, a gate roll, a run in progress) start clean.
func after_load(trial_offered: bool) -> void:
	job_trial.offered = trial_offered
	workout.active = false
	penalty.active = false
	awake_override = false
	gate_info = {}
	gate_red = false
	daily_quest.reset()
	gate_alert.reset()
	notices.reset()
	shadow_army.clear()
	test_modified = false
	change_room("hub")

## NEW GAME and the test panel's reset: everything back to a fresh start (settings are kept).
func reset_progress() -> void:
	combat_quest.setup("E")
	workout.active = false
	penalty.active = false
	PlayerStats.reset()
	Progress.reset()
	job_trial.offered = false
	shadow_army.clear()
	practice.configure(["goblin"], 1.0)
	awake_override = false
	test_modified = false
	gate_info = {}
	gate_red = false
	daily_quest.reset()
	gate_alert.reset()
	notices.reset()
	tips.reset()

## A red gate holds you in until its boss is dead (no exit portal, no Leave gate).
func sealed_gate() -> bool:
	return room == "warren" and gate_red and gate_run.running

## The hunter rank follows level (E 1, D 5, C 10, B 15, A 20, S 30), not the first gate clear.
func sync_rank() -> void:
	PlayerStats.set_rank("S" if "trial" in Progress.cleared_gates else GateRanks.rank_for_level(PlayerStats.level))

func finish_warren() -> void:
	var weapons_before: int = PlayerStats.owned_weapons.size()
	Progress.register_gate_clear("warren")
	if PlayerStats.owned_weapons.size() > weapons_before:
		notify("NEW WEAPONS IN THE ARMORY  /  Steel Dagger, Knight's Longsword")
	sync_rank()  # Rocky's clear sets rank D; the hunter rank follows level instead
	if combat_quest.record_gate(): quest_progress()  # placeholder for gate.gd until Samaii's gates land
	# One gate per completed Daily Quest: a cleared gate does not come back until the next one is done.
	Progress.portals_open = false
	gate_info = {}
	gate_red = false
	Progress.changed.emit()
	if gate_alert != null: gate_alert.reset()
	if OpeningDirector.scripted_run(): notify("GATE CLEARED  /  THE EXIT PORTAL IS OPEN")
	else: notices.push("gate", {})
	audio.play_cue("reward")
	open_exit_portal()
	save_game()

## The exit portal after a gate's boss or the trial's last second: stand in it for 1 s (or press A) to go home.
func open_exit_portal() -> void:
	if is_instance_valid(world) and world.has_method("open_exit"):
		var exit_area: Area3D = world.open_exit()
		if exit_area == null:
			return
		exit_area.collision_mask = 4
		exit_area.body_entered.connect(func(body: Node3D): if body == player: leave_by_exit.call_deferred())
		exit_node = exit_area
		exit_inside = 0.0

## In a gate's room or the trial arena.
func in_gate_room() -> bool:
	return room == "warren" or room == "trial" or is_campaign_gate()

## The job-change alert: the QUEST notice, and the special gate takes the place of any gate at home.
func announce_job_change() -> void:
	if OpeningDirector.scripted_run(): notify("QUEST  /  JOB CHANGE  /  A trial awaits. Survive.")
	else: notices.push("job_change", {})
	audio.play_cue("warning")
	if is_instance_valid(gate):
		gate.queue_free()  # the day's ordinary gate waits (its roll is kept in gate_info)
		gate = null
	spawn_gate()

## One trial wave begins.
func announce_trial_wave(index: int, title: String) -> void:
	notify("JOB CHANGE TRIAL  /  %s" % title)
	audio.play_cue("warning")

## A trial enemy walks out of the dark at the far end, like a gate's.
func spawn_trial_enemy(enemy_type: String, slot: int) -> void:
	var lanes := [-6.0, 2.0, -2.0, 6.0]
	var x: float = lanes[slot % lanes.size()] + rng.randf_range(-0.8, 0.8)
	var enemy := spawn_enemy(enemy_type, Vector3(x, 0.0, -9.0), false)
	enemy.apply_rank(JobTrial.MULTIPLIER)
	enemy.ready_at = now + 1.5

## The 90 s are up: whoever is left falls, the job is given, JOB ACQUIRED shows and the exit opens.
func finish_trial() -> void:
	clear_enemies()
	Progress.set_job(JobTrial.JOB, JobTrial.TITLE)  # unlocks ARISE
	if OpeningDirector.scripted_run(): notify("JOB ACQUIRED  /  Job: %s  /  Title: %s" % [JobTrial.JOB, JobTrial.TITLE])
	else: notices.push("job_acquired", {})
	notify("THE EXIT PORTAL IS OPEN")
	audio.play_cue("reward")
	open_exit_portal()
	save_game()

## The open exit portal: standing in it for 1 s takes you home even if you were already inside when it opened.
func update_exit(delta: float) -> void:
	if not is_instance_valid(exit_node) or not in_gate_room():
		return
	if exit_contains_player():
		exit_inside += delta
		if exit_inside >= EXIT_STAY:
			exit_node = null
			leave_by_exit()
	else:
		exit_inside = 0.0

func exit_contains_player() -> bool:
	if not is_instance_valid(exit_node):
		return false
	return player in exit_node.get_overlapping_bodies() or flat_distance(exit_node.global_position, player.global_position) <= 1.0

## A within 2.5 m of the open exit goes home.
func exit_in_reach() -> bool:
	return in_gate_room() and is_instance_valid(exit_node) and flat_distance(exit_node.global_position, player.global_position) <= GatePortal.ENTER_RANGE

func flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

## The gate opens on your wall (or 2 m ahead) once the alert's OK is pressed, and stays for the hub.
## The gate board is offered at home while no gate is open (and no gate run or trial is waiting).
## After the wake, the day's first gate opens by itself at your rank (the board in pause offers others).
func auto_gate() -> void:
	if Progress.workout_state == "available" and can_choose_gate():
		choose_gate(GateRanks.rank_for_level(PlayerStats.level))

func can_choose_gate() -> bool:
	return room == "hub" and not Progress.portals_open and not is_instance_valid(gate) and not job_trial.pending()

## Opens the picked gate on the wall: its rank, and the usual red-gate roll from rank C.
func choose_gate(rank: String) -> void:
	if not can_choose_gate():
		return
	gate_info = {"rank": rank, "red": GateRanks.roll_red(rng, rank), "announced": false}
	gate_rest = -1.0
	set_menu("")
	Progress.portals_open = true
	Progress.changed.emit()

func spawn_gate() -> void:
	var trial := job_trial.pending()
	if room != "hub" or not (Progress.portals_open or trial) or is_instance_valid(gate):
		return
	var walls: Array = room_walls_override if room_walls_override != null else (room_scan.walls() if room_scan != null else [])
	var area: PackedVector3Array = play_area_override if play_area_override != null else play_area()
	var info := {"rank": "C", "red": false} if trial else current_gate()  # the trial gate is a rank C size, red rim, gold core
	gate = GatePortal.new()
	gate.rank = info["rank"]
	gate.red = info["red"]
	gate.trial = trial
	world.add_child(gate)
	gate.global_transform = GatePlacer.place(player.camera.global_transform, walls, area, hub_start)
	gate.entered.connect(begin_gate_entry)
	if not trial: announce_red_gate(info)

## The gate of this Daily Quest: its rank follows the level, and from rank C up one in five is red.
func current_gate() -> Dictionary:
	if gate_info.is_empty():
		var rank := GateRanks.rank_for_level(PlayerStats.level)
		gate_info = {"rank": rank, "red": GateRanks.roll_red(rng, rank), "announced": false}
	return gate_info

func announce_red_gate(info: Dictionary) -> void:
	if not info["red"] or info.get("announced", false):
		return
	info["announced"] = true
	if OpeningDirector.scripted_run(): notify("ALERT  /  RED GATE  /  %s" % GateRanks.RED_NOTICE)
	else: notices.push("red_gate", {})

func remove_gate() -> void:
	if is_instance_valid(gate):
		gate.queue_free()
	gate = null
	if room != "warren":
		gate_info = {}

## The headset's play-area bounds in world space (empty on the desktop or when there are none).
func play_area() -> PackedVector3Array:
	var out := PackedVector3Array()
	if not xr_enabled or XRServer.primary_interface == null or not is_instance_valid(player.origin):
		return out
	for p: Vector3 in XRServer.primary_interface.get_play_area():
		out.append(player.origin.global_transform * p)
	return out

func gate_can_enter() -> bool:
	return room == "hub" and is_instance_valid(gate) and not gate.entering and gate_transition == null and not menu_open and not gate_alert.showing()

## Every frame: walking through the gate, and the Press A to enter tip the first time you are close.
func update_gate(_delta: float) -> void:
	if not is_instance_valid(gate) or room != "hub":
		return
	if not gate_can_enter():
		gate.track(player.camera.global_position)
		return
	gate.update(player.camera.global_position)
	if gate.near(player.global_position):
		tips.show_tip("enter", "Press A to enter")

## Stepping in: the swirl fills the view in 0.6 s of real time, then the warren, then a 0.4 s fade-in.
func begin_gate_entry() -> void:
	if gate_transition != null:
		return
	tips.done("enter")
	gate_transition = GateTransition.new()
	var destination := "trial" if (is_instance_valid(gate) and gate.trial) else ("c_" + str(gate_info["campaign"]) if gate_info.has("campaign") else "warren")
	gate_transition.on_swirl_done = func(): change_room(destination)
	gate_transition.tree_exited.connect(func(): gate_transition = null)
	player.camera.add_child(gate_transition)

## Samaii's campaign gates (Goblin Warren, Kasaka's Nest, Final Rank Challenge) play in rooms of their own,
## "c_<id>", next to the ranked gates ("warren") and the job trial ("trial").
func is_campaign_gate() -> bool:
	return room.begins_with("c_")

func campaign_id() -> String:
	return room.trim_prefix("c_") if is_campaign_gate() else ""

func gate_title() -> String:
	return (Campaign.GATES[campaign_id()].name if is_campaign_gate() else GateRanks.gate_name(gate_rank)).to_upper()

func finish_gate() -> void:
	if not is_campaign_gate() or world.exit_portal.active:
		return
	var id := campaign_id()
	var weapons_before: Array[String] = PlayerStats.owned_weapons.duplicate()
	Progress.register_gate_clear(id)
	sync_rank()
	if combat_quest.record_gate(): quest_progress()
	var rewards := PackedStringArray()
	for weapon_id: String in Weapons.WARREN_REWARDS:
		if PlayerStats.owns_weapon(weapon_id) and weapon_id not in weapons_before:
			rewards.append(Weapons.find(weapon_id).display_name)
	var next: String = "" if "trial" in Progress.cleared_gates else Campaign.GATES[Campaign.next_gate(Progress)].name
	warren_recap.show_clear(PlayerStats.rank, rewards, next)
	ui.toast_left = 0.0
	Progress.portals_open = false
	gate_info = {}
	Progress.changed.emit()
	if gate_alert != null: gate_alert.reset()
	audio.play_cue("reward")
	open_exit_portal()
	var sign := World.label(world.exit_portal, "FINISH TRIAL" if id == "trial" else "EXIT TO HUB", Vector3(0, 2.5, 0.5), 32, Color("b0deff"))
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.pixel_size = 0.008
	save_game()

func gate_status(id: String) -> String:
	return Campaign.lock_hint(id) if not Campaign.unlocked(id, Progress) else ""

## Straight in (tests and the flat page's fallback). The gate board goes through choose_campaign.
func enter_gate(id: String) -> void:
	if room != "hub" or not Campaign.GATES.has(id):
		return
	if not Campaign.unlocked(id, Progress):
		notify(Campaign.lock_hint(id))
		return
	change_room("c_" + id)

## Picked on the gate board: the campaign gate opens on your wall like a ranked one.
func choose_campaign(id: String) -> void:
	if not can_choose_gate() or not Campaign.GATES.has(id):
		return
	if not Campaign.unlocked(id, Progress):
		notify(Campaign.lock_hint(id))
		return
	gate_info = {"rank": Campaign.GATES[id].rank, "red": false, "announced": false, "campaign": id}
	gate_rest = -1.0
	set_menu("")
	Progress.portals_open = true
	Progress.changed.emit()

func leave_cleared_gate(id: String) -> void:
	if id != campaign_id() or id not in Progress.cleared_gates:
		return
	change_room("hub")
	if id == "trial":
		set_menu("victory")

## The exit portal: home, or the victory page after the Final Rank Challenge.
func leave_by_exit() -> void:
	if is_campaign_gate(): leave_cleared_gate(campaign_id())
	else: change_room("hub")

## A shadow's news: its own line on the computer, the floating notice in VR.
func shadow_say(message: String) -> void:
	if xr_enabled: notify(message)
	else: ui.notify_shadow(message)

func _on_hub_portal_entered(body: Node3D) -> void:
	if body == player and room == "hub" and Progress.portals_open and not menu_open:
		change_room.call_deferred("c_" + str(gate_info["campaign"]) if gate_info.has("campaign") else "warren")

## True when the player's weapon (guard to tip) touches the enemy's weapon (butt to tip).
func xr_blade_contact(enemy: CharacterBody3D) -> bool:
	var pair := Geometry3D.get_closest_points_between_segments(player.weapon.global_position, player.blade_position, enemy.blade_base(), enemy.blade_tip())
	return pair[0].distance_to(pair[1]) < PARRY_CONTACT

## An XR block (grip held as the swing lands) counts when the dagger is between the enemy and the head, within 0.6 m of the head.
## No exact contact with the enemy's weapon is asked for: a seated player cannot judge where it is.
## HP and MP to full (Rocky's full_heal is HP only; the Mana Bow spends MP and there are no potions).
func refill() -> void:
	PlayerStats.mp = PlayerStats.max_mp()
	PlayerStats.full_heal()

## The shield is cyan only when the block would really count: the same test resolve_attack uses, against
## the enemy that is winding up (or the nearest one while nobody is).
func update_shield_covers() -> void:
	var threat: CharacterBody3D = null
	var best := INF
	for enemy in enemies:
		if not is_instance_valid(enemy) or enemy.state == "dying": continue
		var d: float = enemy.global_position.distance_to(player.camera.global_position) - (1000.0 if enemy.state == "windup" else 0.0)
		if d < best:
			best = d
			threat = enemy
	player.shield_covers = threat != null and player.is_blocking and (xr_block_covers(threat) if xr_enabled else faces_enemy(threat))

func xr_block_covers(enemy: CharacterBody3D) -> bool:
	if not player.armed:
		return false
	var head: Vector3 = player.camera.global_position
	var near := Geometry3D.get_closest_point_to_segment(head, player.weapon.global_position, player.reach_tip())
	if near.distance_to(head) > XR_BLOCK_RANGE:
		return false
	return (near - head).dot(enemy.global_position + Vector3(0, 1, 0) - head) > 0.0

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
		if not player.armed:
			break
		if not is_instance_valid(enemy) or enemy.state == "dying":
			continue
		if enemy.state == "windup" and xr_blade_contact(enemy):
			enemy.attempts.append(now)
			if player.xr_grip and player.right_speed >= 2.0 and now >= enemy.impact_at - PlayerStats.parry_window(Progress.is_mastered(enemy.definition.id)) and now <= enemy.impact_at:
				enemy.parried = true
		var key: int = enemy.get_instance_id()
		if (is_campaign_gate() or room in ["penalty", "warren", "trial", "tutorial", "practice", "training"]) and player.right_speed > 1.5 and now >= float(next_hit_at.get(key, -1.0)):
			# Rocky's blade sweep against the body capsule, or (seated, short reach) the blade passing within 0.5 m of the chest.
			var contact := blade_body_contact(enemy)
			if not contact.is_finite():
				var chest: Vector3 = enemy.global_position + Vector3(0, 1, 0)
				var closest := Geometry3D.get_closest_point_to_segment(chest, player.weapon.global_position, player.reach_tip())
				if closest.distance_to(chest) < 0.5: contact = closest
			if contact.is_finite():
				next_hit_at[key] = now + XR_HIT_COOLDOWN
				var swing := Rules.vr_swing(player.right_speed)
				hit_enemy(enemy, swing, contact)
				player.buzz(player.right, clampf(0.3 + 0.45 * swing, 0.3, 0.85), 0.06)
	lunge_samples.append({"time": now, "position": player.camera.position})
	while not lunge_samples.is_empty() and now - float(lunge_samples[0].time) > 0.2:
		lunge_samples.pop_front()
	if not workout.active and not lunge_samples.is_empty() and player.xr_held(true) > 0.6:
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
			else: notify("Enter the Penalty Zone first.")
		"mastery":
			start_training(["goblin"], 1.0)
			for i in range(9): practice.record(-100 - i, "Perfect." if i < 6 else "Too late.")
			notify("6 Perfect / 3 late. Parry the next attack to earn mastery.")
		"simulate_squat", "simulate_punch": replay_gesture(command == "simulate_squat")
		"reset":
			reset_progress()
			change_room("hub")
			opening.show_title()
			notify("Fresh session. All progress reset.")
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
	notify("Replayed XR %s through the shared gesture detector.%s" % ["squat" if squat else "punch", "" if workout.active else " Begin a workout to count reps."])

## Rocky's 1280x720 panel only redraws while it is on screen.
func sync_xr_view() -> void:
	if xr_view == null or xr_panel == null: return
	xr_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if xr_panel.visible else SubViewport.UPDATE_DISABLED

func setup_xr_ui() -> void:
	xr_view = SubViewport.new()
	xr_view.size = Vector2i(1280, 720)
	xr_view.transparent_bg = true
	xr_view.gui_embed_subwindows = true
	xr_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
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
	if not menu_open or not player.hand_available():
		return
	var aim: Node3D = player.pointer_aim()
	var start: Vector3 = xr_panel.to_local(aim.global_position)
	var end: Vector3 = xr_panel.to_local(aim.to_global(Vector3(0, 0, -5)))
	var direction := end - start
	if absf(direction.z) < 0.00001: return
	var fraction := -start.z / direction.z
	var point := start + direction * fraction
	var poke_point: Vector3 = xr_panel.to_local(player.poke_point())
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
	var pressed: bool = player.xr_float("trigger_value", player.pointer_hand_is_left()) > 0.6 or poke
	if pressed != xr_pressed: send_xr_click(uv, pressed)
	xr_pressed = pressed
	var scroll: float = player.turn_vector().y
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
