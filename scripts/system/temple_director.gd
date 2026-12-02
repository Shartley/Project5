class_name TempleDirector
extends Node
## The double dungeon in the "temple" room. Phase "laws": three laws obeyed with the body (or the
## Buttons path): I kneel, II praise, III kneel and bow together, then freeze while the eyes glow.
## From law II the statue's eyes glow for 3 s every 6 s, and moving then makes a figure lurch
## (a red flash, never damage). Phase "finale": the statues wake for FINALE_TIME seconds, HP floors
## at 1, a dagger lies on the floor, and the first statue lurch shows the dodge tip. Phase
## "notified": the System NOTIFICATION; DECLINE answers with the refusal line and offers again,
## ACCEPT fades to white over FADE_TIME and emits `finished` (the AR wake belongs to the caller).
##
## Everything runs on real time (SystemWindow.real_delta), so first-time slow motion never stretches
## a hold, and a pause (menu open, or tracking lost in XR) freezes it all.
## A System window with the standard contract: priority 25, interactive only for the offer.

signal finished

const FINALE_TIME := 60.0
const EYE_PERIOD := 6.0
const EYE_GLOW := 3.0
## Seconds after the eyes light before moving counts (reaction time).
const REACT_GRACE := 0.4
const MOVE_HEAD := 0.15
const MOVE_HAND := 0.3
const LURCH_TIME := 0.9
const LURCH_DISTANCE := 0.8
const LURCH_COOLDOWN := 1.5
const FLASH_ALPHA := 0.35
const REFUSAL_TIME := 2.2
const FADE_TIME := 1.2
const PICKUP_RANGE := 0.7
const DESKTOP_PICKUP_RANGE := 1.8
const RESPAWN_TIME := 4.0
const SEATED_TIP := "Seated? Pause menu: Body moves to Buttons"
const STATUE := "res://resources/enemies/statue.tres"

var game: Node
var window: NotificationWindow
var body := BodyActions.new()
## "" (not in the temple), "laws", "finale" or "notified".
var phase := ""
var law := 1
var figures: Array = []
var lurches := 0
var finale_time := 0.0
## 0..1 white fade after ACCEPT.
var fade := 0.0
var calibrated := false
## Tests: a non-empty dictionary replaces the device. {"mode": "buttons", "buttons": {...}} or
## {"mode": "full", "head": Transform3D, "left": Vector3, "right": Vector3}.
var test_input: Dictionary = {}

var _note := ""  # "", offer, declining, refusal, reoffer, fading, done
var _note_t := 0.0
var _eyes_t := 0.0
var _faith := false
var _glow_t := 0.0
var _glow_moved := false
var _anchor: Array = []
var _lurch_cool := 0.0
var _lurch_figure: Node3D
var _lurch_t := 0.0
var _flash := 0.0
var _rest := {}
var _calib_t := 0.0
var _was_paused := false
var _dodge_anchor: Variant = null
var _respawn_t := 0.0
var _fade_quad: MeshInstance3D
var _flash_quad: MeshInstance3D


func _ready() -> void:
	window = NotificationWindow.new()
	window.name = "NotificationWindow"
	add_child(window)
	window.accepted.connect(accept)
	window.declined.connect(decline)
	window.chime = func(): game.audio.play_cue("system_chime", window.global_position)


func _process(_delta: float) -> void:
	advance(SystemWindow.real_delta())


func _exit_tree() -> void:
	if phase != "":
		_restore()


# The System window contract (see SystemWindows)
func window_node() -> SystemWindow:
	return window


func priority() -> int:
	return 25


func interactive() -> bool:
	return phase == "notified" and _note == "offer" and (window.state == "opening" or window.state == "open") and not game.menu_open


func on_accept() -> void:
	accept()


func on_cancel() -> bool:
	return false


func blocks_notices() -> bool:
	return false


func swallows_input() -> bool:
	return false


## Left clicks are swallowed while the notification is up (a click must never swing the sword).
func handle_desktop_click(screen_pos: Vector2, pressed: bool) -> bool:
	if phase != "notified" or _note == "" or _note == "done":
		return false
	if _note == "offer" and window.state == "open":
		game.windows.pointer.desktop_click(window, game.player.camera, screen_pos, pressed)
	return true


## main.change_room tells the director every room change.
func on_room(kind: String) -> void:
	if kind == "temple":
		start()
	elif phase != "":
		stop()


