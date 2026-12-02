class_name LessonWindow
extends SystemWindow
## A tutorial lesson panel: a boxed "! TRAINING · n / 6" header, the lesson line in bold italic and
## small hint lines for the device in use. Lesson 1 carries one SELECT button (point and pull the
## trigger). Built again for each lesson.

signal selected

const SIZE_M := Vector2(0.54, 0.36)
const SIZE_PX := Vector2i(648, 432)
const HEADER := "TRAINING"

var select_button: Button
var _root: MarginContainer


func _init() -> void:
	super()
	set_window_size(SIZE_M, SIZE_PX)
	square_to_gaze = true


## `title` is the header text after the "!" icon; `hints` are small lines under the message.
func show_lesson(title: String, text: String, hints: Array, with_button: bool) -> void:
	_fresh()
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 10)
	_root.add_child(layout)
	SystemStyle.header(layout, title, true).autowrap_mode = TextServer.AUTOWRAP_OFF  # else the shrunk box wraps it letter by letter
	var gap := Control.new()
	gap.custom_minimum_size.y = 4
	layout.add_child(gap)
	SystemStyle.message(layout, text)
	for h in hints:
		if str(h) == "":
			continue
		var l := Label.new()
		l.text = str(h)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_color", SystemStyle.GLOW)
		l.add_theme_font_size_override("font_size", 19)
		l.add_theme_font_override("font", SystemStyle.font(SystemStyle.OXANIUM, 600, 1))
		layout.add_child(l)
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(fill)
	if with_button:
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		layout.add_child(row)
		select_button = SystemStyle.button(row, "SELECT", true)
		select_button.pressed.connect(func(): selected.emit())
	mark_dirty()


func _fresh() -> void:
	select_button = null
	if _root:
		content.remove_child(_root)
		_root.queue_free()
	_root = MarginContainer.new()
	_root.name = "Layout"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	for k in ["left", "right", "top", "bottom"]:
		_root.add_theme_constant_override("margin_" + k, 20)
	content.add_child(_root)
