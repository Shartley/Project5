extends Control
signal action(id: String, payload: Variant)
const Weapons = preload("res://scripts/weapons.gd")
const NAVY := Color("0b1a2e")
const BLUE := Color("3fb8ff")
const GOLD := Color("ffc94a")
const WHITE := Color("dadada")
var game: Node
var page: String = ""
var resources: Dictionary = {}
var bar_labels: Dictionary = {}
var status: Label
var context: Label
var objective: Label
var prompt: Label
var toast_label: Label
var controls: Label
var overlay: ColorRect
var body: VBoxContainer
var page_title: Label
var close_button: Button
var stat_labels: Dictionary = {}
var stat_buttons: Dictionary = {}
## Weapon id -> its Equip button on the Armory page.
var armory_buttons: Dictionary = {}
var points_label: Label
var low_hp: Panel
## The desktop HUD box (top left): outlined System glass around the title and bars.
var hud_panel: PanelContainer
var toast_left: float = 0.0
var shadow_notice: Label
var shadow_notice_left := 0.0
var enemy_one: OptionButton
var enemy_two: OptionButton
var speed_choice: OptionButton
var debug_indicator: Label
## XR only: frames per second on the pause page, for the headset check.
var fps_label: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = create_theme()
	var top := MarginContainer.new()
	add_child(top)
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.add_theme_constant_override("margin_left", 28)
	top.add_theme_constant_override("margin_top", 22)
	top.add_theme_constant_override("margin_right", 28)
	var header := HBoxContainer.new()
	top.add_child(header)
	# The desktop HUD in the System style: an outlined glass box, Oxanium text, red/blue/gold bars.
	hud_panel = PanelContainer.new()
	hud_panel.name = "HudPanel"
	hud_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var hud_style := SystemStyle.box_style(0.55, Color(0.01, 0.03, 0.06, 0.55))
	hud_style.set_content_margin_all(14)
	hud_panel.add_theme_stylebox_override("panel", hud_style)
	header.add_child(hud_panel)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 300
	hud_panel.add_child(left)
	status = text(left, "THE SYSTEM", 20, SystemStyle.TEXT)
	status.add_theme_font_override("font", SystemStyle.font(SystemStyle.OXANIUM, 700, 2))
	for kind in ["HP", "MP", "FATIGUE"]:
		var row := HBoxContainer.new()
		left.add_child(row)
		var title := text(row, kind, 14, SystemStyle.SUB)
		title.add_theme_font_override("font", SystemStyle.font(SystemStyle.OXANIUM, 700, 2))
		title.custom_minimum_size.x = 76
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(145, 14)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.show_percentage = false
		var back := SystemStyle.box_style(0.85, Color(0, 0, 0, 0.5))
		back.set_corner_radius_all(7)
		var fill := style(SystemStyle.RED if kind == "HP" else (SystemStyle.BLUE if kind == "MP" else SystemStyle.GOLD), 7)
		bar.add_theme_stylebox_override("background", back)
		bar.add_theme_stylebox_override("fill", fill)
		row.add_child(bar)
		resources[kind] = bar
		bar_labels[kind] = text(row, "100/100", 14, SystemStyle.TEXT)
		bar_labels[kind].add_theme_font_override("font", SystemStyle.font(SystemStyle.OXANIUM, 600))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	var right := VBoxContainer.new()
	header.add_child(right)
	context = text(right, "PERSONAL CHAMBER", 22, SystemStyle.TEXT)
	context.add_theme_font_override("font", SystemStyle.font(SystemStyle.OXANIUM, 700, 3))
	context.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	objective = text(right, "Complete your daily workout", 16, SystemStyle.GLOW)
	objective.add_theme_font_override("font", SystemStyle.font(SystemStyle.OXANIUM, 600, 1))
	objective.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	debug_indicator = text(right, "", 13, GOLD)
	debug_indicator.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var center := Label.new()
	center.text = "+"
	center.add_theme_color_override("font_color", Color(0.85, 0.94, 1, 0.6))
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	prompt = Label.new()
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_font_size_override("font_size", 28)
	prompt.add_theme_color_override("font_color", SystemStyle.TEXT)
	prompt.add_theme_font_override("font", SystemStyle.font(SystemStyle.EXO2_ITALIC, 700))
	prompt.add_theme_color_override("font_outline_color", Color(SystemStyle.GLOW, 0.55))
	prompt.add_theme_constant_override("outline_size", 6)
	add_child(prompt)
	prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	prompt.offset_left = -600
	prompt.offset_right = 600
	prompt.offset_top = -180
	prompt.offset_bottom = -80
	prompt.add_theme_font_size_override("font_size", 23)
	toast_label = Label.new()
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.add_theme_font_size_override("font_size", 20)
	toast_label.add_theme_color_override("font_color", SystemStyle.GOLD)
	toast_label.add_theme_font_override("font", SystemStyle.font(SystemStyle.OXANIUM, 700, 1))
	add_child(toast_label)
	toast_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	toast_label.offset_left = -500
	toast_label.offset_right = 500
	toast_label.offset_top = 155
	toast_label.offset_bottom = 215
	toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	shadow_notice = toast_label.duplicate() as Label
	add_child(shadow_notice)
	shadow_notice.offset_top = 217
	shadow_notice.offset_bottom = 265
	shadow_notice.add_theme_color_override("font_color", Color("e3caff"))
	shadow_notice.hide()
	controls = Label.new()
	controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	controls.add_theme_font_size_override("font_size", 15)
	controls.add_theme_color_override("font_color", SystemStyle.SUB)
	controls.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	controls.add_theme_constant_override("outline_size", 5)
	controls.add_theme_font_override("font", SystemStyle.font(SystemStyle.OXANIUM, 600, 1))
	add_child(controls)
	controls.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	controls.offset_top = -65
	controls.offset_bottom = -15
	low_hp = Panel.new()
	var warning_style := style(Color(0, 0, 0, 0), 0)
	warning_style.border_color = Color(0.9, 0.15, 0.18, 0.5)
	warning_style.set_border_width_all(8)
	low_hp.add_theme_stylebox_override("panel", warning_style)
	low_hp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(low_hp)
	low_hp.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	low_hp.hide()
	overlay = ColorRect.new()
	overlay.color = Color(0.01, 0.025, 0.045, 0.78)
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	overlay.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -340
	panel.offset_right = 340
	panel.offset_top = -300
	panel.offset_bottom = 300
	var margin := MarginContainer.new()
	for edge in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 24)
	panel.add_child(margin)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 16)
	margin.add_child(stack)
	var heading := HBoxContainer.new()
	stack.add_child(heading)
	page_title = text(heading, "SYSTEM", 28, BLUE)
	page_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close_button = button(heading, "Close", func(): action.emit("close", null))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	stack.add_child(scroll)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	scroll.add_child(body)
	overlay.hide()
	# A captured cursor freezes wherever it was. Over a HUD panel that ate every turn and click.
	for hud: Control in find_children("*", "Control", true, false):
		if hud != overlay and not overlay.is_ancestor_of(hud): hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	PlayerStats.changed.connect(refresh_stats)
	# Rebuild the Armory after the press that changed the weapon has finished.
	PlayerStats.weapon_changed.connect(func(_id: String): _refresh_armory.call_deferred())
	refresh_stats()

