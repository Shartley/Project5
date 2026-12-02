class_name NotificationWindow
extends SystemWindow
## The System NOTIFICATION that ends the double dungeon: an offer with ACCEPT and DECLINE, or the
## refusal line (no buttons) that answers a DECLINE.

signal accepted
signal declined

const SIZE_M := Vector2(0.5, 0.34)
const SIZE_PX := Vector2i(600, 408)
const HEADER := "NOTIFICATION"
const MESSAGE := "You have met the conditions to become a Player."
const SUB := "Accept?"
const REFUSAL := "The System does not accept refusal."

var _root: MarginContainer


func _init() -> void:
	super()
	set_window_size(SIZE_M, SIZE_PX)


func show_offer() -> void:
	var layout := _fresh()
	SystemStyle.header(layout, HEADER, true)
	_spacer(layout)
	SystemStyle.message(layout, MESSAGE, SUB)
	_spacer(layout)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 24)
	layout.add_child(h)
	SystemStyle.button(h, "ACCEPT", true).pressed.connect(func(): accepted.emit())
	SystemStyle.button(h, "DECLINE", false).pressed.connect(func(): declined.emit())
	_no_wrap(_root, false)


func show_refusal() -> void:
	var layout := _fresh()
	SystemStyle.header(layout, HEADER, true)
	_spacer(layout)
	SystemStyle.message(layout, REFUSAL)
	_spacer(layout)
	_no_wrap(_root, false)


func _fresh() -> VBoxContainer:
	if _root:
		content.remove_child(_root)
		_root.queue_free()
	var m := MarginContainer.new()
	_root = m
	m.name = "Layout"
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for k in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + k, 22)
	content.add_child(m)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 12)
	m.add_child(layout)
	return layout


func _spacer(parent: Node) -> void:
	var s := Control.new()
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(s)


## Short labels stay on one line; the message wraps inside the panel.
func _no_wrap(n: Node, _all: bool) -> void:
	if n is Label and n.text.length() < 14:
		n.autowrap_mode = TextServer.AUTOWRAP_OFF
	for c in n.get_children():
		_no_wrap(c, _all)
