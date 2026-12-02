class_name TitleCard
extends SystemWindow
## The title card of the opening: AWAKENING, PROJECT 5, PRESS ANY BUTTON, then CONTINUE (only when a
## save exists), NEW GAME and SKIP OPENING. NEW GAME with a save asks "Start over? Your save will be
## erased." with YES and NO first.

signal skip_pressed
signal continue_pressed
signal new_game_confirmed

const TITLE := "AWAKENING"
const SUBTITLE := "PROJECT 5"
const PROMPT := "PRESS ANY BUTTON"
const SKIP := "SKIP OPENING"
const CONTINUE := "CONTINUE"
const NEW_GAME := "NEW GAME"
const CONFIRM := "Start over? Your save will be erased."

var skip_button: Button
## The "Start over?" question is up.
var confirming := false
## A button of the card was pressed since this was last cleared (a click on one never starts the opening).
var button_hit := false
var _root: MarginContainer
var _has_save := false
var _notice := ""


## has_save: a save exists (CONTINUE shows, and NEW GAME asks first). notice: a line about an ignored save.
func show_card(has_save := false, notice := "") -> void:
	_has_save = has_save
	_notice = notice
	confirming = false
	_clear()
	var m := _margin()
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 12)
	m.add_child(layout)
	_spacer(layout)
	var t := _label(layout, TITLE, SystemStyle.TEXT, 64, SystemStyle.font(SystemStyle.EXO2_ITALIC, 700))
	t.add_theme_color_override("font_outline_color", Color(SystemStyle.GLOW, 0.6))
	t.add_theme_constant_override("outline_size", 3)
	_label(layout, SUBTITLE, SystemStyle.SUB, 26, SystemStyle.font(SystemStyle.OXANIUM, 700, 8))
	_spacer(layout)
	_label(layout, PROMPT, SystemStyle.GOLD, 24, SystemStyle.font(SystemStyle.OXANIUM, 700, 4))
	if notice != "":
		_label(layout, notice, SystemStyle.SUB, 18, SystemStyle.font(SystemStyle.OXANIUM, 600, 1))
	_spacer(layout)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	layout.add_child(col)
	if has_save:
		_choice(col, CONTINUE, true, func(): continue_pressed.emit())
	_choice(col, NEW_GAME, not has_save, _on_new_game)
	skip_button = _choice(col, SKIP, false, func(): skip_pressed.emit())
	_finish(m)


## "Start over?" with YES and NO, in place of the buttons.
func _ask() -> void:
	_clear()
	confirming = true
	var m := _margin()
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 12)
	m.add_child(layout)
	_spacer(layout)
	_label(layout, CONFIRM, SystemStyle.GOLD, 28, SystemStyle.font(SystemStyle.OXANIUM, 700, 2))
	_spacer(layout)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	layout.add_child(col)
	_choice(col, "YES", true, func(): confirming = false; new_game_confirmed.emit())
	_choice(col, "NO", false, answer_no)
	_spacer(layout)
	_finish(m)


## NO (or Esc): back to the card, nothing erased.
func answer_no() -> void:
	if confirming:
		show_card(_has_save, _notice)


func _on_new_game() -> void:
	if _has_save:
		_ask()
	else:
		new_game_confirmed.emit()


func _choice(parent: Node, text: String, primary: bool, action: Callable) -> Button:
	var b := SystemStyle.button(parent, text, primary)
	b.custom_minimum_size = Vector2(300, 52)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(func():
		button_hit = true
		action.call())
	return b


func _clear() -> void:
	if _root:
		content.remove_child(_root)
		_root.queue_free()
		_root = null


func _margin() -> MarginContainer:
	var m := MarginContainer.new()
	_root = m
	m.name = "Layout"
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for k in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + k, 20)
	content.add_child(m)
	return m


func _finish(m: Node) -> void:
	_no_wrap(m)
	mark_dirty()


func _label(parent: Node, text: String, color: Color, size: int, f: Font) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_font_override("font", f)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l


func _spacer(parent: Node) -> void:
	var s := Control.new()
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(s)


func _no_wrap(n: Node) -> void:
	if n is Label:
		n.autowrap_mode = TextServer.AUTOWRAP_OFF
	for c in n.get_children():
		_no_wrap(c)