func start() -> void:
	stop()
	phase = "laws"
	law = 1
	lurches = 0
	finale_time = 0.0
	fade = 0.0
	calibrated = false
	body = BodyActions.new()
	_note = ""
	_eyes_t = 0.0
	_faith = false
	_calib_t = 0.0
	_was_paused = false
	_dodge_anchor = null
	_lurch_cool = 0.0
	_lurch_figure = null
	_flash = 0.0
	game.player.set_armed(false)
	game.world.set_eyes(false)
	game.world.set_dagger_visible(true)
	_make_overlays()
	_spawn_figures()


## Leaves the temple: HP, the dagger, the overlays and the window go back to normal.
func stop() -> void:
	_set_law_cue(false)
	_restore()
	phase = ""
	_note = ""
	figures.clear()
	_rest.clear()
	if window:
		game.windows.release_pointer()
		window.close()
		window.tick(window.BLINK_OUT + 0.1, game.player.camera.global_transform)


## The PlayerStats autoload, looked up by path so this class compiles in --script test runs.
func _set_floor(value: float) -> void:
	var stats: Node = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("PlayerStats")
	if stats:
		stats.hp_floor = value


func _restore() -> void:
	_set_floor(0.0)
	if is_instance_valid(game) and is_instance_valid(game.player):
		game.player.set_armed(true)
	for quad in [_fade_quad, _flash_quad]:
		if is_instance_valid(quad):
			quad.queue_free()
	_fade_quad = null
	_flash_quad = null
	fade = 0.0


func eyes_glowing() -> bool:
	if phase == "finale" or phase == "notified":
		return true
	return phase == "laws" and law >= 2 and fmod(_eyes_t, EYE_PERIOD) >= EYE_PERIOD - EYE_GLOW


## The flat HUD line for the desktop and the browser: which keys do the body actions.
func hint() -> String:
	match phase:
		"laws":
			var line := "Read the tablet" if law == 1 else ("Obey the laws" if law == 2 else "Prove your faith")
			if not game.xr_enabled or game.settings.body_moves == "buttons":
				line += (("\nA kneel  /  B bow  /  trigger (hold 1 s) praise  /  grip (hold 3 s) still" if game.player.one_controller() else "\nA kneel  /  B bow  /  both triggers praise  /  both grips still") if game.xr_enabled
					else "\nK kneel  /  B bow  /  P praise  /  hold F still")
			return line
		"finale":
			return "SURVIVE  %02d" % maxi(0, ceili(FINALE_TIME - finale_time)) + ("" if game.player.armed else ("\nGrip the dagger to take it" if game.xr_enabled else "\nTake the dagger: E"))
		"notified":
			return ""
	return ""


func rest_position(figure: Node3D) -> Vector3:
	return _rest.get(figure, figure.position)


func advance(delta: float) -> void:
	if phase == "" or delta <= 0.0:
		return
	if _paused():
		_was_paused = true
		_set_law_cue(false)
		return
	if _was_paused:
		_was_paused = false
		body.reset_tracking()  # the head may have moved during the pause
	_advance_overlays(delta)
	_advance_lurch(delta)
	_lurch_cool = maxf(0.0, _lurch_cool - delta)
	_poll_pickup()
	match phase:
		"laws":
			_advance_laws(delta)
		"finale":
			_advance_finale(delta)
		"notified":
			_advance_note(delta)
	if is_instance_valid(game.world):
		game.world.set_eyes(eyes_glowing())


func _set_law_cue(on: bool) -> void:
	if is_instance_valid(game.world) and game.world.has_method("set_law_cue"):
		game.world.set_law_cue(on)


func _paused() -> bool:
	return game.menu_open or (game.xr_enabled and not game.player.valid_tracking)


# ---- Phase 1: the laws -------------------------------------------------------------------

