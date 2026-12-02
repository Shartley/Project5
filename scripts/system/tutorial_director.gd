class_name TutorialDirector
extends Node
## The tutorial hall and the practice dungeon that open the game.
##
## Phase "lessons" (room "tutorial"): six lessons, each by its own action and strictly in order.
## Floor rings mark them (gold now, green done, blue not yet): 1 select on the panel, 2 walk to the
## next ring, 3 grab the dagger, 4 hit the dummy 3 times then block its swing, 5 dodge a slow orb,
## 6 pause, then open Status. Phase "gate": the E gate at the end of the hall; walking in or A goes
## to practice (`hall_left`). Phase "practice" (room "practice"): 3 slow goblins (0.6 x speed,
## 0.5 x damage, the same parry window). Phase "notified": the System NOTIFICATION; DECLINE answers
## with the refusal line and offers again, ACCEPT fades to white over FADE_TIME and emits `finished`.
##
## Everything runs on real time (SystemWindow.real_delta), so first-time slow motion never stretches
## a hold; a pause (menu open, or tracking lost in XR) freezes it all.
## A System window with the standard contract: priority 26, interactive for lesson 1 and the offer.

signal hall_left
signal finished

const LESSONS := 6
const TEXTS := [
	"Point at this window and pull the trigger.",
	"Walk to the next ring.",
	"Grab the dagger.",
	"Hit the dummy. Then block its swing.",
	"Dodge the orb.",
	"Pause, then open Status.",
]
const GATE_TEXT := "Walk into the gate."
const HITS_NEEDED := 3
const DUMMY_WINDUP := 1.5
const ORB_SPEED := 1.5
const ORB_DODGE := 0.25
const ORB_DISTANCE := 6.0
const ORB_DELAY := 1.5
const PICKUP_RANGE := 0.7
const DESKTOP_PICKUP_RANGE := 1.8
const GOBLIN_SPEED := 0.6
const GOBLIN_DAMAGE := 0.5
const GOBLIN := "res://resources/enemies/goblin.tres"
const REFUSAL_TIME := 2.2
const FADE_TIME := 1.2
const FAR_LIMIT := 1.0e8

var game: Node
var window: LessonWindow
var note: NotificationWindow
## "" (not in the tutorial or the practice), "lessons", "gate", "practice" or "notified".
var phase := ""
## 1..6, then 7 once every lesson is done.
var lesson := 1
var hits := 0
var blocks := 0
var dummy: CharacterBody3D
var goblins: Array = []
var gate: GatePortal
var orb: MeshInstance3D
var orbs_dodged := 0
var orbs_missed := 0
## 0..1 white fade after ACCEPT.
var fade := 0.0
var paused_seen := false

var _shown := 0
var _note := ""  # "", offer, declining, refusal, reoffer, fading, done
var _note_t := 0.0
var _orb_delay := 0.0
var _orb_velocity := Vector3.ZERO
var _orb_min := INF
var _was_paused := false
var _fade_quad: MeshInstance3D
var _transition: GateTransition


func _ready() -> void:
	window = LessonWindow.new()
	window.name = "LessonWindow"
	add_child(window)
	window.selected.connect(func(): complete(1))
	window.chime = func(): game.audio.play_cue("system_chime", window.global_position)
	note = NotificationWindow.new()
	note.name = "NotificationWindow"
	add_child(note)
	note.accepted.connect(accept)
	note.declined.connect(decline)
	note.chime = func(): game.audio.play_cue("system_chime", note.global_position)


func _process(_delta: float) -> void:
	advance(SystemWindow.real_delta())


func _exit_tree() -> void:
	if phase != "":
		_restore()


# ---- The System window contract (see SystemWindows) ----------------------------------------------

func window_node() -> SystemWindow:
	return note if phase == "notified" else window


func priority() -> int:
	return 26


func interactive() -> bool:
	if game.menu_open:
		return false
	if phase == "lessons" and lesson == 1 and _shown == 1:
		return window.state == "opening" or window.state == "open"
	return phase == "notified" and _note == "offer" and (note.state == "opening" or note.state == "open")


func on_accept() -> void:
	if phase == "notified":
		accept()
	elif phase == "lessons" and lesson == 1 and window.state == "open":
		complete(1)


func on_cancel() -> bool:
	return false


func blocks_notices() -> bool:
	return false


func swallows_input() -> bool:
	return false


## Left clicks go to the window while it is the one to press (a click must never swing the sword
## then). True = consumed.
func handle_desktop_click(screen_pos: Vector2, pressed: bool) -> bool:
	var w := window_node()
	if not interactive():
		return false
	if w.state == "open":
		game.windows.pointer.desktop_click(w, game.player.camera, screen_pos, pressed)
	return true


