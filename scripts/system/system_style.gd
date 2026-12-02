class_name SystemStyle
extends RefCounted
## Anime System panel look: black scratched glass, a boxed header, bold italic glowing messages.
## The glass, rails and glow are drawn by unfold.gdshader (blink.gdshader role); this builds the controls.

const BLUE := Color("2FB6FF")
const GLOW := Color("7FD8FF")
const TEXT := Color("F4FBFF")
const GOLD := Color("FFC94A")
const RED := Color("E5383B")
const WHITE := Color.WHITE
const LINE := Color("D2F0FF")
const SUB := Color("BFE9FF")

const OXANIUM := "res://assets/fonts/Oxanium-Variable.ttf"
const EXO2 := "res://assets/fonts/Exo2-Variable.ttf"
const EXO2_ITALIC := "res://assets/fonts/Exo2-Italic-Variable.ttf"
## OpenType 'wght' axis tag.
const WGHT := 0x77676874

static var _fonts := {}


## A variable font at a weight with optional letter spacing, cached.
static func font(path: String, weight: int, spacing := 0) -> Font:
	var key := "%s/%d/%d" % [path, weight, spacing]
	if _fonts.has(key):
		return _fonts[key]
	var f := FontVariation.new()
	f.base_font = load(path)
	f.variation_opentype = {WGHT: weight}
	f.spacing_glyph = spacing
	# Godot's embedded font ships on every platform, so glyphs the OFL fonts lack render the same on desktop and Quest.
	f.fallbacks = [ThemeDB.fallback_font]
	_fonts[key] = f
	return f


## The content panel draws nothing: the shader paints the glass behind the controls.
static func panel_style() -> StyleBox:
	return StyleBoxEmpty.new()


static func _label(parent: Node, text: String, color: Color, size: int, f: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_font_override("font", f if f else font(OXANIUM, 600))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if parent:
		parent.add_child(l)
	return l


## A 1 px light outline box, no fill.
static func box_style(alpha := 0.9, fill := Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.set_border_width_all(1)
	s.border_color = Color(LINE, alpha)
	return s


## Boxed label at the top left; `icon` adds the circled "!" box beside it. Returns the label.
static func header(parent: Node, text: String, icon := false) -> Label:
	var h := BoxContainer.new() # not an HBoxContainer: row counters look for those
	h.name = "Header"
	h.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	h.add_theme_constant_override("separation", 12)
	if icon:
		h.add_child(_icon())
	var box := PanelContainer.new()
	var s := box_style(0.85)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	box.add_theme_stylebox_override("panel", s)
	h.add_child(box)
	var l := _label(box, text, TEXT, 18, font(OXANIUM, 700, 4))
	if parent:
		parent.add_child(h)
	return l


static func _icon() -> Control:
	var c := Control.new()
	c.name = "HeaderIcon"
	c.custom_minimum_size = Vector2(38, 38)
	c.draw.connect(func():
		c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(LINE, 0.85), false, 1.0)
		c.draw_arc(c.size * 0.5, 12.5, 0.0, TAU, 32, TEXT, 1.5, true))
	var l := _label(c, "!", TEXT, 18, font(EXO2, 700))
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return c


## Bold italic white message, centred; the optional sub-line sits under it. Returns the message label.
static func message(parent: Node, text: String, sub := "") -> Label:
	var l := _label(parent, text, TEXT, 28, font(EXO2_ITALIC, 700))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if sub != "":
		var s := _label(parent, sub, SUB, 20, font(EXO2_ITALIC, 600))
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


## The big centred title of a window (message style, larger). Returns the label.
static func title_band(parent: Node, text: String) -> Label:
	var l := _label(null, text, TEXT, 34, font(EXO2_ITALIC, 700))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_top", 10)
	m.add_theme_constant_override("margin_bottom", 10)
	m.add_child(l)
	if parent:
		parent.add_child(m)
	return l


## Label on the left, value on the right. Returns [label, value].
static func row(parent: Node, label: String, value: String) -> Array[Label]:
	var h := HBoxContainer.new()
	var a := _label(h, label, SUB, 26)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b := _label(h, value, TEXT, 26, font(OXANIUM, 700))
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if parent:
		parent.add_child(h)
	var out: Array[Label] = [a, b]
	return out


static func reward(parent: Node, text: String) -> Label:
	return _label(parent, text, GOLD, 24)


## Red warning line with a drawn triangle icon (no glyph needed, so no font fallback). Returns the label.
static func warning(parent: Node, text: String) -> Label:
	var h := BoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var ic := Control.new()
	ic.name = "WarningIcon"
	ic.custom_minimum_size = Vector2(28, 26)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.draw.connect(func():
		var pts := PackedVector2Array([Vector2(14, 2), Vector2(26, 24), Vector2(2, 24), Vector2(14, 2)])
		ic.draw_polyline(pts, RED, 2.0, true)
		ic.draw_line(Vector2(14, 9), Vector2(14, 16), RED, 2.0)
		ic.draw_circle(Vector2(14, 20), 1.4, RED))
	h.add_child(ic)
	var l := _label(h, text, RED, 24)
	if parent:
		parent.add_child(h)
	return l


## A small right arrow drawn as a node (no glyph needed).
static func arrow_icon() -> Control:
	var ic := Control.new()
	ic.name = "ArrowIcon"
	ic.custom_minimum_size = Vector2(34, 26)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.draw.connect(func():
		var y := ic.size.y * 0.5
		ic.draw_line(Vector2(5, y), Vector2(28, y), TEXT, 2.0, true)
		ic.draw_polyline(PackedVector2Array([Vector2(21, y - 6), Vector2(28, y), Vector2(21, y + 6)]), TEXT, 2.0, true))
	return ic


## Outlined button; the primary one carries a blue fill.
static func button(parent: Node, text: String, primary: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(190, 64)
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_font_override("font", font(OXANIUM, 700, 4))
	for state in ["normal", "hover", "pressed", "focus"]:
		var s := box_style(1.0 if primary else 0.55, Color(BLUE, 0.10 if primary else 0.0))
		if state == "hover":
			s.bg_color = Color(BLUE, 0.24 if primary else 0.10)
		elif state == "pressed":
			s.bg_color = Color(BLUE, 0.4)
		b.add_theme_stylebox_override(state, s)
	var c := TEXT if primary else SUB
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, c)
	if parent:
		parent.add_child(b)
	return b


## Turns off wrapping on every label under `n` (narrow System windows would otherwise wrap letter by letter).
static func no_wrap(n: Node) -> void:
	if n is Label:
		n.autowrap_mode = TextServer.AUTOWRAP_OFF
	for c in n.get_children():
		no_wrap(c)
