class_name AriseWindow
extends SystemWindow
## The ARISE prompt after a boss dies: a NOTIFICATION asking "Extract a shadow?" with ARISE and
## LEAVE. When the army is full ARISE is refused: the message turns into "Shadow capacity reached"
## and only LEAVE stays usable.

signal arise_pressed
signal leave_pressed

const SIZE_M := Vector2(0.5, 0.36)
const SIZE_PX := Vector2i(600, 432)
const HEADER := "NOTIFICATION"
const QUESTION := "Extract a shadow?"
const REFUSAL := "Shadow capacity reached"
## The mock's violet rails and glow.
const ACCENT := Color("7F5BFF")

var _root: MarginContainer
var _message: Label
var _arise: Button


func _init() -> void:
	super()
	set_window_size(SIZE_M, SIZE_PX)
	square_to_gaze = true
	set_accent(ACCENT)
	show_prompt()


func show_prompt() -> void:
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
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 10)
	m.add_child(layout)
	SystemStyle.header(layout, HEADER, true)
	var top := Control.new()
	top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(top)
	_message = SystemStyle.message(layout, QUESTION)
	var bottom := Control.new()
	bottom.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(bottom)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 24)
	layout.add_child(h)
	_arise = SystemStyle.button(h, "ARISE", true)
	_arise.pressed.connect(func(): arise_pressed.emit())
	SystemStyle.button(h, "LEAVE", false).pressed.connect(func(): leave_pressed.emit())
	SystemStyle.no_wrap(m)
	mark_dirty()


## ARISE was refused: say why and take the button away.
func show_refusal() -> void:
	_message.text = REFUSAL
	_arise.disabled = true
	mark_dirty()