# ---- Rooms ----------------------------------------------------------------------------------------

## main.change_room tells the director every room change.
func on_room(kind: String) -> void:
	if kind == "tutorial":
		start_lessons()
	elif kind == "practice":
		start_practice()
	elif phase != "":
		stop()


func start_lessons() -> void:
	stop()
	phase = "lessons"
	lesson = 1
	hits = 0
	blocks = 0
	paused_seen = false
	_shown = 0
	_was_paused = false
	_set_floor(1.0)
	game.player.set_armed(false)
	game.world.set_ring_states(0)
	game.world.set_dagger_visible(false)


func start_practice() -> void:
	stop()
	phase = "practice"
	_note = ""
	_shown = 0
	_set_floor(1.0)
	game.player.set_armed(true)
	_make_fade()
	goblins.clear()
	var def: Resource = load(GOBLIN).duplicate()
	def.speed = def.speed * GOBLIN_SPEED
	def.damage = def.damage * GOBLIN_DAMAGE
	for i in range(game.world.goblin_spots.size()):
		var g: CharacterBody3D = preload("res://scripts/test_enemy.gd").new()
		game.world.add_child(g)
		g.setup(def, false)
		g.position = game.world.goblin_spots[i]
		g.look_at(Vector3(0, 0, 4.0), Vector3.UP)
		g.ready_at = game.now + 2.0 + 0.6 * i
		game.enemies.append(g)
		goblins.append(g)


## Leaves the tutorial and the practice: HP, the dagger, the overlays and the windows go back to normal.
func stop() -> void:
	_restore()
	phase = ""
	_note = ""
	_shown = 0
	goblins.clear()
	dummy = null
	gate = null
	orb = null
	_transition = null
	if window:
		game.windows.release_pointer()
		for w in [window, note]:
			w.close()
			w.tick(w.BLINK_OUT + 0.1, game.player.camera.global_transform)


## The PlayerStats autoload, looked up by path so this class compiles in --script test runs.
func _set_floor(value: float) -> void:
	var stats: Node = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("PlayerStats")
	if stats:
		stats.hp_floor = value


func _restore() -> void:
	_set_floor(0.0)
	if is_instance_valid(game) and is_instance_valid(game.player):
		game.player.set_armed(true)
	if is_instance_valid(_fade_quad):
		_fade_quad.queue_free()
	_fade_quad = null
	fade = 0.0


# ---- The platform's words -----------------------------------------------------------------------------

## The lesson's main line for the device in use (the computer has no trigger to pull).
func text_for(n: int) -> String:
	if n == 1 and not game.xr_enabled:
		return "Click SELECT on this window."
	return TEXTS[n - 1]


## The lesson's hint lines for the device in use.
func hints_for(n: int) -> Array:
	if not game.xr_enabled:
		return [["Click SELECT, or press E"], ["WASD to walk, mouse to look"], ["Walk up and press E"],
			["Left click swings, hold right click to block"], ["Space or A / D to dodge"], ["Esc to pause, then Tab for Status"]][n - 1]
	var one: bool = game.player.one_controller()
	var hands: bool = hands_active()
	var out: Array = []
	match n:
		1:
			out.append(("Trigger" if not one else "Trigger on your controller") if not hands else "Pinch your index and thumb.")
		2:
			out.append("Stick, or walk for real" if not hands else "Walk, or pinch at the floor to teleport")
		3:
			out.append("Grip to pick up, or press A" if not hands else "Close your hand or pinch on it")
		4:
			out.append("Swing to hit. Hold grip to block." if not hands else "Swing to hit. Close your hand to block.")
		5:
			out.append("Lean, duck or teleport aside")
		6:
			out.append("Hold B to pause, then tap B for Status" if not hands else "Palm up, pinch and hold to pause; then palm up and pinch for Status")
	return out


## Hand tracking is on and the hands are in use (the rig's is_hands_active).
func hands_active() -> bool:
	return game.settings.hands == "on" and game.player.is_hands_active()


## A lesson panel is on screen (opening or open).
func panel_showing() -> bool:
	return window != null and (window.state == "opening" or window.state == "open")


## The flat HUD line for the desktop and the browser.
func hint() -> String:
	match phase:
		"lessons":
			return "TRAINING  %d / 6\n%s" % [mini(lesson, 6), (hints_for(mini(lesson, 6)) + [""])[0]]
		"gate":
			return "TRAINING COMPLETE\nWalk into the gate" + ("" if game.xr_enabled else ", or press E")
		"practice":
			return "PRACTICE DUNGEON\n%d GOBLINS LEFT" % _goblins_left()
	return ""


