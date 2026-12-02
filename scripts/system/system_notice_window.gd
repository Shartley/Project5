class_name SystemNoticeWindow
extends SystemWindow
## A small System notice: header, band and rows. No buttons; it takes no input.

const SIZE_M := Vector2(0.5, 0.3)
const SIZE_PX := Vector2i(600, 360)
const HEADER := "SYSTEM"
const LEVEL_BAND := "LEVEL UP"
const GATE_BAND := "GATE CLEARED"
const RED_HEADER := "ALERT · RED GATE"
const JOB_HEADER := "QUEST · JOB CHANGE"
const JOB_PROMPT := "A trial awaits. Survive."
const JOB_BAND := "JOB ACQUIRED"
const QUEST_GOLD := Color("FFC94A")
const GATE_ROWS := [["Gate", "Goblin Warren"], ["Rank", "E"], ["Exit", "The portal is open"]]

var _root: MarginContainer


func _init() -> void:
	super()
	set_window_size(SIZE_M, SIZE_PX)
	square_to_gaze = true


## Rows as [label, value] pairs and the band for a notice kind.
static func content_for(kind: String, data: Dictionary) -> Dictionary:
	if kind == "level":
		return {
			"band": LEVEL_BAND,
			"rows": [
				["Level", "%02d → %02d" % [int(data.get("from", 0)), int(data.get("to", 0))]],
				["Points", "+%d" % int(data.get("points", 5))],
				["HP", "Restored"],
			],
		}
	if kind == "daily":
		return {"header": "QUEST INFO", "band": "DAILY QUEST COMPLETE" if data.get("done", false) else "DAILY QUEST", "rows": data.get("rows", []), "accent": QUEST_GOLD if data.get("done", false) else SystemStyle.BLUE}
	if kind == "red_gate":
		return {"header": RED_HEADER, "band": "", "rows": [], "warning": GateRanks.RED_NOTICE}
	if kind == "job_change":
		return {"header": JOB_HEADER, "band": "", "rows": [["Trial", "3 waves · 90 seconds"]], "warning": JOB_PROMPT, "accent": QUEST_GOLD}
	if kind == "job_acquired":
		return {"band": JOB_BAND, "rows": [["Job", "Necromancer"], ["Title", "One Who Rose"]], "accent": QUEST_GOLD}
	return {"band": GATE_BAND, "rows": GATE_ROWS}


func show_notice(kind: String, data: Dictionary) -> void:
	var c := content_for(kind, data)
	set_accent(c.get("accent", SystemStyle.BLUE))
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
	layout.add_theme_constant_override("separation", 6)
	m.add_child(layout)
	SystemStyle.header(layout, c.get("header", HEADER), true)
	if c["band"] != "":
		SystemStyle.title_band(layout, c["band"])
	if c.has("warning"):
		var gap := Control.new()
		gap.custom_minimum_size.y = 24
		layout.add_child(gap)
		SystemStyle.warning(layout, c["warning"])
	for r in c["rows"]:
		var pair := SystemStyle.row(layout, r[0], r[1])
		if "→" in r[1]:
			_split_arrow(pair[1], r[1])
	_no_wrap(m)


## "04 → 05": the fonts (even the embedded fallback) have no arrow glyph, so draw it as a node between the two numbers.
func _split_arrow(value: Label, text: String) -> void:
	var parts := text.split(" → ")
	value.text = parts[0]
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var row := value.get_parent()
	var arrow := SystemStyle.arrow_icon()
	row.add_child(arrow)
	var to := Label.new()
	to.text = parts[1]
	to.add_theme_font_override("font", value.get_theme_font("font"))
	to.add_theme_font_size_override("font_size", value.get_theme_font_size("font_size"))
	to.add_theme_color_override("font_color", SystemStyle.TEXT)
	to.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(to)


func _no_wrap(n: Node) -> void:
	if n is Label:
		n.autowrap_mode = TextServer.AUTOWRAP_OFF
	for c in n.get_children():
		_no_wrap(c)