func _advance_laws(delta: float) -> void:
	tick_one_hand(delta)
	var s := _sample()
	_calibrate(s, delta)
	body.update(delta, s["head"], s["left"], s["right"], s["buttons"], s["mode"])
	_set_law_cue(law == 1 and s["mode"] == "full" and body.almost_kneel(s["head"].origin.y))
	var was_glowing := eyes_glowing()
	if law >= 2:
		_eyes_t += delta
	var glowing := eyes_glowing()
	if glowing and not was_glowing:
		_glow_t = 0.0
		_glow_moved = false
		_anchor = [s["head"].origin, s["left"], s["right"]]
	if glowing:
		_glow_t += delta
		if _glow_t >= REACT_GRACE and _moved(s):
			_glow_moved = true
			if _lurch_cool <= 0.0:
				lurch()
	if law == 1 and body.is_held("kneel"):
		law = 2
		_eyes_t = 0.0
	elif law == 2 and body.is_held("praise"):
		law = 3
	elif law == 3 and body.is_held("kneel") and body.is_held("bow"):
		_faith = true
	if was_glowing and not glowing and law == 3 and _faith and not _glow_moved and body.is_held("still"):
		_start_finale()


## True when the body moved during a glow: any action button pressed (Buttons), or the head or
## either hand drifted from where it was when the eyes lit (Full body).
func _moved(s: Dictionary) -> bool:
	if s["mode"] == "buttons":
		var b: Dictionary = s["buttons"]
		return bool(b.get("kneel", false)) or bool(b.get("bow", false)) or bool(b.get("praise", false))
	return (s["head"].origin.distance_to(_anchor[0]) > MOVE_HEAD
		or s["left"].distance_to(_anchor[1]) > MOVE_HAND
		or s["right"].distance_to(_anchor[2]) > MOVE_HAND)


## Standing head height is measured on entry (Full body only). A seated start is refused, the tip
## suggests Buttons, and the measurement is tried again each second in case the player stands up.
func _calibrate(s: Dictionary, delta: float) -> void:
	if s["mode"] != "full" or calibrated:
		return
	_calib_t -= delta
	if _calib_t > 0.0:
		return
	_calib_t = 1.0
	calibrated = body.calibrate(s["head"].origin.y)
	if not calibrated and game.tips:
		game.tips.show_tip("seated", SEATED_TIP)


## Pose or buttons for this frame, in the shape BodyActions wants.
func _sample() -> Dictionary:
	var s := test_input
	if s.is_empty():
		s = _device_sample()
	var out := {"mode": s.get("mode", "buttons")}
	out["head"] = s.get("head", Transform3D.IDENTITY)
	out["left"] = s.get("left", Vector3.ZERO)
	out["right"] = s.get("right", Vector3.ZERO)
	out["buttons"] = s.get("buttons", {})
	return out


## One controller: how long its trigger has been held, and the hold that counts as praise.
## (Still needs 3 s on the grip; BodyActions times that one.)
const PRAISE_HOLD := 1.0
var one_trigger_time := 0.0


func tick_one_hand(delta: float) -> void:
	var p: Node = game.player
	if game.xr_enabled and game.settings.body_moves == "buttons" and p.one_controller() and p.xr_float("trigger_value", p.pointer_hand_is_left()) > 0.6:
		one_trigger_time += delta
	else:
		one_trigger_time = 0.0


func _device_sample() -> Dictionary:
	var p: Node = game.player
	if not game.xr_enabled:
		# Desktop has no body to read: K kneel, B bow, P praise, hold F still.
		return {"mode": "buttons", "buttons": {
			"kneel": Input.is_physical_key_pressed(KEY_K),
			"bow": Input.is_physical_key_pressed(KEY_B),
			"praise": Input.is_physical_key_pressed(KEY_P),
			"still": Input.is_physical_key_pressed(KEY_F)}}
	if game.settings.body_moves == "buttons":
		if p.one_controller():
			# One controller: A kneels, B bows, its trigger held 1 s praises, its grip held 3 s stills.
			var side: bool = p.pointer_hand_is_left()
			return {"mode": "buttons", "buttons": {
				"kneel": _xr_button("interact", side),
				"bow": _xr_button("stats", side),
				"praise": one_trigger_time >= PRAISE_HOLD,
				"still": p.xr_float("grip_value", side) > 0.6}}
		return {"mode": "buttons", "buttons": {
			"kneel": _xr_button("interact", false),
			"bow": _xr_button("stats", false),
			"praise": p.xr_float("trigger_value", true) > 0.6 and p.xr_float("trigger_value", false) > 0.6,
			"still": p.xr_float("grip_value", true) > 0.6 and p.xr_float("grip_value", false) > 0.6}}
	return {"mode": "full", "head": p.camera.transform, "left": p.left.position, "right": p.right.position}