func _goblins_left() -> int:
	var n := 0
	for g in goblins:
		if is_instance_valid(g) and g.state != "dying":
			n += 1
	return n


# ---- Frame -----------------------------------------------------------------------------------------

func advance(delta: float) -> void:
	if phase == "" or delta <= 0.0:
		return
	if _paused():
		_was_paused = true
		return
	_was_paused = false
	_sync_panel()
	match phase:
		"lessons":
			_advance_lessons(delta)
		"gate":
			_advance_gate(delta)
		"practice":
			if _goblins_left() == 0:
				_begin_note()
		"notified":
			_advance_note(delta)
	if _fade_quad:
		_set_alpha(_fade_quad, fade)


func _paused() -> bool:
	return game.menu_open or (game.xr_enabled and not game.player.valid_tracking)


## The panel shows the current lesson: the old one folds away first, then the next blinks in.
func _sync_panel() -> void:
	var want := 0
	if phase == "lessons":
		want = lesson
	elif phase == "gate":
		want = 7
	if want == _shown:
		return
	if window.state == "opening" or window.state == "open":
		game.windows.release_pointer()
		window.close()
		return
	if window.state != "closed":
		return
	_shown = want
	if want == 0:
		return
	if want == 7:
		window.show_lesson("TRAINING COMPLETE", GATE_TEXT, ["Or press A when close" if game.xr_enabled else "Or press E when close"], false)
	else:
		window.show_lesson("TRAINING · %d / %d" % [want, LESSONS], text_for(want), hints_for(want), want == 1)
	window.follow_up_deg = 6.0 if game.xr_enabled else 0.0
	window.follow_left_deg = 0.0
	window.follow_distance = Follow.distance_for(game.xr_enabled)
	window.open(game.player.camera.global_transform)


func _head() -> Vector3:
	return game.player.camera.global_position


# ---- The lessons -----------------------------------------------------------------------------------

## Finishes lesson `n`. Only the current lesson can finish, so the order always holds.
func complete(n: int) -> bool:
	if phase != "lessons" or n != lesson or n > LESSONS:
		return false
	lesson += 1
	game.world.set_ring_states(lesson - 1)
	if game.audio:
		game.audio.play_cue("good")
	_enter_lesson()
	return true


func _enter_lesson() -> void:
	match lesson:
		2:
			if game.xr_enabled and game.tips:
				game.tips.show_tip("move", "Push the stick up or down to walk" if game.player.one_controller() else TipDirector.TIPS[0][1])
				game.tips.show_tip("turn", "Flick the stick sideways to turn")
				game.tips.show_tip("teleport", "Hold the grip and push the stick forward to teleport" if game.player.one_controller() else "Push the turn stick forward to aim a teleport, let go to go")
		3:
			if game.tips:
				for id in ["move", "turn", "teleport"]:
					game.tips.done(id)
			game.world.set_dagger_visible(true)
			if game.tips:
				game.tips.show_tip("grip", TipDirector.TIPS[2][1] if game.xr_enabled else "Press E to pick up", true)
		4:
			game.world.set_dagger_visible(false)
			_spawn_dummy()
		5:
			_remove_dummy()
			_orb_delay = ORB_DELAY
			if game.tips:
				game.tips.show_tip("dodge", TipDirector.TIPS[3][1] if game.xr_enabled else "Space, or step aside, to dodge")
		6:
			paused_seen = game.menu_open and game.ui.page == "pause"
			if game.tips:
				game.tips.done("dodge")
		7:
			_open_gate()


func _advance_lessons(delta: float) -> void:
	_recover_position()
	match lesson:
		2:
			var d: Vector3 = _head() - game.world.ring_centers[1]
			if Vector2(d.x, d.z).length() <= game.world.RING_RADIUS:
				complete(2)
		3:
			_poll_pickup()
		5:
			_advance_orb(delta)


## A player who somehow ends up outside the hall is put back on the current lesson's ring.
func _recover_position() -> void:
	var p := _head()
	var wb = game.world
	if absf(p.x) > wb.HALL_HALF_WIDTH + 0.5 or p.z > wb.HALL_FRONT + 0.5 or p.z < wb.HALL_END - 0.5:
		game.player.place_at(wb.ring_centers[mini(lesson, LESSONS) - 1] + Vector3(0, 0.05, 0))


