class_name StatusWindow
extends SystemWindow
## The Status System window (layout from the reference): STATUS, big LEVEL, JOB / TITLE, an HP/MP/FATIGUE
## box, a stats box with "+" buttons and the points, and potion buttons, all live from PlayerStats. Built once; refresh() updates it in place so a
## held pointer press survives a stat change.

signal close_pressed

const WINDOW_SIZE := Vector2(0.62, 0.92)
const WINDOW_PIXELS := Vector2i(744, 1104)
const POTIONS: Array[String] = ["health", "mana", "tonic"]
const HP_COLOR := Color("E5383B")
## Grid order from the reference: STR VIT / AGI INT / PER, then the points cell.
const STAT_ORDER: Array[String] = ["Strength", "Vitality", "Agility", "Intelligence", "Perception"]

## What each number does, per point. Only effects the game really uses.
const GUIDE := [
	["HP", "Refills when you clear a room or go home"],
	["MP", "Mana Bow arrows cost 2"],
	["FATIGUE", "At 100 you cannot sprint or dash"],
	["STR", "+2% damage, and unlocks heavier weapons"],
	["VIT", "+10 max HP, 0.5% less damage taken"],
	["AGI", "Dash sooner, recover from fatigue faster"],
	["INT", "+2 max MP"],
	["PER", "+1% critical chance, easier parries"],
]

## The node that owns potion actions (main.gd): called as game.handle_ui("potion", kind).
var game: Node

var _root: MarginContainer
var _level: Label
var _job: Label
var _title: Label
var _rank: Label
var _xp: Label
var _bars := {}
var _bar_values := {}
var _fatigue: Label
var _stat_labels := {}
var _stat_buttons := {}
var _points: Label
var _potion_buttons := {}


func _init() -> void:
	super()
	set_window_size(WINDOW_SIZE, WINDOW_PIXELS)


## Builds the content once and keeps it in sync with PlayerStats.
func show_status() -> void:
	if not _ps().changed.is_connected(refresh):
		_ps().changed.connect(refresh)
	if _pr() != null and not _pr().changed.is_connected(refresh):
		_pr().changed.connect(refresh)
	if _root:
		_update()
		return
	var m := MarginContainer.new()
	_root = m
	m.name = "Layout"
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for k in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + k, 20)
	content.add_child(m)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 14)
	m.add_child(layout)
	SystemStyle.header(layout, "STATUS")
	_identity(layout)
	var vitals := _box(layout, "VitalsBox")
	_bar(vitals, "HP", HP_COLOR)
	_bar(vitals, "MP", SystemStyle.BLUE)
	_fatigue = _label(vitals, SystemStyle.TEXT, 24)
	_fatigue.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var stats := _box(layout, "StatsBox")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 8)
	stats.add_child(grid)
	for stat in STAT_ORDER:
		var h := HBoxContainer.new()
		h.custom_minimum_size.y = 60
		h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(h)
		var name_label := _label(h, SystemStyle.TEXT, 28, SystemStyle.font(SystemStyle.OXANIUM, 700))
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_stat_labels[stat] = name_label
		var plus := SystemStyle.button(h, "+", true)
		plus.custom_minimum_size = Vector2(56, 52)
		plus.pressed.connect(func(): _ps().spend_point(stat))
		_stat_buttons[stat] = plus
	var pc := HBoxContainer.new()
	pc.add_theme_constant_override("separation", 12)
	grid.add_child(pc)
	var cap := _label(pc, SystemStyle.SUB, 15)
	cap.text = "AVAILABLE ABILITY POINTS"
	cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_points = _label(pc, SystemStyle.TEXT, 48, SystemStyle.font(SystemStyle.OXANIUM, 700))
	_points.name = "PointsValue"
	var guide := GridContainer.new()
	guide.name = "Guide"
	guide.columns = 2
	guide.add_theme_constant_override("h_separation", 18)
	guide.add_theme_constant_override("v_separation", 0)
	layout.add_child(guide)
	for row in GUIDE:
		_label(guide, SystemStyle.BLUE, 20).text = row[0]
		_label(guide, SystemStyle.TEXT, 20).text = row[1]
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(spacer)
	var potions := HBoxContainer.new()
	potions.alignment = BoxContainer.ALIGNMENT_CENTER
	potions.add_theme_constant_override("separation", 12)
	layout.add_child(potions)
	potions.visible = false  # potions are gone: cleared rooms and home fill HP at once
	for kind in POTIONS:
		var b := SystemStyle.button(potions, "", false)
		b.custom_minimum_size = Vector2(180, 64)
		b.pressed.connect(func():
			if game:
				game.handle_ui("potion", kind))
		_potion_buttons[kind] = b
	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	layout.add_child(footer)
	SystemStyle.button(footer, "CLOSE", true).pressed.connect(func(): close_pressed.emit())
	_no_wrap(m)
	_update()


