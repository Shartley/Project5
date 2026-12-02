class_name WristHud
extends SystemWindow
## The XR HUD: a small System panel (0.14 x 0.07 m) on the wrist of the hand that is not holding the
## dagger, or on whichever hand is tracked. It shows LV nn · R and HP and MP bars, and brightens
## while you look at it (the gaze within LOOK_DEG of the panel). Not interactive; never follows the head.

const WINDOW_SIZE := Vector2(0.14, 0.07)
const WINDOW_PIXELS := Vector2i(560, 280)
const LOOK_DEG := 25.0
const DIM := 0.35
const FADE_RATE := 5.0
## Where the panel sits in the hand's grip space: on the back of the wrist, tilted up toward the face.
const WRIST_OFFSET := Vector3(0, 0.07, 0.07)
const WRIST_TILT_DEG := -60.0

## "left" or "right": the hand the panel rides on.
var hand := ""
var brightness := 1.0

var _root: MarginContainer
var _level: Label
var _bars := {}
var _gaze_deg := 180.0


func _init() -> void:
	super()
	set_window_size(WINDOW_SIZE, WINDOW_PIXELS)
	auto_tick = false
	_build()


func _build() -> void:
	var m := MarginContainer.new()
	_root = m
	m.name = "Layout"
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.add_theme_constant_override("margin_left", 22)
	m.add_theme_constant_override("margin_right", 22)
	m.add_theme_constant_override("margin_top", 14)
	m.add_theme_constant_override("margin_bottom", 14)
	content.add_child(m)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 10)
	layout.alignment = BoxContainer.ALIGNMENT_CENTER
	m.add_child(layout)
	_level = Label.new()
	_level.name = "Level"
	_level.add_theme_color_override("font_color", SystemStyle.TEXT)
	_level.add_theme_font_size_override("font_size", 38)
	_level.add_theme_font_override("font", SystemStyle.font(SystemStyle.OXANIUM, 700, 2))
	layout.add_child(_level)
	_bar(layout, "HP", SystemStyle.RED)
	_bar(layout, "MP", SystemStyle.BLUE)
	SystemStyle.no_wrap(m)


func _bar(parent: Node, id: String, color: Color) -> void:
	var bar := ProgressBar.new()
	bar.name = id + "Bar"
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 26)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(13)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0, 0, 0, 0.5)
	back.set_corner_radius_all(13)
	back.set_border_width_all(2)
	back.border_color = Color(SystemStyle.LINE, 0.85)
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", back)
	parent.add_child(bar)
	_bars[id] = bar


## The PlayerStats autoload by path, so the class compiles in --script runs.
func _ps() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node_or_null("PlayerStats")


func _enter_tree() -> void:
	var ps := _ps()
	if ps and not ps.changed.is_connected(refresh):
		ps.changed.connect(refresh)


func _exit_tree() -> void:
	var ps := _ps()
	if ps and ps.changed.is_connected(refresh):
		ps.changed.disconnect(refresh)


var _shown: Array = []

## Updates the text and bars in place from PlayerStats.
func refresh() -> void:
	var ps := _ps()
	if ps == null:
		return
	_level.text = "LV %02d · %s" % [ps.level, ps.rank]
	(_bars["HP"] as ProgressBar).max_value = maxf(1.0, ps.max_hp())
	(_bars["HP"] as ProgressBar).value = ps.hp
	(_bars["MP"] as ProgressBar).max_value = maxf(1.0, ps.max_mp())
	(_bars["MP"] as ProgressBar).value = ps.mp
	# Regeneration fires `changed` every frame: redraw only when what is drawn changes (whole numbers).
	var shown := [ps.level, ps.rank, roundi(ps.hp), roundi(ps.max_hp()), roundi(ps.mp), roundi(ps.max_mp())]
	if shown != _shown:
		_shown = shown
		mark_dirty()


## Shows the panel fully open (no blink: it is not a window you summon).
func show_hud() -> void:
	if state == "open" and visible:
		return
	state = "open"
	progress = 1.0
	_set_shown(true)
	_apply_progress()
	refresh()


func hide_hud() -> void:
	if state == "closed":
		return
	state = "closed"
	progress = 0.0
	_set_shown(false)


## Which hand carries it: the one that is not holding the dagger, else whichever is tracked.
## Returns "" when no hand is tracked. The dagger is in the right hand; with one controller it is
## in the only hand there is, so the panel stays on that wrist.
static func pick_hand(left_tracked: bool, right_tracked: bool) -> String:
	if left_tracked and right_tracked:
		return "left"
	if left_tracked:
		return "left"
	if right_tracked:
		return "right"
	return ""


## Angle in degrees between the gaze and the direction to the panel (180 when it is not placed).
func gaze_angle() -> float:
	return _gaze_deg


func looked_at() -> bool:
	return _gaze_deg < LOOK_DEG


## Per frame: fade toward bright or dim by the last measured gaze angle, and redraw if needed.
func update_hud(delta: float) -> void:
	_fade(delta)
	_update_render(delta)


## Per frame from main.gd (XR only): shows the panel on the right wrist while the head and a hand
## are tracked, hides it on the title card and the white fade, and fades it by gaze.
func drive(game: Node, delta: float) -> void:
	var p: Node = game.player
	var hidden: bool = game.opening != null and (game.opening.state == "title" or game.opening.state == "white")
	var side := pick_hand(p.left_valid, p.right_valid) if (game.xr_enabled and p.valid_tracking and not hidden) else ""
	if side == "":
		hide_hud()
		return
	hand = side
	show_hud()
	attach(p.grip_node(side == "left"), p.camera.global_transform)
	update_hud(delta)


## Places the panel on `grip` (the hand's controller node) and measures the gaze against `head`.
func attach(grip: Node3D, head: Transform3D) -> void:
	var local := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(WRIST_TILT_DEG)), WRIST_OFFSET)
	global_transform = grip.global_transform * local
	var to_panel := global_position - head.origin
	_gaze_deg = rad_to_deg((-head.basis.z).angle_to(to_panel)) if to_panel.length() > 0.0001 else 0.0


func _fade(delta: float) -> void:
	brightness = move_toward(brightness, 1.0 if looked_at() else DIM, delta * FADE_RATE)
	_material.set_shader_parameter("dim", brightness)