## Buttons mode on Quest uses actions that are already bound: A (interact) kneels, B (stats) bows,
## both triggers praise, both grips held freeze. With one controller its trigger praises and its
## grip stills (BodyActions already holds praise 1 s and still 3 s). main.gd keeps B from opening
## Status or pausing in the temple.
func _xr_button(action: String, left_hand: bool) -> bool:
	var p: Node = game.player
	if p.simulated:
		return bool(p.simulated_inputs.get(action, false))
	var c: XRController3D = p.left if left_hand else p.right
	return c.is_button_pressed(action)


# ---- Lurch ----------------------------------------------------------------------------------

## A figure steps toward the player and back, with a red flash. Never damage.
func lurch() -> void:
	var f := _nearest_figure()
	if f == null:
		return
	lurches += 1
	_lurch_cool = LURCH_COOLDOWN
	_lurch_figure = f
	_lurch_t = 0.0
	_flash = 1.0
	f.warning.text = "!"
	f.warning.visible = true
	f.play_model(&"attack", 0.6)
	if game.audio:
		game.audio.play_cue("warning", f.global_position)


func _nearest_figure() -> Node3D:
	var best: Node3D = null
	var best_d := INF
	var at: Vector3 = game.player.camera.global_position
	for f in figures:
		if not is_instance_valid(f):
			continue
		var d: float = f.global_position.distance_to(at)
		if d < best_d:
			best_d = d
			best = f
	return best


func _advance_lurch(delta: float) -> void:
	if not is_instance_valid(_lurch_figure):
		_lurch_figure = null
		return
	_lurch_t += delta
	var rest: Vector3 = rest_position(_lurch_figure)
	if _lurch_t >= LURCH_TIME:
		_lurch_figure.position = rest
		_lurch_figure.warning.visible = false
		_lurch_figure = null
		return
	var to_player: Vector3 = game.player.camera.global_position - _lurch_figure.global_position
	to_player.y = 0.0
	var dir := to_player.normalized() if to_player.length() > 0.01 else Vector3.ZERO
	_lurch_figure.position = rest + dir * LURCH_DISTANCE * sin(PI * _lurch_t / LURCH_TIME)


# ---- Phase 2: the finale --------------------------------------------------------------------

func _start_finale() -> void:
	phase = "finale"
	finale_time = 0.0
	_set_floor(1.0)
	if is_instance_valid(_lurch_figure):
		_lurch_figure.position = rest_position(_lurch_figure)
		_lurch_figure.warning.visible = false
		_lurch_figure = null
	for i in range(figures.size()):
		var f: CharacterBody3D = figures[i]
		f.warning.visible = false
		f.state = "approach"
		f.ready_at = game.now + 2.0 + 0.7 * i
		if f not in game.enemies:
			game.enemies.append(f)
	if not game.player.armed and game.tips:
		game.tips.show_tip("grip", TipDirector.TIPS[2][1], true)


func _advance_finale(delta: float) -> void:
	finale_time += delta
	var head: Vector3 = game.player.camera.global_position
	if _dodge_anchor == null:
		for f in figures:
			if is_instance_valid(f) and f.state == "windup" and game.tips:
				if game.tips.show_tip("dodge", TipDirector.TIPS[3][1], true):
					_dodge_anchor = head
				else:
					_dodge_anchor = false  # already shown this session
				break
	elif _dodge_anchor is Vector3 and head.distance_to(_dodge_anchor) > 0.25:
		game.tips.done("dodge")  # you moved: slow motion can end
		_dodge_anchor = false
	_respawn(delta)
	if finale_time >= FINALE_TIME:
		_begin_note()


## A figure that dies is replaced after a few seconds, so the 60 s never runs out of enemies.
func _respawn(delta: float) -> void:
	var gone: Array[int] = []
	for i in range(figures.size()):
		var f = figures[i]
		if not is_instance_valid(f) or f.state == "dying":
			gone.append(i)
	if gone.is_empty():
		_respawn_t = 0.0
		return
	_respawn_t += delta
	if _respawn_t < RESPAWN_TIME:
		return
	_respawn_t = 0.0
	var i: int = gone[0]
	var fresh := _make_figure(game.world.figure_spots[i])
	figures[i] = fresh
	fresh.ready_at = game.now + 1.0
	game.enemies.append(fresh)


# ---- The dagger -------------------------------------------------------------------------------