static func style(color: Color, radius: int = 6) -> StyleBoxFlat:
	var result := StyleBoxFlat.new()
	result.bg_color = color
	result.set_corner_radius_all(radius)
	result.set_content_margin_all(10)
	return result

static func create_theme() -> Theme:
	var result := Theme.new()
	result.default_font_size = 18
	result.set_color("font_color", "Label", WHITE)
	result.set_color("font_color", "Button", WHITE)
	var panel := style(NAVY)
	panel.border_color = Color("295274")
	panel.set_border_width_all(2)
	result.set_stylebox("panel", "PanelContainer", panel)
	for type in ["Button", "OptionButton"]:
		result.set_stylebox("normal", type, style(Color("1b354e")))
		result.set_stylebox("hover", type, style(Color("275678")))
		result.set_stylebox("pressed", type, style(Color("326b90")))
		result.set_stylebox("disabled", type, style(Color("142638")))
		var focus := style(Color(0, 0, 0, 0))
		focus.border_color = BLUE
		focus.set_border_width_all(2)
		result.set_stylebox("focus", type, focus)
	return result

func text(parent: Node, value: String, size: int = 18, color: Color = WHITE) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label

func paragraph(value: String, color: Color = WHITE) -> void:
	var label := text(body, value, 18, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func button(parent: Node, title: String, callback: Callable) -> Button:
	var result := Button.new()
	result.text = title
	result.custom_minimum_size.y = 42
	result.pressed.connect(callback)
	parent.add_child(result)
	return result

func xr_help() -> String:
	if game.player != null and game.player.one_controller():
		return "One controller: stick up and down walks / flick the stick sideways to snap turn / hold grip and push forward to teleport, release to go"
	var move: String = game.settings.move_stick
	var other: String = game.settings.other_stick()
	return "%s stick move (pull back to walk backwards) / %s stick snap turn, push forward to teleport / click sprint" % [move.capitalize(), other.capitalize()]


func show_page(id: String) -> void:
	page = id
	overlay.visible = not id.is_empty()
	close_button.visible = id not in ["checkpoint_title", "new_game_confirm"]
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	stat_labels.clear()
	stat_buttons.clear()
	armory_buttons.clear()
	points_label = null
	fps_label = null
	if game.room == "shadow_drill" and id == "pause":
		page_title.text = "SHADOW TRAINING"
		button(body, "Resume drill", func(): action.emit("close", null))
		button(body, "Leave drill / return to hub", func(): action.emit("hub", null))
		return
	match id:
		"checkpoint_title":
			page_title.text = "AWAKENING"
			paragraph("Resume your hunt from the last cleared gate.")
			button(body, "Continue", func(): action.emit("continue_game", null))
			button(body, "New Game", func(): action.emit("confirm_new_game", null))
		"new_game_confirm":
			page_title.text = "START A NEW HUNT?"
			paragraph("Your previous checkpoint stays available until you clear a gate and return to the hub in the new game.")
			button(body, "Start New Game", func(): action.emit("new_game", null))
			button(body, "Back", func(): action.emit("cancel_new_game", null))
		"welcome", "pause":
			page_title.text = "AWAKENING" if id == "welcome" else "SYSTEM / PAUSED"
			paragraph("Open a gate from the pause menu." if game.room == "hub" else "Review your stats, change weapons, or resume the hunt.")
			button(body, "Enter chamber" if id == "welcome" else "Resume", func(): action.emit("close", null))
			if game.room == "hub":
				if Progress.portals_open:
					button(body, "Enter the Goblin Warren", func(): action.emit("warren", null))
				if id == "pause" and Progress.workout_state == "available":
					button(body, "Daily Quest", func(): action.emit("daily_quest", null))
				if Progress.workout_state == "available":
					button(body, "Begin daily workout", func(): action.emit("workout", null))
				if Progress.workout_state != "active":
					button(body, "Training", func(): action.emit("training", null))
					if not game.xr_enabled:
						button(body, "Shadow Training", func(): action.emit("shadow_drill", null))
				else:
					button(body, "Abandon workout / enter Penalty Zone", func(): action.emit("abandon", null))
			elif game.room == "training":
				button(body, "Configure training", func(): action.emit("configure", null))
				button(body, "Leave training", func(): action.emit("hub", null))
			elif game.in_gate_room():
				var leave := button(body, "Leave gate (sealed)" if game.sealed_gate() else "Leave gate", func(): action.emit("hub", null))
				leave.disabled = game.sealed_gate()
			button(body, "Status", func(): action.emit("stats", null))
			if game.room == "hub": button(body, "Armory / choose a weapon", func(): action.emit("armory", null))
			if id == "pause":
				button(body, "Tips", func(): action.emit("tips", null))
				button(body, "Body moves: " + ("Buttons" if game.settings.body_moves == "buttons" else "Full body"), func(): action.emit("setting", "body_moves"))
				button(body, "Controllers: " + ("One" if game.settings.controllers == "one" else "Both"), func(): action.emit("setting", "controllers"))
				button(body, "Move stick: " + game.settings.move_stick.capitalize(), func(): action.emit("setting", "move_stick"))
				button(body, "Hands: " + ("Off" if game.settings.hands == "off" else "On"), func(): action.emit("setting", "hands"))
				if game.room == "temple":
					button(body, "Leave the temple", func(): action.emit("leave_temple", null))
				if game.xr_enabled:
					fps_label = text(body, "", 14, Color("8fa9bd"))
			if OS.is_debug_build():
				button(body, "Test controls / F1", func(): action.emit("debug_page", null))
			paragraph(xr_help() + "\nB status (hold B: pause) / Left menu button pause / A start workout\nGrip dagger to block or parry / left grip + lunge to dash\nMenus: right ray + trigger (left if only it works), or poke / %s stick scroll" % ("the same" if game.player.one_controller() else game.settings.other_stick()) if game.xr_enabled else "WASD move  /  mouse look  /  Shift sprint\nE interact  /  Tab status  /  Esc pause\nLeft click attack  /  Right click block & parry  /  Space dash", Color("8fa9bd"))
		"victory":
			page_title.text = "CAMPAIGN COMPLETE"
			var rank_mark := text(body, "S", 80, GOLD)
			rank_mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			var rank_title := text(body, "S-Rank Hunter", 22, WHITE)
			rank_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			paragraph("You cleared the Goblin Warren, defeated Kasaka, and passed the Final Rank Challenge.")
			var names := PackedStringArray()
			for enemy_type: String in Progress.stored_shadow_types:
				names.append(enemy_type.capitalize())
			paragraph("Stored shadows: " + (", ".join(names) if not names.is_empty() else "None"))
			button(body, "Return to the hub", func(): action.emit("close", null))
		"stats":
			page_title.text = "SYSTEM / STATUS"
			points_label = text(body, "", 20, GOLD)
			points_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			var descriptions := ["+2% damage", "+10 HP, 0.5% mitigation", "Faster dash & Fatigue recovery", "+4 ms parry, +1% critical", "+2 MP, stronger shadows"]
			for i in range(PlayerStats.STAT_NAMES.size()):
				var stat: String = PlayerStats.STAT_NAMES[i]
				var row := HBoxContainer.new()
				body.add_child(row)
				var label := text(row, "", 18)
				label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				stat_labels[stat] = label
				var description := text(row, descriptions[i], 14, Color("8fa9bd"))
				description.custom_minimum_size.x = 240
				stat_buttons[stat] = button(row, "+", func(): PlayerStats.spend_point(stat))
			paragraph("Points are permanent for this session. Bonuses start above 10.", Color("8fa9bd"))
			var potion_row := HBoxContainer.new()
			body.add_child(potion_row)
			potion_row.visible = false  # potions are gone
			for kind in ["health", "mana", "tonic"]:
				var potion_button := button(potion_row, ("Hold " if game.xr_enabled else "Use ") + kind.capitalize(), func(): action.emit("potion", kind))
				potion_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button(body, "Armory  /  %s equipped" % PlayerStats.weapon().display_name, func(): action.emit("armory", null))
			refresh_stats()
		"armory":
			page_title.text = "SYSTEM / ARMORY"
			paragraph("Equipped: %s   /   Strength %d" % [PlayerStats.weapon().display_name, PlayerStats.stats.Strength], GOLD)
			for definition: Resource in Weapons.all():
				var weapon_id: String = definition.id
				var owned: bool = PlayerStats.owns_weapon(weapon_id)
				var row := HBoxContainer.new()
				row.add_theme_constant_override("separation", 12)
				body.add_child(row)
				var needs := ("Strength %d" % definition.strength_required) if definition.strength_required > 0 else "no Strength needed"
				var details := "Base %d   /   %d cm blade   /   %s" % [int(definition.base_damage), roundi(Weapons.blade_length(weapon_id) * 100.0), needs]
				if Weapons.is_bow(definition):
					details = "Base %d   /   mana arrows, %d MP each   /   %s" % [int(definition.base_damage), int(definition.mana_cost), needs]
				var info := text(row, "%s\n%s\n%s" % [definition.display_name, details, definition.description if owned else "Locked: " + definition.unlock_hint], 16, WHITE if owned else Color("8fa9bd"))
				info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				var reason: String = PlayerStats.equip_block_reason(weapon_id)
				var equipped: bool = weapon_id == PlayerStats.equipped_weapon
				var title := "Equipped" if equipped else ("Equip" if reason.is_empty() else ("Locked" if not owned else "Needs STR %d" % definition.strength_required))
				var equip_button := button(row, title, func(): action.emit("equip", weapon_id))
				equip_button.custom_minimum_size.x = 150
				equip_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				equip_button.disabled = equipped or not reason.is_empty()
				armory_buttons[weapon_id] = equip_button
			if game.xr_enabled:
				paragraph("Or reach down to the weapon shelf below this window and squeeze right grip on a hilt.", BLUE)
				paragraph("Swords: hold right grip and swing; faster swings hit harder. Mana Bow (left hand): right trigger on the string, pull back and let go; a fuller draw hits harder.", Color("8fa9bd"))
			else:
				paragraph("Left click to attack; swords reach further than daggers. With the Mana Bow, hold left click to draw and let go to shoot at the crosshair.", Color("8fa9bd"))
			button(body, "Status & potions", func(): action.emit("stats", null))
		"training":
			page_title.text = "SYSTEM / TRAINING"
			paragraph("Select one or two opponents. Seven Perfect parries in ten attacks at full speed against one type earns mastery.")
			enemy_one = enemy_selector(false)
			enemy_two = enemy_selector(true)
			speed_choice = OptionButton.new()
			for label in ["100% speed / mastery enabled", "75% speed / practice", "50% speed / practice"]:
				speed_choice.add_item(label)
			body.add_child(speed_choice)
			button(body, "Begin round", func():
				var types: Array[String] = [enemy_one.get_item_metadata(enemy_one.selected)]
				var second: String = enemy_two.get_item_metadata(enemy_two.selected)
				if not second.is_empty(): types.append(second)
				action.emit("start_training", {"types": types, "speed": [1.0, 0.75, 0.5][speed_choice.selected]})
			)
			paragraph("Mastered: " + (", ".join(Progress.mastered_types) if not Progress.mastered_types.is_empty() else "none yet"), GOLD)
			if not Progress.stored_shadow_types.is_empty():
				var names := PackedStringArray()
				for enemy_type: String in Progress.stored_shadow_types:
					names.append(enemy_type.capitalize())
				paragraph("Stored shadows: " + ", ".join(names), BLUE)
			paragraph(game.practice.last_report, BLUE)
			button(body, "Return to hub", func(): action.emit("hub", null))
		"debug":
			page_title.text = "SYSTEM / TEST CONTROLS"
			paragraph("These controls change this session. Reset restores all starting values and rewards.", GOLD)
			var commands := {"xp": "+200 XP", "points": "+5 stat points", "damage": "Take 25 damage", "low_hp": "Level 5 / low HP scenario", "mp": "Empty MP", "fatigue": "Fatigue 100 / lock sprint and dash", "rest": "Advance resource recovery 5 seconds", "potions": "Refill potion inventory", "awake": "Toggle awake-enemy test override", "portals": "Open portals (skip the workout)", "warren": "Simulate Warren clear", "nest": "Simulate Nest clear", "shadow": "Simulate stored Spitter shadow", "weapons": "Unlock all weapons", "penalty": "Enter Penalty Zone", "advance_penalty": "Advance Penalty clock 30 seconds", "mastery": "Set up 6 Perfect / 3 late round", "simulate_squat": "Replay XR squat sample", "simulate_punch": "Replay XR punch sample", "reset": "Reset entire session"}
			for command: String in commands:
				button(body, commands[command], func(): action.emit("debug", command))

func enemy_selector(optional: bool) -> OptionButton:
	var picker := OptionButton.new()
	if optional:
		picker.add_item("Second opponent: none")
		picker.set_item_metadata(0, "")
	for enemy_type: String in Progress.unlocked_types:
		picker.add_item(enemy_type.capitalize() + (" / Mastered" if Progress.is_mastered(enemy_type) else ""))
		picker.set_item_metadata(picker.item_count - 1, enemy_type)
	body.add_child(picker)
	return picker

func refresh_stats() -> void:
	if status == null:
		return
	var stats: Node = game.combat_stats()
	status.text = "PRACTICE RESOURCES" if game.room == "shadow_drill" else "LV %02d  /  RANK %s  /  %s" % [stats.level, stats.rank, "MAX" if stats.level == 50 else "%d / %d XP" % [stats.xp, stats.xp_cost()]]
	var values := {"HP": [stats.hp, stats.max_hp()], "MP": [stats.mp, stats.max_mp()], "FATIGUE": [stats.fatigue, 100.0]}
	for kind: String in values:
		resources[kind].max_value = values[kind][1]
		resources[kind].value = values[kind][0]
		bar_labels[kind].text = "%d/%d" % [ceili(values[kind][0]), int(values[kind][1])]
	if is_instance_valid(points_label):
		points_label.text = "%d AVAILABLE POINTS" % PlayerStats.points
	for stat: String in stat_labels:
		stat_labels[stat].text = "%s   %d" % [stat, PlayerStats.stats[stat]]
		stat_buttons[stat].disabled = PlayerStats.points <= 0
	low_hp.visible = stats.hp < stats.max_hp() * 0.3

func notify(message: String) -> void:
	toast_label.text = message
	toast_left = 5.0

func notify_shadow(message: String) -> void:
	shadow_notice.text = message
	shadow_notice_left = 5.0

func update_view(delta: float) -> void:
	if is_instance_valid(fps_label):
		fps_label.text = "FPS %d" % Engine.get_frames_per_second()
	shadow_notice_left = maxf(0.0, shadow_notice_left - delta)
	shadow_notice.visible = shadow_notice_left > 0.0 and not game.menu_open
	toast_left = maxf(0.0, toast_left - delta)
	toast_label.visible = toast_left > 0.0 and not game.boss_tag_showing()  # the boss tag takes the top of the view
	debug_indicator.text = ("TEST STATE MODIFIED  /  " if game.test_modified else "") + ("SIMULATED XR" if game.simulated_xr else ("OPENXR" if game.xr_enabled else "KEYBOARD + MOUSE"))
	context.text = {"hub": "PERSONAL CHAMBER", "training": "PRACTICE CHAMBER", "penalty": "PENALTY ZONE", "warren": GateRanks.room_title(game.gate_rank, game.gate_red), "trial": "JOB CHANGE TRIAL", "temple": "THE DOUBLE DUNGEON", "tutorial": "TRAINING HALL", "practice": "PRACTICE DUNGEON"}.get(game.room, "SYSTEM")
	if game.is_campaign_gate():
		context.text = game.gate_title() + ("" if game.campaign_id() == "trial" else "  /  RANK " + game.gate_rank)
	objective.text = "LOW HP!  /  " if low_hp.visible else ""
	objective.text += "SPRINT / DASH LOCKED" if PlayerStats.exhausted else "%d STAT POINTS AVAILABLE" % PlayerStats.points
	controls.visible = game.room != "tutorial" and game.room != "practice"
	controls.text = "WASD Move   Mouse/Arrows Look   Shift Sprint   LMB Attack (hold: draw bow)   RMB/R Parry/Block   Space Dash\nTab Status   Esc Pause   F1 Test Controls"
	var show_shadow_controls: bool = (game.is_campaign_gate() or game.room == "warren") and not game.xr_enabled
	controls.offset_top = -85 if show_shadow_controls else -65
	if show_shadow_controls:
		controls.text += "\n" + game.shadow_controls()
	if game.workout.active:
		var key: String = "SPACE / SQUAT" if game.workout.action() == "squat" else "J or K / PUNCH"
		var until: float = maxf(0.0, game.workout.next_beat - game.workout.elapsed)
		prompt.text = "%s   %d / 30\n%s" % [key, game.workout.reps, "NOW" if until <= 0.15 else "Beat in %.1f" % until]
		if game.xr_enabled:
			var how: String = "Lower then stand fully" if game.workout.action() == "squat" else "Strike the glowing pads"
			if game.settings.body_moves == "buttons":
				how = "Press A on the beat"
			prompt.text = "%s  %d / 30\n%s" % [game.workout.action().to_upper(), game.workout.reps, how]
	elif game.room == "training":
		prompt.text = "[%s]\n%d / 10  /  %s" % [game.last_grade, game.practice.grades.size(), game.practice.last_report]
	elif game.room == "penalty":
		prompt.text = "SURVIVE  %02d:%02d\n%d / 4 CENTIPEDES" % [int(180 - game.penalty.elapsed) / 60, int(180 - game.penalty.elapsed) % 60, game.penalty.alive]
	elif game.room == "warren":
		var left: int = game.encounter.queue.size() + game.encounter.active
		prompt.text = ("%s\n%d ENEMIES LEFT" % [game.encounter.title(), left]) if game.encounter.running else "GATE CLEARED\nWALK INTO THE EXIT PORTAL"
	elif game.room == "shadow_drill":
		context.text = "SHADOW TRAINING"
		prompt.text = game.shadow_drill.instruction(game.drill_corpse_available())
		controls.text = "Practice resources only   /   Esc to pause or leave"
		objective.text = ""
	elif game.is_campaign_gate():
		prompt.text = game.warren_prompt()
		if game.xr_enabled and not game.encounter.running:
			prompt.text = game.warren_recap.text + "\n" + prompt.text
	elif game.room == "trial":
		prompt.text = ("%s / %d\n%d SECONDS LEFT" % [game.job_trial.wave_title(), JobTrial.WAVES, ceili(game.job_trial.time_left())]) if game.job_trial.running else "JOB ACQUIRED\nWALK INTO THE EXIT PORTAL"
	elif game.room == "temple":
		prompt.text = game.temple.hint()
	elif game.room == "tutorial" or game.room == "practice":
		prompt.text = game.tutorial.hint()
	else:
		if Progress.workout_state == "available" and game.daily_quest.auto_offer:
			prompt.text = ("A / BEGIN WORKOUT" if game.xr_enabled else "E / BEGIN WORKOUT")
		elif Progress.portals_open:
			prompt.text = "A GATE IS OPEN\n" + ("Walk in, or press A near it" if game.xr_enabled else "Walk in, or press E near it")
		elif Progress.workout_state == "available":
			# The Daily Quest window carries the goals; the line only says where the fights are.
			prompt.text = "FIND A GATE\n" + ("Hold B  ›  OPEN A GATE" if game.xr_enabled else "Esc  ›  OPEN A GATE")
		else:
			prompt.text = "DAILY QUEST COMPLETE\n" + ("Hold B for the menu" if game.xr_enabled else "Esc for the menu")
	# The lesson panel already says it: the flat line would repeat it at the bottom of the screen.
	prompt.visible = not (game.tutorial != null and game.tutorial.panel_showing())
	if game.player.look_free and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		objective.text = "CLICK THE GAME TO CAPTURE THE MOUSE"

## Deferred, so it looks again: taking a weapon off the VR shelf closes the menu in the same frame.
func _refresh_armory() -> void:
	if page == "armory" and game.menu_open:
		show_page("armory")