## Gripping with a hand within reach of the dagger on the floor arms the player.
func try_pickup(hand_position: Vector3, gripping: bool) -> bool:
	var pickup: Node3D = game.world.dagger_pickup
	if phase != "lessons" or lesson != 3 or game.player.armed or not gripping or pickup == null or not pickup.visible:
		return false
	if hand_position.distance_to(pickup.global_position) > PICKUP_RANGE:
		return false
	_take_dagger(pickup)
	return true


func _take_dagger(pickup: Node3D) -> void:
	game.player.set_armed(true)
	game.world.set_dagger_visible(false)
	if game.tips:
		game.tips.done("grip")
	if game.audio:
		game.audio.play_cue("good", pickup.global_position)
	complete(3)


func _poll_pickup() -> void:
	if game.player.armed:
		return
	var p: Node = game.player
	if game.xr_enabled:
		if p.valid_tracking:
			for left_hand in [false, true]:
				if not (p.left_valid if left_hand else p.right_valid):
					continue
				var gripping: bool = p.xr_float("grip_value", left_hand) > 0.6
				if p.hands_active:
					gripping = gripping or bool(p.hand_state["left" if left_hand else "right"].pinch)
				try_pickup(p.grip_node(left_hand).global_position, gripping)
	elif Input.is_action_just_pressed("interact"):
		desktop_pickup()


## E next to the dagger (desktop).
func desktop_pickup() -> bool:
	var pickup: Node3D = game.world.dagger_pickup
	if phase != "lessons" or lesson != 3 or game.player.armed or pickup == null or not pickup.visible:
		return false
	var flat: Vector3 = game.player.global_position
	flat.y = pickup.global_position.y
	if flat.distance_to(pickup.global_position) > DESKTOP_PICKUP_RANGE:
		return false
	_take_dagger(pickup)
	return true


# Lesson 4: the dummy

func _spawn_dummy() -> void:
	var def := EnemyDefinition.new()
	def.id = "dummy"
	def.display_name = "Training Dummy"
	def.health = 99999.0
	def.damage = 0.0
	def.armor = 0.0
	def.speed = 0.0
	def.reach = 1.8
	def.windup = DUMMY_WINDUP
	def.color = Color("6e5233")
	def.base_xp = 0
	dummy = preload("res://scripts/test_enemy.gd").new()
	game.world.add_child(dummy)
	dummy.setup(def, false)
	dummy.position = game.world.ring_centers[3]
	dummy.ready_at = game.now + FAR_LIMIT
	hits = 0
	blocks = 0
	game.enemies.append(dummy)


func _remove_dummy() -> void:
	if is_instance_valid(dummy):
		game.enemies.erase(dummy)
		dummy.state = "approach"
		dummy.ready_at = game.now + FAR_LIMIT
		dummy.warning.visible = false


## main.hit_enemy calls this for every landed hit.
func on_player_hit(enemy: Node) -> void:
	if phase != "lessons" or lesson != 4 or enemy != dummy or hits >= HITS_NEEDED:
		return
	hits += 1
	if hits >= HITS_NEEDED:
		dummy.ready_at = game.now + 0.6  # now it swings back, slowly


## main.resolve_attack calls this for every attack that lands or is answered.
func on_attack_resolved(enemy: Node, blocked: bool, perfect: bool) -> void:
	if phase != "lessons" or lesson != 4 or enemy != dummy or hits < HITS_NEEDED:
		return
	if blocked or perfect:
		blocks += 1
		complete(4)


# Lesson 5: the orb

func _advance_orb(delta: float) -> void:
	if orb == null:
		_orb_delay -= delta
		if _orb_delay <= 0.0:
			_launch_orb()
		return
	orb.global_position += _orb_velocity * delta
	var to_head := _head() - orb.global_position
	_orb_min = minf(_orb_min, to_head.length())
	if to_head.dot(_orb_velocity) < 0.0:  # the orb is past the head
		orb.queue_free()
		orb = null
		if _orb_min >= ORB_DODGE:
			orbs_dodged += 1
			complete(5)
		else:
			orbs_missed += 1
			_orb_delay = 1.0
			if game.audio:
				game.audio.play_cue("warning")


## A slow red orb from ORB_DISTANCE away (less if a wall is in the way), aimed at the head.
func _launch_orb() -> void:
	var head := _head()
	var forward: Vector3 = -game.player.camera.global_basis.z
	forward.y = 0.0
	forward = forward.normalized() if forward.length() > 0.01 else Vector3.FORWARD
	var distance := ORB_DISTANCE
	if game.player.is_inside_tree():
		var query := PhysicsRayQueryParameters3D.create(head, head + forward * ORB_DISTANCE, 1)
		var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			distance = maxf(2.0, head.distance_to(hit.position) - 0.4)
	orb = MeshInstance3D.new()
	orb.name = "Orb"
	var ball := SphereMesh.new()
	ball.radius = 0.12
	ball.height = 0.24
	orb.mesh = ball
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("ff3a30")
	orb.material_override = mat
	orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.world.add_child(orb)
	orb.global_position = head + forward * distance
	_orb_velocity = (head - orb.global_position).normalized() * ORB_SPEED
	_orb_min = INF
	if game.audio:
		game.audio.play_cue("warning", orb.global_position)