## Gripping with a hand within reach of the dagger on the floor arms the player.
func try_pickup(hand_position: Vector3, gripping: bool) -> bool:
	var pickup: Node3D = game.world.dagger_pickup
	if phase != "finale" or game.player.armed or not gripping or pickup == null or not pickup.visible:
		return false
	if hand_position.distance_to(pickup.global_position) > PICKUP_RANGE:
		return false
	game.player.set_armed(true)
	game.world.set_dagger_visible(false)
	if game.tips:
		game.tips.done("grip")
	if game.audio:
		game.audio.play_cue("good", pickup.global_position)
	return true


func _poll_pickup() -> void:
	if game.player.armed or not test_input.is_empty():
		return
	var p: Node = game.player
	if game.xr_enabled:
		if p.valid_tracking:
			if p.right_valid:
				try_pickup(p.right.global_position, p.xr_float("grip_value", false) > 0.6)
			if p.left_valid:
				try_pickup(p.left.global_position, p.xr_float("grip_value", true) > 0.6)
	elif Input.is_action_just_pressed("interact"):
		var pickup: Node3D = game.world.dagger_pickup
		var flat: Vector3 = p.global_position
		flat.y = pickup.global_position.y
		if flat.distance_to(pickup.global_position) <= DESKTOP_PICKUP_RANGE:
			try_pickup(pickup.global_position, true)


# ---- The notification -------------------------------------------------------------------------

func _begin_note() -> void:
	phase = "notified"
	_note = "offer"
	for f in figures:
		if is_instance_valid(f):
			game.enemies.erase(f)
			if f.state != "dying":
				f.state = "statue"
				f.velocity = Vector3.ZERO
				f.warning.visible = false
				f.play_model(&"idle")
	_open_offer()


func _open_offer() -> void:
	window.follow_up_deg = 0.0
	window.follow_left_deg = 0.0
	window.follow_distance = Follow.distance_for(game.xr_enabled)
	window.show_offer()
	window.open(game.player.camera.global_transform)
	if game.xr_enabled and game.tips:
		game.tips.show_tip("select", TipDirector.TIPS[1][1])


func _advance_note(delta: float) -> void:
	match _note:
		"declining":
			if window.state == "closed":
				window.show_refusal()
				window.open(game.player.camera.global_transform)
				_note = "refusal"
				_note_t = 0.0
		"refusal":
			if window.state == "open":
				_note_t += delta
				if _note_t >= REFUSAL_TIME:
					window.close()
					_note = "reoffer"
		"reoffer":
			if window.state == "closed":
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
	window.close()


## ACCEPT: the window folds away and everything turns white over FADE_TIME.
func accept() -> void:
	if phase != "notified" or _note != "offer":
		return
	_note = "fading"
	_note_t = 0.0
	if game.tips:
		game.tips.done("select")
	game.windows.release_pointer()
	window.close()


# ---- Figures and overlays -------------------------------------------------------------------

func _spawn_figures() -> void:
	figures.clear()
	_rest.clear()
	for spot in game.world.figure_spots:
		figures.append(_make_figure(spot))


func _make_figure(spot: Vector3) -> CharacterBody3D:
	var f: CharacterBody3D = preload("res://scripts/test_enemy.gd").new()
	game.world.add_child(f)
	f.setup(load(STATUE), false)
	f.position = spot
	f.look_at(Vector3(0, spot.y, 0.5), Vector3.UP)
	f.state = "approach"
	f.play_model(&"idle")
	_rest[f] = spot
	return f


func _make_overlays() -> void:
	_fade_quad = _overlay(Color.WHITE, 0.2)
	_flash_quad = _overlay(Color(0.9, 0.12, 0.12), 0.25)


func _overlay(color: Color, distance: float) -> MeshInstance3D:
	var quad := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2(4, 4)
	quad.mesh = mesh
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.no_depth_test = true
	m.render_priority = 100
	m.albedo_color = Color(color, 0.0)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material_override = m
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	quad.visible = false
	game.player.camera.add_child(quad)
	quad.position = Vector3(0, 0, -distance)
	return quad


func _advance_overlays(delta: float) -> void:
	_flash = maxf(0.0, _flash - delta / 0.45)
	_set_alpha(_flash_quad, FLASH_ALPHA * _flash)
	_set_alpha(_fade_quad, fade)


func _set_alpha(quad: MeshInstance3D, alpha: float) -> void:
	if not is_instance_valid(quad):
		return
	quad.visible = alpha > 0.001
	var m: StandardMaterial3D = quad.material_override
	m.albedo_color.a = alpha