## The PlayerStats autoload, looked up by path so this class compiles in --script test runs
## (autoload identifiers are not defined there when a test script names the class).
func _ps() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node_or_null("PlayerStats")


## The Progress autoload (same lookup as _ps).
func _pr() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Progress")


func _exit_tree() -> void:
	var ps := _ps()
	if ps == null:
		return
	if ps.changed.is_connected(refresh):
		ps.changed.disconnect(refresh)
	var pr := _pr()
	if pr != null and pr.changed.is_connected(refresh):
		pr.changed.disconnect(refresh)


## Keeps the content in sync with PlayerStats; skipped while the window is closed (opening refreshes it).
func refresh() -> void:
	if state == "closed":
		return
	_update()


## Updates every text, bar and button in place.
func _update() -> void:
	if not _root:
		return
	_level.text = str(_ps().level)
	_job.text = "JOB: %s" % (_pr().job if _pr().job != "" else "None")
	_title.text = "TITLE: %s" % (_pr().title if _pr().title != "" else "None")
	_rank.text = "RANK: %s" % _ps().rank
	_xp.text = "XP MAX" if _ps().level >= 50 else "XP %d / %d" % [_ps().xp, _ps().xp_cost()]
	_set_bar("HP", _ps().hp, _ps().max_hp())
	_set_bar("MP", _ps().mp, _ps().max_mp())
	_fatigue.text = "FATIGUE: %d" % int(_ps().fatigue)
	var points: int = _ps().points
	_points.text = str(points)
	for stat: String in _ps().STAT_NAMES:
		_stat_labels[stat].text = "%s: %d" % [stat.substr(0, 3).to_upper(), int(_ps().stats[stat])]
		_stat_buttons[stat].visible = points > 0
	for kind: String in POTIONS:
		var n := int(_ps().potions.get(kind, 0))
		var b: Button = _potion_buttons[kind]
		b.text = "%s ×%d" % [kind.capitalize(), n]
		b.disabled = n <= 0
		b.modulate.a = 0.4 if n <= 0 else 1.0


func _set_bar(id: String, current: float, maximum: float) -> void:
	var bar: ProgressBar = _bars[id]
	bar.max_value = maxf(1.0, maximum)
	bar.value = current
	_bar_values[id].text = "%d/%d" % [ceili(current), int(maximum)]


## Level number with its caption on the left, JOB / TITLE / rank / XP on the right.
func _identity(parent: Node) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 28)
	parent.add_child(h)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", -6)
	h.add_child(lv)
	_level = _label(lv, SystemStyle.TEXT, 104, SystemStyle.font(SystemStyle.OXANIUM, 700))
	_level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var cap := _label(lv, SystemStyle.TEXT, 24, SystemStyle.font(SystemStyle.OXANIUM, 600, 3))
	cap.text = "LEVEL"
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var info := VBoxContainer.new()
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.add_theme_constant_override("separation", 4)
	h.add_child(info)
	_job = _label(info, SystemStyle.SUB, 26)
	_title = _label(info, SystemStyle.SUB, 26)
	_rank = _label(info, SystemStyle.SUB, 22)
	_xp = _label(info, SystemStyle.SUB, 22)


## An outlined box (the reference's HP/MP and stats frames) holding a VBox; returns the VBox.
func _box(parent: Node, id: String) -> VBoxContainer:
	var pc := PanelContainer.new()
	pc.name = id
	var s := SystemStyle.box_style(0.55, Color(0, 0, 0, 0.25))
	s.set_content_margin_all(18)
	pc.add_theme_stylebox_override("panel", s)
	parent.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	pc.add_child(v)
	return v


func _bar(parent: Node, id: String, color: Color) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	parent.add_child(h)
	var name_label := _label(h, SystemStyle.TEXT, 24, SystemStyle.font(SystemStyle.OXANIUM, 700))
	name_label.text = id
	name_label.custom_minimum_size.x = 56
	var bar := ProgressBar.new()
	bar.name = id.capitalize() + "Bar"
	bar.show_percentage = false
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.custom_minimum_size = Vector2(0, 22)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(11)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0, 0, 0, 0.45)
	back.set_corner_radius_all(11)
	back.set_border_width_all(2)
	back.border_color = Color(SystemStyle.LINE, 0.85)
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", back)
	h.add_child(bar)
	var value := _label(h, SystemStyle.SUB, 20)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.custom_minimum_size.x = 130
	_bars[id] = bar
	_bar_values[id] = value


func _label(parent: Node, color: Color, size: int, f: Font = null) -> Label:
	var l := Label.new()
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_font_override("font", f if f else SystemStyle.font(SystemStyle.OXANIUM, 600))
	parent.add_child(l)
	return l


func _no_wrap(n: Node) -> void:
	if n is Label:
		n.autowrap_mode = TextServer.AUTOWRAP_OFF
	for c in n.get_children():
		_no_wrap(c)
