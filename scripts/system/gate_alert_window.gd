class_name GateAlertWindow
extends SystemWindow
## The System's gate alert: announces that a gate has opened. One OK button.

signal ok_pressed

const HEADER := "ALERT"
const TITLE := "A GATE HAS OPENED"
const ROWS := [["Rank", "E"], ["Gate", "Goblin Warren"], ["Inside", "Goblins · Kobolds"]]
const WARNING := "Clear the gate before it closes on you"

var _root: MarginContainer


static func rows_for(rank: String) -> Array:
	if rank == "E":
		return ROWS
	return [["Rank", rank], ["Gate", GateRanks.gate_name(rank)], ["Inside", GateRanks.INSIDE[rank]]]


## One of Samaii's campaign gates: its own name and goal.
static func campaign_rows(id: String) -> Array:
	var g: Dictionary = load("res://scripts/campaign.gd").GATES[id]
	return [["Rank", g.rank], ["Gate", g.name], ["Goal", g.objective]]


func show_alert(rank := "E", campaign := "") -> void:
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
	SystemStyle.title_band(layout, TITLE)
	for r in (campaign_rows(campaign) if campaign != "" else rows_for(rank)):
		SystemStyle.row(layout, r[0], r[1])
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(spacer)
	SystemStyle.warning(layout, WARNING)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	layout.add_child(h)
	SystemStyle.button(h, "OK", true).pressed.connect(func(): ok_pressed.emit())
	_no_wrap(m)


## Single-line labels: a wrapping Label reports a tiny minimum width, which blows up the layout height.
func _no_wrap(n: Node) -> void:
	if n is Label:
		n.autowrap_mode = TextServer.AUTOWRAP_OFF
	for c in n.get_children():
		_no_wrap(c)