# Lesson 6: pause, then Status

## main.set_menu tells the director every page.
func on_menu_changed(id: String) -> void:
	if phase != "lessons" or lesson != 6:
		return
	if id == "pause":
		paused_seen = true
	elif id == "stats" and paused_seen:
		complete(6)


# ---- The gate ----------------------------------------------------------------------------------------

func _open_gate() -> void:
	phase = "gate"
	gate = GatePortal.new()
	gate.rank = "E"
	game.world.add_child(gate)
	gate.position = Vector3(0, gate.size_m().y * 0.5 + 0.1, game.world.GATE_Z)  # the gate's origin is its centre
	gate.entered.connect(_begin_exit)
	if game.audio:
		game.audio.play_cue("reward")


func _advance_gate(_delta: float) -> void:
	if not is_instance_valid(gate) or _transition != null:
		return
	if game.menu_open:
		gate.track(_head())
		return
	gate.update(_head())
	if game.xr_enabled and gate.near(game.player.global_position) and game.tips:
		game.tips.show_tip("enter", "Press A to enter")


## A (or E) within the gate's reach. True when it went in.
func press_a() -> bool:
	if phase != "gate" or not is_instance_valid(gate) or _transition != null or game.menu_open:
		return false
	return gate.try_enter_by_button(game.player.global_position)


## Stepping in: the swirl fills the view in 0.6 s, then practice.
func _begin_exit() -> void:
	if _transition != null:
		return
	if game.tips:
		game.tips.done("enter")
	_transition = GateTransition.new()
	_transition.on_swirl_done = func(): hall_left.emit()
	_transition.tree_exited.connect(func(): _transition = null)
	game.player.camera.add_child(_transition)


# ---- The notification ----------------------------------------------------------------------------------

func _begin_note() -> void:
	phase = "notified"
	_note = "offer"
	_open_offer()


func _open_offer() -> void:
	note.follow_up_deg = 0.0
	note.follow_left_deg = 0.0
	note.follow_distance = Follow.distance_for(game.xr_enabled)
	note.show_offer()
	note.open(game.player.camera.global_transform)
	if game.xr_enabled and game.tips:
		game.tips.show_tip("select", TipDirector.TIPS[1][1])


func _advance_note(delta: float) -> void:
	match _note:
		"declining":
			if note.state == "closed":
				note.show_refusal()
				note.open(game.player.camera.global_transform)
				_note = "refusal"
				_note_t = 0.0
		"refusal":
			if note.state == "open":
				_note_t += delta
				if _note_t >= REFUSAL_TIME:
					note.close()
					_note = "reoffer"
		"reoffer":
			if note.state == "closed":
				_open_offer()
				_note = "offer"
		"fading":
			_note_t += delta
			fade = minf(1.0, _note_t / FADE_TIME)
			if _note_t >= FADE_TIME:
				_note = "done"
				finished.emit()


## DECLINE: the offer folds away, the refusal line blinks in, then the same offer again.
func decline() -> void:
	if phase != "notified" or _note != "offer":
		return
	_note = "declining"
	game.windows.release_pointer()
	note.close()


## ACCEPT: the window folds away and everything turns white over FADE_TIME.
func accept() -> void:
	if phase != "notified" or _note != "offer":
		return
	_note = "fading"
	_note_t = 0.0
	if game.tips:
		game.tips.done("select")
	game.windows.release_pointer()
	note.close()


func _make_fade() -> void:
	if is_instance_valid(_fade_quad):
		_fade_quad.queue_free()
	var quad := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2(4, 4)
	quad.mesh = mesh
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.no_depth_test = true
	m.render_priority = 100
	m.albedo_color = Color(1, 1, 1, 0.0)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material_override = m
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	quad.visible = false
	game.player.camera.add_child(quad)
	quad.position = Vector3(0, 0, -0.2)
	_fade_quad = quad


func _set_alpha(quad: MeshInstance3D, alpha: float) -> void:
	if not is_instance_valid(quad):
		return
	quad.visible = alpha > 0.001
	var m: StandardMaterial3D = quad.material_override
	m.albedo_color.a = alpha
