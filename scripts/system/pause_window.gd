class_name PauseWindow
extends SystemWindow
## The System pause menu: a boxed "! PAUSED" header and five rows (RESUME, STATUS, SETTINGS, TIPS,
## QUIT TO TITLE). In a gate a LEAVE GATE row sits before QUIT TO TITLE (disabled as LEAVE GATE
## (SEALED) in a red gate). A row press emits `chosen` with its id. Built once.

signal chosen(id: String)

const WINDOW_SIZE := Vector2(0.5, 0.7)
const WINDOW_PIXELS := Vector2i(600, 840)
## Row id, label and the small hint shown at the right edge.
const ROWS := [
	["resume", "RESUME", ""],
	["status", "STATUS", "Tab"],
	["settings", "SETTINGS", "Body · Stick · Hands"],
	["tips", "TIPS", "replay"],
	["quit", "QUIT TO TITLE", ""],
]

var _root: MarginContainer
var _status_hint: Label
var _layout: VBoxContainer
var _leave_row: Button


func _init() -> void:
	super()
	set_window_size(WINDOW_SIZE, WINDOW_PIXELS)
	_build()


func _build() -> void:
	var m := MarginContainer.new()
	_root = m
	m.name = "Layout"
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for k in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + k, 20)
	content.add_child(m)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 12)
	m.add_child(layout)
	_layout = layout
	SystemStyle.header(layout, "PAUSED", true)
	var gap := Control.new()
	gap.custom_minimum_size.y = 6
	layout.add_child(gap)
	for row in ROWS:
		var b := row_button(layout, row[1], row[2], row[0] == "resume")
		var id: String = row[0]
		b.pressed.connect(func(): chosen.emit(id))
		if id == "status":
			_status_hint = b.get_child(0) as Label
	SystemStyle.no_wrap(m)


## The LEAVE GATE row: "" (none, at home), "leave" or "sealed" (a red gate: disabled).
var _armory_row: Button

## ARMORY (Rocky's weapon page and VR shelf), at home only.
func set_armory(on: bool) -> void:
	if on == (_armory_row != null):
		return
	if on:
		_armory_row = row_button(_layout, "ARMORY", "", false)
		_armory_row.pressed.connect(func(): chosen.emit("armory"))
		_layout.move_child(_armory_row, _layout.get_child_count() - 2)
		SystemStyle.no_wrap(_armory_row)
	else:
		_layout.remove_child(_armory_row)
		_armory_row.queue_free()
		_armory_row = null
	mark_dirty()


var _drill_row: Button

## Samaii's shadow command practice: keyboard only, at home.
func set_drill(on: bool) -> void:
	if on == (_drill_row != null):
		return
	if on:
		_drill_row = row_button(_layout, "SHADOW DRILL", "", false)
		_drill_row.pressed.connect(func(): chosen.emit("drill"))
		_layout.move_child(_drill_row, _layout.get_child_count() - 2)
		SystemStyle.no_wrap(_drill_row)
	else:
		_layout.remove_child(_drill_row)
		_drill_row.queue_free()
		_drill_row = null
	mark_dirty()


func set_gate(mode: String) -> void:
	if _leave_row:
		_layout.remove_child(_leave_row)
		_leave_row.queue_free()
		_leave_row = null
	if mode == "board":
		_leave_row = row_button(_layout, "OPEN A GATE", "", false)
		_leave_row.pressed.connect(func(): chosen.emit("gates"))
		_layout.move_child(_leave_row, _layout.get_child_count() - 2)
		SystemStyle.no_wrap(_leave_row)
	elif mode != "":
		var sealed := mode == "sealed"
		_leave_row = row_button(_layout, "LEAVE GATE (SEALED)" if sealed else ("LEAVE DRILL" if mode == "drill" else "LEAVE GATE"), "", false)
		_leave_row.disabled = sealed
		_leave_row.pressed.connect(func(): chosen.emit("leave_gate"))
		_layout.move_child(_leave_row, _layout.get_child_count() - 2)  # before QUIT TO TITLE
		SystemStyle.no_wrap(_leave_row)
	mark_dirty()


## The Status hint names the platform's key: B in XR, Tab on desktop.
func set_xr(xr: bool) -> void:
	if _status_hint:
		_status_hint.text = "B" if xr else "Tab"
	mark_dirty()


## A full-width System row: the label at the left, an optional hint at the right.
static func row_button(parent: Node, text: String, hint: String, primary: bool) -> Button:
	var b := SystemStyle.button(parent, text, primary)
	b.custom_minimum_size = Vector2(0, 68)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	for state in ["normal", "hover", "pressed", "focus"]:
		var s: StyleBoxFlat = b.get_theme_stylebox(state)
		s.content_margin_left = 18
		s.content_margin_right = 18
	if hint != "":
		var l := Label.new()
		l.text = hint
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_color_override("font_color", SystemStyle.SUB)
		l.add_theme_font_size_override("font_size", 16)
		l.add_theme_font_override("font", SystemStyle.font(SystemStyle.OXANIUM, 600, 1))
		l.set_anchors_preset(Control.PRESET_FULL_RECT)
		l.offset_right = -18
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b.add_child(l)
	return b
