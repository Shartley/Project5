class_name TipWindow
extends SystemWindow
## A one-line System tip: a boxed TIP header and a bold italic message. No buttons, no input.

const SIZE_M := Vector2(0.5, 0.2)
const SIZE_PX := Vector2i(600, 240)

var _root: MarginContainer


func _init() -> void:
	super()
	set_window_size(SIZE_M, SIZE_PX)
	square_to_gaze = true
	auto_tick = false


func show_tip(text: String) -> void:
	if _root:
		content.remove_child(_root)
		_root.queue_free()
	var m := MarginContainer.new()
	_root = m
	m.name = "Layout"
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for k in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + k, 16)
	content.add_child(m)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 10)
	m.add_child(layout)
	SystemStyle.header(layout, "TIP").autowrap_mode = TextServer.AUTOWRAP_OFF  # else the narrow box wraps it letter by letter
	var l := SystemStyle.message(layout, text)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
