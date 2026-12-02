class_name DailyQuestWindow
extends SystemWindow
## The Daily Quest System window: offer, progress and complete states.

signal accepted
signal later

const ROWS := [["Squats", 5], ["Punches", 10], ["Squats", 5], ["Punches", 10]]
const TITLE := "DAILY QUEST · BODY TRAINING"
const REWARD := "REWARD · +3 stat points · full HP · gates open"
const WARNING := "Leave it unfinished and the Penalty Zone opens"

## Six rows (push-ups, sit-ups, then Rocky's four) need more height than the default window.
const WINDOW_PIXELS := Vector2i(744, 700)
const WINDOW_SIZE := Vector2(0.62, 0.583)

var _root: MarginContainer
var _layout: VBoxContainer
var _has_buttons := false


func _init() -> void:
	super()
	set_window_size(WINDOW_SIZE, WINDOW_PIXELS)


## Per-row completed counts from the total reps; rows fill in order.
static func row_counts(reps: int) -> Array[int]:
	var out: Array[int] = []
	var left := maxi(reps, 0)
	for r in ROWS:
		var n := mini(left, int(r[1]))
		out.append(n)
		left -= n
	return out


func has_buttons() -> bool:
	return _has_buttons


## The strength rows come first, then Rocky's.
const STRENGTH_ROWS := [["Push-ups", 10], ["Sit-ups", 10]]


func show_offer() -> void:
	_begin("QUEST INFO", TITLE)
	for r in STRENGTH_ROWS + ROWS:
		SystemStyle.row(_layout, r[0], "0 / %d" % r[1])
	_footer(true)
	_no_wrap(_root)


## Rocky's workout is running; the strength rows are done by then.
func show_progress(reps: int) -> void:
	_progress([int(STRENGTH_ROWS[0][1]), int(STRENGTH_ROWS[1][1])], reps)


## The strength part is running: push-ups and sit-ups done so far, Rocky's rows still at zero.
func show_strength(pushups: int, situps: int) -> void:
	_progress([pushups, situps], 0)


func _progress(strength: Array, reps: int) -> void:
	_begin("QUEST INFO", TITLE)
	_spacer()
	var rows: Array = []
	for i in STRENGTH_ROWS.size():
		rows.append([STRENGTH_ROWS[i][0], mini(int(strength[i]), int(STRENGTH_ROWS[i][1])), STRENGTH_ROWS[i][1]])
	var counts := row_counts(reps)
	for i in ROWS.size():
		rows.append([ROWS[i][0], counts[i], ROWS[i][1]])
	var current := -1
	for i in rows.size():
		if rows[i][1] < int(rows[i][2]):
			current = i
			break
	for i in rows.size():
		var total: int = rows[i][2]
		var pair := SystemStyle.row(_layout, rows[i][0], "%d / %d" % [rows[i][1], total])
		if rows[i][1] >= total:
			pair[1].add_theme_color_override("font_color", SystemStyle.BLUE)
		if i == current:
			var h: Control = pair[0].get_parent()
			var pc := PanelContainer.new()
			var st := StyleBoxFlat.new()
			st.bg_color = Color(SystemStyle.BLUE, 0.12)
			pc.add_theme_stylebox_override("panel", st)
			pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_layout.add_child(pc)
			_layout.move_child(pc, h.get_index())
			_layout.remove_child(h)
			pc.add_child(h)
	_footer(false)
	_spacer()
	_no_wrap(_root)


func show_complete() -> void:
	_begin("QUEST INFO", "QUEST COMPLETE")
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_layout.add_child(spacer)
	var r := SystemStyle.reward(_layout, REWARD)
	r.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var spacer2 := Control.new()
	spacer2.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_layout.add_child(spacer2)
	_no_wrap(_root)


## Single-line labels: a wrapping Label reports a tiny minimum width, which blows up the layout height.
func _no_wrap(n: Node) -> void:
	if n is Label:
		n.autowrap_mode = TextServer.AUTOWRAP_OFF
	for c in n.get_children():
		_no_wrap(c)


func _begin(header: String, title: String) -> void:
	_has_buttons = false
	if _root:
		content.remove_child(_root)
		_root.queue_free()
	var m := MarginContainer.new()
	_root = m
	m.name = "Layout"
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for k in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + k, 20)
	content.add_child(m)
	_layout = VBoxContainer.new()
	_layout.add_theme_constant_override("separation", 10)
	m.add_child(_layout)
	SystemStyle.header(_layout, header)
	SystemStyle.title_band(_layout, title)


func _spacer() -> void:
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_layout.add_child(spacer)


func _footer(buttons: bool) -> void:
	if buttons:
		_spacer()
	SystemStyle.reward(_layout, REWARD)
	SystemStyle.warning(_layout, WARNING)
	if buttons:
		var h := HBoxContainer.new()
		h.alignment = BoxContainer.ALIGNMENT_CENTER
		h.add_theme_constant_override("separation", 24)
		_layout.add_child(h)
		SystemStyle.button(h, "ACCEPT", true).pressed.connect(func(): accepted.emit())
		SystemStyle.button(h, "LATER", false).pressed.connect(func(): later.emit())
		_has_buttons = true
