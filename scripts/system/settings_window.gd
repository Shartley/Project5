class_name SettingsWindow
extends SystemWindow
## The System settings panel: the existing toggles (Body moves, Move stick, Controllers) plus
## Hands, and BACK. A toggle press emits `toggled(id)`; the owner flips game.settings and calls
## refresh(), which relabels in place.

signal toggled(id: String)
signal back_pressed

const WINDOW_SIZE := Vector2(0.5, 0.62)
const WINDOW_PIXELS := Vector2i(600, 744)

var settings: GameSettings
var _buttons := {}
var _root: MarginContainer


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
	SystemStyle.header(layout, "SETTINGS", true)
	var gap := Control.new()
	gap.custom_minimum_size.y = 6
	layout.add_child(gap)
	for id in ["body_moves", "move_stick", "controllers", "hands"]:
		var b := PauseWindow.row_button(layout, "", "", false)
		var toggle: String = id
		b.pressed.connect(func(): toggled.emit(toggle))
		_buttons[id] = b
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(spacer)
	var back := PauseWindow.row_button(layout, "BACK", "", true)
	back.pressed.connect(func(): back_pressed.emit())
	SystemStyle.no_wrap(m)
	refresh()


## The label of a setting row for the given settings.
static func label_for(id: String, s: GameSettings) -> String:
	match id:
		"body_moves":
			return "Body moves: " + ("Buttons" if s.body_moves == "buttons" else "Full body")
		"move_stick":
			return "Move stick: " + s.move_stick.capitalize()
		"controllers":
			return "Controllers: " + ("One" if s.controllers == "one" else "Both")
		"hands":
			return "Hands: " + ("Off" if s.hands == "off" else "On")
	return ""


## Relabels every row from the current settings.
func refresh() -> void:
	var s: GameSettings = settings if settings != null else GameSettings.new()
	for id in _buttons:
		(_buttons[id] as Button).text = label_for(id, s)
