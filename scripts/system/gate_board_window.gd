class_name GateBoardWindow
extends SystemWindow
## The gate board (from the pause menu at home, when no gate is open): one gate below your rank, one at
## it and one above (marked DANGER), each with its rank, name and level. Picking one opens it on your wall.

signal picked(rank: String)
signal campaign_picked(id: String)
signal back_pressed

const WINDOW_SIZE := Vector2(0.5, 0.62)
const WINDOW_PIXELS := Vector2i(600, 744)
const LEVELS := {"E": 1, "D": 5, "C": 10, "B": 15, "A": 20, "S": 30}

var _layout: VBoxContainer
var _rows: Array[Button] = []
## Samaii's campaign gates, under the ranked ones.
var campaign_rows: Array[Button] = []
const Campaign = preload("res://scripts/campaign.gd")


func _init() -> void:
	super()
	set_window_size(WINDOW_SIZE, WINDOW_PIXELS)
	var m := MarginContainer.new()
	m.name = "Layout"
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for k in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + k, 20)
	content.add_child(m)
	_layout = VBoxContainer.new()
	_layout.add_theme_constant_override("separation", 12)
	m.add_child(_layout)
	SystemStyle.header(_layout, "GATES", true)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_layout.add_child(spacer)
	var back := PauseWindow.row_button(_layout, "BACK", "", true)
	back.pressed.connect(func(): back_pressed.emit())
	SystemStyle.no_wrap(m)


## The ranks on offer for a player's rank: one below (if any), theirs, one above (if any).
static func options_for(rank: String) -> Array:
	var i: int = GateRanks.RANKS.find(rank)
	var out: Array = []
	for j in [i - 1, i, i + 1]:
		if j >= 0 and j < GateRanks.RANKS.size():
			out.append(GateRanks.RANKS[j])
	return out


static func label_for(rank: String, player_rank: String) -> String:
	var danger := GateRanks.RANKS.find(rank) > GateRanks.RANKS.find(player_rank)
	return "Rank %s  ·  Lv %d+%s" % [rank, int(LEVELS[rank]), "  ·  DANGER" if danger else ""]


func show_options(player_rank: String, progress: Node = null) -> void:
	for b in _rows:
		_layout.remove_child(b)
		b.queue_free()
	_rows.clear()
	var at := 1
	for rank: String in options_for(player_rank):
		var b := PauseWindow.row_button(_layout, label_for(rank, player_rank), "", rank == player_rank)
		var r := rank
		b.pressed.connect(func(): picked.emit(r))
		_layout.move_child(b, at)
		at += 1
		_rows.append(b)
	for b in campaign_rows:
		_layout.remove_child(b)
		b.queue_free()
	campaign_rows.clear()
	for id: String in Campaign.ORDER:
		var open := progress == null or Campaign.unlocked(id, progress)
		var b := PauseWindow.row_button(_layout, "%s%s" % [Campaign.GATES[id].name, "" if open else "  ·  LOCKED"], "", false)
		b.disabled = not open
		var picked_id := id
		b.pressed.connect(func(): campaign_picked.emit(picked_id))
		_layout.move_child(b, at)
		at += 1
		campaign_rows.append(b)
	SystemStyle.no_wrap(_layout)
	mark_dirty()


func row_labels() -> Array:
	return _rows.map(func(b): return b.text)
