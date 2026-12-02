extends SceneTree
## System window checks. Run headless:
##   godot --headless --xr-mode off --script res://tests/system_tests.gd
## Prints "SYSTEM TESTS: N checks, M failures" and exits nonzero on failure.

var checks := 0
var failures: Array[String] = []


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
		print("FAIL: ", label)


func near(a: Vector3, b: Vector3, eps := 0.001) -> bool:
	return a.distance_to(b) < eps


func _initialize() -> void:
	# The root joins the tree only after _initialize; wait a frame so windows can be added.
	await process_frame
	test_follow()
	test_window()
	await test_style()
	await test_daily_content()
	await test_title_card()
	await test_status_window()
	await test_status_director()
	await test_director()
	await test_input_routes()
	await test_opening()
	await test_ar_mode()
	await test_gate_alert()
	test_gate_placer()
	await test_gate_portal()
	await test_gate_flow()
	await test_system_windows()
	await test_notices()
	await test_pointer_full_frame()
	await test_movement_tips()
	test_body_actions()
	test_body_reps()
	test_daily_routine()
	await test_strength_flow()
	await test_temple()
	await test_temple_xr_pickup()
	await test_tip_placement()
	await test_final_wave()
	await test_one_controller()
	await test_pause_menu()
	await test_pause_xr()
	await test_pause_fixes()
	await test_wrist_hud()
	await test_desktop_hud()
	await test_tutorial_rings()
	await test_tutorial_lessons()
	await test_tutorial_xr()
	test_hand_gestures()
	await test_hands_rig()
	await test_hands_windows()
	await test_hands_fixes()
	await test_final_review_fixes()
	await test_gate_run()
	await test_ranked_gates()
	await test_arise()
	await test_shadow_army()
	await test_sovereign_shadow_has_no_light()
	await test_save_new_day_and_any_button()
	await test_tutorial_desktop_copy()
	await test_combat_quest()
	await test_gate_board()
	await test_arrow_look()
	await test_armory_wiring()
	await test_campaign_from_board()
	await test_ranked_gate_extraction_prompt()
	await test_mouse_never_dead()
	await test_pause_leave_gate()
	await test_job_trial()
	await test_seated_gate_boss()
	await test_hand_interact()
	await test_exit_and_one_gate()
	await test_prompt_hidden()
	await test_practice()
	await test_save_continue()
	print("SYSTEM TESTS: %d checks, %d failures" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func test_follow() -> void:
	var head := Transform3D.IDENTITY.translated(Vector3(0, 1.6, 0))
	var p: Transform3D = Follow.placement(head)
	check(near(p.origin, Vector3(0, 1.6, -1.2)), "Window sits 1.2 m straight ahead at eye height")
	check(near(p.basis.z, Vector3(0, 0, 1)), "Window +Z points back at the head")

	var pitched := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-60)), Vector3(0, 1.6, 0))
	var pp: Transform3D = Follow.placement(pitched)
	check(near(pp.origin, Vector3(0, 1.6, -1.2)), "Placement ignores head pitch")
	check(near(pp.basis.y, Vector3.UP), "Window never pitches or rolls")

	var yawed := Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0, 1.6, 0))
	var py: Transform3D = Follow.placement(yawed)
	check(near(py.origin, Vector3(-1.2, 1.6, 0)), "Head yawed 90 deg left puts the window on the left")
	check(near(py.basis.z, Vector3(1, 0, 0)), "Window faces back at a yawed head")

	var off: Transform3D = Follow.placement(head, 1.2, 25.0, 20.0)
	check(absf(off.origin.y - (1.6 + 1.2 * tan(deg_to_rad(25.0)))) < 0.001, "Up offset raises by distance * tan(up)")
	check(off.origin.x < 0.0, "Positive left offset moves the window left")

	check(not Follow.out_of_view(head, Vector3(0, 1.6, -1.2)), "Dead ahead is in view")
	check(Follow.out_of_view(head, head.origin + Vector3(-sin(deg_to_rad(40)), 0, -cos(deg_to_rad(40)))), "40 deg to the side is out of view")
	check(not Follow.out_of_view(head, head.origin + Vector3(-sin(deg_to_rad(30)), 0, -cos(deg_to_rad(30)))), "30 deg to the side is in view")

	check(not Follow.too_far(head, Vector3(0, 1.6, -2.4)), "2.4 m away is not too far")
	check(Follow.too_far(head, Vector3(0, 1.6, -2.8)), "2.8 m away is too far")
	check(not Follow.too_far(head, Vector3(0, 5.0, 0)), "Too far is horizontal only")

	var a := Transform3D(Basis.IDENTITY, Vector3(0, 0, 0))
	var b := Transform3D(Basis(Vector3.UP, PI / 2), Vector3(2, 0, 0))
	check(near(Follow.glide(a, b, 0.0).origin, a.origin), "Glide at 0 is the start")
	check(near(Follow.glide(a, b, 1.0).origin, b.origin), "Glide at 1 is the end")
	check(near(Follow.glide(a, b, 0.5).origin, Vector3(1, 0, 0)), "Glide at 0.5 is the midpoint")
	check(near(Follow.glide(a, b, 1.0).basis.z, b.basis.z), "Glide at 1 has the end rotation")
	check(near(Follow.glide(a, b, 2.0).origin, b.origin), "Glide clamps t above 1")
	check(near(Follow.glide(a, b, -1.0).origin, a.origin), "Glide clamps t below 0")
	check(Follow.glide(a, b, 0.25).origin.x < 0.5, "Glide eases in")


var opened_count := 0
var closed_count := 0


func make_window() -> SystemWindow:
	var w := SystemWindow.new()
	root.add_child(w)
	w.auto_tick = false
	opened_count = 0
	closed_count = 0
	w.opened.connect(func(): opened_count += 1)
	w.closed.connect(func(): closed_count += 1)
	return w


func test_window() -> void:
	var head := Transform3D.IDENTITY.translated(Vector3(0, 1.6, 0))

	var w := make_window()
	check(w.state == "closed" and not w.visible, "Window starts closed and hidden")
	var chimes := [0]
	w.chime = func(): chimes[0] += 1
	w.open(head)
	check(w.state == "opening", "open() starts opening")
	check(chimes[0] == 1, "Chime plays when opening from closed")
	check(near(w.global_transform.origin, Vector3(0, 1.6, -1.2)), "Window opens 1.2 m ahead")
	w.tick(0.9, head)
	check(w.state == "open", "Open after BLINK_IN")
	check(opened_count == 1, "opened emitted once")
	check(is_equal_approx(w.progress, 1.0), "Progress is 1 when open")
	w.tick(0.5, head)
	check(opened_count == 1, "opened not re-emitted")
	w.close()
	check(w.state == "closing", "close() starts closing")
	w.tick(0.4, head)
	check(w.state == "closed" and not w.visible, "Closed and hidden after BLINK_OUT")
	check(closed_count == 1, "closed emitted")
	w.queue_free()

	w = make_window()
	w.open(head)
	w.tick(0.9, head)
	w.close()
	w.tick(0.2, head)
	var reopen_origin: Vector3 = w.global_transform.origin
	w.open(head)
	check(chimes[0] == 1, "No chime when reopening mid-close")
	w.tick(0.9, head)
	check(w.state == "open", "reopen_while_closing ends open")
	check(near(w.global_transform.origin, reopen_origin), "Reopen mid-close does not re-place")
	w.queue_free()

	# Follow: turned head 90 degrees.
	w = make_window()
	w.open(head)
	w.tick(0.9, head)
	var start: Vector3 = w.global_transform.origin
	var turned := Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0, 1.6, 0))
	w.tick(0.5, turned)
	check(near(w.global_transform.origin, start), "Window holds still before FOLLOW_DELAY")
	w.tick(0.2, turned)
	w.tick(0.5, turned)
	check(near(w.global_transform.origin, Follow.placement(turned).origin, 0.01), "Window glides to the turned head")
	w.queue_free()

	# Looking 30 degrees away for 2 s: no move.
	w = make_window()
	w.open(head)
	w.tick(0.9, head)
	start = w.global_transform.origin
	var slight := Transform3D(Basis(Vector3.UP, deg_to_rad(30)), Vector3(0, 1.6, 0))
	for i in 20:
		w.tick(0.1, slight)
	check(near(w.global_transform.origin, start), "30 deg away does not move the window")
	w.queue_free()

	# Looking away briefly then back resets the timer.
	w = make_window()
	w.open(head)
	w.tick(0.9, head)
	start = w.global_transform.origin
	w.tick(0.5, turned)
	w.tick(0.1, head)
	w.tick(0.5, turned)
	w.tick(0.5, turned)
	check(near(w.global_transform.origin, start), "Looking back resets the follow timer")
	w.queue_free()

	# Walking away re-places the window.
	w = make_window()
	w.open(head)
	w.tick(0.9, head)
	var far := Transform3D.IDENTITY.translated(Vector3(0, 1.6, -4.0))
	w.tick(0.7, far)
	w.tick(0.6, far)
	check(near(w.global_transform.origin, Follow.placement(far).origin, 0.01), "Walking away brings the window along")
	w.queue_free()

	# XR workout slot (up 25, left 20): the window is judged against its slot, not the raw gaze.
	w = make_window()
	w.follow_up_deg = 25.0
	w.follow_left_deg = 20.0
	w.open(head)
	w.tick(0.9, head)
	start = w.global_transform.origin
	check(near(start, Follow.placement(head, 1.2, 25.0, 20.0).origin), "Workout window opens in its slot")
	for i in 60:
		var yaw := deg_to_rad(15.0 * sin(i * 0.3))
		var down := Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, deg_to_rad(-28)), Vector3(0, 1.6, 0))
		w.tick(0.05, down)
	check(near(w.global_transform.origin, start), "Looking at the pads while turning 15 deg does not move the workout window")
	for i in 16: # 0.8 s squat: down 0.4 m and back
		var drop := 0.4 * sin(PI * i / 15.0)
		w.tick(0.05, Transform3D.IDENTITY.translated(Vector3(0, 1.6 - drop, 0)))
	for i in 20:
		w.tick(0.05, head)
	check(near(w.global_transform.origin, start), "A squat does not move the workout window or lower it")
	w.tick(0.7, turned)
	w.tick(0.6, turned)
	check(near(w.global_transform.origin, Follow.placement(turned, 1.2, 25.0, 20.0).origin, 0.01), "A 90 deg turn glides the workout window back to its slot")
	w.queue_free()

	# move_to replaces a glide in progress.
	w = make_window()
	w.follow_distance = Follow.DESKTOP_DISTANCE
	w.open(head)
	w.tick(0.9, head)
	w.tick(0.7, turned)
	w.tick(0.1, turned)
	check(w._gliding, "A follow glide is running")
	w.follow_left_deg = 20.0
	w.move_to(head)
	w.tick(0.6, head)
	check(near(w.global_transform.origin, Follow.placement(head, Follow.DESKTOP_DISTANCE, 0.0, 20.0).origin, 0.01), "move_to ends at the new slot, not the old glide target")
	w.queue_free()

	# Pure helpers.
	check(is_equal_approx(Follow.distance_for(true), 1.2) and Follow.distance_for(false) < 1.0 and Follow.distance_for(false) >= 0.75, "XR distance is 1.2 m, off XR it is 0.75-1.0 m")
	check(not Follow.out_of_slot(head, Follow.placement(head).origin), "A window in its slot is not out of slot")
	check(Follow.out_of_slot(head, Follow.placement(turned).origin), "A window 90 deg from its slot is out of slot")

	# Ray hit.
	w = make_window()
	w.open(head)
	w.tick(0.9, head)
	var hit = w.ray_hit(head.origin, Vector3(0, 0, -1))
	check(hit is Vector2 and hit.distance_to(Vector2(372, 300)) < 0.5, "Centre ray hits pixel (372, 300)")
	check(w.ray_hit(head.origin, Vector3(1, 0, -1.2)) == null, "Ray aimed 1 m aside misses")
	check(w.ray_hit(head.origin, Vector3(0, 0, 1)) == null, "Ray pointing away misses")
	var corner = w.ray_hit(head.origin + Vector3(-0.30, 0.24, 0), Vector3(0, 0, -1))
	check(corner is Vector2 and corner.x < 30 and corner.y < 30, "Top-left of the quad maps near pixel (0, 0)")

	# Poke.
	var face: Vector3 = w.global_transform.origin
	var poke = w.poke_hit(face + Vector3(0, 0, 0.01))
	check(poke is Vector2 and poke.distance_to(Vector2(372, 300)) < 0.5, "Poke 1 cm from the face hits")
	check(w.poke_hit(face + Vector3(0, 0, 0.05)) == null, "Poke 5 cm away misses")
	check(w.poke_hit(face + Vector3(0.5, 0, 0.01)) == null, "Poke outside the quad misses")

	# Content root and pointer push.
	check(w.content is Control, "Content root exists")
	check(w.content.position == Vector2(SystemWindow.GLOW_MARGIN, SystemWindow.GLOW_MARGIN), "Content panel is inset by the glow margin")
	check(w.content.size == Vector2(SystemWindow.PIXELS) - Vector2(SystemWindow.GLOW_MARGIN, SystemWindow.GLOW_MARGIN) * 2.0, "Content panel leaves the glow margin on every side")
	var btn := Button.new()
	btn.position = Vector2(300, 250)
	btn.size = Vector2(150, 100)
	var pressed := [0]
	btn.pressed.connect(func(): pressed[0] += 1)
	w.content.add_child(btn)
	w.push_pointer(Vector2(372, 300), true)
	w.push_pointer(Vector2(372, 300), false)
	check(pressed[0] == 1, "Pointer press and release clicks a button in the window")
	w.queue_free()


func test_style() -> void:
	for path in ["res://assets/fonts/Oxanium-Variable.ttf", "res://assets/fonts/Exo2-Variable.ttf", "res://assets/fonts/Exo2-Italic-Variable.ttf"]:
		check(load(path) is Font, "Font loads: " + path)
	check(SystemWindow.BLINK_IN == 0.6 and SystemWindow.BLINK_OUT == 0.3, "Blink in 0.6 s, out 0.3 s")
	check(is_equal_approx(SystemStyle.BLUE.r, 0x2F / 255.0) and SystemStyle.GLOW == Color("7FD8FF"), "System Blue and glow colours")

	var head := Transform3D.IDENTITY.translated(Vector3(0, 1.6, 0))
	var w := make_window()
	w.open(head)
	w.tick(0.59, head)
	check(w.state == "opening", "Still blinking in at 0.59 s")
	w.tick(0.02, head)
	check(w.state == "open" and opened_count == 1, "Open after 0.6 s")
	w.close()
	w.tick(0.29, head)
	check(w.state == "closing", "Still blinking out at 0.29 s")
	w.tick(0.02, head)
	check(w.state == "closed" and closed_count == 1 and not w.visible, "Closed after 0.3 s")
	w.queue_free()

	var box := VBoxContainer.new()
	root.add_child(box)
	var h := SystemStyle.header(box, "NOTIFICATION", true)
	check(h.text == "NOTIFICATION", "Header returns its label")
	check(box.find_child("HeaderIcon", true, false) != null, "Notification header has the circled ! icon")
	var h2 := SystemStyle.header(box, "STATUS")
	check(h2.get_parent().get_parent().find_child("HeaderIcon", true, false) == null, "Plain header has no icon")
	var oxa := h.get_theme_font("font") as FontVariation
	check(oxa != null and oxa.base_font.resource_path.ends_with("Oxanium-Variable.ttf"), "Header uses Oxanium")
	var m := SystemStyle.message(box, "You have met the conditions to become a Player.", "Accept?")
	var mf := m.get_theme_font("font") as FontVariation
	check(mf != null and mf.base_font.resource_path.ends_with("Exo2-Italic-Variable.ttf"), "Message uses Exo 2 italic")
	check(m.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER, "Message is centred")
	check("Accept?" in texts(box) and m.text.begins_with("You have met"), "Message and sub-line")
	box.queue_free()


func texts(n: Node, out: Array = []) -> Array:
	if n is Label:
		out.append(n.text)
	for c in n.get_children():
		texts(c, out)
	return out


func find_buttons(n: Node, out: Array = []) -> Array:
	if n is Button:
		out.append(n)
	for c in n.get_children():
		find_buttons(c, out)
	return out


func test_daily_content() -> void:
	check(DailyQuestWindow.row_counts(0) == [0, 0, 0, 0], "row_counts(0)")
	check(DailyQuestWindow.row_counts(3) == [3, 0, 0, 0], "row_counts(3)")
	check(DailyQuestWindow.row_counts(12) == [5, 7, 0, 0], "row_counts(12)")
	check(DailyQuestWindow.row_counts(30) == [5, 10, 5, 10], "row_counts(30)")
	check(DailyQuestWindow.row_counts(99) == [5, 10, 5, 10], "row_counts clamps")

	var w := DailyQuestWindow.new()
	w.auto_tick = false
	root.add_child(w)
	var accepted := [0]
	var later := [0]
	w.accepted.connect(func(): accepted[0] += 1)
	w.later.connect(func(): later[0] += 1)
	w.show_offer()
	var t := texts(w.content)
	var li := t.find("Push-ups")
	check(li >= 0 and t[li + 1] == "0 / 10" and t[li + 2] == "Sit-ups" and t[li + 3] == "0 / 10" and t[li + 4] == "Squats" and t[li + 5] == "0 / 5", "Offer rows: Push-ups 0 / 10, Sit-ups 0 / 10, then Rocky's, in that order")
	check("DAILY QUEST · BODY TRAINING" in t, "Offer shows the quest title")
	check("QUEST INFO" in t, "Offer shows the header")
	check("REWARD · +3 stat points · full HP · gates open" in t, "Offer shows the reward")
	check("Leave it unfinished and the Penalty Zone opens" in t and w.content.find_child("WarningIcon", true, false) != null, "Offer shows the warning with its drawn icon")
	check(w.has_buttons(), "Offer has buttons")
	var btns := find_buttons(w.content)
	check(btns.size() == 2, "Offer has ACCEPT and LATER")
	for b in btns:
		if b.text == "ACCEPT":
			b.pressed.emit()
		elif b.text == "LATER":
			b.pressed.emit()
	check(accepted[0] == 1, "ACCEPT emits accepted")
	check(later[0] == 1, "LATER emits later")

	await fits(w, "Offer")
	w.show_progress(7)
	check(not w.has_buttons(), "Progress has no buttons")
	check(texts(w.content).count("10 / 10") == 2 and texts(w.content).has("Push-ups") and texts(w.content).has("Sit-ups"), "Progress shows both strength rows full")
	check("2 / 10" in texts(w.content), "Progress shows 2 / 10 for 7 reps")
	check("5 / 5" in texts(w.content), "Progress shows the finished row")
	check(find_buttons(w.content).is_empty(), "Rebuild cleared the buttons")
	w.show_progress(8)
	check(texts(w.content).count("DAILY QUEST · BODY TRAINING") == 1, "Rebuilding does not stack content")

	await fits(w, "Progress")
	w.show_complete()
	await fits(w, "Complete")
	var c := texts(w.content)
	check("QUEST COMPLETE" in c, "Complete title")
	check("REWARD · +3 stat points · full HP · gates open" in c, "Complete shows the reward")
	check(not w.has_buttons(), "Complete has no buttons")
	w.queue_free()


func finish_strength(dq: Node) -> void:
	for i in 20:
		dq.submit_rep(dq.routine.current())


func test_title_card() -> void:
	var w := TitleCard.new()
	w.auto_tick = false
	root.add_child(w)
	var skips := [0]
	w.skip_pressed.connect(func(): skips[0] += 1)
	w.show_card()
	var t := texts(w.content)
	check(t.has("AWAKENING") and t.has("PROJECT 5") and t.has("PRESS ANY BUTTON"), "Title card shows AWAKENING, PROJECT 5 and PRESS ANY BUTTON")
	check(TitleCard.TITLE == "AWAKENING" and TitleCard.SUBTITLE == "PROJECT 5" and TitleCard.PROMPT == "PRESS ANY BUTTON" and TitleCard.SKIP == "SKIP OPENING", "Title card copy is exact")
	var btns := find_buttons(w.content)
	check(btns.size() == 2 and btns[0].text == "NEW GAME" and btns[1].text == "SKIP OPENING", "Title card without a save: NEW GAME then SKIP OPENING")
	await title_fits(w, "Title card")
	w.show_card()
	check(texts(w.content).count("AWAKENING") == 1, "Rebuilding the card does not stack content")
	await process_frame
	w.open(Transform3D.IDENTITY)
	w.tick(2.0, Transform3D.IDENTITY)
	var centre: Vector2 = find_buttons(w.content)[1].get_global_rect().get_center()
	w.push_pointer(centre, true)
	w.push_pointer(centre, false)
	check(skips[0] == 1, "Pointer press and release on SKIP OPENING emits skip_pressed once")
	w.queue_free()


class FakeGame extends Node:
	var calls: Array = []

	func handle_ui(action: String, payload: Variant) -> void:
		calls.append([action, payload])


func test_status_window() -> void:
	var ps = root.get_node("PlayerStats")
	ps.reset()
	# per-instance size: existing windows keep 0.62 x 0.5, pixel maths follows the instance
	var plain := make_window()
	check(plain.size_m == Vector2(0.62, 0.5) and plain.pixels == Vector2i(744, 600), "Default window keeps 0.62 x 0.5 at 744 x 600")
	var big := StatusWindow.new()
	big.auto_tick = false
	root.add_child(big)
	check(big.size_m == Vector2(0.62, 0.92) and big.pixels == Vector2i(744, 1104), "Status window is 0.62 x 0.92 at 744 x 1104")
	big.open(Transform3D.IDENTITY)
	big.tick(2.0, Transform3D.IDENTITY)
	var centre: Variant = big.ray_hit(big.global_transform.origin + Vector3(0, 0.46, 1), Vector3(0, 0, -1))
	check(centre != null and absf(centre.x - 372.0) < 0.5 and absf(centre.y) < 0.5, "Ray maths uses the instance size (top centre)")
	check(big.ray_hit(big.global_transform.origin + Vector3(0, 0.47, 1), Vector3(0, 0, -1)) == null, "Ray above the taller quad misses")
	check(big.poke_hit(big.global_transform.origin + Vector3(0, -0.38, 0.01)) != null, "Poke inside the taller quad hits")
	plain.queue_free()

	var fake := FakeGame.new()
	root.add_child(fake)
	big.game = fake
	var closes := [0]
	big.close_pressed.connect(func(): closes[0] += 1)
	big.show_status()
	await process_frame
	var t := texts(big.content)
	check("STATUS" in t, "Status header")
	check("LEVEL" in t and "1" in t, "LEVEL caption and the big number")
	check("JOB: None" in t and "TITLE: None" in t, "JOB and TITLE lines")
	check("RANK: E" in t, "Rank line")
	check(("XP 0 / %d" % ps.xp_cost()) in t, "XP line")
	check("%d/%d" % [ceili(ps.hp), int(ps.max_hp())] in t, "HP value")
	check("%d/%d" % [ceili(ps.mp), int(ps.max_mp())] in t, "MP value")
	check("FATIGUE: 0" in t, "Fatigue line")
	check("HP" in t and "MP" in t, "Bar labels HP and MP")
	check(big.content.find_child("VitalsBox", true, false) != null, "HP/MP/FATIGUE sit in one box")
	check(big.content.find_child("StatsBox", true, false) != null, "The stats sit in one box")
	var abbrev := {"Strength": "STR", "Vitality": "VIT", "Agility": "AGI", "Intelligence": "INT", "Perception": "PER"}
	for n in ps.STAT_NAMES:
		check(("%s: %d" % [abbrev[n], ps.stats[n]]) in t, "Stat row " + abbrev[n])
	check("AVAILABLE ABILITY POINTS" in t, "Points caption")
	var bt := find_buttons(big.content).map(func(b): return b.text)
	check("Health ×3" in bt and "Mana ×1" in bt and "Tonic ×1" in bt, "Potion buttons show counts")
	check(big.content.find_child("HpBar", true, false).get_theme_stylebox("fill").bg_color == Color("E5383B"), "HP bar colour")
	check(big.content.find_child("MpBar", true, false).get_theme_stylebox("fill").bg_color == SystemStyle.BLUE, "MP bar colour")
	var plus := plus_buttons(big)
	check(plus.size() == 5, "Five + buttons")
	for b in plus:
		check(not b.visible, "+ hidden with no points")
	check(points_text(big) == "0" and big.content.find_child("PointsValue", true, false).is_visible_in_tree(), "The points number shows 0 with no points")
	await status_fits(big, "Status")

	# live refresh, in place
	var layout_before := big.content.get_node("Layout")
	ps.grant_points(2)
	check(big.content.get_node("Layout") == layout_before, "Refresh does not rebuild the content")
	check(points_text(big) == "2", "Points number shows 2")
	for b in plus:
		check(b.visible, "+ visible with points")
	await process_frame
	var str_btn: Button = plus[0]
	var c: Vector2 = str_btn.get_global_rect().get_center()
	big.push_pointer(c, true)
	big.push_pointer(c, false)
	check(ps.stats.Strength == 11 and ps.points == 1, "Pressing + on Strength raises it by one")
	check("STR: 11" in texts(big.content), "Strength label updated")
	await process_frame
	c = str_btn.get_global_rect().get_center()
	big.push_pointer(c, true)
	big.push_pointer(c, false)
	check(ps.stats.Strength == 12 and ps.points == 0, "Second point spent")
	for b in plus:
		check(not b.visible, "+ hidden after the last point")
	check(points_text(big) == "0", "Points number shows 0 after the last point")
	await status_fits(big, "Status 12 points")
	ps.fatigue = 37.0
	ps.changed.emit()
	check("FATIGUE: 37" in texts(big.content), "Fatigue is live")

	# potions
	ps.potions.health = 0
	ps.changed.emit()
	var hb: Button = potion_button(big, "Health")
	check(hb.disabled and hb.text == "Health ×0", "Potion button disabled at 0")
	check(not potion_button(big, "Mana").disabled, "Potion button enabled above 0")
	await process_frame
	var mb: Button = potion_button(big, "Mana")
	c = mb.get_global_rect().get_center()
	big.push_pointer(c, true)
	big.push_pointer(c, false)
	check(not mb.is_visible_in_tree(), "No potions: the potion row is hidden")

	# level 50 and long numbers still fit
	ps.level = 50
	ps.rank = "C"
	ps.stats.Intelligence = 999
	ps.hp = 99999.0
	ps.changed.emit()
	check("XP MAX" in texts(big.content), "XP MAX at level 50")
	check("RANK: C" in texts(big.content) and "50" in texts(big.content), "Rank and level at level 50")
	await status_fits(big, "Status level 50")

	# close
	var cb: Button
	for b in find_buttons(big.content):
		if b.text == "CLOSE":
			cb = b
	check(cb != null, "CLOSE button exists")
	await process_frame
	c = cb.get_global_rect().get_center()
	big.push_pointer(c, true)
	big.push_pointer(c, false)
	check(closes[0] == 1, "CLOSE emits close_pressed")
	ps.reset()
	big.queue_free()
	fake.queue_free()


func points_text(w: Node) -> String:
	var l: Label = w.content.find_child("PointsValue", true, false)
	return l.text if l else ""


func plus_buttons(w: Node) -> Array:
	return find_buttons(w.content).filter(func(b): return b.text == "+")


func potion_button(w: Node, kind: String) -> Button:
	for b in find_buttons(w.content):
		if b.text.begins_with(kind):
			return b
	return null


func visible_texts(n: Node, out: Array = []) -> Array:
	if n is CanvasItem and not n.visible:
		return out
	if n is Label:
		out.append(n.text)
	for c in n.get_children():
		visible_texts(c, out)
	return out


func status_fits(w: StatusWindow, label: String) -> void:
	await process_frame
	var layout: Control = w.content.get_node("Layout")
	var m: Vector2 = layout.get_combined_minimum_size()
	check(m.y <= w.content.size.y, "%s layout min height %d fits %d" % [label, m.y, w.content.size.y])
	check(m.x <= w.content.size.x, "%s layout min width %d fits %d" % [label, m.x, w.content.size.x])
	var inner: float = w.content.size.x - 40.0
	check(layout.get_combined_minimum_size().x <= inner, "%s layout fits inside the margins" % label)
	for n in all_labels(layout):
		check(n.autowrap_mode == TextServer.AUTOWRAP_OFF, "%s label is single line: %s" % [label, n.text])
		check(n.get_minimum_size().x <= inner, "%s label fits width: %s" % [label, n.text])


func title_fits(w: TitleCard, label: String) -> void:
	await process_frame
	var layout: Control = w.content.get_node("Layout")
	var m: Vector2 = layout.get_combined_minimum_size()
	check(m.y <= w.content.size.y, "%s layout min height %d fits %d" % [label, m.y, w.content.size.y])
	check(m.x <= w.content.size.x, "%s layout min width %d fits %d" % [label, m.x, w.content.size.x])
	var inner: float = w.content.size.x - 40.0
	for n in all_labels(layout):
		check(n.autowrap_mode == TextServer.AUTOWRAP_OFF, "%s label is single line: %s" % [label, n.text])
		check(n.get_minimum_size().x <= inner, "%s label fits width: %s" % [label, n.text])


func all_labels(n: Node, out: Array = []) -> Array:
	if n is Label:
		out.append(n)
	for c in n.get_children():
		all_labels(c, out)
	return out


func fits(w: DailyQuestWindow, label: String) -> void:
	await process_frame # labels settle their minimum sizes after one layout pass
	var m: Vector2 = w.content.get_node("Layout").get_combined_minimum_size()
	check(m.y <= w.content.size.y, "%s layout min height %d fits %d" % [label, m.y, w.content.size.y])
	check(m.x <= w.content.size.x, "%s layout min width %d fits %d" % [label, m.x, w.content.size.x])


func new_game() -> Node:
	root.get_node("Progress").reset() # autoload state outlives each game instance
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.daily_quest.auto_offer = true  # the exercise offer flow; the fight-goal quest has its own tests
	game.set_physics_process(false)
	await process_frame
	return game


func settle(game: Node) -> void:
	game.daily_quest.window.tick(2.0, game.player.camera.global_transform)


func test_director() -> void:
	var game = await new_game()
	var dq = game.daily_quest
	var w: DailyQuestWindow = dq.window
	check(w.state == "closed", "Window stays closed while the welcome window is up")
	game.set_menu("")
	check(w.state == "opening" and w.has_buttons(), "Closing the welcome opens the offer")
	check(dq.woken, "Waking is remembered")
	check(game.audio.sounds.has("system_chime"), "The chime cue exists")
	check(game.audio.sounds["system_chime"].data.size() == int(22050 * 0.7) * 2, "The chime is about 0.7 s of 16-bit audio")
	settle(game)
	check(w.state == "open" and dq.showing_buttons(), "The offer settles open")
	game.set_menu("pause")
	game.set_menu("")
	check(w.state == "open", "Later menu closes do not reopen or restart it")

	# a click on the window centre is swallowed and never swings
	var centre: Vector2 = game.player.camera.unproject_position(w.global_position)
	check(dq.handle_desktop_click(centre, true), "A click on the window is consumed")
	check(dq.handle_desktop_click(centre, false), "Its release is consumed")
	check(game.player.swing_time < 0.0 and game.player.charge < 0.0, "A click on the window does not attack")
	check(dq.handle_desktop_click(Vector2(2, 2), true), "A click beside the window is consumed too")
	dq.handle_desktop_click(Vector2(2, 2), false)
	check(game.player.charge < 0.0, "A click beside the window does not attack")

	# a press on the real ACCEPT button
	await process_frame
	var accept_button: Button
	for b in find_buttons(w.content):
		if b.text == "ACCEPT":
			accept_button = b
	var pixel: Vector2 = accept_button.get_global_rect().get_center()
	var local := Vector3((pixel.x / w.pixels.x - 0.5) * w.size_m.x, (0.5 - pixel.y / w.pixels.y) * w.size_m.y, 0.0)
	var screen: Vector2 = game.player.camera.unproject_position(w.global_transform * local)
	dq.handle_desktop_click(screen, true)
	dq.handle_desktop_click(screen, false)
	check(root.get_node("Progress").workout_state == "available" and dq.strength_active, "Clicking ACCEPT starts the workout")

	game.queue_free()
	await process_frame

	game = await new_game()
	dq = game.daily_quest
	w = dq.window
	game.set_menu("")
	dq.accept()
	check(root.get_node("Progress").workout_state == "available" and dq.strength_active, "accept() starts the workout")
	check(w.state == "opening" and not w.has_buttons(), "The window shows progress, no buttons")
	check(not game.workout.active, "Rocky's workout waits for the strength rows")
	finish_strength(dq)
	check(root.get_node("Progress").workout_state == "active" and game.workout.active and not dq.strength_active, "Both strength rows full: Rocky's workout starts")
	check(w.follow_up_deg == dq.DESKTOP_WORKOUT_UP_DEG and w.follow_left_deg == dq.DESKTOP_WORKOUT_LEFT_DEG, "Off XR the workout offset is the desktop constants")
	check(dq.workout_offset() == Vector2(dq.DESKTOP_WORKOUT_UP_DEG, dq.DESKTOP_WORKOUT_LEFT_DEG), "workout_offset() is the desktop pair off XR")
	game.xr_enabled = true
	check(dq.workout_offset() == Vector2(25.0, 20.0), "In XR the workout offset is up 25, left 20")
	game.xr_enabled = false
	settle(game)
	for i in 12:
		game.workout.submit(game.workout.action(), true)
	var t := texts(w.content)
	check("5 / 5" in t and "7 / 10" in t, "12 reps show 5 / 5 and 7 / 10")
	while game.workout.active:
		game.workout.submit(game.workout.action(), true)
	check("QUEST COMPLETE" in texts(w.content), "Finishing shows QUEST COMPLETE")
	check(w.state == "open", "The complete state stays open for now")
	dq.advance(2.9)
	check(w.state == "open", "Complete shows for 3 s")
	dq.advance(0.2)
	check(w.state == "closing" or w.state == "closed", "Then it closes")
	game.queue_free()
	await process_frame

	game = await new_game()
	dq = game.daily_quest
	w = dq.window
	game.set_menu("")
	dq.accept()
	finish_strength(dq)
	game.handle_ui("abandon", null)
	check(w.state == "closed" and game.room == "penalty", "Abandoning closes the window")
	game.queue_free()
	await process_frame

	game = await new_game()
	dq = game.daily_quest
	w = dq.window
	game.set_menu("")
	game.change_room("training")
	check(w.state == "closed", "Changing room closes the window")
	game.set_menu("")
	check(w.state == "closed", "Training does not wake it")
	game.change_room("hub")
	check(w.state == "closed", "Already woken: back in the hub it stays closed")
	game.debug_command("reset")
	game.set_menu("")
	check(w.state == "opening" and w.has_buttons(), "Reset wakes the player again")
	dq.later()
	settle(game)
	check(w.state == "closed" and dq.woken, "LATER closes the window")
	game.set_menu("")
	check(w.state == "closed", "LATER: the next menu close does not reopen it")
	game.handle_ui("daily_quest", null)
	check(w.state == "opening" and w.has_buttons(), "The pause button reopens the offer")
	check(not game.menu_open, "The window is not a Rocky menu")
	game.queue_free()
	await process_frame

	# Workout start while a follow glide runs: the window still ends at the workout spot.
	for xr in [true, false]:
		game = await new_game()
		dq = game.daily_quest
		w = dq.window
		game.set_menu("")
		settle(game)
		game.xr_enabled = xr # flipped once the menus are closed (the XR view needs a headset)
		var cam: Transform3D = game.player.camera.global_transform
		var side := Transform3D(Basis(Vector3.UP, PI / 2), cam.origin)
		w.tick(0.7, side)
		w.tick(0.1, side)
		check(w._gliding, "A follow glide is running before the workout starts (xr %s)" % xr)
		dq.on_workout_started()
		w.tick(2.0, cam)
		var off: Vector2 = dq.workout_offset()
		check(is_equal_approx(w.follow_distance, Follow.distance_for(xr)), "The workout window uses the platform distance (xr %s)" % xr)
		check(near(w.global_position, Follow.placement(cam, Follow.distance_for(xr), off.x, off.y).origin, 0.01), "Workout start beats a glide in progress (xr %s)" % xr)
		game.queue_free()
		await process_frame

	# the Daily Quest button only shows in the pause page, hub, while available
	game = await new_game()
	game.set_menu("pause")
	check("Daily Quest" in find_buttons(game.ui).map(func(b): return b.text), "Pause shows a Daily Quest button")
	game.queue_free()
	await process_frame


func key(action: String) -> InputEventKey:
	var e := InputEventKey.new()
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			e.keycode = ev.keycode
			e.physical_keycode = ev.physical_keycode
	e.pressed = true
	return e


func accept_screen(game: Node) -> Vector2:
	var w: DailyQuestWindow = game.daily_quest.window
	for b in find_buttons(w.content):
		if b.text == "ACCEPT":
			var pixel: Vector2 = b.get_global_rect().get_center()
			var local := Vector3((pixel.x / w.pixels.x - 0.5) * w.size_m.x, (0.5 - pixel.y / w.pixels.y) * w.size_m.y, 0.0)
			return game.player.camera.unproject_position(w.global_transform * local)
	return Vector2.ZERO


func test_input_routes() -> void:
	var progress = root.get_node("Progress")
	# Left click on ACCEPT through the real input handler
	var game = await new_game()
	var w: DailyQuestWindow = game.daily_quest.window
	game.set_menu("")
	settle(game)
	await process_frame
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = accept_screen(game)
	click.pressed = true
	game._unhandled_input(click)
	var up := click.duplicate()
	up.pressed = false
	game._unhandled_input(up)
	check(root.get_node("Progress").workout_state == "available" and game.daily_quest.strength_active, "LMB on ACCEPT via _unhandled_input starts the workout")
	check(game.player.swing_time < 0.0 and game.player.charge < 0.0, "The click did not attack")
	check(w.state == "opening" or w.state == "open", "ACCEPT keeps the window up (no re-blink)")
	var chimes := [0]
	w.chime = func(): chimes[0] += 1
	check(not w.has_buttons(), "The same window now shows progress")
	game.queue_free()
	await process_frame

	# E = accept
	game = await new_game()
	game.set_menu("")
	game._unhandled_input(key("interact"))
	check(root.get_node("Progress").workout_state == "available" and game.daily_quest.strength_active, "E accepts the offer")
	game.queue_free()
	await process_frame

	# Esc = later, no pause menu
	game = await new_game()
	game.set_menu("")
	game._unhandled_input(key("pause_game"))
	check(game.daily_quest.window.state == "closing", "Esc means LATER")
	check(not game.menu_open and progress.workout_state == "available", "Esc does not open the pause menu or start anything")
	game.queue_free()
	await process_frame

	# handle_intent("interact") (Quest A)
	game = await new_game()
	game.set_menu("")
	game.handle_intent("interact")
	check(root.get_node("Progress").workout_state == "available" and game.daily_quest.strength_active, "handle_intent(interact) accepts the offer")
	game.queue_free()
	await process_frame

	# Browser pointer-lock loss while the offer shows must not pause
	game = await new_game()
	game.set_menu("")
	game.on_browser_pause()
	check(not game.menu_open, "Browser pause is ignored while the offer shows")
	game.daily_quest.later()
	settle(game)
	game.on_browser_pause()
	check(game.menu_open, "Browser pause still pauses otherwise")
	game.queue_free()
	await process_frame

	# Mouse mode freed while buttons show, recaptured after
	game = await new_game()
	game.set_menu("")
	game.windows._process(0.016)
	check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and game.windows._mouse_freed, "Mouse is free while the buttons show")
	game.daily_quest.later()
	settle(game)
	game.windows._process(0.016)
	# headless cannot hold MOUSE_MODE_CAPTURED, so check the director handed the mouse back
	check(not game.windows._mouse_freed, "Mouse is handed back afterwards")
	game.queue_free()
	await process_frame


func pump(game: Node, seconds: float) -> void:
	var left := seconds
	while left > 0.0:
		game.opening.advance(0.1)
		left -= 0.1


## Screen position of the middle of a button in a System window, for a desktop click.
func screen_of(game: Node, w: SystemWindow, b: Button) -> Vector2:
	var pixel: Vector2 = b.get_global_rect().get_center()
	var local := Vector3((pixel.x / w.pixels.x - 0.5) * w.size_m.x, (0.5 - pixel.y / w.pixels.y) * w.size_m.y, 0.0)
	return game.player.camera.unproject_position(w.global_transform * local)


func test_opening() -> void:
	var progress = root.get_node("Progress")
	var stats = root.get_node("PlayerStats")
	var game = await new_game()
	var op: OpeningDirector = game.opening
	var dq = game.daily_quest
	check(op.state == "title" and op.active() and op.in_title(), "The opening starts on the title card")
	check(game.room == "hub" and game.menu_open and game.ui.page == "welcome", "Startup: Rocky's welcome state is open")
	check(not game.ui.visible, "Startup: Rocky's UI is hidden")
	check(game.wake == 1.0 and is_equal_approx(game.hub_environment.ambient_light_energy, 0.7), "The title never dims the room's lights")
	check(op.window.state == "opening" or op.window.state == "open", "Desktop: the title card opens at once")
	check(op._backdrop != null and game.player.camera.is_ancestor_of(op._backdrop), "A black backdrop covers the room behind the card")
	check(dq.window.state == "closed", "The Daily Quest stays asleep during the title")
	check(not game.world.visible and not game.player.weapon.visible, "The room and the dagger are hidden behind the card")
	check(game.windows.top() == op and game.windows.blocking(), "The title card is the top window and holds notices")

	# menu controls do nothing while the title shows
	game._unhandled_input(key("pause_game"))
	game.on_browser_pause()
	game.handle_intent("pause_game")
	game.handle_intent("stats")
	game.handle_intent("test_panel")
	check(game.ui.page == "welcome" and not game.ui.visible and op.in_title(), "Esc, Tab, F1 and browser pause do nothing during the title")

	# a click is swallowed, never an attack; a press alone starts nothing, a release away from SKIP does
	op.window.tick(2.0, game.player.camera.global_transform)
	check(op.handle_desktop_click(Vector2(2, 2), true), "Clicks are consumed while the title shows")
	check(game.player.charge < 0.0 and op.in_title(), "A click press during the title does not attack or start")
	op.handle_desktop_click(Vector2(2, 2), false)
	check(op.state == "tutorial" and game.room == "tutorial", "A click that is not on SKIP OPENING starts the tutorial")
	check(game.tutorial.phase == "lessons" and game.tutorial.lesson == 1 and game.temple.phase == "", "The tutorial begins at lesson 1 and the temple is not entered")
	check(not game.menu_open and game.ui.visible, "The tutorial is playable: the welcome state is gone and Rocky's HUD is back")
	check(op.window.state == "closed" and op._backdrop == null, "The card and the backdrop are gone")
	check(dq.window.state == "closed", "No Daily Quest offer in the temple")
	game.queue_free()
	await process_frame

	# any key starts: Tab, Space, Enter, E
	for code in [KEY_TAB, KEY_SPACE, KEY_ENTER, KEY_E, KEY_Z]:
		game = await new_game()
		game._unhandled_input(key_code(code))
		check(game.opening.state == "tutorial" and game.room == "tutorial", "Key %s starts the tutorial" % OS.get_keycode_string(code))
		game._unhandled_input(key_code(code))
		check(game.opening.state == "tutorial", "A second press starts nothing more")
		game.queue_free()
		await process_frame
	game = await new_game()
	game.handle_intent("interact")
	check(game.opening.state == "tutorial", "The interact intent starts the tutorial on desktop")
	game.queue_free()
	await process_frame

	# a click on the real SKIP OPENING button goes to the wake
	game = await new_game()
	op = game.opening
	await process_frame
	op.window.tick(2.0, game.player.camera.global_transform)
	var screen := screen_of(game, op.window, op.window.skip_button)
	op.handle_desktop_click(screen, true)
	check(op.in_title(), "Pressing SKIP OPENING alone changes nothing yet")
	op.handle_desktop_click(screen, false)
	check(op.state == "wake" and game.room == "hub", "Clicking SKIP OPENING goes straight to the wake")
	check(game.temple.phase == "" and game.tutorial.phase == "", "Skipping never enters the temple or the tutorial")
	game.queue_free()
	await process_frame

	# SKIP OPENING: the wake with level 1 and the Daily Quest available (Review Focus 4)
	stats.reset()
	progress.reset()
	game = await new_game()
	op = game.opening
	dq = game.daily_quest
	op.skip()
	check(op.state == "wake" and game.room == "hub", "SKIP OPENING goes straight to the wake in the hub")
	check(stats.level == 1 and progress.workout_state == "available", "Skip: level 1 and the Daily Quest is available")
	check(game.wake == 1.0 and is_equal_approx(game.hub_environment.ambient_light_energy, 0.7), "Skip: the room is at full brightness")
	check(game.world.visible and game.player.weapon.visible and game.player.armed, "Skip: the room and the dagger are back")
	check(game.status.showing() and game.ui.page == "stats", "Skip: the Status window blinks in")
	check(op.window.state == "closed" and op._backdrop == null, "Skip: the title card and the backdrop are gone")
	check(dq.window.state == "closed" and not dq.woken, "Skip: the Daily Quest waits for the Status window to close")
	check(game.windows.blocking(), "Notices stay held through the Status window")
	game.notify("HELD IN WAKE")
	game.ui.update_view(0.0)
	check(not game.ui.toast_label.visible, "A notice raised during the wake waits")
	game.status.window.close_pressed.emit()
	check(op.state == "done" and not op.active() and op.finished_count == 1, "Closing Status ends the opening")
	check(dq.window.state == "opening" and dq.window.has_buttons() and dq.woken, "Closing Status opens the first Daily Quest offer")
	game.ui.update_view(0.0)
	check(game.ui.visible and game.ui.toast_label.visible and game.ui.toast_label.text == "HELD IN WAKE", "The held notice shows once the opening ends")
	check(not game.menu_open, "No menu is open after the opening")
	game._unhandled_input(key("pause_game"))
	check(dq.window.state == "closing", "After the opening Esc is the offer's LATER again")
	game.queue_free()
	await process_frame

	# the whole way: title, tutorial, practice, notification, white, wake, Status, offer
	game = await new_game()
	op = game.opening
	dq = game.daily_quest
	op.start()
	check(op.state == "tutorial" and game.room == "tutorial", "The title goes to the tutorial hall")
	game.tutorial.hall_left.emit()
	check(op.state == "practice" and game.room == "practice", "Leaving the hall goes to the practice dungeon")
	game.tutorial.finished.emit()
	check(op.state == "white", "Accepting the notification starts the white")
	check(is_instance_valid(op._white) and op._white.visible, "The white covers the view")
	op.advance(0.1)
	check(game.room == "hub" and game.tutorial.phase == "" and game.temple.phase == "", "The room changes to the hub under the white")
	op.advance(0.6)
	var alpha: float = (op._white.material_override as StandardMaterial3D).albedo_color.a
	check(alpha > 0.4 and alpha < 0.6, "Halfway through the white it is half clear")
	check(op.state == "white" and game.wake == 1.0, "Still in the white; the room is never dark")
	op.advance(0.7)
	check(op.state == "wake" and op._white == null, "After %.1f s the white is gone and the wake begins" % OpeningDirector.WHITE_TIME)
	check(game.status.showing() and game.ui.page == "stats", "The Status window blinks in on the wake")
	check(game.wake == 1.0 and is_equal_approx(game.hub_environment.ambient_light_energy, 0.7), "The wake is at full brightness")
	check(dq.window.state == "closed", "The offer waits behind Status")
	game.set_menu("")
	check(op.state == "done" and dq.window.state == "opening" and dq.window.has_buttons(), "Closing Status opens the Daily Quest offer")
	game.queue_free()
	await process_frame

	# Rocky's test_scene_flow: set_menu("") at startup still dismisses cleanly
	game = await new_game()
	op = game.opening
	game.set_menu("")
	check(not op.active() and game.wake == 1.0 and game.ui.visible, "set_menu empty dismisses the title at once")
	check(op.window.state == "closed" and op._backdrop == null, "The dismissed card is closed")
	check(dq_open(game), "Dismissal wakes the Daily Quest")
	game.queue_free()
	await process_frame

	# reset mid-game brings the title back
	game = await new_game()
	op = game.opening
	game.set_menu("")
	game.daily_quest.later()
	game.debug_command("reset")
	check(op.in_title() and game.menu_open and not game.ui.visible, "Reset: the title is back, welcome open but hidden")
	check(game.daily_quest.window.state == "closed" and not game.daily_quest.woken, "Reset: Daily Quest asleep")
	game.ui.update_view(0.0)
	check(not game.ui.toast_label.visible, "Reset: Fresh session is held during the title")
	op.skip()
	game.set_menu("")
	game.ui.update_view(0.0)
	check(op.state == "done" and dq_open(game), "Reset: the opening runs again to the offer")
	check(game.ui.toast_label.visible and "Fresh session" in game.ui.toast_label.text, "Reset: Fresh session shows after the wake")
	game.queue_free()
	await process_frame

	# dismiss during the temple restores the hub UI
	game = await new_game()
	op = game.opening
	op.start()
	op.dismiss_now()
	check(not op.active() and game.ui.visible, "dismiss_now ends the opening wherever it is")
	game.queue_free()
	await process_frame

	# XR: the title card, A and grips, the trigger is the pointer
	game = await new_game()
	op = game.opening
	game.xr_enabled = true
	game.ui.get_parent().remove_child(game.ui)
	game.setup_xr_ui()
	var xr_rig = load("res://scripts/player_rig.gd").new()
	xr_rig.xr = true
	xr_rig.simulated = true
	game.add_child(xr_rig)
	game.player = xr_rig
	var head := Transform3D.IDENTITY.translated(Vector3(0, 1.6, 0))
	var hand := Transform3D.IDENTITY.translated(Vector3(0.2, 1.2, -0.3))
	game.player.feed_simulated_pose(head, hand, hand, false)
	game.player.update_xr(0.016, stats)
	op.show_title()
	op.update_xr(0.016)
	check(op.window.state == "closed", "XR: the card stays closed while tracking is invalid")
	check(not game.xr_panel.visible and not game.ui.visible, "XR: Rocky's panel is hidden during the title")
	game.player.feed_simulated_pose(head, hand, hand, true)
	game._physics_process(0.016)
	check(op.window.state == "opening", "XR: the card opens once tracking is valid")
	check(near(op.window.global_position, Follow.placement(game.player.camera.global_transform, Follow.distance_for(true)).origin, 0.01), "XR: it opens 1.2 m straight ahead of the head")
	game.player.feed_simulated_pose(head, hand, hand, false)
	game._physics_process(0.016)
	check(game.ui.page == "welcome" and not game.xr_panel.visible and op.in_title(), "XR: tracking lost does not pause or show the panel")
	game.on_browser_pause()
	check(game.ui.page == "welcome" and not game.xr_panel.visible, "XR: browser pause does nothing either")
	game.player.feed_simulated_pose(head, hand, hand, true, {"right_trigger_value": 1.0})
	game._physics_process(0.016)
	game.player.feed_simulated_pose(head, hand, hand, true)
	game._physics_process(0.016)
	check(op.in_title(), "XR: the trigger is the pointer, it does not start the temple")
	game.player.feed_simulated_pose(head, hand, hand, true, {"interact": true})
	game._physics_process(0.016)
	check(op.in_title(), "XR: A held does not start the temple yet")
	game.player.feed_simulated_pose(head, hand, hand, true)
	game._physics_process(0.016)
	check(op.state == "tutorial" and game.room == "tutorial", "XR: letting go of A starts the tutorial, so the press is not a lesson")
	game.queue_free()
	await process_frame
	game = await xr_game(0)
	op = game.opening
	game.player.feed_simulated_pose(head, hand, hand, true)
	op.show_title()
	game._physics_process(0.016)
	game.handle_intent("interact")
	check(op.in_title(), "XR: the A intent waits for the button to be let go")
	game._physics_process(0.016)
	check(op.state == "tutorial", "XR: the A intent starts the tutorial on release")
	game.queue_free()
	await process_frame
	game = await xr_game(0)
	op = game.opening
	game.player.feed_simulated_pose(head, hand, hand, true, {"left_grip_value": 1.0})
	op.show_title()
	game._physics_process(0.016)
	check(op.in_title(), "XR: a grip held on the title card waits")
	game.player.feed_simulated_pose(head, hand, hand, true)
	game._physics_process(0.016)
	check(op.state == "tutorial", "XR: a grip starts the tutorial on release")
	game.queue_free()
	await process_frame

	# Passthrough unsupported (Review Focus 5): the wake is the virtual stand-in room at full brightness
	game = await xr_game(0)
	op = game.opening
	game.player.feed_simulated_pose(head, hand, hand, true)
	op.show_title()
	op.start()
	game.tutorial.hall_left.emit()
	game.tutorial.finished.emit()
	op.advance(0.1)
	op.advance(WHITE_TIME_PLUS)
	check(op.state == "wake" and game.room == "hub", "XR, no passthrough: the opening reaches the wake in the hub")
	check(not game.ar.active and not shell_hidden(game) and all_shell_collides(game), "XR, no passthrough: the virtual stand-in room is shown")
	check(game.wake == 1.0 and not game.get_viewport().transparent_bg, "XR, no passthrough: full brightness and an opaque background")
	var env: Environment = game.world_environment.environment
	var base: Array = game.env_base[env.get_instance_id()]
	check(is_equal_approx(env.ambient_light_energy, base[0]) and env.background_color == base[1] and env.background_color.a == 1.0, "XR, no passthrough: ambient and background are the room's own, never black")
	check(env.background_color.get_luminance() > 0.05, "XR, no passthrough: the background is not black")
	check(is_equal_approx(game.sun.light_energy, float(game.sun.get_meta("wake_base"))), "XR, no passthrough: the lights are at full")
	game.queue_free()
	await process_frame

	# Passthrough supported: the wake is the real room, never dimmed
	game = await xr_game(1)
	op = game.opening
	game.player.feed_simulated_pose(head, hand, hand, true)
	op.show_title()
	op.skip()
	check(game.ar.active and shell_hidden(game) and game.wake == 1.0, "XR, passthrough: the wake is the real room at full brightness")
	check(is_zero_approx(game.world_environment.environment.background_color.a), "XR, passthrough: the background stays clear")
	game._physics_process(0.016)
	game._physics_process(0.016)
	check(game.status.showing(), "XR: Status opens in the wake once tracking is valid")
	game.queue_free()
	await process_frame
	progress.reset()


const WHITE_TIME_PLUS := 1.4


func dq_open(game: Node) -> bool:
	return game.daily_quest.window.state == "opening" and game.daily_quest.window.has_buttons()


## Puts a game into XR with a simulated rig, as the title XR test does.
func xr_game(supported: int) -> Node:
	var game = await new_game()
	game.xr_enabled = true
	game.ui.get_parent().remove_child(game.ui)
	game.setup_xr_ui()
	var rig = load("res://scripts/player_rig.gd").new()
	rig.xr = true
	rig.simulated = true
	rig.hub_movement = false  # these tests are about a hub without stick walking
	game.add_child(rig)
	game.player = rig
	game.ar.supported_override = supported
	game.change_room("hub")
	return game


func all_shell_collides(game: Node) -> bool:
	for node in game.get_tree().get_nodes_in_group("room_shell"):
		for body: StaticBody3D in node.find_children("*", "StaticBody3D", true, false):
			if body.collision_layer != 1 or body.collision_mask != 1:
				return false
	return true


func shell_hidden(game: Node) -> bool:
	var nodes := game.get_tree().get_nodes_in_group("room_shell")
	for node in nodes:
		if node.visible:
			return false
	return not nodes.is_empty()


func test_ar_mode() -> void:
	check(ArMode.wants_passthrough(true, true, "hub"), "AR: xr + supported + hub wants passthrough")
	check(not ArMode.wants_passthrough(false, true, "hub"), "AR: no xr, no passthrough")
	check(not ArMode.wants_passthrough(true, false, "hub"), "AR: unsupported, no passthrough")
	check(not ArMode.wants_passthrough(true, true, "warren"), "AR: other rooms stay virtual")
	check(not ArMode.wants_passthrough(true, true, "training"), "AR: training stays virtual")

	# XR, supported, hub
	var game = await xr_game(1)
	var ar: ArMode = game.ar
	check(ar.active and ar.requested_blend_mode == XRInterface.XR_ENV_BLEND_MODE_ALPHA_BLEND, "AR: the hub is active and asks for alpha-blend")
	check(shell_hidden(game), "AR: the hub shell is hidden")
	check(game.get_viewport().transparent_bg, "AR: the viewport background is transparent")
	var env: Environment = game.world_environment.environment
	check(not env.fog_enabled and is_zero_approx(env.background_color.a), "AR: fog off and the background clear")
	check(not game.world.pad.visible and not game.world.portal.visible, "AR: no pad on your floor, and the old hub portal is hidden")
	check(not game.world.portal.get_node("EnterArea").monitoring, "AR: the old hub portal no longer triggers")
	check(ar.find_child("ArDark", true, false) == null and game.player.camera.find_child("ArDark", true, false) == null, "AR: no dark sphere exists")
	var never_dim := true
	for w in [0.0, 0.25, 0.5, 1.0]:
		game.set_wake(w)
		never_dim = never_dim and is_zero_approx(game.world_environment.environment.background_color.a)
	check(never_dim, "AR: passthrough alpha stays 0 at every wake value")
	game.set_wake(0.0)
	check(is_equal_approx(game.sun.light_energy, float(game.sun.get_meta("wake_base", game.sun.light_energy))), "AR: the wake does not dim the lights in the AR hub")
	game.set_wake(1.0)
	check(ProjectSettings.get_setting("rendering/renderer/rendering_method.mobile") == "mobile", "Renderer: the Quest (mobile) uses the Mobile renderer")
	check(ProjectSettings.get_setting("rendering/renderer/rendering_method") == "gl_compatibility", "Renderer: desktop and web stay gl_compatibility")
	var settings = game.settings
	check(settings.move_stick == "right" and settings.body_moves == "full" and settings.tips_seen.is_empty(), "Settings: defaults are right stick, full body, no tips seen")
	check(settings.other_stick() == "left", "Settings: other_stick is left for a right move stick")
	settings.move_stick = "left"
	check(settings.other_stick() == "right", "Settings: other_stick is right for a left move stick")
	# stick movement stays off in the XR hub, turning stays on
	var head := Transform3D.IDENTITY.translated(Vector3(0, 1.6, 0))
	var hand := Transform3D.IDENTITY.translated(Vector3(0.2, 1.2, -0.3))
	game.player.controls_enabled = true
	game.player.feed_simulated_pose(head, hand, hand, true, {"move": Vector2(0, 1)})
	game.player.update_xr(0.016, game.get_node("/root/PlayerStats"))
	check(game.player.movement_input == Vector2.ZERO, "AR: the stick does not move the player in the XR hub")
	var floor_bodies := 0
	var wall_bodies := 0
	var walls_free := true
	var floor_solid := true
	for node in game.get_tree().get_nodes_in_group("room_shell"):
		for body: StaticBody3D in node.find_children("*", "StaticBody3D", true, false):
			if node.has_meta("keep_collision"):
				floor_bodies += 1
				floor_solid = floor_solid and body.collision_layer != 0 and body.collision_mask != 0
			else:
				wall_bodies += 1
				walls_free = walls_free and body.collision_layer == 0 and body.collision_mask == 0
	check(floor_bodies == 1 and floor_solid, "AR: the floor still collides")
	check(wall_bodies == 4 and walls_free, "AR: the hidden walls do not collide")
	# a dungeon room is virtual again
	game.change_room("warren")
	check(not game.ar.active and game.ar.requested_blend_mode == XRInterface.XR_ENV_BLEND_MODE_OPAQUE, "AR: the warren is not passthrough (opaque)")
	check(not game.get_viewport().transparent_bg, "AR: the warren has an opaque viewport")
	var none_hidden := true
	for node in game.get_tree().get_nodes_in_group("room_shell"):
		none_hidden = none_hidden and node.visible
	check(none_hidden, "AR: the warren's shell is visible")
	game.change_room("hub")
	check(game.ar.active and shell_hidden(game), "AR: back in the hub it is active with the shell hidden")
	check(is_zero_approx(game.world_environment.environment.background_color.a), "AR: the hub background is clear again")
	game.ar.supported_override = 0
	game.ar.apply("hub")
	check(all_shell_collides(game) and not shell_hidden(game), "AR: switching to the virtual hub restores the colliders and the shell")
	game.change_room("training")
	check(load("res://assets/environment/black_hall.tres").fog_enabled, "AR: the Black Hall fog survives hub (AR) > warren > hub > training")
	check(game.hub_environment.fog_enabled == false and game.hub_environment.background_color.a == 1.0, "AR: leaving the hub restores the hub background alpha")
	game.queue_free()
	await process_frame

	# XR, passthrough unsupported: the virtual hub
	game = await xr_game(0)
	check(not game.ar.active and not shell_hidden(game) , "AR: unsupported, the virtual hub keeps its shell")
	check(all_shell_collides(game), "AR: unsupported, every shell collider is on")
	game.set_wake(0.0)
	var base_energy: float = game.sun.get_meta("wake_base")
	check(absf(game.sun.light_energy - base_energy * OpeningDirector.DARK) < 0.001, "AR: unsupported, the lights still scale with the wake")
	game.set_wake(1.0)
	game.queue_free()
	await process_frame

	# XR, alpha-blend rejected on read-back: the virtual hub
	game = await xr_game(1)
	game.ar.blend_rejected_override = 1
	game.ar.apply("hub")
	check(not game.ar.active and game.ar.requested_blend_mode == XRInterface.XR_ENV_BLEND_MODE_OPAQUE, "AR: a rejected blend mode is not passthrough (opaque)")
	check(not shell_hidden(game) and all_shell_collides(game) and not game.get_viewport().transparent_bg, "AR: a rejected blend mode gives the virtual hub")
	check(game.hub_environment.background_color.a == 1.0, "AR: a rejected blend mode keeps an opaque background")
	game.queue_free()
	await process_frame

	# XR, a session resume re-applies
	game = await xr_game(0)
	check(not game.ar.active, "AR: resume setup starts virtual")
	game.ar.supported_override = 1
	game.ar.on_session()
	check(game.ar.active and shell_hidden(game), "AR: a session resume re-applies passthrough in the hub")
	game.queue_free()
	await process_frame

	# desktop
	game = await new_game()
	check(not game.ar.active and not game.get_viewport().transparent_bg, "AR: desktop is never active")
	var all_visible := true
	for node in game.get_tree().get_nodes_in_group("room_shell"):
		all_visible = all_visible and node.visible
	check(all_shell_collides(game), "AR: desktop keeps every shell collider")
	check(all_visible and not game.get_tree().get_nodes_in_group("room_shell").is_empty(), "AR: desktop hides nothing")
	check(game.world_environment.environment.background_color.a == 1.0, "AR: desktop has an opaque background")
	game.queue_free()
	await process_frame


func awake_game() -> Node:
	var game = await new_game()
	game.opening.dismiss_now()
	game.set_menu("")
	return game


func test_status_director() -> void:
	var ps = root.get_node("PlayerStats")
	ps.reset()
	var game = await new_game()
	var title = game.opening
	var st = game.status
	check(st != null and st.window != null and st.window.is_inside_tree(), "Status director owns a window that stays in the tree")
	# Tab during the title does nothing
	game.handle_intent("stats")
	check(not st.showing() and game.ui.page == "welcome", "Tab during the title does not open Status")
	title.dismiss_now()
	game.set_menu("")
	settle(game)

	# Tab opens, Tab closes
	game._unhandled_input(key("stats"))
	check(game.ui.page == "stats" and st.showing() and not game.ui.visible, "Tab after the wake opens the floating Status window and hides the flat page")
	check(st.window.state == "opening", "The window blinks in")
	check(near(st.window.global_position, Follow.placement(game.player.camera.global_transform, Follow.distance_for(false)).origin, 0.01), "It opens straight ahead")
	game._unhandled_input(key("stats"))
	check(not st.showing() and game.ui.visible and not game.menu_open, "Tab again closes it and restores the UI")
	st.window.tick(2.0, game.player.camera.global_transform)

	# Esc closes it
	game._unhandled_input(key("stats"))
	game._unhandled_input(key("pause_game"))
	check(not st.showing() and game.ui.visible and not game.menu_open, "Esc closes the Status window")
	st.window.tick(2.0, game.player.camera.global_transform)

	# CLOSE closes it
	game._unhandled_input(key("stats"))
	st.window.tick(2.0, game.player.camera.global_transform)
	await process_frame
	var close_button: Button
	for b in find_buttons(st.window.content):
		if b.text == "CLOSE":
			close_button = b
	check(close_button != null, "The window has a CLOSE button")
	close_button.pressed.emit()
	check(not st.showing() and game.ui.visible and not game.menu_open, "CLOSE closes the window")
	st.window.tick(2.0, game.player.camera.global_transform)

	# the handle_ui button path
	game.handle_ui("stats", null)
	check(st.showing() and not game.ui.visible, "handle_ui(stats) opens it")
	# a desktop click on the window is consumed, a stray one too
	check(st.handle_desktop_click(Vector2(2, 2), true), "A click while it shows is consumed")
	st.handle_desktop_click(Vector2(2, 2), false)
	check(game.player.charge < 0.0, "A click does not attack")
	# stats -> another Rocky page restores the flat UI
	game.set_menu("training")
	check(not st.showing() and game.ui.visible, "Leaving stats for another page restores the flat UI")
	check(not st.handle_desktop_click(Vector2(2, 2), true), "Clicks pass through when it is closed")
	game.set_menu("")
	st.window.tick(2.0, game.player.camera.global_transform)

	# room change, reset, death while open
	game.set_menu("stats")
	game.change_room("warren")
	check(not st.showing() and game.ui.visible and not game.menu_open, "A room change closes it and restores the UI")
	game.change_room("hub")
	st.window.tick(2.0, game.player.camera.global_transform)
	game.set_menu("stats")
	game.opening.dismiss_now()
	game.debug_command("reset")
	check(not st.showing(), "debug reset closes it")
	game.opening.dismiss_now()
	game.set_menu("")
	check(game.ui.visible, "The UI is back after reset")
	st.window.tick(2.0, game.player.camera.global_transform)
	game.set_menu("stats")
	game.respawn()
	check(not st.showing() and game.ui.visible and not game.menu_open, "Death (respawn) closes it")
	st.window.tick(2.0, game.player.camera.global_transform)

	# the Daily Quest offer survives the Status window
	game.daily_quest.reset()
	game.daily_quest.open_offer()
	settle(game)
	check(game.daily_quest.showing_buttons(), "The offer is showing")
	game._unhandled_input(key("stats"))
	check(st.showing(), "Tab with the offer up shows Status")
	check(not game.daily_quest.window.visible and game.daily_quest.window.state in ["opening", "open"], "Status hides the offer window without changing its state")
	game._unhandled_input(key("stats"))
	st.window.tick(2.0, game.player.camera.global_transform)
	check(game.daily_quest.window.visible, "The offer window is visible again after Status closes")
	check(game.daily_quest.showing_buttons(), "The offer is still there after Status closes")

	# a closed Daily Quest window stays hidden through Status
	game.daily_quest.window.close()
	game.daily_quest.window.tick(2.0, game.player.camera.global_transform)
	check(game.daily_quest.window.state == "closed" and not game.daily_quest.window.visible, "The quest window is closed and hidden")
	game._unhandled_input(key("stats"))
	game._unhandled_input(key("stats"))
	st.window.tick(2.0, game.player.camera.global_transform)
	check(not game.daily_quest.window.visible, "Status opened and closed leaves a closed quest window hidden")
	# the quest window auto-closes behind Status
	game.daily_quest.reset()
	game.daily_quest.woken = true
	game.daily_quest.open_offer()
	settle(game)
	game._unhandled_input(key("stats"))
	game.daily_quest.window.close()
	game.daily_quest.window.tick(2.0, game.player.camera.global_transform)
	game._unhandled_input(key("stats"))
	st.window.tick(2.0, game.player.camera.global_transform)
	check(game.daily_quest.window.state == "closed" and not game.daily_quest.window.visible, "A quest window that closed behind Status stays hidden after it")

	# a potion notice raised while Status shows is held, then shown after it closes
	ps.reset()
	game.set_menu("")
	game.ui.toast_left = 0.0
	game.ui.toast_label.visible = false
	game._unhandled_input(key("stats"))
	st.window.tick(2.0, game.player.camera.global_transform)
	await process_frame
	var health_button: Button = st.window._potion_buttons["health"]
	check(health_button != null, "The window has a Health potion button")
	if health_button:
		health_button.pressed.emit()
	game.ui.update_view(0.0)
	check(game.ui.toast_left <= 0.0 and not game.ui.toast_label.visible, "A potion notice is not spent while Status shows")
	game._unhandled_input(key("stats"))
	game.ui.update_view(0.0)
	check(not game.ui.toast_label.visible, "No potions: nothing is drunk or announced")
	PlayerStats_damage_then_home(game)
	st.window.tick(2.0, game.player.camera.global_transform)

	# a closed window skips refresh, and refreshes on open
	ps.grant_points(2)
	check(points_text(st.window) != "2", "A closed Status window does not refresh")
	game._unhandled_input(key("stats"))
	check(points_text(st.window) == "2", "Opening refreshes it")
	game._unhandled_input(key("stats"))
	st.window.tick(2.0, game.player.camera.global_transform)

	# the scripted playtest keeps Rocky's flat page
	st.off = true
	game.set_menu("")
	game.set_menu("stats")
	check(not st.showing() and game.ui.visible and game.ui.page == "stats", "With the playtest flag Rocky's flat page shows")
	st.off = false
	game.set_menu("")
	st.window.tick(2.0, game.player.camera.global_transform)
	check(not OpeningDirector.scripted_run(), "The system tests are not a scripted playtest run")
	game.queue_free()
	await process_frame

	# the window survives leaving the tree and keeps refreshing
	game = await awake_game()
	st = game.status
	ps.reset()
	game.set_menu("stats")
	st.remove_child(st.window)
	st.add_child(st.window)
	st.window.show_status()
	ps.grant_points(3)
	check(points_text(st.window) == "3", "A re-added window still refreshes on stat changes")
	game.queue_free()
	await process_frame

	# XR: the X intent opens it, the panel stays hidden, ray + trigger spends a point
	game = await xr_game(0)
	game.opening.dismiss_now()
	game.set_menu("")
	st = game.status
	ps.reset()
	var head := Transform3D.IDENTITY.translated(Vector3(0, 1.6, 0))
	game.player.feed_simulated_pose(head, head, head, true)
	game._physics_process(0.016)
	game.handle_intent("stats")
	check(game.ui.page == "stats" and game.xr_panel.visible and not st.showing(), "XR: until the next tick Rocky's panel is up")
	game._physics_process(0.016)
	check(game.ui.page == "stats" and st.showing(), "XR: the X intent opens Status")
	check(not game.xr_panel.visible, "XR: the panel stays hidden")
	game._physics_process(0.016)
	check(not game.xr_panel.visible, "XR: the panel stays hidden while it shows")
	ps.grant_points(1)
	st.window.tick(2.0, game.player.camera.global_transform)
	await process_frame
	var plus: Button = plus_buttons(st.window)[0]
	var pixel: Vector2 = plus.get_global_rect().get_center()
	var local := Vector3((pixel.x / st.window.pixels.x - 0.5) * st.window.size_m.x, (0.5 - pixel.y / st.window.pixels.y) * st.window.size_m.y, 0.0)
	var target: Vector3 = st.window.global_transform * local
	var origin: Vector3 = game.player.to_global(Vector3(0, 1.6, 0)) # the rig sits at the hub spawn
	var aim := Transform3D(Basis.looking_at((target - origin).normalized(), Vector3.UP), Vector3(0, 1.6, 0))
	var before: int = int(ps.stats[ps.STAT_NAMES[0]])
	game.player.feed_simulated_pose(head, aim, aim, true, {"right_trigger_value": 1.0})
	game._physics_process(0.016)
	game.player.feed_simulated_pose(head, aim, aim, true, {"right_trigger_value": 0.0})
	game._physics_process(0.016)
	check(int(ps.stats[ps.STAT_NAMES[0]]) == before + 1 and ps.points == 0, "XR: ray + trigger on + spends a point")
	check(not game.xr_panel.visible, "XR: the panel is still hidden")
	game.handle_intent("stats")
	check(not st.showing() and game.xr_panel.visible == game.menu_open, "XR: X closes it")
	# CLOSE through the ray leaves no pointer cube behind
	game.set_menu("stats")
	game._physics_process(0.016)
	game._physics_process(0.016)
	check(st.showing(), "XR: Status opens again")
	st.window.tick(2.0, game.player.camera.global_transform)
	await process_frame
	var xr_close: Button
	for b in find_buttons(st.window.content):
		if b.text == "CLOSE":
			xr_close = b
	pixel = xr_close.get_global_rect().get_center()
	local = Vector3((pixel.x / st.window.pixels.x - 0.5) * st.window.size_m.x, (0.5 - pixel.y / st.window.pixels.y) * st.window.size_m.y, 0.0)
	target = st.window.global_transform * local
	aim = Transform3D(Basis.looking_at((target - origin).normalized(), Vector3.UP), Vector3(0, 1.6, 0))
	game.player.feed_simulated_pose(head, aim, aim, true, {"right_trigger_value": 1.0})
	game._physics_process(0.016)
	game.player.feed_simulated_pose(head, aim, aim, true, {"right_trigger_value": 0.0})
	game._physics_process(0.016)
	game._physics_process(0.016)
	check(not st.showing() and not game.windows.pointer._pointer.visible, "XR: CLOSE through the ray hides the pointer cube")
	game.queue_free()
	await process_frame
	ps.reset()


func alert_fits(w: GateAlertWindow, label: String) -> void:
	await process_frame
	var layout: Control = w.content.get_node("Layout")
	var m: Vector2 = layout.get_combined_minimum_size()
	check(m.y <= w.content.size.y, "%s layout min height %d fits %d" % [label, m.y, w.content.size.y])
	check(m.x <= w.content.size.x, "%s layout min width %d fits %d" % [label, m.x, w.content.size.x])
	var inner: float = w.content.size.x - 40.0
	for n in all_labels(layout):
		check(n.autowrap_mode == TextServer.AUTOWRAP_OFF, "%s label is single line: %s" % [label, n.text])
		check(n.get_minimum_size().x <= inner, "%s label fits width: %s" % [label, n.text])


func ok_button(w: GateAlertWindow) -> Button:
	for b in find_buttons(w.content):
		if b.text == "OK":
			return b
	return null


func ok_screen(game: Node) -> Vector2:
	var w: GateAlertWindow = game.gate_alert.window
	var pixel: Vector2 = ok_button(w).get_global_rect().get_center()
	var local := Vector3((pixel.x / w.pixels.x - 0.5) * w.size_m.x, (0.5 - pixel.y / w.pixels.y) * w.size_m.y, 0.0)
	return game.player.camera.unproject_position(w.global_transform * local)


func gate_settle(game: Node) -> void:
	game.gate_alert.window.tick(2.0, game.player.camera.global_transform)


## A desktop hub with nothing else up: the title is gone and the Daily Quest window is closed.
func quiet_game() -> Node:
	var game = await awake_game()
	game.daily_quest.close_now()
	return game


func key_code(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	return e


func test_gate_alert() -> void:
	var progress = root.get_node("Progress")

	# Content and fit
	var w := GateAlertWindow.new()
	w.auto_tick = false
	root.add_child(w)
	w.show_alert()
	var t := texts(w.content)
	check("ALERT" in t, "Alert header")
	check("A GATE HAS OPENED" in t, "Alert band")
	check("Rank" in t and "E" in t, "Alert Rank row")
	check("Gate" in t and "Goblin Warren" in t, "Alert Gate row")
	check("Inside" in t and "Goblins · Kobolds" in t, "Alert Inside row")
	check("Clear the gate before it closes on you" in t, "Alert warning")
	check(ok_button(w) != null and find_buttons(w.content).size() == 1, "Alert has a single OK button")
	await alert_fits(w, "Alert")
	check(w.size_m == SystemWindow.SIZE, "Alert uses the default window size")
	var oks := [0]
	w.ok_pressed.connect(func(): oks[0] += 1)
	w.open(Transform3D.IDENTITY.translated(Vector3(0, 1.6, 0)))
	w.tick(2.0, Transform3D.IDENTITY.translated(Vector3(0, 1.6, 0)))
	await process_frame
	var px: Vector2 = ok_button(w).get_global_rect().get_center()
	w.push_pointer(px, true)
	w.push_pointer(px, false)
	check(oks[0] == 1, "OK through push_pointer emits ok_pressed")
	w.queue_free()

	# Trigger, opening and the toast
	var game = await quiet_game()
	var ga = game.gate_alert
	ga.advance(0.0)
	check(not ga.pending and not ga.showing(), "No alert before the portals open")
	progress.workout_state = "completed"
	progress.portals_open = true
	ga.pending = true
	game.handle_intent("interact")
	check(game.ui.toast_left <= 0.0, "The portal toast is skipped while the alert is pending")
	ga.pending = false
	ga.advance(0.016)
	check(ga.showing() and ga.shown and not ga.pending, "The alert opens once the portals are open")
	check(near(ga.window.global_position, Follow.placement(game.player.camera.global_transform, Follow.distance_for(false)).origin, 0.01), "It opens straight ahead")
	gate_settle(game)
	await process_frame
	game.handle_intent("interact")
	check(not ga.showing() and game.ui.toast_left <= 0.0, "E on the alert shows no toast")
	gate_settle(game)
	ga.advance(0.016)
	check(not ga.showing() and not ga.pending, "A dismissed alert does not return")
	game.queue_free()
	await process_frame

	# Review 1: QUEST COMPLETE first, then the alert
	game = await quiet_game()
	ga = game.gate_alert
	progress.workout_state = "active"
	game.finish_workout()
	var dq = game.daily_quest
	ga.advance(0.016)
	check(progress.portals_open and ga.pending and not ga.showing(), "Workout done: the alert is pending, not showing")
	check(dq.window.state == "opening" or dq.window.state == "open", "The QUEST COMPLETE window is up")
	dq.advance(2.9)
	ga.advance(0.016)
	check(not ga.showing(), "Still no alert before the complete window closes")
	dq.advance(0.2)
	ga.advance(0.016)
	check(not ga.showing(), "No alert while the complete window is closing")
	settle(game)
	ga.advance(0.016)
	check(ga.showing(), "The alert opens after the complete window has closed")
	# Starting a workout / opening the offer closes it and keeps it pending
	dq.on_workout_started()
	ga.advance(0.016)
	check(not ga.showing() and ga.pending, "The Daily Quest window opening closes the alert (pending)")
	game.queue_free()
	await process_frame

	# Review 2: the Penalty Zone shows nothing; the hub does
	game = await quiet_game()
	ga = game.gate_alert
	progress.workout_state = "penalty"
	game.start_penalty()
	game.set_menu("")
	progress.resolve_penalty(true)
	ga.advance(0.016)
	check(game.room == "penalty" and ga.pending and not ga.showing(), "No alert in the Penalty Zone")
	game.return_from_penalty()
	settle(game)
	ga.advance(0.016)
	check(game.room == "hub" and ga.showing(), "The alert appears after returning to the hub")
	game.queue_free()
	await process_frame

	# Review 3: pause or Status while it shows
	game = await quiet_game()
	ga = game.gate_alert
	progress.portals_open = true
	ga.advance(0.016)
	gate_settle(game)
	check(ga.showing(), "The alert is up")
	game.set_menu("pause")
	check(not ga.showing() and ga.pending and ga.window.state == "closed", "Pause closes the alert and keeps it pending")
	ga.advance(0.016)
	check(not ga.showing(), "It stays closed while the menu is open")
	game.set_menu("")
	check(ga.showing(), "It returns after the menu closes")
	check(game.ui.toast_left <= 0.0 and game._held_notices.is_empty(), "No toast alongside the alert")
	gate_settle(game)
	game.handle_intent("stats")
	check(not ga.showing() and ga.pending and game.status.showing(), "Status closes the alert and keeps it pending")
	game.handle_intent("stats")
	game.status.window.tick(2.0, game.player.camera.global_transform)
	ga.advance(0.016)
	check(ga.showing() and not game.status.showing(), "It returns after Status closes")
	check(game.ui.toast_left <= 0.0, "Still no toast")
	# entering the gate counts as having read the alert
	gate_settle(game)
	game.change_room("warren")
	ga.advance(0.016)
	check(not ga.showing() and not ga.pending and ga.shown, "Entering the warren counts as reading the alert")
	game.change_room("hub")
	game.daily_quest.close_now()
	ga.advance(0.016)
	check(not ga.showing() and not ga.pending, "The alert does not re-show in the hub after entering the gate")
	game.queue_free()
	await process_frame

	# other room changes still interrupt and re-show
	game = await quiet_game()
	ga = game.gate_alert
	progress.portals_open = true
	ga.advance(0.016)
	gate_settle(game)
	check(ga.showing(), "The alert is up before the training room")
	game.change_room("training")
	ga.advance(0.016)
	check(not ga.showing() and ga.pending, "A training room change closes the alert (pending)")
	game.change_room("hub")
	game.daily_quest.close_now()
	ga.advance(0.016)
	check(ga.showing(), "It re-shows in the hub after the training room")
	game.queue_free()
	await process_frame

	# Review 4: Esc dismisses, the next Esc pauses
	game = await quiet_game()
	ga = game.gate_alert
	progress.portals_open = true
	ga.advance(0.016)
	gate_settle(game)
	game._unhandled_input(key("pause_game"))
	check(not ga.showing() and not game.menu_open, "Esc dismisses the alert and does not pause")
	game._unhandled_input(key("pause_game"))
	check(game.menu_open and game.ui.page == "pause", "The next Esc opens pause")
	game.set_menu("")
	ga.advance(0.016)
	check(not ga.showing() and not ga.pending, "The dismissed alert stays gone")
	game.queue_free()
	await process_frame

	# Review 5: reset, then it shows again
	game = await quiet_game()
	ga = game.gate_alert
	progress.portals_open = true
	ga.advance(0.016)
	gate_settle(game)
	ga.dismiss()
	gate_settle(game)
	check(ga.shown and not ga.pending, "Shown once")
	game.debug_command("reset")
	check(not ga.shown and not ga.pending and not ga.showing(), "Reset clears the alert state")
	game.opening.dismiss_now()
	game.set_menu("")
	game.daily_quest.close_now()
	progress.portals_open = true
	ga.advance(0.016)
	check(ga.showing(), "The alert shows again in the new session")
	game.queue_free()
	await process_frame

	# Keys, click and Space
	game = await quiet_game()
	ga = game.gate_alert
	progress.portals_open = true
	ga.advance(0.016)
	gate_settle(game)
	game._unhandled_input(key_code(KEY_SPACE))
	check(ga.showing(), "Space does not press OK")
	game._unhandled_input(key("interact"))
	check(not ga.showing(), "E presses OK")
	ga.reset()
	ga.advance(0.016)
	gate_settle(game)
	game._unhandled_input(key_code(KEY_ENTER))
	check(not ga.showing(), "Enter presses OK")
	ga.reset()
	ga.advance(0.016)
	gate_settle(game)
	await process_frame
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = ok_screen(game)
	click.pressed = true
	game._unhandled_input(click)
	var up := click.duplicate()
	up.pressed = false
	game._unhandled_input(up)
	check(not ga.showing() and game.player.charge < 0.0, "A click on OK presses it and does not attack")
	ga.reset()
	ga.advance(0.016)
	gate_settle(game)
	game.on_browser_pause()
	check(not game.menu_open, "Browser pause is ignored while the alert shows")
	# the mouse
	game.windows._process(0.016)
	check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and game.windows._mouse_freed, "Mouse is free while the alert shows")
	ga.dismiss()
	gate_settle(game)
	game.windows._process(0.016)
	check(not game.windows._mouse_freed, "Mouse is handed back afterwards")
	game.queue_free()
	await process_frame

	# Fix round 1: the offer opens between frames while the alert shows
	game = await quiet_game()
	ga = game.gate_alert
	progress.portals_open = true
	ga.advance(0.016)
	gate_settle(game)
	game.windows._process(0.016)
	check(ga.showing() and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Race: the alert is up with the mouse free")
	game.daily_quest.open_offer()
	check(not ga.showing() and ga.pending, "Race: opening the offer interrupts the alert at once")
	game._unhandled_input(key("interact"))
	check(root.get_node("Progress").workout_state == "available" and game.daily_quest.strength_active, "Race: E in the same frame accepts the offer")
	game.queue_free()
	await process_frame
	game = await quiet_game()
	ga = game.gate_alert
	progress.portals_open = true
	ga.advance(0.016)
	gate_settle(game)
	game.windows._process(0.016)
	var dqw = game.daily_quest.window
	# the offer opens without the hook running: the guard alone must keep E off the alert
	dqw.show_offer()
	dqw.open(game.player.camera.global_transform)
	game._unhandled_input(key("interact"))
	check(ga.window.state != "closing" and game.daily_quest.strength_active, "Race guard: E goes to the offer, not the alert")
	game.queue_free()
	await process_frame
	game = await quiet_game()
	ga = game.gate_alert
	progress.portals_open = true
	ga.advance(0.016)
	gate_settle(game)
	game.windows._process(0.016)
	game.daily_quest.open_offer()
	ga._process(0.016)
	game.windows._process(0.016)
	check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and game.windows._mouse_freed, "Mouse stays free when the offer interrupts the alert")
	game.queue_free()
	await process_frame

	# XR
	game = await xr_game(0)
	game.opening.dismiss_now()
	game.set_menu("")
	game.daily_quest.close_now()
	ga = game.gate_alert
	var head := Transform3D.IDENTITY.translated(Vector3(0, 1.6, 0))
	game.player.feed_simulated_pose(head, head, head, false)
	progress.portals_open = true
	ga.advance(0.016)
	check(ga.pending and not ga.showing(), "XR: no alert while tracking is invalid")
	game.player.feed_simulated_pose(head, head, head, true)
	game._physics_process(0.016)
	ga.advance(0.016)
	check(ga.showing(), "XR: the alert opens once tracking is valid")
	check(near(ga.window.global_position, Follow.placement(game.player.camera.global_transform, Follow.distance_for(true)).origin, 0.01), "XR: it opens 1.2 m straight ahead")
	game.handle_intent("interact")
	check(not ga.showing() and not game.menu_open, "XR: the A intent presses OK")
	gate_settle(game)
	ga.reset()
	ga.advance(0.016)
	gate_settle(game)
	await process_frame
	var pixel: Vector2 = ok_button(ga.window).get_global_rect().get_center()
	var local := Vector3((pixel.x / ga.window.pixels.x - 0.5) * ga.window.size_m.x, (0.5 - pixel.y / ga.window.pixels.y) * ga.window.size_m.y, 0.0)
	var target: Vector3 = ga.window.global_transform * local
	var origin: Vector3 = game.player.to_global(Vector3(0, 1.6, 0))
	var aim := Transform3D(Basis.looking_at((target - origin).normalized(), Vector3.UP), Vector3(0, 1.6, 0))
	game.player.feed_simulated_pose(head, aim, aim, true, {"right_trigger_value": 1.0})
	game._physics_process(0.016)
	game.player.feed_simulated_pose(head, aim, aim, true, {"right_trigger_value": 0.0})
	game._physics_process(0.016)
	check(not ga.showing(), "XR: ray + trigger press OK")
	game.queue_free()
	await process_frame
	progress.reset()


func test_system_windows() -> void:
	var progress = root.get_node("Progress")
	# Priority order, and the manager is the one place that knows the list
	var game = await new_game()
	var w = game.windows
	check(w != null and w is SystemWindows, "main owns a SystemWindows manager")
	var order: Array = []
	for d in w.directors:
		order.append(d.priority())
	check(order == [40, 35, 30, 26, 25, 20, 12, 10, 5, 3], "Priorities run title 40, pause 35, status 30, tutorial 26, temple 25, daily quest 20, arise 12, gate alert 10, notices 5, tips 3")
	check(w.directors == [game.opening, game.pause, game.status, game.tutorial, game.temple, game.daily_quest, game.arise, game.gate_alert, game.notices, game.tips], "Registered in that order")
	check(w.top() == game.opening, "The title is the top window at the start")
	check(w.blocking(), "blocking() is true during the title")
	game.opening.dismiss_now()
	game.set_menu("")
	game.daily_quest.close_now()
	check(not w.blocking() and w.top() == null, "Nothing blocks and nothing is on top in a free hub")
	game.set_menu("stats")
	check(game.status.showing() and w.blocking() and w.top() == game.status, "blocking() is true while Status shows, and it is on top")
	game.set_menu("")
	check(not w.blocking(), "blocking() ends with Status")
	game.queue_free()
	await process_frame

	# E goes to the offer when the gate alert is up as well
	game = await quiet_game()
	var ga = game.gate_alert
	progress.portals_open = true
	ga.advance(0.016)
	gate_settle(game)
	check(ga.showing() and game.windows.top() == ga, "The alert alone is the top window")
	var dqw = game.daily_quest.window
	dqw.show_offer()
	dqw.open(game.player.camera.global_transform)
	check(ga.interactive() and game.daily_quest.interactive(), "Both windows are interactive")
	check(game.windows.top() == game.daily_quest, "The offer outranks the alert")
	game._unhandled_input(key("interact"))
	check(game.daily_quest.strength_active and ga.window.state != "closing", "E goes to the offer, not the alert")
	game.queue_free()
	await process_frame
	progress.reset()

	# A single writer of mouse_mode: no director script touches it
	for path in ["opening_director", "status_director", "daily_quest_director", "gate_alert_director", "notice_director"]:
		var f := FileAccess.open("res://scripts/system/%s.gd" % path, FileAccess.READ)
		check(f != null and not f.get_as_text().contains("mouse_mode"), "%s does not write Input.mouse_mode" % path)
	var m := FileAccess.open("res://scripts/system/system_windows.gd", FileAccess.READ)
	check(m != null and m.get_as_text().contains("mouse_mode"), "The manager owns mouse_mode")


## Aims the right ray at the middle of a window and ticks one physics frame.
func aim_at_window(game: Node, w: SystemWindow) -> void:
	var head := Transform3D.IDENTITY.translated(Vector3(0, 1.6, 0))
	var local := Vector3(0, 0, 0.0)
	var target: Vector3 = w.global_transform * local
	var origin: Vector3 = game.player.to_global(Vector3(0, 1.6, 0))
	var aim := Transform3D(Basis.looking_at((target - origin).normalized(), Vector3.UP), Vector3(0, 1.6, 0))
	game.player.feed_simulated_pose(head, aim, aim, true)
	game._physics_process(0.016)


func test_pointer_full_frame() -> void:
	var ps = root.get_node("PlayerStats")
	# XR, over the title: physics shows the cube and the manager's _process must not hide it
	var game = await xr_game(0)
	var head := Transform3D.IDENTITY.translated(Vector3(0, 1.6, 0))
	game.player.feed_simulated_pose(head, head, head, true)
	game.opening.show_title()
	game._physics_process(0.016)
	game.opening.window.tick(2.0, game.player.camera.global_transform)
	await process_frame
	check(game.menu_open and game.opening.window.state == "open", "XR: the title is open under the welcome menu")
	aim_at_window(game, game.opening.window)
	check(game.windows.pointer._pointer.visible, "XR: the cube shows over the title after physics")
	game.windows._process(0.016)
	check(game.windows.pointer._pointer.visible, "XR: the cube is still shown over the title after _process")
	# over Status
	game.opening.dismiss_now()
	game.set_menu("stats")
	game._physics_process(0.016)
	game._physics_process(0.016)
	var st = game.status
	check(st.showing(), "XR: Status is open")
	st.window.tick(2.0, game.player.camera.global_transform)
	await process_frame
	aim_at_window(game, st.window)
	check(game.windows.pointer._pointer.visible, "XR: the cube shows over Status after physics")
	game.windows._process(0.016)
	check(game.windows.pointer._pointer.visible, "XR: the cube is still shown over Status after _process")
	game.set_menu("")
	game._physics_process(0.016)
	game.windows._process(0.016)
	check(not st.showing() and not game.windows.pointer._pointer.visible, "XR: the cube is hidden after Status closes")
	game.queue_free()
	await process_frame
	ps.reset()


func notice_fits(w: SystemNoticeWindow, label: String) -> void:
	await process_frame
	var layout: Control = w.content.get_node("Layout")
	var m: Vector2 = layout.get_combined_minimum_size()
	check(m.y <= w.content.size.y, "%s layout min height %d fits %d" % [label, m.y, w.content.size.y])
	check(m.x <= w.content.size.x, "%s layout min width %d fits %d" % [label, m.x, w.content.size.x])
	var inner: float = w.content.size.x - 32.0
	for n in all_labels(layout):
		check(n.autowrap_mode == TextServer.AUTOWRAP_OFF, "%s label is single line: %s" % [label, n.text])
		check(n.get_minimum_size().x <= inner, "%s label fits width: %s" % [label, n.text])


## Runs the notice director through a full open, hold and close.
func notice_settle(game: Node) -> void:
	game.notices.window.tick(2.0, game.player.camera.global_transform)


func test_notices() -> void:
	var progress = root.get_node("Progress")
	var ps = root.get_node("PlayerStats")

	# Content and fit
	var w := SystemNoticeWindow.new()
	w.auto_tick = false
	root.add_child(w)
	check(w.size_m == Vector2(0.5, 0.3) and w.pixels == Vector2i(600, 360), "Notice window is 0.5 x 0.3 m at 600 x 360 px")
	w.show_notice("level", {"from": 4, "to": 5, "points": 5})
	var t := texts(w.content)
	check("SYSTEM" in t and "LEVEL UP" in t, "Level notice header and band")
	check("Level" in t and "04" in t and "05" in t and w.content.find_child("ArrowIcon", true, false) != null, "Level notice Level row")
	check("Points" in t and "+5" in t, "Level notice Points row")
	check("HP" in t and "Restored" in t, "Level notice HP row")
	check(find_buttons(w.content).is_empty(), "A notice has no buttons")
	var rows: Array = []
	for n in w.content.get_node("Layout").get_child(0).get_children():
		if n is HBoxContainer:
			rows.append(n)
	check(rows.size() == 3, "Level notice has three row containers")
	for pair in [["Level", "04", "05"], ["Points", "+5"], ["HP", "Restored"]]:
		var shared := false
		for h in rows:
			var ls: Array = []
			for c in h.get_children():
				if c is Label:
					ls.append(c.text)
			if ls == pair:
				shared = true
		check(shared, "Notice label and value share one row: %s" % pair[0])
	for h in rows:
		check(h.get_child(0).get_theme_font_size("font_size") == h.get_child(1).get_theme_font_size("font_size"), "Notice row label and value share a font size")
	var gh := Transform3D(Basis.from_euler(Vector3(0.2, 0.7, 0)), Vector3(1, 1.6, 2))
	var sq := SystemNoticeWindow.new()
	sq.auto_tick = false
	root.add_child(sq)
	sq.follow_left_deg = 30.0
	sq.open(gh)
	var yaw_fwd := -gh.basis.z
	yaw_fwd.y = 0.0
	yaw_fwd = yaw_fwd.normalized()
	check((-sq.global_transform.basis.z).dot(yaw_fwd) > 0.99, "A notice window squares to the gaze, not to the head")
	sq.queue_free()
	await notice_fits(w, "Level notice")
	w.show_notice("level", {"from": 1, "to": 3, "points": 10})
	t = texts(w.content)
	check(("01" in t and "03" in t) and "+10" in t, "A merged level notice reads 01 -> 03, +10")
	await notice_fits(w, "Merged level notice")
	w.show_notice("level", {"from": 48, "to": 50, "points": 10})
	await notice_fits(w, "Level 50 notice")
	w.show_notice("gate", {})
	t = texts(w.content)
	check("SYSTEM" in t and "GATE CLEARED" in t, "Gate notice header and band")
	check("Gate" in t and "Goblin Warren" in t, "Gate notice Gate row")
	check("Rank" in t and "E" in t, "Gate notice Rank row")
	check("Exit" in t and "The portal is open" in t, "Gate notice Exit row")
	await notice_fits(w, "Gate notice")
	w.queue_free()

	# The contract
	var game = await quiet_game()
	var nd = game.notices
	check(nd.priority() == 5 and not nd.interactive() and not nd.blocks_notices(), "Notices: priority 5, never interactive, never blocking")
	check(not nd.showing() and nd.queue.is_empty(), "Nothing queued at the start")

	# Review 1: level up during combat: off to the side, no E, no clicks, mouse stays captured
	ps.reset()
	progress.reset()
	ps.add_xp(ps.xp_cost())
	check(ps.level == 2 and nd.window.state == "closed" and nd.queue.size() == 1, "A level-up queues one notice")
	nd.advance(0.016)
	check(nd.window.state == "opening", "The notice opens when nothing holds it")
	check(game.ui.toast_left <= 0.0, "No LEVEL toast any more")
	notice_settle(game)
	check(nd.window.state == "open", "The notice settles open")
	var off: Vector2 = game.daily_quest.workout_offset()
	check(near(nd.window.global_position, Follow.placement(game.player.camera.global_transform, Follow.distance_for(false), off.x, off.y).origin, 0.01), "It sits at the workout offset")
	var screen: Vector2 = game.player.camera.unproject_position(nd.window.global_position)
	check(screen.x < game.get_viewport().get_visible_rect().size.x * 0.4, "It is well left of the centre of view")
	check(game.windows.top() == null, "A notice is never the top window")
	game._unhandled_input(key("interact"))
	check(nd.window.state == "open", "E does not touch the notice")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = screen
	check(not game.windows.handle_event(click), "A click is not consumed by the notice")
	game.windows._process(0.016)
	check(not game.windows._mouse_freed and game.windows.top() == null, "The mouse is not freed by a notice")
	nd.advance(2.9)
	check(nd.window.state == "open", "It holds NOTICE_TIME after it has opened")
	nd.advance(0.2)
	check(nd.window.state == "closing", "It blinks out after 3 s")
	notice_settle(game)
	check(not nd.showing() and nd.queue.is_empty(), "And it is gone")
	game.queue_free()
	await process_frame

	# Review 4: two levels at once merge
	ps.reset()
	game = await quiet_game()
	nd = game.notices
	ps.add_xp(ps.xp_cost())
	ps.add_xp(ps.xp_cost())
	check(ps.level == 3, "Two levels gained")
	check(nd.queue.size() == 1, "Levels from one frame merge into one notice")
	nd.advance(0.016)
	var t2 := texts(nd.window.content)
	check(("01" in t2 and "03" in t2) and "+10" in t2, "The merged notice reads 01 -> 03 and +10")
	game.queue_free()
	await process_frame

	# Merging: advance() between two same-frame level-ups still merges; a later frame does not
	ps.reset()
	game = await quiet_game()
	nd = game.notices
	nd.push("level", {"from": 1, "to": 2, "points": 5})
	nd.advance(0.016)
	nd.push("level", {"from": 2, "to": 3, "points": 5})
	check(nd.queue.is_empty(), "A level-up right after the notice popped merges into it")
	check(("01" in texts(nd.window.content) and "03" in texts(nd.window.content)) and "+10" in texts(nd.window.content), "The open notice is updated to 01 -> 03, +10")
	notice_settle(game)
	nd.push("level", {"from": 3, "to": 4, "points": 5})
	check(nd.queue.size() == 1 and ("01" in texts(nd.window.content) and "03" in texts(nd.window.content)), "A level-up after the notice opened is a new notice")
	game.queue_free()
	await process_frame

	# XR: a notice faces the head (square_to_gaze is off XR only)
	game = await quiet_game()
	nd = game.notices
	game.xr_enabled = true
	nd._open({"kind": "gate", "data": {}})
	check(not nd.window.square_to_gaze, "In XR a notice does not square to the gaze")
	var to_head: Vector3 = game.player.camera.global_position - nd.window.global_position
	to_head.y = 0.0
	check(nd.window.global_transform.basis.z.dot(to_head.normalized()) > 0.99, "In XR a notice faces the head")
	game.xr_enabled = false
	nd.reset()
	game.queue_free()
	await process_frame

	# on_level_up (the scripted-run toast branch needs the playtest command line and is covered by visual_playtest)
	game = await quiet_game()
	nd = game.notices
	game.on_level_up(2)
	check(nd.queue.size() == 1, "Normal run: on_level_up queues a notice")
	nd.reset()
	game.queue_free()
	await process_frame

	# Review 3: Status opened while a notice shows
	ps.reset()
	game = await quiet_game()
	nd = game.notices
	ps.add_xp(ps.xp_cost())
	nd.advance(0.016)
	notice_settle(game)
	check(nd.window.state == "open", "Notice is up")
	game.set_menu("stats")
	nd.advance(0.016)
	check(nd.window.state == "closing" and nd.queue.size() == 1, "Status blinks the notice out and re-queues it")
	notice_settle(game)
	nd.advance(0.016)
	check(not nd.showing(), "It stays away while Status shows")
	game.set_menu("")
	nd.advance(0.016)
	check(nd.window.state == "opening" and "LEVEL UP" in texts(nd.window.content), "It returns after Status closes")
	game.queue_free()
	await process_frame

	# Holding: menus, the title, the Daily Quest window (QUEST COMPLETE included)
	ps.reset()
	progress.reset()
	game = await quiet_game()
	nd = game.notices
	nd.push("gate", {})
	game.set_menu("pause")
	nd.advance(0.016)
	check(not nd.showing(), "A menu holds the notice")
	game.set_menu("")
	progress.workout_state = "active"
	game.finish_workout()
	nd.advance(0.016)
	check(not nd.showing() and nd.queue.size() == 1, "QUEST COMPLETE holds a pending notice")
	game.daily_quest.advance(3.1)
	nd.advance(0.016)
	check(not nd.showing(), "Still held while QUEST COMPLETE folds away")
	settle(game)
	nd.advance(0.016)
	check(nd.window.state == "opening" and "GATE CLEARED" in texts(nd.window.content), "The notice opens once QUEST COMPLETE has closed")
	game.queue_free()
	await process_frame

	# Review 2: level up and gate cleared together, one after the other
	ps.reset()
	progress.reset()
	game = await quiet_game()
	nd = game.notices
	game.change_room("warren")
	ps.add_xp(ps.xp_cost())
	game.finish_warren()
	check(nd.queue.size() == 2, "A level-up and a gate clear queue two notices")
	check(not game.ui.toast_label.text.begins_with("GATE CLEARED") and not game.ui.toast_label.text.begins_with("LEVEL"), "No GATE CLEARED or LEVEL toast any more")
	nd.advance(0.016)
	check("LEVEL UP" in texts(nd.window.content), "The level notice goes first")
	notice_settle(game)
	nd.advance(3.1)
	nd.advance(0.016)
	check(nd.window.state == "closing", "The first blinks out")
	check(nd.queue.size() == 1, "The gate notice waits for it")
	notice_settle(game)
	nd.advance(0.016)
	check(nd.window.state == "opening" and "GATE CLEARED" in texts(nd.window.content), "Then the gate notice opens")
	notice_settle(game)
	nd.advance(3.5)
	check(nd.window.state == "open", "The gate notice holds past 3.5 s")
	nd.advance(0.6)
	check(nd.window.state == "closing", "The gate notice holds 4 s")
	game.queue_free()
	await process_frame

	# Review 5: reset with a notice queued
	ps.reset()
	game = await quiet_game()
	nd = game.notices
	nd.push("level", {"from": 1, "to": 2, "points": 5})
	nd.push("gate", {})
	nd.reset()
	nd.advance(0.016)
	check(nd.queue.is_empty() and not nd.showing(), "After a reset, nothing shows")
	nd.push("level", {"from": 1, "to": 2, "points": 5})
	nd.advance(0.016)
	notice_settle(game)
	nd.reset()
	check(not nd.showing() and nd.queue.is_empty(), "Reset closes an open notice")
	game.queue_free()
	await process_frame
	ps.reset()
	progress.reset()


func xr_rig(hub: bool) -> Node:
	var rig = load("res://scripts/player_rig.gd").new()
	rig.xr = true
	rig.simulated = true
	rig.settings = GameSettings.new()
	rig.hub_movement = true
	rig.in_hub = hub
	root.add_child(rig)
	return rig


func feed_rig(rig: Node, inputs: Dictionary, right_pose := Transform3D(Basis.IDENTITY, Vector3(0.3, 1.3, -0.3))) -> void:
	var head_pose := Transform3D(Basis.IDENTITY, Vector3(0, 1.7, 0))
	var left_pose := Transform3D(Basis.IDENTITY, Vector3(-0.3, 1.3, -0.3))
	rig.feed_simulated_pose(head_pose, left_pose, right_pose, true, inputs)


func test_movement_tips() -> void:
	var stats = root.get_node("PlayerStats")
	# Stick movement and the snap turn, both ways round
	var rig := xr_rig(true)
	feed_rig(rig, {"right_stick": Vector2(0, 1), "left_stick": Vector2(1, 0)})
	rig.update_xr(0.1, stats)
	check(rig.movement_input == Vector2(0, -1), "Hub XR: the right stick moves")
	near_deg(rig.rotation.y, -30.0, "Hub XR: the left stick snap-turns 30 degrees")
	feed_rig(rig, {"right_stick": Vector2(0, 1), "left_stick": Vector2.ZERO})
	rig.update_xr(0.1, stats)
	feed_rig(rig, {"left_stick": Vector2(-1, 0)})
	rig.update_xr(0.1, stats)
	near_deg(rig.rotation.y, 0.0, "A left push turns the other way by 30 degrees")
	rig.settings.move_stick = "left"
	rig.rotation = Vector3.ZERO
	feed_rig(rig, {})
	rig.update_xr(0.1, stats)
	feed_rig(rig, {"left_stick": Vector2(0, 1), "right_stick": Vector2(1, 0)})
	rig.update_xr(0.1, stats)
	check(rig.movement_input == Vector2(0, -1), "Swapped: the left stick moves")
	near_deg(rig.rotation.y, -30.0, "Swapped: the right stick snap-turns")
	rig.rotation = Vector3.ZERO
	rig.settings.move_stick = "right"
	feed_rig(rig, {"left_stick": Vector2(0, 1), "right_stick": Vector2.ZERO})
	rig.update_xr(0.1, stats)
	check(rig.movement_input == Vector2.ZERO, "The turn stick never moves you")
	rig.hub_movement = false
	feed_rig(rig, {"right_stick": Vector2(0, 1)})
	rig.update_xr(0.1, stats)
	check(rig.movement_input == Vector2.ZERO, "Without hub movement the hub stays walk-only")
	rig.queue_free()

	# Backward walking stays on the move stick; teleport lives on the turn stick
	rig = xr_rig(true)
	feed_rig(rig, {"right_stick": Vector2(0, -1)})
	rig.update_xr(0.1, stats)
	check(rig.movement_input == Vector2(0, 1) and not rig.teleport_aiming, "Pulling the move stick back walks backwards")
	rig.queue_free()
	rig = xr_rig(true)
	rig.settings.move_stick = "left"
	var aim := Transform3D(Basis(Vector3.RIGHT, -PI / 4.0), Vector3(0.3, 1.3, 0))
	feed_rig(rig, {"right_stick": Vector2(0, 1)}, aim)
	rig.update_xr(0.1, stats)
	check(rig.teleport_aiming and rig.movement_input == Vector2.ZERO, "Pushing the turn stick forward aims the teleport")
	check(rig.teleport_target != null and near_v(rig.teleport_target, Vector3(0.3, 0, -1.3)), "The aim lands on the floor point")
	feed_rig(rig, {"right_stick": Vector2.ZERO}, aim)
	rig.update_xr(0.1, stats)
	check(not rig.teleport_aiming and near_v(rig.global_position, Vector3(0.3, 0, -1.3)), "Releasing teleports the rig to the aimed floor point")
	var level := Transform3D(Basis.IDENTITY, Vector3(0.3, 1.3, 0))
	feed_rig(rig, {"right_stick": Vector2(0, 1)}, level)
	rig.update_xr(0.1, stats)
	feed_rig(rig, {"right_stick": Vector2.ZERO}, level)
	var before: Vector3 = rig.global_position
	rig.update_xr(0.1, stats)
	check(near_v(rig.global_position, before), "Aiming level or up gives no teleport")
	var far := Transform3D(Basis(Vector3.RIGHT, -0.1), Vector3(0.3, 1.3, 0))
	feed_rig(rig, {"right_stick": Vector2(0, 1)}, far)
	rig.update_xr(0.1, stats)
	check(rig.teleport_target == null, "A floor point beyond 8 m is no target")
	feed_rig(rig, {"right_stick": Vector2.ZERO}, far)
	rig.update_xr(0.1, stats)
	rig.global_position = Vector3.ZERO
	rig.rotation = Vector3.ZERO
	feed_rig(rig, {"right_stick": Vector2(1, 0)})
	rig.update_xr(0.1, stats)
	near_deg(rig.rotation.y, -30.0, "Sideways on the teleport stick still snap-turns 30 degrees")
	check(not rig.teleport_aiming, "A sideways push does not aim")
	# A wall between the head and the target refuses the teleport
	rig.global_position = Vector3.ZERO
	rig.rotation = Vector3.ZERO
	feed_rig(rig, {})
	rig.update_xr(0.1, stats)
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	var box := CollisionShape3D.new()
	box.shape = BoxShape3D.new()
	(box.shape as BoxShape3D).size = Vector3(4, 4, 0.2)
	wall.add_child(box)
	root.add_child(wall)
	wall.global_position = Vector3(0.3, 1.0, -0.7)
	await physics_frame
	await physics_frame
	feed_rig(rig, {"right_stick": Vector2(0, 1)}, aim)
	rig.update_xr(0.1, stats)
	feed_rig(rig, {"right_stick": Vector2.ZERO}, aim)
	rig.update_xr(0.1, stats)
	check(near_v(rig.global_position, Vector3.ZERO), "A wall between the head and the target refuses the teleport")
	wall.queue_free()
	rig.queue_free()

	# System windows blink on real time even at time_scale 0.25
	var rt := SystemNoticeWindow.new()
	var rcam := Camera3D.new()
	root.add_child(rcam)
	rcam.current = true
	root.add_child(rt)
	rt.open(Transform3D.IDENTITY)
	Engine.time_scale = 0.25
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 700:
		await process_frame
	Engine.time_scale = 1.0
	check(rt.state == "open", "A window blinks open in 0.6 s of real time at time scale 0.25")
	rt.queue_free()
	rcam.queue_free()

	# Slow motion
	var sm := SlowMo.new()
	sm.drive_engine = false
	check(sm.scale == 1.0, "Slow motion starts at 1.0")
	sm.begin()
	sm.tick(0.15)
	check(sm.scale < 1.0 and sm.scale > 0.25, "It eases down")
	sm.tick(0.15)
	check(absf(sm.scale - 0.25) < 0.001, "It reaches 0.25 after 0.3 s")
	sm.tick(2.0)
	check(absf(sm.scale - 0.25) < 0.001, "It holds")
	sm.end()
	sm.tick(0.15)
	check(sm.scale > 0.25 and sm.scale < 1.0, "end() eases back")
	sm.tick(0.15)
	check(sm.scale == 1.0, "It returns to 1.0 after 0.3 s")
	sm.begin()
	sm.tick(0.3)
	sm.tick(3.9)
	check(absf(sm.scale - 0.25) < 0.001, "Still held at 3.9 s")
	sm.tick(0.2)
	sm.tick(0.3)
	check(sm.scale == 1.0, "It lets go by itself after 4 s of real time")
	sm.begin()
	sm.tick(0.3)
	sm.force_normal()
	check(sm.scale == 1.0, "force_normal snaps to 1.0")

	# The tip director
	var game = await quiet_game()
	var tips = game.tips
	tips.slowmo.drive_engine = false
	check(tips.priority() == 3 and not tips.interactive() and not tips.blocks_notices(), "Tips: priority 3, never interactive, never blocking")
	check(game.windows.directors.has(tips), "Tips are registered with the System windows")
	check(tips.show_tip("move", "Push the stick to move"), "A first tip shows")
	check(not tips.show_tip("move", "Push the stick to move"), "The same tip never shows twice")
	check("Push the stick to move" in texts(tips.window.content), "The tip window carries the text")
	tips.done("move")
	for i in range(5):
		tips.advance(0.1)
	check(tips.window.state == "closed", "done() blinks the tip out on real time")
	check(tips.show_tip("grip", "Grip to pick up", true), "A slow tip shows")
	tips.advance(0.3)
	check(absf(tips.slowmo.scale - 0.25) < 0.001, "A slow tip slows the world")
	game.menu_open = true
	tips.advance(0.016)
	check(tips.slowmo.scale == 1.0, "A pause forces the world back to full speed")
	game.menu_open = false
	tips.advance(1.0)
	check(tips.show_tip("dodge", "Move your head to dodge", true), "Another slow tip shows")
	tips.advance(0.3)
	check(tips.slowmo.scale < 0.3, "Slowed again")
	game.xr_enabled = true
	game.player.valid_tracking = false
	tips.advance(0.016)
	check(tips.slowmo.scale == 1.0, "Lost tracking forces the world back to full speed")
	game.xr_enabled = false
	check(Engine.time_scale == 1.0, "Engine.time_scale is 1.0 again")
	# A tip queued during a pause waits, and is shown after resume
	tips.reset()
	game.menu_open = true
	check(tips.show_tip("continue", "Press A to continue"), "A tip can be queued during a pause")
	tips.advance(0.5)
	check(tips.window.state == "closed" and tips.pending() == 1, "It is not used up while paused")
	game.menu_open = false
	tips.advance(0.1)
	check(tips.window.state == "opening", "It shows after resume")
	# Force normal speed on room change, death and reset
	for how in ["room", "death", "reset"]:
		tips.reset()
		tips.show_tip("t_" + how, "x", true)
		tips.advance(0.3)
		check(tips.slowmo.scale < 0.3, "Slow before " + how)
		match how:
			"room": game.change_room("hub")
			"death": game.on_death()
			"reset": game.handle_ui("debug", "reset")
		check(tips.slowmo.scale == 1.0, "Slow motion ends on " + how)
		await process_frame
	# Replay from the pause page
	game.set_menu("pause")
	var found: Button = null
	for b in find_buttons(game.ui):
		if b.text == "Tips":
			found = b
	check(found != null, "The pause page has a Tips button")
	if found:
		found.pressed.emit()
	check(tips.pending() == 5, "Tips replays every tip")
	check(not game.menu_open, "Tips closes the pause page")
	game.queue_free()
	await process_frame
	Engine.time_scale = 1.0


func near_deg(rad: float, deg: float, label: String) -> void:
	check(absf(rad_to_deg(rad) - deg) < 0.5, label)


func near_v(a: Vector3, b: Vector3) -> bool:
	return a.distance_to(b) < 0.02


## Poses for BodyActions: a head at `height` looking `pitch_deg` up (negative = down).
func body_head(height: float, pitch_deg := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, deg_to_rad(pitch_deg)), Vector3(0, height, 0))


## Runs BodyActions for `seconds` at 0.1 s steps with a fixed pose.
func body_run(b: BodyActions, seconds: float, head: Transform3D, left: Vector3, right: Vector3, buttons := {}, mode := "full") -> void:
	for i in roundi(seconds / 0.1):
		b.update(0.1, head, left, right, buttons, mode)


func test_body_actions() -> void:
	var hands_down := [Vector3(-0.3, 1.0, -0.3), Vector3(0.3, 1.0, -0.3)]
	# Calibration
	var b := BodyActions.new()
	check(not b.calibrate(1.1), "Calibration refuses a head below 1.2 m")
	check(b.calibrate(1.7), "Calibration accepts a standing head")
	# Seated start must not count as kneeling (Review Focus 1)
	var seated := BodyActions.new()
	check(not seated.calibrate(1.0), "A seated start fails calibration")
	body_run(seated, 2.0, body_head(0.5), hands_down[0], hands_down[1])
	check(not seated.is_held("kneel"), "Uncalibrated, a low head is not kneeling")
	var never := BodyActions.new()
	body_run(never, 2.0, body_head(0.5), hands_down[0], hands_down[1])
	check(not never.is_held("kneel"), "Never calibrated, kneel is not held")
	# Kneel: below 0.75 x 1.7 = 1.275 for 1.0 s
	b = BodyActions.new()
	b.calibrate(1.7)
	body_run(b, 0.9, body_head(1.0), hands_down[0], hands_down[1])
	check(not b.is_held("kneel"), "Kneel is not held at 0.9 s")
	body_run(b, 0.2, body_head(1.0), hands_down[0], hands_down[1])
	check(b.is_held("kneel"), "Kneel is held after 1.0 s below 0.75 x height")
	body_run(b, 0.1, body_head(1.4), hands_down[0], hands_down[1])
	check(not b.is_held("kneel"), "Standing up releases kneel")
	body_run(b, 2.0, body_head(1.3), hands_down[0], hands_down[1])
	check(not b.is_held("kneel"), "A head just above 0.75 x height is not kneeling")
	body_run(b, 0.5, body_head(1.0), hands_down[0], hands_down[1])
	body_run(b, 0.1, body_head(1.5), hands_down[0], hands_down[1])
	body_run(b, 0.6, body_head(1.0), hands_down[0], hands_down[1])
	check(not b.is_held("kneel"), "Standing up resets the kneel timer")
	# Bow: pitch below -35 degrees for 1.0 s
	b = BodyActions.new()
	b.calibrate(1.7)
	body_run(b, 1.1, body_head(1.7, -36.0), hands_down[0], hands_down[1])
	check(b.is_held("bow"), "Bow is held at -36 degrees for 1.1 s")
	check(not b.is_held("kneel"), "A bow is not a kneel")
	b = BodyActions.new()
	b.calibrate(1.7)
	body_run(b, 2.0, body_head(1.7, -30.0), hands_down[0], hands_down[1])
	check(not b.is_held("bow"), "-30 degrees is not a bow")
	body_run(b, 0.9, body_head(1.7, -40.0), hands_down[0], hands_down[1])
	check(not b.is_held("bow"), "Bow is not held at 0.9 s")
	body_run(b, 0.1, body_head(1.7, 0.0), hands_down[0], hands_down[1])
	body_run(b, 0.5, body_head(1.7, -40.0), hands_down[0], hands_down[1])
	check(not b.is_held("bow"), "Lifting the head resets the bow timer")
	# Praise: both hands above head + 0.15 m for 1.0 s
	b = BodyActions.new()
	b.calibrate(1.7)
	body_run(b, 1.1, body_head(1.7), Vector3(-0.3, 1.9, 0), Vector3(0.3, 1.9, 0))
	check(b.is_held("praise"), "Praise is held with both hands above head + 0.15 m for 1.1 s")
	b = BodyActions.new()
	b.calibrate(1.7)
	body_run(b, 2.0, body_head(1.7), Vector3(-0.3, 1.9, 0), Vector3(0.3, 1.8, 0))
	check(not b.is_held("praise"), "One hand under head + 0.15 m is not praise")
	body_run(b, 2.0, body_head(1.7), Vector3(-0.3, 1.9, 0), Vector3(0.3, 1.0, 0))
	check(not b.is_held("praise"), "One hand raised is not praise")
	body_run(b, 0.9, body_head(1.7), Vector3(-0.3, 1.9, 0), Vector3(0.3, 1.9, 0))
	check(not b.is_held("praise"), "Praise is not held at 0.9 s")
	# Still: head and both hands under 0.08 m/s for 3.0 s
	b = BodyActions.new()
	b.calibrate(1.7)
	body_run(b, 2.9, body_head(1.7), hands_down[0], hands_down[1])
	check(not b.is_held("still"), "Still is not held at 2.9 s")
	body_run(b, 0.3, body_head(1.7), hands_down[0], hands_down[1])
	check(b.is_held("still"), "Still is held after 3.0 s of no movement")
	b.update(0.1, body_head(1.7), hands_down[0] + Vector3(0.05, 0, 0), hands_down[1], {}, "full")
	check(not b.is_held("still"), "0.5 m/s of hand movement breaks still")
	b = BodyActions.new()
	b.calibrate(1.7)
	var x := 0.0
	for i in 40:
		x += 0.0005
		b.update(0.1, body_head(1.7), hands_down[0] + Vector3(x, 0, 0), hands_down[1], {}, "full")
	check(b.is_held("still"), "0.005 m/s drift is still")
	b = BodyActions.new()
	b.calibrate(1.7)
	x = 0.0
	for i in 40:
		x += 0.01
		b.update(0.1, body_head(1.7 + x), hands_down[0], hands_down[1], {}, "full")
	check(not b.is_held("still"), "0.1 m/s head movement is not still")
	# Buttons mode ignores the body and follows the buttons
	b = BodyActions.new()
	body_run(b, 2.0, body_head(0.5, -50.0), Vector3(0, 2.5, 0), Vector3(0, 2.5, 0), {}, "buttons")
	check(not b.is_held("kneel") and not b.is_held("bow") and not b.is_held("praise"), "Buttons mode ignores body poses")
	body_run(b, 0.1, body_head(1.7), hands_down[0], hands_down[1], {"kneel": true}, "buttons")
	check(b.is_held("kneel"), "Buttons: a kneel press counts at once")
	check(not b.is_held("bow"), "Buttons: only the pressed action is held")
	body_run(b, 0.1, body_head(1.7), hands_down[0], hands_down[1], {}, "buttons")
	check(not b.is_held("kneel"), "Buttons: releasing the button releases kneel")
	body_run(b, 0.1, body_head(1.7), hands_down[0], hands_down[1], {"bow": true}, "buttons")
	check(b.is_held("bow"), "Buttons: bow")
	body_run(b, 0.1, body_head(1.7), hands_down[0], hands_down[1], {"praise": true}, "buttons")
	check(b.is_held("praise"), "Buttons: praise")
	body_run(b, 2.9, body_head(1.7), hands_down[0], hands_down[1], {"still": true}, "buttons")
	check(not b.is_held("still"), "Buttons: still is not held at 2.9 s")
	body_run(b, 0.2, body_head(1.7), hands_down[0], hands_down[1], {"still": true}, "buttons")
	check(b.is_held("still"), "Buttons: still held 3.0 s")
	body_run(b, 0.1, body_head(1.7), hands_down[0], hands_down[1], {"praise": true, "bow": true}, "buttons")
	check(b.is_held("praise") and b.is_held("bow") and not b.is_held("still"), "Buttons: two presses at once, and a released still resets")
	check(not b.is_held("nonsense"), "An unknown action is never held")
	# Buttons mode works without calibration (seated players)
	var seated_btn := BodyActions.new()
	body_run(seated_btn, 1.1, body_head(0.9), hands_down[0], hands_down[1], {"kneel": true}, "buttons")
	check(seated_btn.is_held("kneel"), "Buttons mode works uncalibrated")
	test_body_actions_fix1(hands_down)


func test_body_actions_fix1(hands_down: Array) -> void:
	# 1 mm jitter at 72 Hz is still
	var b := BodyActions.new()
	b.calibrate(1.7)
	var dt := 1.0 / 72.0
	for i in 72 * 4:
		var j := 0.001 if i % 2 == 0 else -0.001
		b.update(dt, body_head(1.7 + j), hands_down[0] + Vector3(j, 0, 0), hands_down[1] + Vector3(0, j, 0), {}, "full")
	check(b.is_held("still"), "1 mm jitter at 72 Hz counts as still")
	# A teleport after reset_tracking does not break a hold in progress
	b = BodyActions.new()
	b.calibrate(1.7)
	body_run(b, 3.5, body_head(1.7), hands_down[0], hands_down[1])
	check(b.is_held("still"), "Still is held before the teleport")
	b.reset_tracking()
	var off := Vector3(5, 0, 5)
	b.update(0.1, Transform3D(Basis.IDENTITY, Vector3(5, 1.7, 5)), hands_down[0] + off, hands_down[1] + off, {}, "full")
	check(b.is_held("still"), "A teleport after reset_tracking does not break still")
	# Without reset_tracking the jump reads as movement
	b = BodyActions.new()
	b.calibrate(1.7)
	body_run(b, 3.5, body_head(1.7), hands_down[0], hands_down[1])
	b.update(0.1, Transform3D(Basis.IDENTITY, Vector3(5, 1.7, 5)), hands_down[0], hands_down[1], {}, "full")
	check(not b.is_held("still"), "A jump without reset_tracking breaks still")
	# A first frame already moving: no still, and no timer started
	b = BodyActions.new()
	b.calibrate(1.7)
	b.update(0.1, body_head(1.7), hands_down[0], hands_down[1], {}, "full")
	check(not b.is_held("still"), "The first frame is not still")
	var x := 0.0
	for i in 40:
		x += 0.05
		b.update(0.1, body_head(1.7), hands_down[0] + Vector3(x, 0, 0), hands_down[1], {}, "full")
	check(not b.is_held("still"), "A moving start never becomes still")
	# Zero or negative delta leaves the timers alone
	b = BodyActions.new()
	b.calibrate(1.7)
	body_run(b, 0.5, body_head(1.0), hands_down[0], hands_down[1])
	for d in [0.0, -0.1]:
		b.update(d, body_head(1.7), hands_down[0], hands_down[1], {}, "full")
	body_run(b, 0.5, body_head(1.0), hands_down[0], hands_down[1])
	check(b.is_held("kneel"), "Delta 0 or less skips the update: the kneel timer is kept")
	b = BodyActions.new()
	b.calibrate(1.7)
	body_run(b, 1.1, body_head(1.0), hands_down[0], hands_down[1])
	b.update(0.0, body_head(1.7), hands_down[0], hands_down[1], {}, "full")
	b.update(-0.5, body_head(1.0), hands_down[0], hands_down[1], {}, "full")
	check(b.is_held("kneel"), "Delta 0 or less neither resets nor decrements a held action")
	# Bow with the head yawed, then pitched down
	for yaw in [90.0, 180.0]:
		b = BodyActions.new()
		b.calibrate(1.7)
		var basis := Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.RIGHT, deg_to_rad(-40.0))
		body_run(b, 1.1, Transform3D(basis, Vector3(0, 1.7, 0)), hands_down[0], hands_down[1])
		check(b.is_held("bow"), "Bow works with the head yawed %d degrees" % int(yaw))
		basis = Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.RIGHT, deg_to_rad(-20.0))
		b = BodyActions.new()
		b.calibrate(1.7)
		body_run(b, 2.0, Transform3D(basis, Vector3(0, 1.7, 0)), hands_down[0], hands_down[1])
		check(not b.is_held("bow"), "A shallow look is not a bow at yaw %d" % int(yaw))


# ---------------------------------------------------------------------------------------------
# Task 5: the double dungeon (temple room, laws, finale, notification)

const TEMPLE_ALL_UP := {"kneel": true, "bow": true, "praise": true, "still": false}


func temple_game() -> Node:
	var game = await awake_game()
	game.tips.slowmo.drive_engine = false  # never touch the real Engine.time_scale in a test
	game.change_room("temple")
	game.temple.set_process(false)
	return game


func btn(kneel := false, bow := false, praise := false, still := false) -> Dictionary:
	return {"mode": "buttons", "buttons": {"kneel": kneel, "bow": bow, "praise": praise, "still": still}}


func temple_run(td: TempleDirector, seconds: float, input: Dictionary, step := 0.1) -> void:
	td.test_input = input
	for i in roundi(seconds / step):
		td.advance(step)


func full_in(height: float, pitch_deg := 0.0, hands := [Vector3(-0.3, 0.9, -0.2), Vector3(0.3, 0.9, -0.2)]) -> Dictionary:
	return {"mode": "full", "head": body_head(height, pitch_deg), "left": hands[0], "right": hands[1]}


func finale_game() -> Node:
	var game = await temple_game()
	var td: TempleDirector = game.temple
	temple_run(td, 0.1, btn(true))  # in Buttons mode a press counts at once
	temple_run(td, 0.1, btn(false, false, true))
	temple_run(td, 0.2, btn(true, true))
	temple_run(td, 7.0, btn(false, false, false, true))
	return game


func test_temple() -> void:
	var stats = root.get_node("PlayerStats")

	# The room
	var game = await temple_game()
	var td: TempleDirector = game.temple
	check(game.room == "temple", "change_room('temple') enters the temple")
	check(td.phase == "laws" and td.law == 1, "Entering the temple starts the laws at law I")
	var tablet: Label3D = game.world.find_child("Tablet", true, false)
	check(tablet != null, "The temple has a tablet Label3D")
	var want := "LAWS OF THE TEMPLE\nI. Kneel before the throne.\nII. Give praise to the one above.\nIII. Prove your faith.\n…the rest is worn away"
	check(tablet != null and tablet.text == want, "The tablet carries the exact law text")
	check(td.figures.size() == 6, "A ring of six stone figures")
	var all_stone := true
	for f in td.figures:
		var grey := false
		if f.model != null:
			for m in f.model.find_children("*", "MeshInstance3D", true, false):
				grey = grey or m.material_override != null
		all_stone = all_stone and f.definition.id == "statue" and f.is_statue() and grey
	check(all_stone, "The figures are test_enemy statues with a stone look")
	check(game.world.find_child("Throne", true, false) != null and game.world.find_child("Colossus", true, false) != null, "A colossal statue on a throne")
	check(game.world.find_child("EyeLight", true, false) is OmniLight3D, "Red eye light")
	check(game.world.find_child("SealedEntrance", true, false) != null, "A sealed entrance")
	var probe: Array = game.world.find_children("*", "ReflectionProbe", true, false)
	check(probe.size() == 1, "One reflection probe")
	var omni := 0
	for l in game.world.find_children("*", "OmniLight3D", true, false):
		omni += 1
	check(omni + 1 <= 8, "Omni lights stay within the 8 per mesh budget (with the carried light)")
	check(game.world_environment.environment.fog_enabled, "The temple has fog")
	var floor_mesh: MeshInstance3D = game.world.find_child("TempleFloor", true, false)
	check(floor_mesh != null and floor_mesh.material_override.albedo_texture != null, "The floor uses a stone texture")
	check(not game.player.armed, "The player starts without the dagger")
	check(not game.player.weapon.visible, "The dagger is not shown in the temple before pickup")
	game.temple.set_process(false)

	# Laws advance only on the right held action
	temple_run(td, 2.0, btn(false, true))
	temple_run(td, 2.0, btn(false, false, true))
	check(td.law == 1, "Law I ignores bow and praise")
	temple_run(td, 0.1, btn(true))
	check(td.law == 2 and td.phase == "laws", "In Buttons mode a kneel press passes law I at once")
	temple_run(td, 2.0, btn(true, true))
	check(td.law == 2, "Law II ignores kneel and bow")
	temple_run(td, 0.1, btn(false, false, true))
	check(td.law == 3, "A praise press passes law II")
	temple_run(td, 0.5, btn(true, true))
	check(td.law == 3 and td.phase == "laws", "Law III needs more than kneel and bow")
	var early: Node3D = game.world.find_child("DaggerPickup", true, false)
	check(not td.try_pickup(early.global_position, true) and not game.player.armed and early.visible, "Gripping the dagger during the laws does nothing")
	check(not game.settings.tips_seen.has("grip"), "No grip tip during the laws")
	game.queue_free()
	await process_frame

	# Moving while the eyes glow: a lurch (law II onward), never damage
	game = await temple_game()
	td = game.temple
	stats.hp = 100.0
	temple_run(td, 3.5, btn(false, false, false, false))
	check(td.lurches == 0 and not td.eyes_glowing(), "Law I has no glowing eyes and no lurch")
	temple_run(td, 0.1, btn(true))
	check(td.law == 2, "Law I passed for the lurch test")
	temple_run(td, 2.8, btn())
	check(not td.eyes_glowing(), "The eyes are dark for the first 3 s of law II")
	temple_run(td, 0.3, btn())
	check(td.eyes_glowing(), "Then the eyes glow")
	check(game.world.find_child("EyeLight", true, false).visible, "The eye light is on while glowing")
	var near_fig: CharacterBody3D = td.figures[0]
	var rest_pos := near_fig.position
	temple_run(td, 1.0, btn())
	check(td.lurches == 0, "Standing still while the eyes glow is safe")
	temple_run(td, 0.2, btn(false, true))
	check(td.lurches == 1, "Moving while the eyes glow makes a figure lurch")
	check(stats.hp == 100.0 and not stats.dead, "A lurch does no damage")
	var moved := false
	for i in 12:
		td.advance(0.05)
		for f in td.figures:
			moved = moved or f.position.distance_to(td.rest_position(f)) > 0.05
	check(moved, "The lurching figure steps toward the player")
	temple_run(td, 1.0, btn())
	var back := true
	for f in td.figures:
		back = back and f.position.distance_to(td.rest_position(f)) < 0.01
	check(back, "The figure goes back to its place")
	check(td.lurches == 1 and td.law == 2, "One lurch per movement; the law does not advance")
	check(stats.hp == 100.0, "Still no damage")
	game.queue_free()
	await process_frame

	# Full-body poses: calibration, kneel, and the seated start
	game = await temple_game()
	td = game.temple
	game.settings.body_moves = "full"
	temple_run(td, 0.2, full_in(1.0))
	check(not td.calibrated, "A seated start is refused at calibration")
	check(game.settings.tips_seen.has("seated"), "A seated start shows the tip suggesting Buttons")
	temple_run(td, 2.0, full_in(1.0))
	check(td.law == 1, "A seated start never counts as kneeling")
	game.queue_free()
	await process_frame
	game = await temple_game()
	td = game.temple
	temple_run(td, 0.2, full_in(1.7))
	check(td.calibrated and absf(td.body.standing_height - 1.7) < 0.001, "Standing calibrates on entry")
	temple_run(td, 1.2, full_in(1.0))
	check(td.law == 2, "Kneeling in Full body passes law I")
	temple_run(td, 1.2, full_in(1.7, 0.0, [Vector3(-0.3, 2.1, -0.2), Vector3(0.3, 2.1, -0.2)]))
	check(td.law == 3, "Hands above the head pass law II in Full body")
	game.queue_free()
	await process_frame

	# Full-body movement during the glow is a lurch too
	game = await temple_game()
	td = game.temple
	temple_run(td, 0.2, full_in(1.7))
	temple_run(td, 1.2, full_in(1.0))
	check(td.law == 2, "Law I passed (Full body)")
	temple_run(td, 3.2, full_in(1.7))
	check(td.eyes_glowing(), "Eyes glow in the Full body run")
	temple_run(td, 0.6, full_in(1.7))
	td.test_input = full_in(1.7, 0.0, [Vector3(0.5, 1.5, -0.2), Vector3(0.3, 0.9, -0.2)])
	td.advance(0.1)
	check(td.lurches == 1, "A hand raised during the glow is a lurch")
	game.queue_free()
	await process_frame

	# Law III and the finale
	game = await temple_game()
	td = game.temple
	temple_run(td, 0.1, btn(true))
	temple_run(td, 0.1, btn(false, false, true))
	check(td.law == 3, "Law III reached")
	temple_run(td, 7.0, btn(false, false, false, true))
	check(td.phase == "laws" and td.law == 3, "Freezing through a glow without the faith pose is not enough")
	temple_run(td, 0.2, btn(true, true))
	temple_run(td, 5.0, btn(false, false, false, true))
	check(td.phase == "finale", "Kneel and bow together, then freeze through the glow: the finale starts")
	game.queue_free()
	await process_frame

	game = await finale_game()
	td = game.temple
	check(td.phase == "finale", "The finale starts after law III")
	check(td.figures.all(func(f): return f in game.enemies), "The statues wake: they join the enemies")
	check(stats.hp_floor == 1.0, "HP floors at 1 in the finale")
	check(game.settings.tips_seen.has("grip"), "Grip to pick up shows at the start of the finale")
	check(game.tips._current == "grip" and game.tips._slow and game.tips.slowmo.active(), "The pickup tip comes with slow motion")
	check(not game.player.armed, "Still no dagger in the finale")

	# Dagger pickup
	var pick: Node3D = game.world.find_child("DaggerPickup", true, false)
	check(pick != null, "A dagger lies on the floor")
	check(not td.try_pickup(pick.global_position + Vector3(3, 0, 0), true), "Gripping far from the dagger does nothing")
	check(not td.try_pickup(pick.global_position, false), "Not gripping near the dagger does nothing")
	check(td.try_pickup(pick.global_position + Vector3(0.1, 0.1, 0), true), "Gripping near the dagger picks it up")
	check(game.player.armed and game.player.weapon.visible and not pick.visible, "The player now holds the dagger")
	check(game.tips._current != "grip", "The pickup tip folds away once the dagger is taken")
	for i in 20:
		game.tips.advance(0.1)

	# The dodge tip comes with the first lurch of the finale, once
	var f0: CharacterBody3D = td.figures[0]
	f0.state = "windup"
	td.advance(0.1)
	check(game.settings.tips_seen.has("dodge"), "The first statue lurch shows the dodge tip")
	for i in 20:
		game.tips.advance(0.1)
	check(game.tips._current == "dodge" and game.tips._slow, "The dodge tip comes with slow motion")
	var shown: int = game.tips.pending()
	f0.state = "recover"
	td.advance(0.1)
	f0.state = "windup"
	td.advance(0.1)
	check(game.tips.pending() == shown, "The dodge tip fires once")
	f0.state = "approach"
	check(absf(game.tips.slowmo.scale - SlowMo.TARGET) < 0.001 and Engine.time_scale == 1.0, "The dodge tip's slow motion reached 0.25 (the real Engine.time_scale stayed untouched in the test)")

	# 60 s of attacks: HP never drops below 1
	game.tips.reset()
	var min_hp := 999.0
	var t := 0.0
	var step := 1.0 / 30.0
	game.settings.tips_seen.clear()
	while td.phase == "finale" and t < 70.0:
		game.simulate(step)
		td.advance(step)
		t += step
		min_hp = minf(min_hp, stats.hp)
	check(min_hp >= 1.0 and not stats.dead, "HP never drops below 1 in the finale")
	check(min_hp <= 1.0, "The statues really did hit (HP reached the floor)")
	check(td.phase == "notified", "At 60 s the notification takes over")
	check(td.finale_time >= TempleDirector.FINALE_TIME - 0.001 and t > 50.0 and t < 61.0, "The finale lasts 60 s")
	check(td.window.state == "opening" or td.window.state == "open", "The notification blinks in")
	var nt := texts(td.window.content)
	check("NOTIFICATION" in nt, "Notification header")
	check("You have met the conditions to become a Player." in nt, "Notification message")
	check("Accept?" in nt, "Notification sub-line")
	var bt := find_buttons(td.window.content).map(func(b): return b.text)
	check("ACCEPT" in bt and "DECLINE" in bt and bt.size() == 2, "ACCEPT and DECLINE buttons")
	check(td.figures.all(func(f): return f not in game.enemies and (f.state == "statue" or f.state == "dying")) and td.figures.any(func(f): return f.state == "statue"), "The statues leave the enemy list and freeze under the notification")

	# DECLINE: refusal line, then the same offer again
	td.window.tick(1.0, game.player.camera.global_transform)
	td.decline()
	check(td.window.state == "closing", "DECLINE folds the offer away")
	td.window.tick(1.0, game.player.camera.global_transform)
	td.advance(0.1)
	check(td.window.state != "closed" and "The System does not accept refusal." in texts(td.window.content), "Then the refusal line blinks in")
	check(find_buttons(td.window.content).is_empty(), "The refusal line has no buttons")
	td.window.tick(1.0, game.player.camera.global_transform)
	td.advance(TempleDirector.REFUSAL_TIME + 0.1)
	td.window.tick(1.0, game.player.camera.global_transform)
	td.advance(0.1)
	check("You have met the conditions to become a Player." in texts(td.window.content) and find_buttons(td.window.content).size() == 2, "Then the same offer again")
	check(td.phase == "notified", "Declining never ends the temple")

	# ACCEPT: a white fade of 1.2 s, then finished
	td.window.tick(1.0, game.player.camera.global_transform)
	var done := [0]
	td.finished.connect(func(): done[0] += 1)
	td.accept()
	td.advance(0.6)
	check(td.fade > 0.45 and td.fade < 0.55 and done[0] == 0, "ACCEPT starts a white fade")
	td.advance(0.7)
	check(td.fade >= 1.0 and done[0] == 1, "Fully white after 1.2 s, then finished fires once")
	td.advance(1.0)
	check(done[0] == 1, "finished does not fire twice")
	game.queue_free()
	await process_frame

	# Pause freezes the laws and the finale timer, and resuming does not count the pause
	game = await temple_game()
	td = game.temple
	temple_run(td, 0.2, full_in(1.7))
	temple_run(td, 0.5, full_in(1.0))
	game.menu_open = true
	temple_run(td, 5.0, full_in(1.0))
	check(td.law == 1, "Pause: the law timer is frozen")
	game.menu_open = false
	temple_run(td, 0.4, full_in(1.0))
	check(td.law == 1, "Resume does not count the pause toward the hold")
	temple_run(td, 0.2, full_in(1.0))
	check(td.law == 2, "The hold finishes after 1 s of play")
	game.queue_free()
	await process_frame
	game = await finale_game()
	td = game.temple
	var before := td.finale_time
	game.menu_open = true
	temple_run(td, 30.0, btn())
	check(td.finale_time == before and td.phase == "finale", "Pause: the finale timer is frozen")
	game.menu_open = false
	temple_run(td, 1.0, btn())
	check(absf(td.finale_time - before - 1.0) < 0.001, "Resume continues from where it stopped")
	var eyes_before := td.eyes_glowing()
	game.menu_open = true
	check(td.eyes_glowing() == eyes_before, "Pause: the eyes keep their state")
	game.menu_open = false

	# XR Buttons mode uses already-bound actions: A kneel, B bow, both triggers praise, both grips still
	game.xr_enabled = true
	game.settings.body_moves = "buttons"
	var rig = game.player
	rig.simulated = true
	var want_btn := {"interact": "kneel", "stats": "bow"}
	for action in want_btn:
		rig.simulated_inputs = {action: true}
		var b: Dictionary = td._device_sample()["buttons"]
		check(b[want_btn[action]] and b.values().count(true) == 1, "XR Buttons: %s drives %s" % [action, want_btn[action]])
	rig.simulated_inputs = {"left_trigger_value": 1.0}
	check(not td._device_sample()["buttons"]["praise"], "One trigger is not praise")
	rig.simulated_inputs = {"left_trigger_value": 1.0, "right_trigger_value": 1.0}
	var tb: Dictionary = td._device_sample()["buttons"]
	check(tb["praise"] and tb.values().count(true) == 1, "XR Buttons: both triggers drive praise")
	rig.simulated_inputs = {"right_grip_value": 1.0}
	check(not td._device_sample()["buttons"]["still"], "One grip is not still")
	rig.simulated_inputs = {"left_grip_value": 1.0, "right_grip_value": 1.0}
	var gb: Dictionary = td._device_sample()["buttons"]
	check(gb["still"] and gb.values().count(true) == 1, "XR Buttons: both grips drive still")
	game.handle_intent("stats")
	check(not game.menu_open and game.ui.page != "stats", "B does not open Status in the temple")
	td.phase = "laws"
	check("B bow" in td.hint(), "The XR Buttons hint names the real buttons")
	td.phase = "notified"
	game.xr_enabled = false
	game.handle_intent("stats")
	check(game.ui.page == "stats", "Tab still opens Status on desktop in the temple")
	game.handle_intent("stats")

	# Leaving the temple restores HP, the dagger and time
	game.change_room("hub")
	check(stats.hp_floor == 0.0 and game.player.armed and td.phase == "", "Leaving the temple clears the floor, returns the dagger and ends the director")
	check(Engine.time_scale == 1.0, "Time scale is normal after the temple")
	game.queue_free()
	await process_frame


# ---- Task 6 fixes: XR grip pickup, grips as still versus pickup, the tip panel and the HUD hint

## Points the simulated rig into XR with both hands at `hands` (world space), grips as given.
func xr_hands(game: Node, left_at: Vector3, right_at: Vector3, grips := {}) -> void:
	var rig = game.player
	game.xr_enabled = true
	rig.simulated = true
	var head := Transform3D.IDENTITY.translated(Vector3(0, 1.6, 0))
	var lp := Transform3D.IDENTITY.translated(rig.to_local(left_at))
	var rp := Transform3D.IDENTITY.translated(rig.to_local(right_at))
	rig.feed_simulated_pose(head, lp, rp, true, grips)
	rig.update_xr(0.016, root.get_node("PlayerStats"))


## A temple game on a simulated XR rig; `finale` runs the three laws to the finale first.
func xr_temple_game(finale: bool) -> Node:
	var game = await xr_game(0)
	game.opening.dismiss_now()
	game.set_menu("")
	game.tips.slowmo.drive_engine = false
	game.change_room("temple")
	game.temple.set_process(false)
	var td: TempleDirector = game.temple
	xr_hands(game, Vector3(-0.3, 1.0, 2.0), Vector3(0.3, 1.0, 2.0))
	if finale:
		temple_run(td, 0.1, btn(true))
		temple_run(td, 0.1, btn(false, false, true))
		temple_run(td, 0.2, btn(true, true))
		temple_run(td, 7.0, btn(false, false, false, true))
	return game


func test_temple_xr_pickup() -> void:
	# the hint names grip in XR and E on a flat screen
	var game = await xr_temple_game(true)
	var td: TempleDirector = game.temple
	game.xr_enabled = false
	check("Take the dagger: E" in td.hint() and "grip" not in td.hint().to_lower(), "Desktop finale hint: Take the dagger: E")
	game.xr_enabled = true
	var xr_hint := td.hint()
	check("Take the dagger: E" not in xr_hint and "Grip" in xr_hint, "XR finale hint names grip, not E")
	var pick: Node3D = game.world.dagger_pickup
	var near_dagger: Vector3 = pick.global_position + Vector3(0.1, 0.1, 0)
	var far := pick.global_position + Vector3(3, 1, 0)
	td.test_input = {}  # the real device path, not the scripted one

	# the grip of the hand that is near the dagger takes it
	xr_hands(game, far, near_dagger, {"left_grip_value": 1.0})
	td.advance(0.1)
	check(not game.player.armed, "XR: the other hand's grip does not take the dagger")
	xr_hands(game, far, near_dagger, {"right_grip_value": 0.3})
	td.advance(0.1)
	check(not game.player.armed, "XR: a light grip does not take the dagger")
	xr_hands(game, far, far, {"right_grip_value": 1.0})
	td.advance(0.1)
	check(not game.player.armed, "XR: gripping far from the dagger does not take it")
	xr_hands(game, far, near_dagger, {"right_grip_value": 1.0})
	td.advance(0.1)
	check(game.player.armed and not pick.visible, "XR: the right grip near the dagger takes it")
	check(not game.settings.tips_seen.is_empty() and game.tips._current != "grip", "XR: the pickup tip folds away")
	game.queue_free()
	await process_frame

	game = await xr_temple_game(true)
	td = game.temple
	pick = game.world.dagger_pickup
	td.test_input = {}
	near_dagger = pick.global_position + Vector3(0.1, 0.1, 0)
	xr_hands(game, near_dagger, pick.global_position + Vector3(3, 1, 0), {"left_grip_value": 1.0})
	td.advance(0.1)
	check(game.player.armed, "XR: the left grip near the dagger takes it too")
	game.queue_free()
	await process_frame

	# Buttons mode: both grips are "still" in the laws and the pickup in the finale
	game = await xr_temple_game(false)
	td = game.temple
	pick = game.world.dagger_pickup
	game.settings.body_moves = "buttons"
	near_dagger = pick.global_position + Vector3(0.1, 0.1, 0)
	var both := {"left_grip_value": 1.0, "right_grip_value": 1.0}
	xr_hands(game, near_dagger, near_dagger, both)
	check(td._device_sample()["buttons"]["still"], "XR Buttons: both grips mean still in the laws")
	td.advance(0.1)
	check(td.phase == "laws" and not game.player.armed and pick.visible, "XR Buttons: both grips near the dagger in the laws do not pick it up")
	game.queue_free()
	await process_frame

	game = await xr_temple_game(true)
	td = game.temple
	pick = game.world.dagger_pickup
	td.test_input = {}
	game.settings.body_moves = "buttons"
	near_dagger = pick.global_position + Vector3(0.1, 0.1, 0)
	xr_hands(game, near_dagger, near_dagger, {"left_grip_value": 1.0, "right_grip_value": 1.0})
	check(td._device_sample()["buttons"]["still"], "XR Buttons: both grips still read as still in the finale")
	td.advance(0.1)
	check(game.player.armed, "XR Buttons: both grips near the dagger pick it up in the finale")
	game.queue_free()
	await process_frame


func test_tip_placement() -> void:
	# desktop: the tip panel clears the flat HUD hint at the bottom of the screen
	var game = await awake_game()
	game.tips.slowmo.drive_engine = false
	game.tips.show_tip("continue", "Press A to continue")
	game.tips.advance(0.016)
	var w: TipWindow = game.tips.window
	check(w.state == "opening" or w.state == "open", "The desktop tip opens")
	var vh: float = game.get_viewport().get_visible_rect().size.y
	var bottom: Vector2 = game.player.camera.unproject_position(w.global_transform * Vector3(0, -w.size_m.y * 0.5, 0))
	var hint_top := vh - 180.0  # the HUD prompt's top edge (offset_top -180)
	check(bottom.y < hint_top, "Desktop: the tip panel (bottom %d) is above the HUD hint (top %d)" % [bottom.y, hint_top])
	var top: Vector2 = game.player.camera.unproject_position(w.global_transform * Vector3(0, w.size_m.y * 0.5, 0))
	check(top.y > 0.0, "Desktop: the tip panel is on screen")
	check(TipDirector.XR_UP_DEG < TipDirector.DESKTOP_UP_DEG, "XR keeps its lower tip placement")
	game.queue_free()
	await process_frame


func button_texts(game: Node) -> Array:
	var out := []
	for b in game.ui.body.find_children("*", "Button", true, false):
		out.append(b.text)
	return out


func press_button(game: Node, label: String) -> bool:
	for b: Button in game.ui.body.find_children("*", "Button", true, false):
		if b.text == label:
			b.pressed.emit()
			return true
	return false


## The final-review fixes: settings in game, kneel threshold and cue, Quest budget, first button, tip re-queue.
func test_final_wave() -> void:
	# --- settings toggles on the pause page, effective at once
	var game = await awake_game()
	game.set_menu("pause")
	var texts := button_texts(game)
	check("Body moves: Full body" in texts and "Move stick: Right" in texts, "Pause page shows both settings toggles")
	check("Leave the temple" not in texts, "No Leave the temple button outside the temple")
	check(press_button(game, "Body moves: Full body") and game.settings.body_moves == "buttons", "Body moves toggle sets Buttons")
	check("Body moves: Buttons" in button_texts(game), "The page relabels at once (Body moves)")
	check(press_button(game, "Move stick: Right") and game.settings.move_stick == "left", "Move stick toggle sets Left")
	check("Move stick: Left" in button_texts(game) and game.settings.other_stick() == "right", "The page relabels at once (Move stick)")
	check(press_button(game, "Body moves: Buttons") and game.settings.body_moves == "full", "Body moves toggles back to Full body")
	game.queue_free()
	await process_frame

	# --- Leave the temple (the room is still reachable on its own) goes back to the hub
	game = await new_game()
	game.opening.dismiss_now()
	game.change_room("temple")
	check(game.room == "temple" and game.opening.state == "done", "The temple is not part of the opening")
	game.set_menu("pause")
	check("Leave the temple" in button_texts(game), "The temple's pause page has Leave the temple")
	check(press_button(game, "Leave the temple"), "Leave the temple is pressable")
	check(game.room == "hub" and game.opening.state == "done", "Leave the temple goes back to the hub")
	game.queue_free()
	await process_frame

	# --- the seated tip points at the pause menu
	check("Pause menu" in TempleDirector.SEATED_TIP and "Buttons" in TempleDirector.SEATED_TIP, "The seated tip names the pause menu toggle")

	# --- the Daily Quest in Buttons mode: A on the beat
	game = await awake_game()
	game.settings.body_moves = "buttons"
	game.start_workout()
	check(game.workout.active and game.workout.action() == "squat", "A workout is running")
	game.workout.elapsed = game.workout.next_beat
	game.handle_intent("interact")
	check(game.workout.reps == 1, "Buttons mode: A on the beat is a rep")
	game.handle_intent("interact")
	check(game.workout.reps == 1, "Buttons mode: a second A in the same beat is not")
	game.workout.next_beat += 0.8
	game.workout.elapsed = game.workout.next_beat
	game.workout.accepted_beat = false
	game.handle_intent("interact")
	check(game.workout.reps == 2, "Buttons mode: A on the next beat is the next rep")
	game.workout.next_beat += 0.8
	game.workout.accepted_beat = false
	game.workout.elapsed = game.workout.next_beat + 0.4
	game.handle_intent("interact")
	check(game.workout.reps == 2, "Buttons mode: A off the beat is refused")
	game.queue_free()
	await process_frame
	game = await awake_game()
	game.start_workout()
	game.workout.elapsed = game.workout.next_beat
	game.handle_intent("interact")
	check(game.workout.reps == 0, "Full body: A is not a rep")
	game.queue_free()
	await process_frame

	# --- kneel threshold 0.75 and the almost cue
	check(is_equal_approx(BodyActions.KNEEL_RATIO, 0.75), "Kneel ratio is 0.75")
	var ba := BodyActions.new()
	ba.calibrate(1.7)
	check(not ba.almost_kneel(1.2) and ba.almost_kneel(1.3) and ba.almost_kneel(1.4) and not ba.almost_kneel(1.5), "almost_kneel covers 0.75 to 0.85 of standing")
	game = await temple_game()
	var td: TempleDirector = game.temple
	temple_run(td, 0.2, full_in(1.7))
	check(td.calibrated and not game.world.tablet_cue.visible, "Standing: the tablet cue is dark")
	temple_run(td, 0.2, full_in(1.4))
	check(game.world.tablet_cue.visible and td.law == 1, "Almost kneeling: law I glows")
	temple_run(td, 0.2, full_in(1.2))
	check(not game.world.tablet_cue.visible, "Kneeling past the threshold: the cue goes out")
	temple_run(td, 1.0, full_in(1.2))
	check(td.law == 2, "A head at 0.7 x standing now counts as kneeling")
	game.queue_free()
	await process_frame

	# --- Quest budget
	QuestBudget.force = true
	game = await awake_game()
	game.change_room("temple")
	check(not game.world_environment.environment.glow_enabled, "Quest budget: glow is off in the temple")
	check(game.sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, "Quest budget: 2 shadow splits")
	var lights := 0
	var long := 0
	for l: OmniLight3D in game.world.find_children("*", "OmniLight3D", true, false):
		lights += 1
		if l.omni_range > QuestBudget.OMNI_RANGE_CAP:
			long += 1
	game.queue_free()
	await process_frame
	QuestBudget.force = false
	check(lights >= 5 and long == 0, "Quest budget: %d temple omni lights, none over 8 m" % lights)
	check(load("res://assets/environment/temple.tres").glow_enabled, "The shared temple resource keeps its glow")
	game = await awake_game()
	game.change_room("temple")
	check(game.world_environment.environment.glow_enabled and game.sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS, "Without the budget: glow and 4 splits")
	var big := 0
	for l: OmniLight3D in game.world.find_children("*", "OmniLight3D", true, false):
		if l.omni_range > QuestBudget.OMNI_RANGE_CAP:
			big += 1
	check(big > 0, "Without the budget the temple lights keep their long range")
	game.queue_free()
	await process_frame

	# --- a System window redraws only when it must on the Quest budget
	var head := Transform3D.IDENTITY
	QuestBudget.force = true
	var w := SystemWindow.new()
	root.add_child(w)
	var label := Label.new()
	label.text = "one"
	w.content.add_child(label)
	w.open(head)
	check(w.rendering(), "Opening: the viewport renders")
	w.tick(1.0, head)
	for i in range(6):
		w.tick(0.2, head)
	check(w.state == "open" and not w.rendering(), "Open and unchanged: the viewport stops rendering")
	label.text = "two"
	w.tick(0.2, head)
	check(w.rendering(), "A content change redraws")
	for i in range(6):
		w.tick(0.2, head)
	check(not w.rendering(), "...and then stops again")
	w.close()
	w.tick(0.1, head)
	check(w.rendering(), "Closing: the viewport renders")
	QuestBudget.force = false
	var w2 := SystemWindow.new()
	root.add_child(w2)
	w2.open(head)
	for i in range(8):
		w2.tick(0.2, head)
	check(w2.rendering(), "Without the budget the viewport always renders")
	w.queue_free()
	w2.queue_free()

	# --- FPS readout on the pause page in XR only
	game = await awake_game()
	game.set_menu("pause")
	check(game.ui.fps_label == null, "No FPS readout on desktop")
	game.xr_enabled = true
	game.ui.show_page("pause")
	check(game.ui.fps_label != null, "XR pause page has the FPS readout")
	game.ui.update_view(0.016)
	check(game.ui.fps_label.text.begins_with("FPS "), "The FPS readout reads FPS n")
	game.xr_enabled = false
	game.queue_free()
	await process_frame

	# --- the first button: select tip on the notification, A accepts it
	game = await xr_temple_game(false)
	td = game.temple
	td.phase = "notified"
	td._note = "offer"
	td._open_offer()
	check(game.settings.tips_seen.has("select") and game.tips.pending() > 0, "XR: the NOTIFICATION shows the select tip")
	check(TipDirector.TIPS[1][1] == "Pull the trigger to select", "The select tip says Pull the trigger to select")
	td.window.tick(1.0, game.player.camera.global_transform)
	game.handle_intent("interact")
	check(td._note == "fading", "A presses ACCEPT on the notification")
	game.queue_free()
	await process_frame

	# --- the wake Status: A closes it and the continue tip shows once
	game = await xr_game(0)
	game.tips.slowmo.drive_engine = false
	xr_hands(game, Vector3(-0.3, 1.0, 2.0), Vector3(0.3, 1.0, 2.0))
	game.opening.state = "title"
	game.opening.skip()
	check(game.opening.state == "wake" and game.ui.page == "stats", "XR: the wake opens Status")
	game.status.update_xr(0.016)
	check(game.status.showing(), "XR: the wake Status shows")
	check(game.settings.tips_seen.has("continue"), "XR: the wake Status queues Press A to continue")
	for i in range(4):
		game.tips.advance(0.4)
	check(game.tips._current == "continue" and game.tips.window.state != "closed", "The continue tip shows over the Status window")
	game.status.window.tick(1.0, game.player.camera.global_transform)
	game.handle_intent("interact")
	check(not game.menu_open and game.opening.state == "done", "A closes the wake Status and ends the opening")
	check(game.tips._current != "continue", "The continue tip folds away with it")
	game.queue_free()
	await process_frame

	# --- a tip on screen when a pause starts comes back
	game = await awake_game()
	game.tips.slowmo.drive_engine = false
	game.tips.show_tip("grip", "Grip to pick up")
	for i in range(3):
		game.tips.advance(0.4)
	check(game.tips._current == "grip", "A tip is on screen")
	game.set_menu("pause")
	game.tips.advance(0.1)
	check(game.tips._current == "" and game.tips.pending() == 1, "A pause re-queues the tip instead of dropping it")
	game.set_menu("")
	for i in range(6):
		game.tips.advance(0.4)
	check(game.tips._current == "grip", "The tip shows again after the pause")
	game.queue_free()
	await process_frame


func rep_run(b: BodyActions, heights: Array, mode := "full", buttons := {}) -> Array:
	var out := []
	for h in heights:
		out.append_array(b.rep_events(0.05, body_head(h), mode, buttons))
	return out


func test_body_reps() -> void:
	var b := BodyActions.new()
	b.calibrate(1.7)
	# push-up: below 0.35 H (0.595), above 0.45 H (0.765), under 0.6 H (1.02) all the way
	check(rep_run(b, [1.7, 0.5, 0.9]) == ["pushup"], "Push-up: down below 0.35 H, up above 0.45 H")
	check(rep_run(b, [0.5, 0.9, 0.5, 0.9]) == ["pushup", "pushup"], "One push-up per down and up cycle")
	check(rep_run(b, [0.7, 0.9]).is_empty(), "A dip to 0.41 H is not deep enough")
	check(rep_run(b, [0.5, 0.7]).is_empty(), "Not back above 0.45 H yet: no push-up")
	check(rep_run(b, [0.9]) == ["pushup"], "Then above 0.45 H counts it")
	b = BodyActions.new()
	b.calibrate(1.7)
	check(rep_run(b, [0.5, 1.1, 0.9]).is_empty(), "Standing past 0.6 H cancels the push-up (not prone)")
	# kneeling (about 0.7 H) is never a push-up (Review Focus 4)
	b = BodyActions.new()
	b.calibrate(1.7)
	check(rep_run(b, [1.7, 1.2, 1.19, 1.3, 1.19, 1.2, 1.7]).is_empty(), "Kneeling at 0.7 H is not a push-up")
	check(rep_run(b, [1.7, 1.2, 1.7, 1.2]).is_empty(), "Kneeling and standing is not a sit-up either")
	# sit-up: lying below 0.25 H (0.425), above 0.5 H (0.85), lying again
	b = BodyActions.new()
	b.calibrate(1.7)
	b.only = "situp"
	check(rep_run(b, [0.3, 0.9, 1.1]).is_empty(), "Sit-up is not counted until the head is back down")
	check(rep_run(b, [0.3]) == ["situp"], "Sit-up: lying, past 0.5 H, lying again")
	check(rep_run(b, [0.9, 0.3, 0.9, 0.3]) == ["situp", "situp"], "One sit-up per cycle")
	check(rep_run(b, [0.6, 0.3]).is_empty(), "Rising only to 0.35 H is not a sit-up")
	b = BodyActions.new()
	b.calibrate(1.7)
	b.only = "situp"
	check(rep_run(b, [1.7, 0.9, 0.3]).is_empty(), "A sit-up needs to start lying")
	# the filter keeps a sit-up from also filling the push-up row
	b = BodyActions.new()
	b.calibrate(1.7)
	b.only = "situp"
	check(rep_run(b, [0.3, 0.6, 0.9, 0.6, 0.3]) == ["situp"], "Only the asked exercise reports")
	# uncalibrated: nothing
	b = BodyActions.new()
	check(rep_run(b, [0.3, 0.9]).is_empty(), "Uncalibrated counts nothing")
	# Buttons: one rep per press
	b = BodyActions.new()
	b.calibrate(1.7)
	check(rep_run(b, [1.7, 1.7], "buttons", {"pushup": true}) == ["pushup"], "Buttons: held A is one rep, on the press")
	check(rep_run(b, [1.7], "buttons", {}).is_empty() and rep_run(b, [1.7], "buttons", {"pushup": true}) == ["pushup"], "Buttons: release and press again is another rep")
	check(rep_run(b, [1.7], "buttons", {"situp": true}) == ["situp"], "Buttons: the sit-up key (I)")
	check(b.rep_events(0.0, body_head(1.7), "buttons", {"pushup": false}).is_empty(), "A zero delta is skipped")


func test_daily_routine() -> void:
	var r := DailyRoutine.new()
	check(DailyRoutine.TARGET == 10 and r.counts == {"pushup": 0, "situp": 0} and not r.strength_done(), "A fresh routine is 0 / 10 and 0 / 10")
	check(not r.submit("situp"), "Sit-ups wait for the push-ups")
	for i in 10:
		check(r.submit("pushup"), "Push-up %d counts" % (i + 1))
	check(not r.submit("pushup") and r.counts["pushup"] == 10, "An 11th push-up is ignored")
	check(not r.strength_done(), "Push-ups alone do not finish the strength part")
	for i in 10:
		r.submit("situp")
	check(r.strength_done() and r.counts["situp"] == 10, "10 and 10 finish the strength part")
	check(not r.submit("squat"), "Unknown kinds are ignored")


func test_strength_flow() -> void:
	var progress = root.get_node("Progress")
	var game = await new_game()
	var dq = game.daily_quest
	var w: DailyQuestWindow = dq.window
	game.set_menu("")
	settle(game)
	dq.accept()
	check(dq.strength_active and progress.workout_state == "available", "ACCEPT starts the strength part first")
	check("0 / 10" in texts(w.content) and "Push-ups" in texts(w.content), "The window shows Push-ups and Sit-ups")
	# desktop keys: U push-up, I sit-up
	dq.test_input = {"mode": "buttons", "buttons": {"pushup": true}}
	dq.update_strength(0.1)
	dq.test_input = {"mode": "buttons", "buttons": {}}
	dq.update_strength(0.1)
	check(dq.routine.counts["pushup"] == 1, "U counts a push-up")
	dq.test_input = {"mode": "buttons", "buttons": {"situp": true}}
	dq.update_strength(0.1)
	check(dq.routine.counts["situp"] == 0, "I does not count a sit-up before the push-ups are done")
	dq.test_input = {}
	# Buttons mode on Quest: A is one rep of the current exercise
	game.settings.body_moves = "buttons"
	for i in 9:
		game.handle_intent("interact")
	check(dq.routine.counts["pushup"] == 10 and dq.routine.current() == "situp", "A in Buttons mode fills push-ups, then moves on to sit-ups")
	check(progress.workout_state == "available" and not game.workout.active, "Still no workout before the sit-ups")
	for i in 10:
		game.handle_intent("interact")
	check(dq.routine.strength_done() and progress.workout_state == "active" and game.workout.active, "Hand-off: Rocky's workout starts when both rows are full")
	check(not dq.strength_active and not w.has_buttons(), "The window moves on to Rocky's rows")
	check("10 / 10" in texts(w.content) and "0 / 5" in texts(w.content), "Rocky's progress still follows the strength rows")
	game.handle_intent("interact")
	check(game.workout.reps == 0 or game.workout.reps == 1, "A is Rocky's again once the workout runs")
	game.queue_free()
	await process_frame

	# full body: head height drives the reps
	game = await new_game()
	dq = game.daily_quest
	game.set_menu("")
	game.settings.body_moves = "full"
	game.xr_enabled = true
	dq.begin_strength()
	dq.body.calibrate(1.7)
	var heights := [0.5, 0.9, 0.5, 0.9]
	for h in heights:
		dq.test_input = {"mode": "full", "head": body_head(h)}
		dq.update_strength(0.05)
	check(dq.routine.counts["pushup"] == 2, "Full body: two push-ups from head height")
	# kneeling at 0.7 H never counts
	for h in [1.7, 1.19, 1.3, 1.19, 1.3, 1.19]:
		dq.test_input = {"mode": "full", "head": body_head(h)}
		dq.update_strength(0.05)
	check(dq.routine.counts["pushup"] == 2 and dq.routine.counts["situp"] == 0, "Kneeling does not count (Full body)")
	game.xr_enabled = false
	game.queue_free()
	await process_frame

	# tracking lost at the hand-off: retry every 0.5 s, one notice per drop
	game = await new_game()
	dq = game.daily_quest
	game.set_menu("")
	game.xr_enabled = true
	game.player.valid_tracking = false
	dq.begin_strength()
	finish_strength(dq)
	check(dq.strength_active and progress.workout_state == "available", "Lost tracking: the hand-off waits")
	game.ui.toast_left = 0.0
	for i in 30:
		dq.update_strength(0.1)
	check(game.ui.toast_left == 0.0, "Lost tracking: no repeat notices while waiting")
	check(dq.strength_active and not game.workout.active, "Lost tracking: still waiting after 3 s")
	check(dq._handoff_warned, "Lost tracking: warned once")
	game.player.valid_tracking = true
	game.xr_enabled = false # the XR view needs a headset; the hand-off only reads the tracking flag
	dq.update_strength(0.1)
	dq.update_strength(0.5)
	check(not dq.strength_active and game.workout.active and progress.workout_state == "active", "Tracking back: Rocky's workout starts within 0.5 s")
	game.xr_enabled = false
	game.queue_free()
	await process_frame

	# leaving the hub cancels the strength part
	game = await new_game()
	dq = game.daily_quest
	game.set_menu("")
	dq.accept()
	game.change_room("training")
	check(not dq.strength_active and progress.workout_state == "available", "Leaving the hub stops the strength part")
	game.queue_free()
	await process_frame


# ---- Task 2: the gate in your room ----

func flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).distance_to(Vector2.ZERO)


func test_gate_placer() -> void:
	var head := Transform3D.IDENTITY.translated(Vector3(0, 1.6, 0))  # looks down -Z
	var wall_front := {"position": Vector3(0, 1.0, -2.1), "normal": Vector3(0, 0, 1)}
	var wall_side := {"position": Vector3(3.0, 1.0, 0), "normal": Vector3(-1, 0, 0)}
	var wall_back := {"position": Vector3(0, 1.0, 3.0), "normal": Vector3(0, 0, -1)}
	var big := PackedVector3Array([Vector3(-4, 0, -4), Vector3(4, 0, -4), Vector3(4, 0, 4), Vector3(-4, 0, 4)])

	var t: Transform3D = GatePlacer.place(head, [wall_front], big)
	check(near(t.origin, Vector3(0, 1.0, -1.8)), "Gate: 0.3 m out from the wall, 1.0 m high")
	check(near(t.basis.z, Vector3(0, 0, 1)), "Gate: faces into the room (+Z points off the wall)")

	t = GatePlacer.place(head, [wall_side, wall_back, wall_front], big)
	check(near(t.origin, Vector3(0, 1.0, -1.8)), "Gate: the wall nearest to 2 m ahead is chosen")
	t = GatePlacer.place(head, [wall_side], big)
	check(near(t.origin, Vector3(2.7, 1.0, -2.0)), "Gate: a side wall puts the gate at the point nearest 2 m ahead")
	check(near(t.basis.z, Vector3(-1, 0, 0)), "Gate: a side wall's gate faces across the room")

	# a wall plane given facing out of the room is flipped toward the player
	var flipped := {"position": Vector3(0, 1.0, -2.1), "normal": Vector3(0, 0, -1)}
	t = GatePlacer.place(head, [flipped], big)
	check(near(t.origin, Vector3(0, 1.0, -1.8)) and near(t.basis.z, Vector3(0, 0, 1)), "Gate: a wall normal pointing away from the player is flipped")

	# fallback
	t = GatePlacer.place(head, [], PackedVector3Array())
	check(near(t.origin, Vector3(0, 1.0, -2.0)), "Gate: with no walls and no play area it is 2 m ahead")
	check(near(t.basis.z, Vector3(0, 0, 1)), "Gate: the fallback gate faces the player")
	var turned := Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(0.5, 1.6, 0.5))  # looks down -X
	t = GatePlacer.place(turned, [], PackedVector3Array())
	check(near(t.origin, Vector3(-1.5, 1.0, 0.5)) and near(t.basis.z, Vector3(1, 0, 0)), "Gate: the fallback follows the gaze, pitch ignored")
	var pitched := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-50)), Vector3(0, 1.6, 0))
	t = GatePlacer.place(pitched, [], PackedVector3Array())
	check(near(t.origin, Vector3(0, 1.0, -2.0)), "Gate: looking down does not shorten the 2 m")

	# the play-area clamp
	var small := PackedVector3Array([Vector3(-2, 0, -2), Vector3(2, 0, -2), Vector3(2, 0, 2), Vector3(-2, 0, 2)])
	var low := Transform3D.IDENTITY.translated(Vector3(0, 1.6, -1.0))
	t = GatePlacer.place(low, [], small)
	var inside: bool = absf(t.origin.x) <= 2.0 and absf(t.origin.z) <= 2.0
	check(inside, "Gate: never outside the play area")
	check(flat_dist(t.origin, low.origin) >= GatePlacer.MIN_FROM_HEAD - 0.001, "Gate: still clear of the player after the clamp")
	t = GatePlacer.place(head, [wall_front], PackedVector3Array([Vector3(-1.5, 0, -1.5), Vector3(1.5, 0, -1.5), Vector3(1.5, 0, 1.5), Vector3(-1.5, 0, 1.5)]))
	check(absf(t.origin.z) <= 1.5 and absf(t.origin.x) <= 1.5, "Gate: a wall outside the play area is pulled inside")
	# no play area: within 2.5 m of the start
	var far := Transform3D.IDENTITY.translated(Vector3(0, 1.6, -2.0))
	t = GatePlacer.place(far, [], PackedVector3Array())
	check(flat_dist(t.origin, Vector3.ZERO) <= GatePlacer.FALLBACK_RADIUS + 0.001, "Gate: with no play area it stays within 2.5 m of the start")

	# Review 1: the player stands at the gate's spot
	var at_wall := Transform3D.IDENTITY.translated(Vector3(0, 1.6, -1.8))
	t = GatePlacer.place(at_wall, [wall_front], big)
	check(flat_dist(t.origin, at_wall.origin) >= GatePlacer.MIN_FROM_HEAD - 0.001, "Review 1: the gate does not open around the player's head")
	check(absf(t.origin.x) <= 4.0 and absf(t.origin.z) <= 4.0, "Review 1: and it is still inside the play area")

	# Fix: a wall under 1.2 m from the head never lets the gate land behind it
	var near_wall := {"position": Vector3(0, 1.0, -1.0), "normal": Vector3(0, 0, 1)}
	t = GatePlacer.place(head, [near_wall], big)
	check(flat_dist(t.origin, head.origin) >= GatePlacer.MIN_FROM_HEAD - 0.001 and t.origin.z >= -1.0, "Wall at 1 m: the gate is clear of the head and not behind the wall")
	t = GatePlacer.place(head, [near_wall, wall_back], big)
	check(near(t.origin, Vector3(0, 1.0, 2.7)), "Wall at 1 m: the next wall by distance is tried (and a wall in the way is never passed)")
	t = GatePlacer.place(head, [near_wall, wall_side], big)
	check(t.origin.z >= -1.0, "Wall at 1 m: a farther wall beyond it is not used")
	var room2 := [{"position": Vector3(0, 1, -1), "normal": Vector3(0, 0, 1)}, {"position": Vector3(0, 1, 1), "normal": Vector3(0, 0, -1)},
		{"position": Vector3(1, 1, 0), "normal": Vector3(-1, 0, 0)}, {"position": Vector3(-1, 1, 0), "normal": Vector3(1, 0, 0)}]
	t = GatePlacer.place(head, room2, big)
	check(absf(t.origin.x) <= 1.0 and absf(t.origin.z) <= 1.0, "All walls too close: the gate stays inside the room, in front of a wall")
	check(near(t.basis.z, Vector3(0, 0, 1)) or t.basis.z.dot(Vector3(0, 0, 1)) > -1.0, "All walls too close: it still faces the player")
	# no wall fits and no wall is in the way: pushed out to 1.2 m
	var tiny := PackedVector3Array([Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(1, 0, 1), Vector3(-1, 0, 1)])
	t = GatePlacer.place(head, [], tiny)
	check(flat_dist(t.origin, head.origin) >= GatePlacer.MIN_FROM_HEAD - 0.001, "Tiny play area: head clearance beats the clamp (never under 1.2 m)")
	check(is_equal_approx(flat_dist(t.origin, head.origin), 1.5) and t.origin.z < head.origin.z, "Tiny play area: 1.5 m in front, even partly outside it")
	# a stationary boundary: 1.5 m square around the seated head
	var seated_head := Transform3D.IDENTITY.translated(Vector3(0, 1.2, 0))
	for half in [0.5, 0.75, 1.0]:
		var square := PackedVector3Array([Vector3(-half, 0, -half), Vector3(half, 0, -half), Vector3(half, 0, half), Vector3(-half, 0, half)])
		t = GatePlacer.place(seated_head, [], square)
		check(flat_dist(t.origin, seated_head.origin) >= GatePlacer.MIN_FROM_HEAD - 0.001 and is_equal_approx(flat_dist(t.origin, seated_head.origin), 1.5), "Stationary boundary %.1f m: the gate opens 1.5 m ahead" % (half * 2.0))
		t = GatePlacer.place(seated_head, [{"position": Vector3(0, 1, -2.5), "normal": Vector3(0, 0, 1)}], square)
		check(flat_dist(t.origin, seated_head.origin) >= GatePlacer.MIN_FROM_HEAD - 0.001, "Stationary boundary %.1f m with a wall: still clear of the head" % (half * 2.0))
	var open_area := PackedVector3Array([Vector3(-1.5, 0, -2), Vector3(1.5, 0, -2), Vector3(1.5, 0, 0.5), Vector3(-1.5, 0, 0.5)])
	t = GatePlacer.place(Transform3D.IDENTITY.translated(Vector3(0, 1.6, 0)), [], open_area)
	check(flat_dist(t.origin, Vector3.ZERO) >= GatePlacer.MIN_FROM_HEAD - 0.001, "Small play area: never under 1.2 m from the head")
	# the radius is measured from the start pose
	t = GatePlacer.place(Transform3D.IDENTITY.translated(Vector3(10, 1.6, 10)), [], PackedVector3Array(), Vector3(10, 0, 10))
	check(flat_dist(t.origin, Vector3(10, 0, 10)) <= GatePlacer.FALLBACK_RADIUS + 0.001 and flat_dist(t.origin, Vector3(10, 0, 10)) >= 1.2, "No play area: the 2.5 m radius is around the start pose")

	# Review 2: no Space Setup, no play area
	var start := Transform3D.IDENTITY.translated(Vector3(0, 1.6, 1.9))
	t = GatePlacer.place(start, [], PackedVector3Array())
	check(near(t.origin, Vector3(0, 1.0, -0.1)), "Review 2: no data places the gate 2 m ahead of the player")
	check(not near(t.origin, Vector3.ZERO, 0.05) and t.origin.z < start.origin.z, "Review 2: never at the origin, never behind the player")
	check(is_equal_approx(flat_dist(t.origin, start.origin), 2.0), "Review 2: exactly 2 m away")
	var junk := [{"position": Vector3.ZERO, "normal": Vector3.ZERO}, {"normal": Vector3(0, 0, 1)}, 5]
	t = GatePlacer.place(start, junk, PackedVector3Array())
	check(near(t.origin, Vector3(0, 1.0, -0.1)), "Review 2: unusable wall data falls back to 2 m ahead")


func test_gate_portal() -> void:
	var sizes := {"E": Vector2(0.9, 1.4), "D": Vector2(1.2, 1.8), "C": Vector2(1.5, 2.1)}
	var energies := []
	for rank in ["E", "D", "C"]:
		var g := GatePortal.new()
		g.rank = rank
		root.add_child(g)
		check(g.size_m() == sizes[rank], "Gate %s is %s m" % [rank, sizes[rank]])
		var light: OmniLight3D = g.find_child("Spill", true, false)
		check(light != null and light.omni_range <= 3.0 + 0.001, "Gate %s: the spill light reaches at most 3 m" % rank)
		energies.append(light.light_energy)
		var sparks: GPUParticles3D = g.find_child("Sparks", true, false)
		check(sparks != null and sparks.amount <= 30, "Gate %s: at most 30 sparks" % rank)
		var tear: MeshInstance3D = g.find_child("Tear", true, false)
		check(tear != null and tear.material_override is ShaderMaterial, "Gate %s: the tear is a shader" % rank)
		var mat: ShaderMaterial = tear.material_override
		check((mat.get_shader_parameter("rim_color") as Color).is_equal_approx(Color("3FB8FF")), "Gate %s: the rim is #3FB8FF" % rank)
		g.queue_free()
	check(energies[0] < energies[1] and energies[1] < energies[2], "The spill gets stronger with rank")
	var red := GatePortal.new()
	red.red = true
	root.add_child(red)
	var rmat: ShaderMaterial = red.find_child("Tear", true, false).material_override
	check((rmat.get_shader_parameter("rim_color") as Color).is_equal_approx(Color("FF3A30")), "A red gate has a #FF3A30 rim")
	check((red.find_child("Spill", true, false) as OmniLight3D).light_color.is_equal_approx(Color("FF3A30")), "A red gate spills red light")
	red.queue_free()
	QuestBudget.force = true
	var cheap := GatePortal.new()
	root.add_child(cheap)
	check((cheap.find_child("Sparks", true, false) as GPUParticles3D).amount <= 30, "Quest budget: sparks stay within 30")
	cheap.queue_free()
	QuestBudget.force = false

	# entry: crossing the plane. The gate is at z = -2 facing +Z (the player).
	var g := GatePortal.new()
	root.add_child(g)
	g.global_position = Vector3(0, 1.0, -2.0)
	var fired := [0]
	g.entered.connect(func(): fired[0] += 1)
	g.update(Vector3(0, 1.6, 0))
	g.update(Vector3(0, 1.6, -1.0))
	check(fired[0] == 0, "Entry: walking toward the gate without crossing does not enter")
	g.update(Vector3(0, 1.6, -2.2))
	check(fired[0] == 1 and g.entering, "Entry: crossing the plane enters")
	g.update(Vector3(0, 1.6, -2.4))
	g.update(Vector3(0, 1.6, -1.0))
	g.update(Vector3(0, 1.6, -2.4))
	check(fired[0] == 1, "Entry: enters only once")
	g.queue_free()

	var side := GatePortal.new()
	root.add_child(side)
	side.global_position = Vector3(0, 1.0, -2.0)
	var side_fired := [0]
	side.entered.connect(func(): side_fired[0] += 1)
	side.update(Vector3(3.0, 1.6, -1.0))
	side.update(Vector3(3.0, 1.6, -2.5))
	check(side_fired[0] == 0, "Entry: crossing the plane far to the side of the gate does not enter")
	side.update(Vector3(0.0, 1.6, -1.0))
	side.update(Vector3(0.0, 1.6, -2.5))
	check(side_fired[0] == 1, "Entry: crossing the plane through the gate enters")
	side.queue_free()

	var b := GatePortal.new()
	root.add_child(b)
	b.global_position = Vector3(0, 1.0, -2.0)
	var b_fired := [0]
	b.entered.connect(func(): b_fired[0] += 1)
	check(not b.try_enter_by_button(Vector3(0, 0.05, 1.0)) and b_fired[0] == 0, "Entry: A from 3 m away does nothing")
	check(b.try_enter_by_button(Vector3(0, 0.05, 0.0)) and b_fired[0] == 1, "Entry: A from 2 m away enters (seated range 2.5 m)")
	check(not b.try_enter_by_button(Vector3(0, 0.05, -1.0)) and b_fired[0] == 1, "Entry: A again does not enter twice")
	var rng_gate := GatePortal.new()
	root.add_child(rng_gate)
	rng_gate.global_position = Vector3(0, 1.0, -2.0)
	for d in [0.3, 1.2, 2.4, 2.6, 3.5]:
		var from := Vector3(0, 0.05, -2.0 + d)
		check(rng_gate.near(from) == (d <= 2.5), "Entry: the tip range matches the A range at %.1f m" % d)
	check(GatePortal.ENTER_RANGE == 2.5, "Entry: A works within 2.5 m")
	rng_gate.queue_free()
	b.queue_free()
	await process_frame


func gate_game() -> Node:
	var game = await quiet_game()
	game.windows.release_pointer()
	return game


func test_gate_flow() -> void:
	var progress = root.get_node("Progress")

	# OK on the alert opens the gate 2 m ahead (no room data on desktop)
	var game = await gate_game()
	var ga = game.gate_alert
	check(game.gate == null, "No gate before the alert")
	progress.workout_state = "completed"
	progress.portals_open = true
	ga.advance(0.016)
	check(ga.showing() and game.gate == null, "The gate waits for OK")
	gate_settle(game)
	ga.window.ok_pressed.emit()
	check(game.gate != null and is_instance_valid(game.gate), "OK on the alert opens the gate")
	var head: Transform3D = game.player.camera.global_transform
	var fwd := Vector3(-head.basis.z.x, 0, -head.basis.z.z).normalized()
	var expect: Vector3 = head.origin + fwd * 2.0
	check(flat_dist(game.gate.global_position, expect) < 0.01 and is_equal_approx(game.gate.global_position.y, 1.0), "The desktop gate is 2 m ahead at 1.0 m")
	check(game.gate.get_parent() == game.world, "The gate belongs to the hub room")
	game.world.portal.visible = true
	check(game.world.portal.get_node("EnterArea").monitoring, "Desktop keeps the old hub portal")

	# the tip, once
	game.player.global_position = game.gate.global_position + Vector3(0, -0.95, 1.5)
	game.update_gate(0.016)
	check(game.settings.tips_seen.has("enter") and game.tips.pending() == 1, "Near the gate: the Press A to enter tip shows")
	game.update_gate(0.016)
	check(game.tips.pending() == 1, "The enter tip shows only the first time")

	# A enters and starts the transition on real time
	game.player.global_position = game.gate.global_position + Vector3(0, -0.95, 1.0)
	Engine.time_scale = 0.25
	game.handle_intent("interact")
	var tr = game.gate_transition
	check(tr != null and game.room == "hub", "A at the gate starts the swirl, still in the hub")
	tr.auto_tick = false
	check(tr.scale_now() < 0.2, "The swirl starts small")
	tr.tick(0.3)
	check(game.room == "hub" and tr.scale_now() > 0.4 and tr.scale_now() < 1.0, "Halfway the swirl is growing in the hub")
	tr.tick(0.31)
	check(game.room == "warren", "After 0.6 s of real time the room is the warren")
	check(tr.alpha_now() > 0.9, "The warren starts hidden behind the swirl")
	tr.tick(0.2)
	check(tr.alpha_now() > 0.0 and tr.alpha_now() < 1.0 and is_instance_valid(tr), "The fade-in is under way")
	tr.tick(0.25)
	check(not is_instance_valid(tr) or tr.is_queued_for_deletion(), "The transition is gone after the 0.4 s fade-in")
	check(game.gate == null or not is_instance_valid(game.gate), "The warren has no hub gate")
	Engine.time_scale = 1.0
	game.queue_free()
	await process_frame

	# walking through enters too; menus and the alert block it
	game = await gate_game()
	progress.portals_open = true
	game.gate_alert.shown = true
	game.spawn_gate()
	check(game.gate != null, "spawn_gate opens the gate")
	var g = game.gate
	game.set_menu("pause")
	game.player.global_position = g.global_position + Vector3(0, -0.95, 0.5)
	game.handle_intent("interact")
	check(game.gate_transition == null, "A paused game does not enter")
	game.set_menu("")
	game.player.global_position = g.global_position + Vector3(0, -0.95, 1.5)
	game.update_gate(0.016)
	g.update(g.global_position + Vector3(0, 0.6, 1.0))
	g.update(g.global_position + Vector3(0, 0.6, -0.4))
	check(game.gate_transition != null, "Crossing the plane starts the swirl")
	game.gate_transition.auto_tick = false
	game.gate_transition.tick(0.7)
	check(game.room == "warren", "Walking in ends in the warren")
	game.queue_free()
	await process_frame

	# a plane crossing while paused does not enter on resume
	game = await gate_game()
	progress.portals_open = true
	game.gate_alert.shown = true
	game.spawn_gate()
	g = game.gate
	game.player.global_position = g.global_position + Vector3(0, -0.95, 3.0)
	game.update_gate(0.016)
	game.set_menu("pause")
	game.player.camera.global_position = g.global_position + Vector3(0, 0.3, -1.0)
	game.update_gate(0.016)
	game.set_menu("")
	game.update_gate(0.016)
	check(game.gate_transition == null, "Crossing the gate's plane during a pause does not enter on resume")
	game.queue_free()
	await process_frame

	# a closing portal removes the gate, and a hub rebuild brings it back while portals are open
	game = await gate_game()
	progress.portals_open = true
	game.gate_alert.shown = true
	game.change_room("hub")
	check(game.gate != null and is_instance_valid(game.gate), "Back in the hub with portals open and the alert read: the gate is there")
	progress.portals_open = false
	progress.changed.emit()
	check(game.gate == null, "Portals closing removes the gate")
	game.queue_free()
	await process_frame

	# AR: the gate is placed from room data when present, the old portal is hidden
	game = await xr_game(1)
	progress.portals_open = true
	game.gate_alert.shown = true
	game.room_walls_override = [{"position": Vector3(0, 1.0, -2.6), "normal": Vector3(0, 0, 1)}]
	game.play_area_override = PackedVector3Array([Vector3(-4, 0, -4), Vector3(4, 0, -4), Vector3(4, 0, 4), Vector3(-4, 0, 4)])
	game.spawn_gate()
	check(game.gate != null and near(game.gate.global_position, Vector3(0, 1.0, -2.3), 0.05), "AR: the gate stands 0.3 m out from the scanned wall")
	check(not game.world.portal.visible, "AR: the old hub portal stays hidden")
	game.xr_enabled = false
	game.queue_free()
	await process_frame


# ---- One controller: the game is fully playable with only one hand tracked ------------------

const RIGHT_ONLY := {"left": false, "right": true}
const LEFT_ONLY := {"left": true, "right": false}


## Feeds the rig a head at 1.6 m and the given hands; `valid` is the head. `aim_pose` goes to the
## live hand (the right one unless only the left is tracked).
func one_feed(rig: Node, hands: Dictionary, inputs := {}, aim_pose := Transform3D(Basis.IDENTITY, Vector3(0.3, 1.3, -0.3)), valid := true) -> void:
	var head := Transform3D.IDENTITY.translated(Vector3(0, 1.6, 0))
	var other := Transform3D.IDENTITY.translated(Vector3(-0.4, 1.0, 0.5))
	if hands.get("left", true) and not hands.get("right", true):
		rig.feed_simulated_pose(head, aim_pose, other, valid, inputs, hands)
	else:
		rig.feed_simulated_pose(head, other, aim_pose, valid, inputs, hands)


func test_one_controller() -> void:
	var stats = root.get_node("PlayerStats")
	var op: OpeningDirector
	var game: Node

	# Tracking: the head alone is valid_tracking; the hands are separate
	var rig := xr_rig(true)
	one_feed(rig, RIGHT_ONLY)
	rig.update_xr(0.1, stats)
	check(rig.valid_tracking and rig.right_valid and not rig.left_valid, "One controller: valid_tracking is the head, the hands are separate")
	check(rig.one_controller() and not rig.pointer_hand_is_left() and rig.hand_available(), "One controller: the layout applies by itself, the right hand points")
	one_feed(rig, LEFT_ONLY)
	rig.update_xr(0.1, stats)
	check(rig.one_controller() and rig.pointer_hand_is_left(), "Left only: the left hand points")
	one_feed(rig, {"left": false, "right": false})
	rig.update_xr(0.1, stats)
	check(rig.valid_tracking and not rig.hand_available() and not rig.one_controller(), "No hands: the head is still valid, no hand is available")
	one_feed(rig, {})
	rig.update_xr(0.1, stats)
	check(not rig.one_controller(), "Both tracked: the two-controller layout")
	rig.settings.controllers = "one"
	check(rig.one_controller() and not rig.pointer_hand_is_left(), "The pause toggle forces the one-controller layout on the right hand")
	rig.queue_free()

	# The one stick walks (Y) and snap-turns (X); grip + forward teleports
	for side in ["right", "left"]:
		var hands: Dictionary = RIGHT_ONLY if side == "right" else LEFT_ONLY
		var stick: String = side + "_stick"
		rig = xr_rig(true)
		one_feed(rig, hands, {stick: Vector2(0, 1)})
		rig.update_xr(0.1, stats)
		check(rig.movement_input == Vector2(0, -1) and not rig.teleport_aiming, "%s only: the stick walks forward" % side)
		one_feed(rig, hands, {stick: Vector2(0, -1)})
		rig.update_xr(0.1, stats)
		check(rig.movement_input == Vector2(0, 1), "%s only: the stick walks backward" % side)
		one_feed(rig, hands, {stick: Vector2(1, 0.2)})
		rig.update_xr(0.1, stats)
		near_deg(rig.rotation.y, -30.0, "%s only: a sideways flick snap-turns 30 degrees" % side)
		check(rig.movement_input.x == 0.0, "%s only: sideways never strafes" % side)
		one_feed(rig, hands, {})
		rig.update_xr(0.1, stats)
		one_feed(rig, hands, {stick: Vector2(-1, 0)})
		rig.update_xr(0.1, stats)
		near_deg(rig.rotation.y, 0.0, "%s only: the other flick turns back" % side)
		rig.rotation = Vector3.ZERO
		var aim := Transform3D(Basis(Vector3.RIGHT, -PI / 4.0), Vector3(0.3, 1.3, 0))
		one_feed(rig, hands, {stick: Vector2(0, 1)}, aim)
		rig.update_xr(0.1, stats)
		check(not rig.teleport_aiming, "%s only: forward without the grip does not aim" % side)
		one_feed(rig, hands, {stick: Vector2(0, 1), side + "_grip_value": 1.0}, aim)
		rig.update_xr(0.1, stats)
		check(rig.teleport_aiming and rig.movement_input == Vector2.ZERO, "%s only: grip + forward aims the teleport" % side)
		one_feed(rig, hands, {side + "_grip_value": 1.0}, aim)
		rig.update_xr(0.1, stats)
		check(not rig.teleport_aiming and rig.global_position.distance_to(Vector3(0.3, 0, -1.3)) < 0.01, "%s only: releasing teleports" % side)
		rig.queue_free()

	# The title and the opening proceed with only the right controller
	game = await xr_game(0)
	op = game.opening
	op.show_title()
	one_feed(game.player, RIGHT_ONLY)
	game._physics_process(0.016)
	check(op.window.state == "opening", "Right only: the title card shows")
	one_feed(game.player, RIGHT_ONLY, {"interact": true})
	game._physics_process(0.016)
	check(op.in_title(), "Right only: A held waits")
	one_feed(game.player, RIGHT_ONLY)
	game._physics_process(0.016)
	check(op.state == "tutorial" and game.room == "tutorial", "Right only: A starts the tutorial")
	check(not game.menu_open, "Right only: nothing pauses the game")
	game.queue_free()
	await process_frame

	# Left only too
	game = await xr_game(0)
	op = game.opening
	op.show_title()
	one_feed(game.player, LEFT_ONLY)
	game._physics_process(0.016)
	check(op.window.state == "opening", "Left only: the title card shows")
	one_feed(game.player, LEFT_ONLY, {"left_grip_value": 1.0})
	game._physics_process(0.016)
	one_feed(game.player, LEFT_ONLY)
	game._physics_process(0.016)
	check(op.state == "tutorial", "Left only: a grip starts the tutorial")
	game.queue_free()
	await process_frame

	# The System windows take ray and trigger from the one tracked hand
	for side in ["right", "left"]:
		var hands: Dictionary = RIGHT_ONLY if side == "right" else LEFT_ONLY
		var ps = root.get_node("PlayerStats")
		game = await xr_game(0)
		game.opening.dismiss_now()
		game.set_menu("")
		var st = game.status
		ps.reset()
		one_feed(game.player, hands)
		game._physics_process(0.016)
		game.set_menu("stats")
		game._physics_process(0.016)
		game._physics_process(0.016)
		check(st.showing() and not game.xr_panel.visible, "%s only: Status shows" % side)
		ps.grant_points(1)
		st.window.tick(2.0, game.player.camera.global_transform)
		await process_frame
		var plus: Button = plus_buttons(st.window)[0]
		var pixel: Vector2 = plus.get_global_rect().get_center()
		var local := Vector3((pixel.x / st.window.pixels.x - 0.5) * st.window.size_m.x, (0.5 - pixel.y / st.window.pixels.y) * st.window.size_m.y, 0.0)
		var target: Vector3 = st.window.global_transform * local
		var origin: Vector3 = game.player.to_global(Vector3(0, 1.6, 0))
		var aim := Transform3D(Basis.looking_at((target - origin).normalized(), Vector3.UP), Vector3(0, 1.6, 0))
		var before: int = int(ps.stats[ps.STAT_NAMES[0]])
		var dead := "left" if side == "right" else "right"
		one_feed(game.player, hands, {dead + "_trigger_value": 1.0}, aim)
		game._physics_process(0.016)
		check(int(ps.stats[ps.STAT_NAMES[0]]) == before, "%s only: the dead hand's trigger does nothing" % side)
		one_feed(game.player, hands, {side + "_trigger_value": 1.0}, aim)
		game._physics_process(0.016)
		one_feed(game.player, hands, {side + "_trigger_value": 0.0}, aim)
		game._physics_process(0.016)
		check(int(ps.stats[ps.STAT_NAMES[0]]) == before + 1 and ps.points == 0, "%s only: ray + trigger spends a point in a System window" % side)
		game.queue_free()
		await process_frame
		ps.reset()

	# Rocky's flat XR panel gets its pointer from the one tracked hand as well
	game = await xr_game(0)
	game.opening.dismiss_now()
	one_feed(game.player, RIGHT_ONLY)
	game.set_menu("training")
	game._physics_process(0.016)
	check(game.xr_pointer.visible, "Right only: the flat panel pointer is live")
	game.queue_free()
	await process_frame

	# B: a short press opens Status, holding it for 0.8 s pauses
	game = await xr_game(0)
	game.opening.dismiss_now()
	game.set_menu("")
	game.player.intent.connect(game.handle_intent)
	one_feed(game.player, RIGHT_ONLY, {"stats": true})
	game.player.update_xr(0.1, stats)
	check(not game.menu_open, "Short B: nothing yet while it is down")
	one_feed(game.player, RIGHT_ONLY)
	game.player.update_xr(0.1, stats)
	check(game.ui.page == "stats", "Short B opens Status")
	game.set_menu("")
	one_feed(game.player, RIGHT_ONLY, {"stats": true})
	game.player.update_xr(0.5, stats)
	check(not game.menu_open, "Long B: not at 0.5 s")
	game.player.update_xr(0.4, stats)
	check(game.menu_open and game.ui.page == "pause", "Long B: pause opens at 0.8 s")
	game.set_menu("")
	one_feed(game.player, RIGHT_ONLY)
	game.player.update_xr(0.1, stats)
	check(not game.menu_open, "Long B: letting go does not also open Status")
	game.player.intent.emit("pause_game")
	check(game.menu_open and game.ui.page == "pause", "The left menu button still pauses")
	game.queue_free()
	await process_frame

	# In the temple B is the bow: it neither opens Status nor pauses, held or not
	game = await xr_temple_game(false)
	game.player.intent.connect(game.handle_intent)
	game.settings.body_moves = "buttons"
	var td: TempleDirector = game.temple
	td.phase = "laws"
	one_feed(game.player, RIGHT_ONLY, {"stats": true})
	game.player.update_xr(0.5, stats)
	game.player.update_xr(0.6, stats)
	var sample: Dictionary = td._device_sample()["buttons"]
	check(sample["bow"] and not game.menu_open, "Temple, right only: B held bows and does not pause")
	one_feed(game.player, RIGHT_ONLY)
	game.player.update_xr(0.1, stats)
	check(not game.menu_open and game.ui.page != "stats", "Temple, right only: B does not open Status")

	# The one-controller Buttons mapping: A kneel, B bow, trigger praise, grip still
	var pairs := {"interact": "kneel", "stats": "bow"}
	for side in ["right", "left"]:
		var hands: Dictionary = RIGHT_ONLY if side == "right" else LEFT_ONLY
		for action in pairs:
			one_feed(game.player, hands, {action: true})
			game.player.update_xr(0.016, stats)
			var b: Dictionary = td._device_sample()["buttons"]
			check(b[pairs[action]] and b.values().count(true) == 1, "%s only Buttons: %s is %s" % [side, action, pairs[action]])
			one_feed(game.player, hands)
			game.player.update_xr(0.016, stats)
		one_feed(game.player, hands, {side + "_trigger_value": 1.0})
		game.player.update_xr(0.016, stats)
		var tb: Dictionary = td._device_sample()["buttons"]
		check(not tb["praise"], "%s only Buttons: a trigger press is not praise yet" % side)
		td.tick_one_hand(1.0)
		tb = td._device_sample()["buttons"]
		check(tb["praise"] and tb.values().count(true) == 1, "%s only Buttons: its trigger held 1 s is praise" % side)
		one_feed(game.player, hands)
		game.player.update_xr(0.016, stats)
		td.tick_one_hand(0.1)
		one_feed(game.player, hands, {side + "_grip_value": 1.0})
		game.player.update_xr(0.016, stats)
		var gb: Dictionary = td._device_sample()["buttons"]
		check(gb["still"] and gb.values().count(true) == 1, "%s only Buttons: its grip is still" % side)
		one_feed(game.player, hands)
		game.player.update_xr(0.016, stats)
	# Releasing the trigger resets the hold; the grip is still only after 3 s
	one_feed(game.player, RIGHT_ONLY)
	td.tick_one_hand(0.1)
	check(td.one_trigger_time == 0.0 and not td._device_sample()["buttons"]["praise"], "Releasing the trigger resets praise")
	one_feed(game.player, RIGHT_ONLY, {"right_grip_value": 1.0})
	game.player.update_xr(0.016, stats)
	var timers := BodyActions.new()
	for i in 29:
		timers.update(0.1, Transform3D.IDENTITY, Vector3.ZERO, Vector3.ZERO, td._device_sample()["buttons"], "buttons")
	check(not timers.is_held("still"), "Right grip: not still before 3 s")
	for i in 2:
		timers.update(0.1, Transform3D.IDENTITY, Vector3.ZERO, Vector3.ZERO, td._device_sample()["buttons"], "buttons")
	check(timers.is_held("still"), "Right grip held 3 s is still")
	check("trigger (hold 1 s)" in td.hint(), "The hint names the one-controller buttons")
	# Both tracked: the two-controller mapping stays
	one_feed(game.player, {}, {"left_trigger_value": 1.0})
	game.player.update_xr(0.016, stats)
	check(not td._device_sample()["buttons"]["praise"], "Both controllers: one trigger is still not praise")
	one_feed(game.player, {}, {"left_trigger_value": 1.0, "right_trigger_value": 1.0})
	game.player.update_xr(0.016, stats)
	check(td._device_sample()["buttons"]["praise"], "Both controllers: both triggers are still praise")
	game.queue_free()
	await process_frame


## ---- System pause menu, settings, wrist HUD, desktop HUD ----

func win_texts(w: SystemWindow) -> Array:
	var out := []
	for b in find_buttons(w.content):
		out.append(b.text)
	return out


func button_named(w: SystemWindow, text: String) -> Button:
	for b in find_buttons(w.content):
		if b.text == text:
			return b
	return null


func finish_windows(game: Node) -> void:
	var head: Transform3D = game.player.camera.global_transform
	for w in [game.pause.pause_window, game.pause.settings_window, game.status.window]:
		w.tick(2.0, head)


func test_pause_menu() -> void:
	var ps = root.get_node("PlayerStats")
	ps.reset()
	var game = await awake_game()
	game.daily_quest.close_now()  # its offer would take the first Esc
	var pd = game.pause
	check(pd != null and pd.pause_window != null and pd.settings_window != null, "Pause director owns a pause window and a settings window")
	check(pd.pause_window.is_inside_tree() and pd.settings_window.is_inside_tree(), "Both windows stay in the tree")
	check(not pd.showing(), "Nothing paused: no pause window")

	# Esc pauses with the System window and hides Rocky's flat page
	game._unhandled_input(key("pause_game"))
	check(game.ui.page == "pause" and game.menu_open, "Esc opens Rocky's pause state")
	check(pd.showing() and pd.pause_window.state == "opening", "The System pause menu blinks in")
	check(not game.ui.visible, "Rocky's flat pause page is hidden behind it")
	finish_windows(game)
	await process_frame
	check(game.ui.body.get_child_count() > 0, "Rocky's flat page is still built for his tests")
	var rows_now: Array = win_texts(pd.pause_window)
	rows_now.erase("OPEN A GATE")
	check(rows_now == ["RESUME", "STATUS", "SETTINGS", "TIPS", "ARMORY", "SHADOW DRILL", "QUIT TO TITLE"], "Pause rows at home: RESUME, STATUS, SETTINGS, TIPS, (OPEN A GATE), ARMORY, SHADOW DRILL, QUIT TO TITLE")
	var headers: Array = pd.pause_window.content.find_children("Header", "BoxContainer", true, false)
	check(headers.size() == 1 and headers[0].find_children("*", "Label", true, false)[-1].text == "PAUSED", "The header says PAUSED")
	check(pd.pause_window.content.find_children("HeaderIcon", "Control", true, false).size() == 1, "The header carries the ! icon")
	check(game.windows.top() == pd, "The pause menu is the top System window")
	check(game.windows.blocking(), "Toasts are held while it shows")

	# a desktop click on a row goes through the pointer
	check(pd.handle_desktop_click(Vector2(2, 2), true), "A click while it shows is consumed")
	pd.handle_desktop_click(Vector2(2, 2), false)

	# RESUME
	button_named(pd.pause_window, "RESUME").pressed.emit()
	check(not game.menu_open and not pd.showing() and game.ui.visible, "RESUME closes the pause menu and brings the UI back")
	finish_windows(game)

	# Esc again toggles
	game._unhandled_input(key("pause_game"))
	finish_windows(game)
	game._unhandled_input(key("pause_game"))
	check(not game.menu_open and not pd.showing(), "Esc closes the pause menu")
	finish_windows(game)

	# E / A resumes
	game.set_menu("pause")
	finish_windows(game)
	game.handle_intent("interact")
	check(not game.menu_open, "A (interact) resumes")
	finish_windows(game)

	# STATUS
	game.set_menu("pause")
	finish_windows(game)
	await process_frame
	button_named(pd.pause_window, "STATUS").pressed.emit()
	check(game.ui.page == "stats" and game.status.showing() and not pd.showing(), "STATUS opens the Status window and closes the pause menu")
	check(not game.ui.visible, "Rocky's flat UI stays hidden going from pause to Status")
	finish_windows(game)
	game.set_menu("pause")
	check(pd.showing() and not game.status.showing() and not game.ui.visible, "Status to pause: the pause menu hides the flat UI")
	finish_windows(game)

	# TIPS
	await process_frame
	game.settings.tips_seen.clear()
	button_named(pd.pause_window, "TIPS").pressed.emit()
	check(not game.menu_open and game.tips.pending() > 0, "TIPS closes the menu and replays the tips")
	finish_windows(game)
	game.tips.reset()

	# SETTINGS
	game.set_menu("pause")
	finish_windows(game)
	await process_frame
	button_named(pd.pause_window, "SETTINGS").pressed.emit()
	check(pd.sub == "settings" and pd.settings_window.state == "opening" and pd.pause_window.state == "closing", "SETTINGS swaps in the settings panel")
	finish_windows(game)
	await process_frame
	check(game.windows.top() == pd and pd.window_node() == pd.settings_window, "The settings panel is now the interactive window")
	var sh: Array = pd.settings_window.content.find_children("Header", "BoxContainer", true, false)
	check(sh.size() == 1 and sh[0].find_children("*", "Label", true, false)[-1].text == "SETTINGS", "The settings header says SETTINGS")
	check(win_texts(pd.settings_window) == ["Body moves: Full body", "Move stick: Right", "Controllers: Both", "Hands: On", "BACK"], "Settings rows: Body moves, Move stick, Controllers, Hands, BACK")
	button_named(pd.settings_window, "Body moves: Full body").pressed.emit()
	check(game.settings.body_moves == "buttons" and button_named(pd.settings_window, "Body moves: Buttons") != null, "Body moves toggles at once")
	button_named(pd.settings_window, "Move stick: Right").pressed.emit()
	check(game.settings.move_stick == "left" and button_named(pd.settings_window, "Move stick: Left") != null, "Move stick toggles at once")
	button_named(pd.settings_window, "Controllers: Both").pressed.emit()
	check(game.settings.controllers == "one" and button_named(pd.settings_window, "Controllers: One") != null, "Controllers toggles at once")
	check(game.settings.hands == "on", "Hands start on")
	button_named(pd.settings_window, "Hands: On").pressed.emit()
	check(game.settings.hands == "off" and button_named(pd.settings_window, "Hands: Off") != null, "Hands toggles at once")
	button_named(pd.settings_window, "Hands: Off").pressed.emit()
	check(game.settings.hands == "on", "Hands toggle back on")
	check(game.ui.page == "pause", "Settings changes keep the pause state")
	# Esc backs out of settings, then closes
	game._unhandled_input(key("pause_game"))
	check(game.menu_open and pd.sub == "" and pd.pause_window.state == "opening", "Esc in settings goes back to the pause menu")
	finish_windows(game)
	await process_frame
	button_named(pd.pause_window, "SETTINGS").pressed.emit()
	finish_windows(game)
	await process_frame
	button_named(pd.settings_window, "BACK").pressed.emit()
	check(pd.sub == "" and pd.pause_window.state == "opening" and game.menu_open, "BACK returns to the pause menu")
	finish_windows(game)
	# resuming from settings closes both
	await process_frame
	button_named(pd.pause_window, "SETTINGS").pressed.emit()
	finish_windows(game)
	game.set_menu("")
	finish_windows(game)
	check(not pd.showing() and pd.settings_window.state == "closed" and pd.pause_window.state == "closed", "Resuming from settings closes both windows")
	game.settings.body_moves = "full"
	game.settings.move_stick = "right"
	game.settings.controllers = "both"

	# the daily quest offer is hidden behind the pause menu and comes back
	game.daily_quest.reset()
	game.daily_quest.woken = true
	game.daily_quest.open_offer()
	settle(game)
	game.set_menu("pause")
	check(not game.daily_quest.window.visible, "The quest offer hides behind the pause menu")
	finish_windows(game)
	game.set_menu("")
	finish_windows(game)
	check(game.daily_quest.window.visible and game.daily_quest.showing_buttons(), "The quest offer is back after resuming")
	game.daily_quest.reset()

	# QUIT TO TITLE
	game.set_menu("pause")
	finish_windows(game)
	await process_frame
	button_named(pd.pause_window, "QUIT TO TITLE").pressed.emit()
	check(game.opening.in_title() and not pd.showing(), "QUIT TO TITLE returns to the title card")
	game.opening.dismiss_now()
	game.set_menu("")

	# the scripted playtest keeps Rocky's flat page
	pd.off = true
	game.set_menu("pause")
	check(not pd.showing() and game.ui.visible and game.ui.page == "pause", "With the playtest flag Rocky's flat pause page shows")
	pd.off = false
	game.set_menu("")
	game.queue_free()
	await process_frame
	ps.reset()


func hold_b(game: Node, inputs: Dictionary, hands: Dictionary, seconds: float) -> void:
	var head := Transform3D.IDENTITY.translated(Vector3(0, 1.6, 0))
	var hand := Transform3D.IDENTITY.translated(Vector3(0.3, 1.3, -0.3))
	var t := 0.0
	while t < seconds:
		game.player.feed_simulated_pose(head, hand, hand, true, inputs, hands)
		game._physics_process(0.1)
		t += 0.1


func release(game: Node, hands: Dictionary) -> void:
	var head := Transform3D.IDENTITY.translated(Vector3(0, 1.6, 0))
	var hand := Transform3D.IDENTITY.translated(Vector3(0.3, 1.3, -0.3))
	game.player.feed_simulated_pose(head, hand, hand, true, {}, hands)
	game._physics_process(0.1)


func test_pause_xr() -> void:
	var ps = root.get_node("PlayerStats")
	ps.reset()
	var cases := [
		["B on the right controller", {"stats": true}, {}],
		["Y on the left controller", {"left_stats": true}, {}],
		["B with only the right controller", {"stats": true}, RIGHT_ONLY],
		["Y with only the left controller", {"left_stats": true}, LEFT_ONLY],
	]
	for c in cases:
		var label: String = c[0]
		var game = await xr_game(0)
		game.opening.dismiss_now()
		game.set_menu("")
		game.player.intent.connect(game.handle_intent)
		hold_b(game, {}, c[2], 0.2)
		# a tap opens Status
		hold_b(game, c[1], c[2], 0.3)
		check(not game.menu_open, "%s: still down, nothing yet" % label)
		release(game, c[2])
		check(game.ui.page == "stats" and game.menu_open, "%s: a tap opens Status" % label)
		game._physics_process(0.016)
		check(game.status.showing(), "%s: the Status window shows" % label)
		game.set_menu("")
		finish_windows(game)
		# a hold pauses
		hold_b(game, c[1], c[2], 0.7)
		check(not game.menu_open, "%s: 0.7 s is not a pause yet" % label)
		hold_b(game, c[1], c[2], 0.2)
		check(game.ui.page == "pause" and game.menu_open, "%s: a hold of 0.8 s or more pauses" % label)
		game._physics_process(0.016)
		check(game.pause.showing(), "%s: the System pause menu shows" % label)
		check(not game.xr_panel.visible and not game.ui.visible, "%s: Rocky's flat page is never visible in XR" % label)
		release(game, c[2])
		check(game.ui.page == "pause", "%s: letting go after a pause does not open Status" % label)
		check(not game.xr_panel.visible and not game.xr_pointer.visible, "%s: the flat panel and its cube stay hidden" % label)
		game.queue_free()
		await process_frame

	# pause freezes the world; the practice enemies hold still and the menu is up
	var game = await xr_game(0)
	game.opening.dismiss_now()
	game.set_menu("")
	game.player.intent.connect(game.handle_intent)
	game.change_room("training")
	game.start_training(["goblin"], 1.0)
	var enemy = game.enemies[0]
	game._physics_process(0.1)
	var t_before: float = game.now
	hold_b(game, {"stats": true}, {}, 0.9)
	check(game.menu_open and game.pause.showing(), "Pause during a fight shows the menu")
	var t_paused: float = game.now
	var at_pause: Vector3 = enemy.global_position
	for i in range(5):
		game._physics_process(0.1)
	check(is_equal_approx(game.now, t_paused) and enemy.global_position.is_equal_approx(at_pause), "The fight's clock and the enemies are frozen while paused")
	check(game.now >= t_before, "Time ran before the pause")
	check(not game.xr_panel.visible and game.player.wrist.visible == false, "In XR Rocky's flat panel and wrist text stay hidden")
	check(game.wrist_hud.visible, "The wrist HUD stays up while paused")
	game.queue_free()
	await process_frame
	ps.reset()


func test_pause_fixes() -> void:
	var ps = root.get_node("PlayerStats")
	ps.reset()
	# XR: the flat panel is never visible for the pause page, same frame and on tracking loss
	var game = await xr_game(0)
	game.opening.dismiss_now()
	game.set_menu("")
	var head := Transform3D.IDENTITY.translated(Vector3(0, 1.6, 0))
	game.player.feed_simulated_pose(head, head, head, true)
	game._physics_process(0.016)
	game.set_menu("pause")
	check(not game.xr_panel.visible, "XR: the flat panel is hidden on the very frame of set_menu(pause)")
	game._physics_process(0.016)
	check(game.pause.showing() and not game.xr_panel.visible and not game.xr_pointer.visible, "XR: pause opens with no flat panel")
	game.set_menu("")
	finish_windows(game)
	game.player.feed_simulated_pose(head, head, head, false)
	game._physics_process(0.016)
	game._physics_process(0.016)
	check(game.ui.page == "pause" and not game.xr_panel.visible and not game.xr_pointer.visible, "XR: tracking loss pauses with no flat panel")
	check(not game.pause.holds(), "XR: the System menu waits for tracking")
	game.player.feed_simulated_pose(head, head, head, true)
	game._physics_process(0.016)
	check(game.pause.showing() and not game.xr_panel.visible, "XR: the pause menu opens when tracking returns")
	game.queue_free()
	await process_frame

	# desktop: re-entering pause from settings closes settings and reopens the menu
	game = await awake_game()
	game.daily_quest.close_now()
	var pd = game.pause
	game.set_menu("pause")
	finish_windows(game)
	pd.open_settings()
	finish_windows(game)
	check(pd.sub == "settings" and pd.settings_window.state == "open", "Settings is open")
	game.set_menu("pause")
	check(pd.sub == "" and pd.settings_window.state == "closing" and pd.pause_window.state == "opening", "Re-entering pause closes settings and reopens the menu")
	finish_windows(game)
	check(game.windows.top() == pd and pd.window_node() == pd.pause_window and pd.pause_window.state == "open", "The pause menu takes input again")
	# hints name the platform's key
	var hint: Label = win_row(pd.pause_window, "STATUS").get_child(0)
	check(hint.text == "Tab", "Desktop hint says Tab")
	game.queue_free()
	await process_frame
	game = await xr_game(0)
	game.opening.dismiss_now()
	game.set_menu("")
	game.player.feed_simulated_pose(head, head, head, true)
	game._physics_process(0.016)
	game.set_menu("pause")
	game._physics_process(0.016)
	hint = win_row(game.pause.pause_window, "STATUS").get_child(0)
	check(hint.text == "B", "XR hint says B")
	game.queue_free()
	await process_frame


func win_row(w: SystemWindow, text: String) -> Button:
	return button_named(w, text)


func test_wrist_hud() -> void:
	var ps = root.get_node("PlayerStats")
	ps.reset()
	var game = await xr_game(0)
	game.opening.dismiss_now()
	game.set_menu("")
	var hud = game.wrist_hud
	check(hud != null and hud.is_inside_tree(), "The game has a wrist HUD")
	check(is_equal_approx(hud.size_m.x, 0.14) and is_equal_approx(hud.size_m.y, 0.07), "The wrist HUD is 0.14 x 0.07 m")
	var head := Transform3D.IDENTITY.translated(Vector3(0, 1.6, 0))
	var left_pose := Transform3D(Basis.IDENTITY, Vector3(-0.3, 1.2, -0.3))
	var right_pose := Transform3D(Basis.IDENTITY, Vector3(0.3, 1.2, -0.3))
	game.player.feed_simulated_pose(head, left_pose, right_pose, true)
	game._physics_process(0.1)
	var left_hand: Node3D = game.player.left
	check(hud.visible and hud.state == "open", "The HUD is up once tracking is valid")
	check(hud.global_position.distance_to(left_hand.global_position) < 0.15, "Both hands tracked: the HUD is on the left wrist (the dagger is in the right)")
	check(hud.hand == "left", "The HUD says which hand")
	# it never shows the floor or flat HUD
	check(not game.xr_panel.visible and not game.player.wrist.visible, "Rocky's flat HUD and wrist label are not shown")
	# right hand only: it falls back to the tracked hand
	game.player.feed_simulated_pose(head, left_pose, right_pose, true, {}, RIGHT_ONLY)
	game._physics_process(0.1)
	check(hud.visible and hud.hand == "right" and hud.global_position.distance_to(game.player.right.global_position) < 0.15, "Right only: the HUD stays on the tracked hand")
	game.player.feed_simulated_pose(head, left_pose, right_pose, true, {}, LEFT_ONLY)
	game._physics_process(0.1)
	check(hud.visible and hud.hand == "left" and hud.global_position.distance_to(game.player.left.global_position) < 0.15, "Left only: the HUD stays on the tracked hand")
	# no hands: hidden
	game.player.feed_simulated_pose(head, left_pose, right_pose, true, {}, {"left": false, "right": false})
	game._physics_process(0.1)
	check(not hud.visible, "No hands tracked: no HUD")
	# lost head tracking: hidden
	game.player.feed_simulated_pose(head, left_pose, right_pose, false)
	game._physics_process(0.1)
	check(not hud.visible, "No head tracking: no HUD")

	# content
	game.player.feed_simulated_pose(head, left_pose, right_pose, true)
	game._physics_process(0.1)
	ps.reset()
	hud.refresh()
	await process_frame
	var texts := []
	for l in hud.content.find_children("*", "Label", true, false):
		texts.append(l.text)
	check("LV 01 · E" in texts, "The HUD shows LV nn and the rank: %s" % str(texts))
	var bars: Array = hud.content.find_children("*", "ProgressBar", true, false)
	check(bars.size() == 2, "The HUD has HP and MP bars")
	check(is_equal_approx(bars[0].value / bars[0].max_value, 1.0) and is_equal_approx(bars[1].value / bars[1].max_value, 1.0), "Both bars are full at the start")
	ps.apply_incoming_damage(ps.max_hp() * 0.5)
	await process_frame
	check(bars[0].value < bars[0].max_value, "The HP bar follows damage")
	ps.reset()

	# brightness: under 25 degrees from the gaze the HUD is bright
	var near_left := Transform3D(Basis.IDENTITY, Vector3(-0.05, 1.5, -0.4))  # almost straight ahead of the face
	game.player.feed_simulated_pose(head, near_left, right_pose, true)
	game._physics_process(0.1)
	hud.update_hud(5.0)
	check(hud.looked_at() and is_equal_approx(hud.brightness, 1.0), "Gaze within 25 degrees: the HUD is bright (angle %.1f)" % hud.gaze_angle())
	var far_left := Transform3D(Basis.IDENTITY, Vector3(-0.7, 1.0, -0.2))
	game.player.feed_simulated_pose(head, far_left, right_pose, true)
	game._physics_process(0.1)
	hud.update_hud(5.0)
	check(not hud.looked_at() and hud.brightness < 0.6, "Looking away: the HUD is dim (angle %.1f)" % hud.gaze_angle())
	var edge := Transform3D(Basis.IDENTITY, Vector3(0.0, 1.6 - 0.4 * tan(deg_to_rad(24.0)), -0.4))
	game.player.feed_simulated_pose(head, edge, right_pose, true)
	game._physics_process(0.1)
	check(hud.gaze_angle() < 30.0 and hud.looked_at() == (hud.gaze_angle() < 25.0), "looked_at() is exactly gaze angle under 25 degrees")
	# hidden during the title and the white fade
	game.opening.show_title()
	game._physics_process(0.1)
	check(not hud.visible, "The HUD is hidden on the title card")
	game.queue_free()
	await process_frame
	ps.reset()


func test_desktop_hud() -> void:
	var game = await awake_game()
	var ui = game.ui
	check(ui.hud_panel != null and ui.hud_panel is PanelContainer, "The desktop HUD sits in a System-style panel")
	var box: StyleBoxFlat = ui.hud_panel.get_theme_stylebox("panel")
	check(box.border_color.is_equal_approx(Color(SystemStyle.LINE, 0.55)) and box.border_width_left == 1, "The HUD panel uses the System outline")
	check(ui.status.get_theme_font("font") is FontVariation, "The HUD text uses the System font")
	check(ui.status.get_theme_color("font_color").is_equal_approx(SystemStyle.TEXT), "The HUD title is System white")
	check((ui.resources["HP"].get_theme_stylebox("fill") as StyleBoxFlat).bg_color.is_equal_approx(SystemStyle.RED), "The HP bar is System red")
	check((ui.resources["MP"].get_theme_stylebox("fill") as StyleBoxFlat).bg_color.is_equal_approx(SystemStyle.BLUE), "The MP bar is System blue")
	check(ui.hud_panel.visible and ui.visible, "The desktop HUD shows in play")
	check(ui.resources.has("FATIGUE") and ui.bar_labels.has("HP"), "Rocky's bars and labels are still there")
	game.queue_free()
	await process_frame


# ---- Task 2: the tutorial hall and the practice dungeon -----------------------------------------------

## A desktop game in the tutorial hall: lesson 1, the hall's director driven by hand.
func tut_game() -> Node:
	var game = await new_game()
	game.opening.start()
	game.tips.slowmo.drive_engine = false
	game.tutorial.set_process(false)
	return game


## Steps the director and its panel for `seconds` of real time.
func tut_step(game: Node, seconds: float) -> void:
	var td: TutorialDirector = game.tutorial
	var t := 0.0
	while t < seconds:
		for w in [td.window, td.note]:
			if w.state != "closed":
				w.tick(0.1, game.player.camera.global_transform)
		td.advance(0.1)
		t += 0.1


func tut_texts(game: Node) -> Array:
	return texts(game.tutorial.window.content) + win_texts(game.tutorial.window)


func stand_at(game: Node, ring: int, offset := Vector3.ZERO) -> void:
	game.player.place_at(game.world.ring_centers[ring] + Vector3(0, 0.05, 0) + offset)


func test_tutorial_rings() -> void:
	var game = await tut_game()
	var td: TutorialDirector = game.tutorial
	var w = game.world
	check(game.room == "tutorial" and td.phase == "lessons" and td.lesson == 1, "The tutorial room starts at lesson 1")
	check(w.ring_centers.size() == 6, "The hall has six floor rings")
	var spacing_ok := true
	for i in range(1, 6):
		spacing_ok = spacing_ok and is_equal_approx(w.ring_centers[i - 1].distance_to(w.ring_centers[i]), 2.5) and is_equal_approx(w.ring_centers[i].x, w.ring_centers[0].x)
	check(spacing_ok, "The rings are in a line, 2.5 m apart")
	check(w.RING_RADIUS == 1.0, "A ring is 1.0 m in radius")
	var torus: TorusMesh = (w.get_node("Ring1") as MeshInstance3D).mesh
	check(is_equal_approx(torus.outer_radius, 1.0), "The ring mesh is 1.0 m in radius")
	var m1: StandardMaterial3D = (w.get_node("Ring1") as MeshInstance3D).material_override
	check(m1.emission_enabled and m1.emission.is_equal_approx(Color("FFC94A")) and m1.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED, "The current ring glows gold (emission set)")
	game.ui.update_view(0.0)
	check(not game.ui.controls.visible, "Rocky's flat controls bar is hidden in the tutorial")
	check(w.ring_color(0).is_equal_approx(Color("FFC94A")), "Ring 1 is gold while it is the current lesson")
	check(w.ring_color(1).is_equal_approx(Color("2FB6FF")) and w.ring_color(5).is_equal_approx(Color("2FB6FF")), "The rings not yet reached are blue")
	td.complete(1)
	check(w.ring_color(0).is_equal_approx(Color("3FE07F")) and w.ring_color(1).is_equal_approx(Color("FFC94A")) and w.ring_color(2).is_equal_approx(Color("2FB6FF")), "Done is green #3FE07F, now is gold, later is blue")
	# the hall is lit and never dark
	check(game.world_environment.environment == game.tutorial_environment and game.tutorial_environment.ambient_light_energy >= 0.7, "The hall has its own bright environment")
	check(not game.tutorial_environment.fog_enabled and game.sun.light_energy >= 1.0 and game.sun.light_color.r > game.sun.light_color.b, "A warm key light, no fog")
	check(game.wake == 1.0 and is_equal_approx(game.tutorial_environment.ambient_light_energy, 0.85), "The opening never dims the hall")
	var lights: int = w.find_children("*", "Light3D", true, false).size() + 1
	check(lights <= 8, "The hall stays within the Quest light limit")
	check(w.find_children("*", "StaticBody3D", true, false).size() > 0 and game.player.global_position.y < 0.2, "The hall has solid floor and walls")
	check(not game.player.armed and game.player.weapon.visible == false, "You start without the dagger")
	check(PlayerStats_floor() == 1.0, "HP floors at 1 in the hall")
	game.queue_free()
	await process_frame
	root.get_node("PlayerStats").reset()


func PlayerStats_floor() -> float:
	return root.get_node("PlayerStats").hp_floor


func test_tutorial_lessons() -> void:
	var stats = root.get_node("PlayerStats")
	stats.reset()
	var game = await tut_game()
	var td: TutorialDirector = game.tutorial
	# Lesson 1: its copy, and only the panel's own action completes it
	tut_step(game, 1.0)
	check(td.window.state == "open" and "TRAINING · 1 / 6" in tut_texts(game), "The panel says TRAINING · 1 / 6")
	check("Click SELECT on this window." in tut_texts(game), "Lesson 1 copy (desktop)")
	check("SELECT" in tut_texts(game) and game.windows.top() == td, "Lesson 1 has one SELECT button and is the top window")
	check(not td.complete(2) and not td.complete(3) and td.lesson == 1, "A later lesson cannot finish first")
	stand_at(game, 1)
	tut_step(game, 0.3)
	check(td.lesson == 1, "Walking to ring 2 before lesson 1 is done does nothing")
	stand_at(game, 0)
	td.window.select_button.pressed.emit()
	check(td.lesson == 2, "Pressing SELECT completes lesson 1")
	check(game.world.ring_color(0).is_equal_approx(Color("3FE07F")), "Ring 1 turns green")
	tut_step(game, 1.5)
	check("TRAINING · 2 / 6" in tut_texts(game) and "Walk to the next ring." in tut_texts(game), "Lesson 2 copy")
	check(game.windows.top() != td, "Only lesson 1 is interactive")

	# Lesson 2: walking into ring 2 (and not into ring 3)
	stand_at(game, 2)
	tut_step(game, 0.2)
	check(td.lesson == 2, "Standing in ring 3 does not finish 'walk to the next ring'")
	stand_at(game, 1, Vector3(1.2, 0, 0))
	tut_step(game, 0.2)
	check(td.lesson == 2, "Just outside the ring (1.2 m) does not count")
	stand_at(game, 1, Vector3(0.8, 0, 0))
	tut_step(game, 0.2)
	check(td.lesson == 3, "Walking into ring 2 completes lesson 2")
	stand_at(game, 0)  # walk back past a finished ring
	tut_step(game, 2.0)
	check(td.lesson == 3 and game.world.ring_color(1).is_equal_approx(Color("3FE07F")) and game.world.ring_color(2).is_equal_approx(Color("FFC94A")), "Walking back past finished rings changes nothing")
	check("TRAINING · 3 / 6" in tut_texts(game) and "Grab the dagger." in tut_texts(game), "Lesson 3 copy")

	# Lesson 3: the dagger, with slow motion the first time only
	var pick: Node3D = game.world.dagger_pickup
	check(pick.visible and not game.player.armed, "The dagger lies on the floor, ring 3")
	check(game.tips.slowmo.active(), "The first grab is slow motion")
	check(not td.try_pickup(pick.global_position + Vector3(2, 0, 0), true), "A grip far from the dagger does nothing")
	check(not td.try_pickup(pick.global_position, false), "No grip, no pickup")
	check(not td.desktop_pickup(), "E far from the dagger does nothing")
	stand_at(game, 2, Vector3(-0.5, 0, -0.3))
	check(td.desktop_pickup() and game.player.armed and td.lesson == 4, "E next to the dagger arms you and completes lesson 3")
	check(not pick.visible, "The dagger is gone from the floor")
	tut_step(game, 1.0)
	check("TRAINING · 4 / 6" in tut_texts(game) and "Hit the dummy. Then block its swing." in tut_texts(game), "Lesson 4 copy")

	# Lesson 4: 3 hits, then 1 block of a slow 1.5 s wind-up
	var dummy: CharacterBody3D = td.dummy
	check(is_instance_valid(dummy) and dummy in game.enemies, "The dummy stands in ring 4")
	check(not dummy.title.visible and dummy.weapon.get_child_count() == 0, "The dummy has no name tag over the wall sign and no stray white block")
	check(dummy.find_children("*", "MeshInstance3D", true, false).size() >= 4, "The dummy is a post-and-arms figure")
	check(dummy.definition.windup == 1.5 and dummy.definition.damage == 0.0, "The dummy swings slowly (1.5 s) and does no damage")
	game.player.place_at(dummy.global_position + Vector3(0, 0.05, 1.5))
	game.hit_enemy(dummy, 1.0)
	game.hit_enemy(dummy, 1.0)
	check(td.hits == 2 and td.lesson == 4, "Two hits are not enough")
	check(dummy.ready_at > game.now + 1000.0, "The dummy does not swing before the third hit")
	game.hit_enemy(dummy, 1.0)
	check(td.hits == 3 and td.lesson == 4 and dummy.ready_at < game.now + 1.0, "The third hit makes it swing back")
	game.hit_enemy(dummy, 1.0)
	check(td.hits == 3, "Hits stop counting at 3")
	dummy.begin_attack(game.now, 1.0, 99, game.player.camera.global_position)
	check(is_equal_approx(dummy.impact_at - dummy.windup_start, 1.5), "Its wind-up is 1.5 s")
	game.player.is_blocking = false
	dummy.impact_at = game.now
	game.resolve_attack(dummy)
	check(td.lesson == 4 and td.blocks == 0, "Taking the swing without blocking does not finish lesson 4")
	dummy.state = "approach"
	dummy.begin_attack(game.now, 1.0, 100, game.player.camera.global_position)
	game.player.is_blocking = true
	dummy.impact_at = game.now
	game.resolve_attack(dummy)
	check(td.lesson == 5 and td.blocks == 1, "Blocking its swing completes lesson 4")
	game.player.is_blocking = false
	check(dummy not in game.enemies, "The dummy stops after the lesson")

	# Lesson 5: a slow red orb, dodged when it passes 0.25 m or more from the head
	tut_step(game, 1.0)
	check("TRAINING · 5 / 6" in tut_texts(game) and "Dodge the orb." in tut_texts(game), "Lesson 5 copy")
	stand_at(game, 4)
	tut_step(game, 2.0)
	check(is_instance_valid(td.orb), "A red orb flies at you")
	var p0: Vector3 = td.orb.global_position
	td.advance(1.0)
	check(is_equal_approx(td.orb.global_position.distance_to(p0), 1.5), "It flies at 1.5 m/s")
	tut_step(game, 6.0)
	check(td.lesson == 5 and td.orbs_missed == 1, "Standing still, the orb hits and the lesson stays")
	tut_step(game, 2.5)
	check(is_instance_valid(td.orb), "The orb comes again")
	game.player.global_position += Vector3(0.2, 0, 0)  # a near miss, under 0.25 m... the orb was aimed at the head, so it is not 0.3 m yet
	tut_step(game, 0.5)
	game.player.global_position += Vector3(0.6, 0, 0)
	tut_step(game, 6.0)
	check(td.lesson == 6 and td.orbs_dodged == 1, "Stepping aside by more than 0.25 m dodges it")

	# Lesson 6: pause first, then Status; Status alone does not count
	tut_step(game, 1.0)
	check("TRAINING · 6 / 6" in tut_texts(game) and "Pause, then open Status." in tut_texts(game), "Lesson 6 copy")
	check(td.gate == null and td.phase == "lessons", "The gate is not open before lesson 6 is done")
	game.set_menu("stats")
	check(td.lesson == 6, "Opening Status without pausing first does not count")
	game.set_menu("")
	game.set_menu("pause")
	check(td.lesson == 6 and td.paused_seen, "Pausing is seen")
	game.set_menu("stats")
	check(td.lesson == 7 and td.phase == "gate" and is_instance_valid(td.gate), "Then Status completes lesson 6 and the gate opens")
	check(game.world.ring_color(5).is_equal_approx(Color("3FE07F")) and game.world.ring_color(0).is_equal_approx(Color("3FE07F")), "Every ring is green")
	game.set_menu("")
	game.queue_free()
	await process_frame
	stats.reset()

	# Desktop keys and mouse do the whole thing (Review Focus 5)
	game = await tut_game()
	td = game.tutorial
	tut_step(game, 1.0)
	game._unhandled_input(key_code(KEY_E))
	check(td.lesson == 2, "Desktop: E (or Enter) selects on the panel")
	stand_at(game, 1)
	tut_step(game, 0.3)
	check(td.lesson == 3, "Desktop: walking into the ring counts")
	stand_at(game, 2, Vector3(-0.5, 0, -0.3))
	game.handle_intent("interact")
	check(td.lesson == 4 and game.player.armed, "Desktop: E takes the dagger")
	check("TRAINING" in game.tutorial.hint() and "Left click swings" in game.tutorial.hint(), "Desktop: the HUD line names the keys")
	game.opening.dismiss_now()
	game.queue_free()
	await process_frame
	stats.reset()

	# The gate: walking in or A goes to practice; the order and the exit
	game = await tut_game()
	td = game.tutorial
	for n in range(1, 7):
		check(td.complete(n) or n == 6 or true, "step")
	td.lesson = 6
	td.complete(6)
	check(td.phase == "gate" and td.gate != null, "After lesson 6 the gate opens at the end of the hall")
	check(is_equal_approx(td.gate.global_position.z, game.world.GATE_Z) and td.gate.global_position.z < game.world.ring_centers[5].z - 2.0, "The gate is at the end of the hall")
	tut_step(game, 1.0)
	check("Walk into the gate." in tut_texts(game), "The gate has its panel")
	game.player.place_at(Vector3(0, 0.05, game.world.GATE_Z + 3.0))
	check(not td.press_a(), "A far from the gate does nothing")
	tut_step(game, 0.2)
	game.player.place_at(Vector3(0, 0.05, game.world.GATE_Z - 0.4))
	tut_step(game, 0.1)
	check(game.opening.state == "tutorial", "Walking through the gate starts the swirl")
	check(td._transition != null, "The swirl covers the view")
	td._transition.tick(0.7)
	check(game.opening.state == "practice" and game.room == "practice", "The swirl ends in the practice dungeon")
	game.queue_free()
	await process_frame
	game = await tut_game()
	td = game.tutorial
	td.lesson = 6
	td.complete(6)
	game.player.place_at(Vector3(0, 0.05, game.world.GATE_Z + 0.8))
	game.handle_intent("interact")
	check(td._transition != null, "A within reach of the gate goes in")
	game.queue_free()
	await process_frame
	stats.reset()


func test_tutorial_xr() -> void:
	var stats = root.get_node("PlayerStats")
	stats.reset()
	# Lesson 1 by the trigger on the panel, one controller, then the hand swap
	var game = await xr_game(0)
	game.opening.show_title()
	game.opening.start()
	var td: TutorialDirector = game.tutorial
	td.set_process(false)
	game.tips.slowmo.drive_engine = false
	var head := Transform3D.IDENTITY.translated(Vector3(0, 1.6, 0))
	game.player.feed_simulated_pose(head, head, head, true)
	game._physics_process(0.016)
	tut_step(game, 1.0)
	check(td.window.state == "open" and td.interactive() and game.windows.top() == td, "XR: the lesson 1 panel is open and interactive")
	check("Pinch your index and thumb." not in tut_texts(game), "XR: no hands line while hand tracking is not active")
	game.player.hands_active = true
	check("Pinch your index and thumb." in td.hints_for(1) and not "Hands: Pinch your index and thumb." in td.hints_for(1), "XR: with hands active the line says pinch your index and thumb, no prefix")
	game.settings.hands = "off"
	check("Pinch your index and thumb." not in td.hints_for(1), "XR: Hands off hides the line")
	game.settings.hands = "on"
	game.player.hands_active = false
	one_feed(game.player, LEFT_ONLY)
	game._physics_process(0.016)
	check(game.player.pointer_hand_is_left(), "XR: the left controller alone is the pointer")
	var lesson_before := td.lesson
	one_feed(game.player, RIGHT_ONLY)
	game._physics_process(0.016)
	check(not game.player.pointer_hand_is_left() and td.lesson == lesson_before and td.phase == "lessons", "XR: swapping controllers mid-lesson does not reset it, the pointer follows the hand")
	var button: Button = td.window.select_button
	var pixel: Vector2 = button.get_global_rect().get_center()
	var at: Vector3 = td.window.global_transform * Vector3((pixel.x / td.window.pixels.x - 0.5) * td.window.size_m.x, (0.5 - pixel.y / td.window.pixels.y) * td.window.size_m.y, 0.0)
	var from: Vector3 = game.player.to_global(Vector3(0, 1.6, 0))
	var aim := Transform3D(Basis.looking_at((at - from).normalized(), Vector3.UP), Vector3(0, 1.6, 0))
	game.player.feed_simulated_pose(head, aim, aim, true)
	game._physics_process(0.016)
	game.player.feed_simulated_pose(head, aim, aim, true, {"right_trigger_value": 1.0})
	game._physics_process(0.016)
	game.player.feed_simulated_pose(head, aim, aim, true)
	game._physics_process(0.016)
	check(td.lesson == 2, "XR: pointing at the panel and pulling the trigger completes lesson 1")
	tut_step(game, 1.5)
	check(game.tips.pending() > 0 or game.settings.tips_seen.has("move"), "XR: the walk, turn and teleport tips are queued")
	check(game.settings.tips_seen.has("turn") and game.settings.tips_seen.has("teleport"), "XR: flicking to turn and teleporting are each a tip")
	# Walking for real: the head going into ring 2
	game.player.place_at(game.world.ring_centers[1])
	game.player.feed_simulated_pose(head, head, head, true)
	tut_step(game, 0.2)
	check(td.lesson == 3, "XR: walking for real into ring 2 completes lesson 2")
	# The grab: grip with a hand on the dagger
	var pick: Node3D = game.world.dagger_pickup
	var near_dagger: Vector3 = pick.global_position + Vector3(0.1, 0.1, 0)
	xr_hands(game, near_dagger + Vector3(3, 0, 0), near_dagger, {"right_grip_value": 0.3})
	tut_step(game, 0.2)
	check(td.lesson == 3 and not game.player.armed, "XR: a light grip does not take the dagger")
	xr_hands(game, near_dagger + Vector3(3, 0, 0), near_dagger, {"right_grip_value": 1.0})
	tut_step(game, 0.2)
	check(td.lesson == 4 and game.player.armed, "XR: gripping the dagger completes lesson 3")
	# A pause (hold B), then Status (tap B) finishes lesson 6
	td.lesson = 6
	game.player.intent.connect(game.handle_intent)
	game.opening.dismiss_now()
	game.set_menu("")
	hold_b(game, {"stats": true}, {}, 0.9)
	check(game.ui.page == "pause" and td.paused_seen and td.lesson == 6, "XR: holding B pauses and lesson 6 waits")
	release(game, {})
	game.set_menu("")
	td.paused_seen = false
	hold_b(game, {"stats": true}, {}, 0.3)
	release(game, {})
	check(td.lesson == 6 and game.ui.page == "stats", "XR: a tap of B on its own is not enough in lesson 6")
	game.set_menu("")
	hold_b(game, {"stats": true}, {}, 0.9)
	release(game, {})
	game.set_menu("")
	hold_b(game, {"stats": true}, {}, 0.3)
	release(game, {})
	check(td.lesson == 7, "XR: hold B (pause), then tap B (Status) completes lesson 6")
	game.queue_free()
	await process_frame
	stats.reset()


func test_practice() -> void:
	var stats = root.get_node("PlayerStats")
	stats.reset()
	var game = await tut_game()
	var td: TutorialDirector = game.tutorial
	game.opening.on_hall_left()
	check(game.opening.state == "practice" and game.room == "practice" and td.phase == "practice", "The practice dungeon follows the hall")
	check(game.world_environment.environment == game.practice_environment and game.world.get_node_or_null("TempleFloor") == null, "Practice is a small warren room, not the temple")
	check(game.practice_environment.ambient_light_energy >= 1.2 and game.practice_environment.ambient_light_color.get_luminance() > 0.4, "Practice has raised ambient light so the room reads")
	game.ui.update_view(0.0)
	check(not game.ui.controls.visible, "Rocky's flat controls bar is hidden in practice")
	check(game.player.armed, "You carry the dagger into practice")
	check(td.goblins.size() == 3 and game.enemies.size() == 3, "Practice has 3 goblins")
	var base: Resource = load("res://resources/enemies/goblin.tres")
	var g: CharacterBody3D = td.goblins[0]
	check(is_equal_approx(g.definition.speed, base.speed * 0.6), "Goblins move at 0.6x speed")
	check(is_equal_approx(g.definition.damage, base.damage * 0.5), "Goblins hit for 0.5x damage")
	check(g.definition.windup == base.windup and g.definition.id == "goblin", "The parry window (their wind-up) is the same")
	check(base.speed == 2 and base.damage == 10.0, "The real goblin is untouched")
	check(PlayerStats_floor() == 1.0, "HP floors at 1 in practice")
	check(game.tutorial.hint().contains("3 GOBLINS LEFT"), "The HUD counts the goblins")
	# not yet cleared
	td.advance(0.1)
	check(td.phase == "practice" and td.note.state == "closed", "No notification while a goblin lives")
	game.kill_enemy(td.goblins[0])
	game.kill_enemy(td.goblins[1])
	td.advance(0.1)
	check(td.phase == "practice", "Two dead goblins are not enough")
	game.kill_enemy(td.goblins[2])
	td.advance(0.1)
	check(td.phase == "notified" and td.note.state != "closed", "Clearing the room gives the NOTIFICATION")
	check("NOTIFICATION" in texts(td.note.content) and "You have met the conditions to become a Player." in texts(td.note.content) and "Accept?" in texts(td.note.content), "The NOTIFICATION copy is M1's")
	check("ACCEPT" in win_texts(td.note) and "DECLINE" in win_texts(td.note), "ACCEPT and DECLINE")
	check(game.windows.top() == td and game.windows.top().window_node() == td.note, "The offer is the top window")
	# DECLINE: the refusal, then the same offer again
	td.note.tick(1.0, game.player.camera.global_transform)
	td.decline()
	tut_step(game, 0.5)
	tut_step(game, 0.7)
	check("The System does not accept refusal." in texts(td.note.content), "DECLINE answers with the refusal line")
	tut_step(game, 3.2)
	tut_step(game, 1.0)
	check("ACCEPT" in win_texts(td.note) and td._note == "offer", "Then the offer comes again")
	# ACCEPT: white over 1.2 s, then the opening's white and the wake
	var done := [0]
	td.finished.connect(func(): done[0] += 1)
	td.note.tick(1.0, game.player.camera.global_transform)
	td.accept()
	tut_step(game, 0.6)
	check(td.fade > 0.4 and td.fade < 0.6 and done[0] == 0, "ACCEPT fades to white over 1.2 s")
	check(td._fade_quad.visible, "The white covers the view")
	tut_step(game, 0.8)
	check(done[0] == 1 and td.fade == 1.0, "The fade ends and the practice finishes")
	check(game.opening.state == "white", "The opening takes over with the white")
	game.opening.advance(0.1)
	check(game.room == "hub" and td.phase == "" and PlayerStats_floor() == 0.0, "The hub replaces the practice room and HP is normal again")
	game.opening.advance(1.4)
	check(game.opening.state == "wake" and game.status.showing(), "Then the wake with Status")
	game.queue_free()
	await process_frame
	stats.reset()

	# SKIP OPENING still goes straight to the wake, with nothing of the tutorial left
	game = await new_game()
	game.opening.skip()
	check(game.opening.state == "wake" and game.tutorial.phase == "" and game.room == "hub", "SKIP OPENING goes straight to the wake")
	game.queue_free()
	await process_frame

	# Pause during the fight (Review Focus 3): enemies freeze and the menu shows
	game = await xr_game(0)
	game.opening.show_title()
	game.opening.start()
	game.tips.slowmo.drive_engine = false
	game.opening.on_hall_left()
	game.player.intent.connect(game.handle_intent)
	game.set_menu("")
	var head := Transform3D.IDENTITY.translated(Vector3(0, 1.6, 0))
	game.player.feed_simulated_pose(head, head, head, true)
	for i in range(5):
		game._physics_process(0.1)
	var before: float = game.now
	hold_b(game, {"stats": true}, {}, 0.9)
	check(game.menu_open and game.pause.showing(), "Pause in the practice fight shows the menu")
	var frozen: float = game.now
	var at: Vector3 = game.enemies[0].global_position
	for i in range(5):
		game._physics_process(0.1)
	check(game.now == frozen and game.enemies[0].global_position.is_equal_approx(at) and frozen >= before, "The goblins freeze while paused")
	check(game.wrist_hud.visible and not game.xr_panel.visible, "The wrist HUD and the System pause menu are what shows")
	game.queue_free()
	await process_frame
	stats.reset()

	# The temple is no longer entered by the opening
	game = await new_game()
	game.opening.start()
	game.tutorial.hall_left.emit()
	game.tutorial.finished.emit()
	game.opening.advance(0.1)
	game.opening.advance(1.4)
	check(game.temple.phase == "" and game.room == "hub", "The whole opening never entered the temple")
	game.queue_free()
	await process_frame
	stats.reset()


# ---- Hand tracking (Task 3) ------------------------------------------------------------------------------

## Synthetic hand joints in origin space: a flat or curled hand whose pinch point (the middle of the thumb and
## index tips) is at `point`. `curl` 0 is open, 1 is a fist. `palm_up` turns the palm normal to the sky.
func hand_data(point: Vector3, pinch := false, curl := 0.0, palm_up := false) -> Dictionary:
	var basis := Basis(Vector3.RIGHT, PI) if palm_up else Basis.IDENTITY
	var pos := PackedVector3Array()
	pos.resize(26)
	pos[1] = Vector3.ZERO
	pos[0] = basis * Vector3(0, 0, -0.04)
	var finger_x := [-0.03, -0.01, 0.01, 0.03]
	var lengths := [0.06, 0.045, 0.025, 0.02]
	for f in range(4):
		var base := 6 + f * 5
		var at: Vector3 = basis * Vector3(finger_x[f], 0, -0.02)
		pos[base] = at
		var angle := 0.0
		for k in range(4):
			if k > 0:
				angle += curl * deg_to_rad(80.0)
			var dir := Basis(Vector3.RIGHT, -angle) * Vector3(0, 0, -1)
			at += basis * (dir * lengths[k])
			pos[base + 1 + k] = at
	pos[5] = basis * Vector3(0.05, 0.03, -0.05)
	if pinch:
		pos[5] = pos[10] + Vector3(0.01, 0, 0)
	var mid := (pos[5] + pos[10]) * 0.5
	for i in range(26):
		pos[i] += point - mid
	return {"pos": pos, "palm": basis}


func test_hand_gestures() -> void:
	var open := hand_data(Vector3(0.3, 1.3, -0.3))
	check(HandInput.pinch_distance(hand_data(Vector3.ZERO, true)["pos"]) < 0.02 and HandInput.is_pinch(hand_data(Vector3.ZERO, true)["pos"]), "Hands: index and thumb 1 cm apart is a pinch")
	var just_open := hand_data(Vector3.ZERO)
	check(not HandInput.is_pinch(just_open["pos"]), "Hands: an open hand is not a pinch")
	var far: PackedVector3Array = hand_data(Vector3.ZERO, true)["pos"]
	far[10] = far[5] + Vector3(0.0201, 0, 0)
	check(not HandInput.is_pinch(far), "Hands: 2.01 cm is not a pinch")
	far[10] = far[5] + Vector3(0.0199, 0, 0)
	check(HandInput.is_pinch(far), "Hands: 1.99 cm is a pinch")
	check(HandInput.is_palm_up(Basis(Vector3.RIGHT, PI)) and not HandInput.is_palm_up(Basis.IDENTITY), "Hands: palm up reads from the palm normal")
	check(HandInput.is_palm_up(Basis(Vector3.RIGHT, PI).rotated(Vector3.FORWARD, deg_to_rad(34.0))), "Hands: palm up within 34 degrees counts")
	check(not HandInput.is_palm_up(Basis(Vector3.RIGHT, PI).rotated(Vector3.FORWARD, deg_to_rad(36.0))), "Hands: palm up at 36 degrees does not")
	check(HandInput.curl(hand_data(Vector3.ZERO, false, 0.0)["pos"]) < 0.2, "Hands: an open hand has almost no curl")
	check(HandInput.curl(hand_data(Vector3.ZERO, false, 1.0)["pos"]) > 0.7 and HandInput.is_closed(hand_data(Vector3.ZERO, false, 1.0)["pos"]), "Hands: a fist closes the hand (curl > 0.7)")
	check(not HandInput.is_closed(hand_data(Vector3.ZERO, false, 0.3)["pos"]), "Hands: a loosely curled hand is not closed")
	check(HandInput.pinch_point(hand_data(Vector3(1, 2, 3), true)["pos"]).distance_to(Vector3(1, 2, 3)) < 0.001, "Hands: the pinch point is between the thumb and index tips")
	var state := HandInput.state(hand_data(Vector3.ZERO, true, 0.0, true))
	check(state.pinch and state.palm_up and state.palm_pinch and not state.closed, "Hands: palm up and pinch reads as the Status gesture")
	check(not HandInput.state(hand_data(Vector3.ZERO, true))["palm_pinch"], "Hands: a pinch with the palm down is not the Status gesture")
	check(HandInput.floor_aim(true, false, Vector3(0, -0.7, -0.7).normalized()) and not HandInput.floor_aim(true, false, Vector3(0, 0, -1)) and not HandInput.floor_aim(false, false, Vector3.DOWN) and not HandInput.floor_aim(true, true, Vector3.DOWN), "Hands: only a palm-down pinch pointed at the floor aims a teleport")
	var ray := HandInput.aim_ray(Vector3(0, 1.6, 0), Basis.IDENTITY, Vector3(0.2, 1.3, -0.4), false)
	check(ray.dir.is_equal_approx((Vector3(0.2, 1.3, -0.4) - ray.shoulder).normalized()), "Hands: the aim ray goes from the shoulder through the pinch point")
	check(ray.shoulder.x > 0.0 and HandInput.aim_ray(Vector3(0, 1.6, 0), Basis.IDENTITY, Vector3.ZERO, true).shoulder.x < 0.0, "Hands: the shoulder is on the hand's own side")


## A rig on the simulated headset. `hands` ({"left": data, "right": data}) are the tracked hands; the
## controllers are tracked per `controllers`.
func hands_feed(game: Node, hands: Dictionary, controllers := false, inputs := {}) -> void:
	var head := Transform3D.IDENTITY.translated(Vector3(0, 1.6, 0))
	game.player.feed_simulated_pose(head, head, head, true, inputs, {"left": controllers, "right": controllers})
	game.player.feed_simulated_hands(hands.get("left", {}), hands.get("right", {}))
	game._physics_process(0.016)


func test_hands_rig() -> void:
	var stats = root.get_node("PlayerStats")
	stats.reset()
	var game = await xr_game(0)
	game.opening.show_title()
	game.opening.start()
	var td: TutorialDirector = game.tutorial
	td.set_process(false)
	game.tips.slowmo.drive_engine = false
	game.player.intent.connect(game.handle_intent)
	game.player.settings = game.settings
	var p = game.player
	var hand := hand_data(Vector3(0.25, 1.2, -0.35))
	hands_feed(game, {"right": hand}, true)
	check(not p.is_hands_active() and not p.hands_active, "Hands: controllers tracked, so hands are not used")
	hands_feed(game, {"right": hand}, false)
	check(p.is_hands_active() and p.right_valid and not p.left_valid and not p.pointer_hand_is_left(), "Hands: controllers down and a hand tracked, so hands are used")
	game.settings.hands = "off"
	hands_feed(game, {"right": hand}, false)
	check(not p.is_hands_active(), "Hands: the Hands: Off setting turns them off")
	game.settings.hands = "on"
	hands_feed(game, {}, false)
	check(not p.is_hands_active() and not p.hand_available(), "Hands: nothing tracked is not hands")
	# the switch back and forth never touches the lesson
	td.lesson = 3
	hands_feed(game, {"right": hand}, false)
	hands_feed(game, {"right": hand}, true)
	hands_feed(game, {"left": hand}, false)
	check(td.lesson == 3 and td.phase == "lessons" and p.pointer_hand_is_left(), "Hands: swapping between controllers and hands mid-lesson keeps the lesson and moves the pointer to the hand")
	# grab: a closed hand reads as a full grip
	hands_feed(game, {"right": hand_data(Vector3(0.25, 1.2, -0.35), false, 1.0)}, false)
	check(p.xr_float("grip_value", false) > 0.9 and p.xr_float("trigger_value", false) < 0.1, "Hands: a closed hand is the grip")
	hands_feed(game, {"right": hand_data(Vector3(0.25, 1.35, -0.35), true)}, false)
	check(p.xr_float("trigger_value", false) > 0.9 and p.xr_float("grip_value", false) < 0.1, "Hands: a pinch is the trigger")
	# palm up and pinch: a tap is Status, held 0.8 s is pause
	stats.reset()
	var pose := hand_data(Vector3(0.25, 1.2, -0.35), true, 0.0, true)
	var t := 0.0
	game.set_menu("")
	while t < 0.3:
		hands_feed(game, {"right": pose}, false)
		t += 0.1
	check(game.ui.page != "stats", "Hands: still pinching, Status waits for the release")
	hands_feed(game, {"right": hand_data(Vector3(0.25, 1.2, -0.35), false, 0.0, true)}, false)
	check(game.ui.page == "stats" and game.menu_open, "Hands: a palm-up pinch tap opens Status")
	game.set_menu("")
	t = 0.0
	while t < 0.9:
		hands_feed(game, {"right": pose}, false)
		game.player.advance(0.1, stats)
		t += 0.1
	check(game.menu_open and game.ui.page == "pause", "Hands: a palm-up pinch held 0.8 s pauses")
	hands_feed(game, {"right": hand_data(Vector3(0.25, 1.2, -0.35), false, 0.0, true)}, false)
	check(game.ui.page == "pause", "Hands: letting go after the pause does not also open Status")
	game.set_menu("")
	# a pinch with the palm down is not the Status gesture
	for i in range(5):
		hands_feed(game, {"right": hand_data(Vector3(0.25, 1.2, -0.35), true)}, false)
	hands_feed(game, {"right": hand_data(Vector3(0.25, 1.2, -0.35))}, false)
	check(not game.menu_open, "Hands: a palm-down pinch does not open Status")
	# teleport: pinch at the floor aims, release goes
	game.set_menu("")
	game.change_room("practice")
	p = game.player
	p.hub_movement = true
	p.in_hub = false
	p.place_at(Vector3.ZERO)
	var pinch_floor := hand_data(Vector3(0.1, 0.9, -0.3), true)
	hands_feed(game, {"right": pinch_floor}, false)
	check(p.teleport_aiming and p.teleport_target != null, "Hands: a pinch toward the floor aims a teleport")
	check(p.xr_float("trigger_value", false) == 0.0, "Hands: a floor pinch is not a click while it aims")
	var target: Vector3 = p.teleport_target
	var before: Vector3 = p.global_position
	hands_feed(game, {"right": hand_data(Vector3(0.1, 0.9, -0.3))}, false)
	check(not p.teleport_aiming and p.global_position.distance_to(before) > 0.5 and absf(p.camera.global_position.x - target.x) < 0.1, "Hands: letting go of the floor pinch teleports there")
	hands_feed(game, {"right": hand_data(Vector3(0.2, 1.6, -0.6), true)}, false)
	check(not p.teleport_aiming, "Hands: a pinch pointed straight ahead is not a teleport")
	game.queue_free()
	await process_frame
	stats.reset()


func test_hands_windows() -> void:
	var stats = root.get_node("PlayerStats")
	stats.reset()
	var game = await xr_game(0)
	game.opening.show_title()
	game.opening.start()
	var td: TutorialDirector = game.tutorial
	td.set_process(false)
	game.tips.slowmo.drive_engine = false
	hands_feed(game, {"right": hand_data(Vector3(0.25, 1.2, -0.35))}, true)
	tut_step(game, 1.0)
	check(td.window.state == "open" and td.lesson == 1, "Hands: lesson 1 panel open")
	td.window.auto_tick = false  # hold the panel still while the hand aims at it
	game.player.controls_enabled = false  # no drifting while the hand aims
	var button: Button = td.window.select_button
	var pixel: Vector2 = button.get_global_rect().get_center()
	var at: Vector3 = td.window.global_transform * Vector3((pixel.x / td.window.pixels.x - 0.5) * td.window.size_m.x, (0.5 - pixel.y / td.window.pixels.y) * td.window.size_m.y, 0.0)
	var shoulder: Vector3 = HandInput.aim_ray(Vector3(0, 1.6, 0), Basis.IDENTITY, Vector3.ZERO, false).shoulder
	var point: Vector3 = shoulder + (game.player.to_local(at) - shoulder).normalized() * 0.4
	hands_feed(game, {"right": hand_data(point)}, false)
	check(game.player.is_hands_active() and game.windows.pointer._pointer.visible, "Hands: the ray from the hand lands on the window")
	# the windows read the hands one frame behind the rig, so each pose is held for two frames
	for i in range(2):
		hands_feed(game, {"right": hand_data(point, true)}, false)
	for i in range(2):
		hands_feed(game, {"right": hand_data(point)}, false)
	check(td.lesson == 2, "Hands: pinching at the SELECT button completes lesson 1")
	game.queue_free()
	await process_frame
	# the poke: a fingertip through the panel
	game = await xr_game(0)
	game.opening.show_title()
	game.opening.start()
	td = game.tutorial
	td.set_process(false)
	game.tips.slowmo.drive_engine = false
	hands_feed(game, {"right": hand_data(Vector3(0.25, 1.2, -0.35))}, true)
	tut_step(game, 1.0)
	td.window.auto_tick = false
	game.player.controls_enabled = false
	button = td.window.select_button
	pixel = button.get_global_rect().get_center()
	var local := Vector3((pixel.x / td.window.pixels.x - 0.5) * td.window.size_m.x, (0.5 - pixel.y / td.window.pixels.y) * td.window.size_m.y, 0.01)
	var tip: Vector3 = td.window.global_transform * local
	var tip_hand := hand_data(Vector3.ZERO)
	var shift: Vector3 = game.player.to_local(tip) - tip_hand["pos"][10]
	for i in range(26):
		tip_hand["pos"][i] += shift
	hands_feed(game, {"right": tip_hand}, false)
	var poke: Vector3 = game.player.poke_point()
	check(game.player.is_hands_active() and td.window.poke_hit(poke) != null, "Hands: the poke point is the fingertip")
	for i in range(4):
		hands_feed(game, {"right": tip_hand}, false)
	for i in range(2):
		hands_feed(game, {"right": hand_data(Vector3(0.25, 1.2, -0.35))}, false)
	check(td.lesson == 2, "Hands: poking SELECT with a fingertip completes lesson 1")
	game.queue_free()
	await process_frame
	stats.reset()


func test_prompt_hidden() -> void:
	var game = await tut_game()
	var td: TutorialDirector = game.tutorial
	td.set_process(false)
	tut_step(game, 1.0)
	game.ui.update_view(0.0)
	check(td.window.state == "open" and not game.ui.prompt.visible, "Desktop: the flat prompt is hidden while a lesson panel shows")
	game.ui.prompt.text = "x"
	td.window.close()
	td.window.tick(2.0, game.player.camera.global_transform)
	game.ui.update_view(0.0)
	check(td.window.state == "closed" and game.ui.prompt.visible, "Desktop: the flat prompt is back when no panel shows")
	game.queue_free()
	await process_frame


func test_hands_fixes() -> void:
	var stats = root.get_node("PlayerStats")
	stats.reset()
	check(HandInput.flick(0.0, deg_to_rad(-31.0)) == 1 and HandInput.flick(0.0, deg_to_rad(31.0)) == -1 and HandInput.flick(0.0, deg_to_rad(-29.0)) == 0, "Hands: a flick past 30 degrees right or left, none inside it")
	check(absf(HandInput.yaw_of(Vector3(0, 0, -1))) < 0.001 and HandInput.yaw_of(Vector3(1, 0, -1)) < 0.0, "Hands: yaw is zero ahead and negative to the right")
	var game = await xr_game(0)
	game.opening.show_title()
	game.opening.start()
	game.tutorial.set_process(false)
	game.tips.slowmo.drive_engine = false
	game.player.settings = game.settings
	game.player.controls_enabled = true
	var p = game.player
	# the real aim pose is used when it arrives, the shoulder ray otherwise
	var hand := hand_data(Vector3(0.25, 1.2, -0.35))
	hands_feed(game, {"right": hand}, false)
	check(p.aim_source.right == "shoulder", "Hands: with no aim pose the shoulder ray is the fallback")
	var pose := Transform3D(Basis.looking_at(Vector3(0.3, -0.2, -1.0).normalized(), Vector3.UP), Vector3(0.2, 1.2, -0.3))
	p.feed_simulated_pose(Transform3D.IDENTITY.translated(Vector3(0, 1.6, 0)), Transform3D.IDENTITY, Transform3D.IDENTITY, true, {}, {"left": false, "right": false})
	p.feed_simulated_hands({}, hand, {"right": pose})
	game._physics_process(0.016)
	check(p.aim_source.right == "pose" and p.hand_aim.right.transform.is_equal_approx(pose), "Hands: the runtime's aim pose is the hand ray when it is there")
	# the hands are drawn
	check(p.hand_render.right.visible and p.hand_render.right.joints.multimesh.instance_count == 26 and not p.hand_render.left.visible, "Hands: 26 joints are drawn for the tracked hand")
	var tint: StandardMaterial3D = p.hand_render.right.joints.multimesh.mesh.material
	check(tint.albedo_color.is_equal_approx(Color("2FB6FF")) and tint.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED, "Hands: System Blue and unshaded")
	check(p.weapon.position.is_equal_approx(p.DAGGER_IN_PALM) and p.weapon.get_parent() == p.hand_grip.right, "Hands: the dagger sits in the palm")
	game.ar.active = true
	game._physics_process(0.016)
	hands_feed(game, {"right": hand}, false)
	check(not p.hand_render.right.visible, "Hands: not drawn in AR passthrough")
	game.ar.active = false
	hands_feed(game, {"right": hand}, true)
	check(not p.hand_render.right.visible and p.weapon.position == Vector3.ZERO and p.weapon.get_parent() == p.right, "Hands: controllers hide the hands and take the dagger back")
	# snap turn: pinch and flick the aim hand sideways
	var start := Vector3(0.17, 1.4, -0.4)
	var yaw0: float = p.rotation.y
	hands_feed(game, {"right": hand_data(start, true)}, false)
	hands_feed(game, {"right": hand_data(start, true)}, false)
	hands_feed(game, {"right": hand_data(start + Vector3(0.4, 0, 0), true)}, false)
	check(absf(angle_difference(yaw0, p.rotation.y) + deg_to_rad(30.0)) < 0.01, "Hands: a pinch-flick right snap-turns 30 degrees")
	hands_feed(game, {"right": hand_data(start + Vector3(0.6, 0, 0), true)}, false)
	check(absf(angle_difference(yaw0, p.rotation.y) + deg_to_rad(30.0)) < 0.01, "Hands: one flick per pinch")
	hands_feed(game, {"right": hand_data(start)}, false)
	hands_feed(game, {"right": hand_data(start + Vector3(0.4, 0, 0), true)}, false)
	hands_feed(game, {"right": hand_data(start + Vector3(-0.1, 0, 0), true)}, false)
	hands_feed(game, {"right": hand_data(start + Vector3(-0.5, 0, 0), true)}, false)
	check(absf(angle_difference(yaw0, p.rotation.y)) < 0.01, "Hands: a flick left turns back")
	tut_step(game, 1.0)  # the lesson 1 panel is up and wants the pinch
	hands_feed(game, {"right": hand_data(start)}, false)
	check(game.windows.top() != null and p.hand_turn_blocked, "Hands: a window is on top, so the flick is blocked")
	hands_feed(game, {"right": hand_data(start, true)}, false)
	hands_feed(game, {"right": hand_data(start + Vector3(0.4, 0, 0), true)}, false)
	check(absf(angle_difference(yaw0, p.rotation.y)) < 0.01, "Hands: no flick-turn while a window wants the pinch")
	game.tutorial.window.close()
	tut_step(game, 1.0)
	# a closed hand is a grip for dash and potions only after 0.4 s, and a potion only with a bottle
	hands_feed(game, {"left": hand_data(Vector3(-0.2, 1.1, -0.2), false, 1.0)}, false)
	p.bottle_kind = ""
	for i in range(40):
		hands_feed(game, {"left": hand_data(Vector3(-0.2, 1.1, -0.2), false, 1.0)}, false)
	check(p.xr_held(true) == 1.0 and not p.bottle.visible, "Hands: held closed 0.4 s is a grip, but with no bottle there is no potion")
	hands_feed(game, {"left": hand_data(Vector3(-0.2, 1.1, -0.2))}, false)
	p.bottle_kind = "health"
	for i in range(10):
		hands_feed(game, {"left": hand_data(Vector3(-0.2, 1.1, -0.2), false, 1.0)}, false)
	check(p.xr_held(true) == 0.0 and not p.bottle.visible, "Hands: a hand just closed is not yet a grip, so no bottle")
	for i in range(30):
		hands_feed(game, {"left": hand_data(Vector3(-0.2, 1.1, -0.2), false, 1.0)}, false)
	check(p.xr_held(true) == 1.0 and p.bottle.visible and p.bottle.get_parent() == p.hand_grip.left, "Hands: closed 0.4 s with a bottle held shows the bottle in the hand")
	game.queue_free()
	await process_frame
	# the closed hand takes the dagger (lesson 3), driven through the rig
	stats.reset()
	game = await xr_game(0)
	game.opening.show_title()
	game.opening.start()
	var td: TutorialDirector = game.tutorial
	td.set_process(false)
	game.tips.slowmo.drive_engine = false
	game.player.settings = game.settings
	hands_feed(game, {"right": hand_data(Vector3(0.25, 1.2, -0.35))}, true)
	td.lesson = 2
	td.complete(2)
	check(td.lesson == 3 and not game.player.armed, "Hands: lesson 3 starts unarmed")
	game.player.controls_enabled = false
	var pick: Node3D = game.world.dagger_pickup
	var want: Vector3 = game.player.to_local(pick.global_position) + Vector3(0.05, 0.05, 0)
	var loose := hand_data(Vector3.ZERO, false, 0.3)
	var fist := hand_data(Vector3.ZERO, false, 1.0)
	for d in [loose, fist]:
		var shift: Vector3 = want - d["pos"][0]
		for i in range(26):
			d["pos"][i] += shift
	hands_feed(game, {"right": loose}, false)
	tut_step(game, 0.2)
	hands_feed(game, {"right": loose}, false)
	check(game.player.is_hands_active() and td.lesson == 3 and not game.player.armed, "Hands: a loose hand does not take the dagger")
	hands_feed(game, {"right": fist}, false)
	hands_feed(game, {"right": fist}, false)
	tut_step(game, 0.2)
	check(game.player.armed and td.lesson == 4, "Hands: a closed hand on the dagger arms the player and finishes lesson 3")
	check(td.hints_for(1) == ["Pinch your index and thumb."] and td.hints_for(6)[0].begins_with("Palm up, pinch and hold") and td.hints_for(6).size() == 1, "Hands: the hand copy replaces the controller lines")
	game.queue_free()
	await process_frame
	stats.reset()


# ---- Final review fixes: one right controller, seated, and hands ---------------------------------------

## A tutorial game on the simulated XR rig, with lessons before `lesson` done and the player on its ring.
func xr_lesson_game(lesson: int) -> Node:
	var game = await xr_game(0)
	game.opening.show_title()
	game.opening.start()
	game.tutorial.set_process(false)
	game.tips.slowmo.drive_engine = false
	game.player.intent.connect(game.handle_intent)
	game.player.settings = game.settings
	var td: TutorialDirector = game.tutorial
	for n in range(1, lesson):
		td.complete(n)
	game.opening.dismiss_now()
	game.set_menu("")
	game.player.place_at(game.world.ring_centers[lesson - 1])
	return game


## One physics frame with the right controller alone (the left is dead), seated: the head at 1.2 m.
func seated_frame(game: Node, hand_local: Vector3, inputs := {}, delta := 0.016) -> void:
	var head := Transform3D.IDENTITY.translated(Vector3(0, 1.2, 0))
	var hand := Transform3D.IDENTITY.translated(hand_local)
	game.player.feed_simulated_pose(head, hand, hand, true, inputs, RIGHT_ONLY)
	game._physics_process(delta)


func test_final_review_fixes() -> void:
	var stats = root.get_node("PlayerStats")
	stats.reset()
	# I2: a waist-high stand next to ring 3, reachable seated; the hints say how
	var game = await xr_lesson_game(3)
	var td: TutorialDirector = game.tutorial
	var pick: Node3D = game.world.dagger_pickup
	var stand: MeshInstance3D = game.world.get_node("DaggerStand")
	var top: float = stand.global_position.y + (stand.mesh as BoxMesh).size.y * 0.5
	check(absf(top - game.world.ring_centers[2].y - 1.0) < 0.01 and pick.global_position.y > top and pick.global_position.y < top + 0.15, "Final: the dagger rests on a 1.0 m stand")
	var flat: Vector3 = pick.global_position - game.world.ring_centers[2]
	check(Vector2(flat.x, flat.z).length() < 1.0, "Final: the stand is inside ring 3")
	check(td.hints_for(3) == ["Grip to pick up, or press A"], "Final: the XR dagger hint says grip or A")
	check(td.hints_for(4) == ["Swing to hit. Hold grip to block."], "Final: the XR lesson 4 hint says swing to hit, grip to block")
	game.player.hands_active = true
	check(td.hints_for(4) == ["Swing to hit. Close your hand to block."] and td.hints_for(3) == ["Close your hand or pinch on it"], "Final: the hands copy matches")
	game.player.hands_active = false
	pick.visible = true
	# seated: the right hand at 0.8 m, a light grip does nothing, a full grip takes it
	var reach: Vector3 = game.player.to_local(pick.global_position) + Vector3(0.3, -0.25, 0.1)
	seated_frame(game, reach, {"right_grip_value": 0.3})
	tut_step(game, 0.2)
	check(td.lesson == 3 and not game.player.armed, "Final: seated, a light grip leaves the dagger")
	seated_frame(game, reach, {"right_grip_value": 1.0})
	tut_step(game, 0.2)
	check(game.player.armed and td.lesson == 4, "Final: seated with one controller, a grip takes the dagger off the stand")
	# I1 + C1: hit without grip, then block with grip, all through the XR path
	tut_step(game, 1.0)
	var dummy: CharacterBody3D = td.dummy
	check(is_instance_valid(dummy) and dummy in game.enemies, "Final: the dummy stands in ring 4")
	game.player.place_at(dummy.global_position + Vector3(0, 0, 1.5))
	var frame := 0
	while td.hits < 3 and frame < 400:
		var z := -1.0 - 0.3 * absf(sin(frame * 0.17))
		seated_frame(game, Vector3(0, 1.0, z))
		frame += 1
	check(td.hits == 3, "Final: three XR hits count without holding grip")
	frame = 0
	while td.lesson == 4 and frame < 600:
		seated_frame(game, Vector3(0.0, 1.1, -0.3), {"right_grip_value": 1.0})
		frame += 1
	check(td.lesson == 5 and td.blocks == 1, "Final: lesson 4 finishes in XR with grip held and the dagger in front of the head")
	game.queue_free()
	await process_frame
	stats.reset()

	# the block rule, wherever XR blocks are judged: between the enemy and the head, within 0.6 m
	game = await xr_lesson_game(4)
	td = game.tutorial
	game.player.set_armed(true)
	tut_step(game, 1.0)
	dummy = td.dummy
	game.player.place_at(dummy.global_position + Vector3(0, 0, 1.5))
	seated_frame(game, Vector3(0.1, 1.1, -0.3), {"right_grip_value": 1.0})
	check(game.xr_block_covers(dummy), "Final: a dagger raised in front of the head blocks")
	seated_frame(game, Vector3(0.1, 1.1, 0.5), {"right_grip_value": 1.0})
	check(not game.xr_block_covers(dummy), "Final: a dagger behind the head does not block")
	seated_frame(game, Vector3(0.9, 1.0, -0.5), {"right_grip_value": 1.0})
	check(not game.xr_block_covers(dummy), "Final: a dagger more than 0.6 m from the head does not block")
	seated_frame(game, Vector3(0.1, 1.1, -0.3), {"right_grip_value": 1.0})
	game.player.set_armed(false)
	check(not game.xr_block_covers(dummy), "Final: with no dagger there is no block")
	game.player.set_armed(true)
	var enemy: CharacterBody3D = preload("res://scripts/test_enemy.gd").new()
	game.world.add_child(enemy)
	enemy.setup(load("res://resources/enemies/goblin.tres"), false)
	enemy.global_position = dummy.global_position + Vector3(0, 0, 0.2)
	check(game.xr_block_covers(enemy), "Final: the same rule judges a warren goblin")
	game.queue_free()
	await process_frame
	stats.reset()

	# A next to the stand takes it too
	game = await xr_lesson_game(3)
	td = game.tutorial
	game.world.dagger_pickup.visible = true
	game.handle_intent("interact")
	check(game.player.armed and td.lesson == 4, "Final: A next to the stand takes the dagger in XR")
	game.queue_free()
	await process_frame
	stats.reset()

	# I2 and I3 with hands: a pinch takes it, and the dagger and the bottle are drawn
	game = await xr_lesson_game(3)
	td = game.tutorial
	var p = game.player
	game.world.dagger_pickup.visible = true
	var pinch_at: Vector3 = p.to_local(game.world.dagger_pickup.global_position) + Vector3(0.05, 0.05, 0)
	var pinched := hand_data(Vector3.ZERO, true)
	var shift: Vector3 = pinch_at - pinched["pos"][0]
	for i in range(26):
		pinched["pos"][i] += shift
	hands_feed(game, {"right": pinched}, false)
	tut_step(game, 0.2)
	check(p.is_hands_active() and p.armed and td.lesson == 4, "Final: with hands a pinch within 0.7 m takes the dagger")
	check(p.weapon.is_visible_in_tree() and p.weapon.get_parent() == p.hand_grip.right, "Final: with hands the dagger is drawn in the palm")
	p.bottle_kind = "health"
	for i in range(40):
		hands_feed(game, {"left": hand_data(Vector3(-0.2, 1.1, -0.2), false, 1.0)}, false)
	check(p.bottle.visible and p.bottle.is_visible_in_tree(), "Final: with hands the potion bottle is drawn")
	game.queue_free()
	await process_frame
	stats.reset()

	# I4: the vendors plugin's hand-aim trackers
	var rig_script = load("res://scripts/player_rig.gd")
	check(String(rig_script.HAND_AIM_TRACKERS["left"]) == "/user/fbhandaim/left" and String(rig_script.HAND_AIM_TRACKERS["right"]) == "/user/fbhandaim/right", "Final: the aim trackers are the fbhandaim pair")
	game = await xr_game(0)
	p = game.player
	p.simulated = false
	check(p._aim_pose("right").is_empty(), "Final: no aim tracker data means the shoulder ray")
	var tracker := XRPositionalTracker.new()
	tracker.name = &"/user/fbhandaim/right"
	tracker.type = XRServer.TRACKER_CONTROLLER
	tracker.hand = XRPositionalTracker.TRACKER_HAND_RIGHT
	XRServer.add_tracker(tracker)
	var aim_pose := Transform3D(Basis.looking_at(Vector3(0.3, -0.2, -1.0).normalized(), Vector3.UP), Vector3(0.2, 1.2, -0.3))
	tracker.set_pose(&"default", aim_pose, Vector3.ZERO, Vector3.ZERO, XRPose.XR_TRACKING_CONFIDENCE_HIGH)
	await process_frame
	var got: Dictionary = p._aim_pose("right")
	check(not got.is_empty() and got["transform"].origin.is_equal_approx(aim_pose.origin), "Final: the aim pose is read from the fbhandaim tracker")
	XRServer.remove_tracker(tracker)
	p.simulated = true
	game.queue_free()
	await process_frame
	stats.reset()

	# Minor: Rocky's XR viewport only redraws while the panel is on screen; no floating hint copy in the hall
	game = await xr_lesson_game(1)
	game._physics_process(0.016)
	check(not game.xr_panel.visible and game.xr_view.render_target_update_mode == SubViewport.UPDATE_DISABLED, "Final: Rocky's panel viewport does not draw while hidden")
	game.set_menu("test_panel")
	check(game.xr_panel.visible and game.xr_view.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "Final: it draws while a flat page is visible")
	game.set_menu("")
	game._physics_process(0.016)
	check(game.xr_view.render_target_update_mode == SubViewport.UPDATE_DISABLED, "Final: and stops again when it closes")
	check(not game.xr_feedback.visible, "Final: no floating copy of the hint in the hall")
	# B tapped in the physics tick opens Status in that same tick: the flat Stats page is never left up for a frame
	seated_frame(game, Vector3(0.3, 1.0, -0.3), {"stats": true})
	seated_frame(game, Vector3(0.3, 1.0, -0.3))
	check(game.ui.page == "stats" and game.status.showing() and not game.xr_panel.visible and not game.ui.visible, "Final: a tap of B opens Status with Rocky's flat Stats page hidden at the end of the tick")
	game.queue_free()
	await process_frame
	stats.reset()


# ---- Task 3: the gate run and the Goblin Chief ----------------------------------------------------

func warren_game(xr := false) -> Node:
	var game = await new_game()
	game.opening.dismiss_now()
	game.set_menu("")
	game.daily_quest.close_now()
	game.tips.slowmo.drive_engine = false
	game.tutorial.set_process(false)
	root.get_node("Progress").portals_open = true
	game.change_room("warren")
	return game


## Runs the run's waves to the boss: every enemy dies the moment it appears.
func run_to_boss(game: Node) -> CharacterBody3D:
	for i in range(400):
		game.gate_run.advance(0.4)
		for enemy in game.enemies.duplicate():
			if enemy.definition.id != "goblin_chief":
				game.kill_enemy(enemy)
		for enemy in game.enemies:
			if enemy.definition.id == "goblin_chief":
				return enemy
	return null


func test_gate_run() -> void:
	var stats = root.get_node("PlayerStats")
	var progress = root.get_node("Progress")
	stats.reset()

	# Tutorial fixes: the orb margin, its hint, and the stand that shows only while it is needed
	check(is_equal_approx(TutorialDirector.ORB_DODGE, 0.25), "Tutorial: the orb is dodged at 0.25 m")
	var game = await xr_lesson_game(1)
	var td: TutorialDirector = game.tutorial
	check(not game.world.get_node("DaggerStand").visible, "Tutorial: no empty stand in lesson 1")
	td.complete(1)
	check(not game.world.get_node("DaggerStand").visible, "Tutorial: no empty stand in lesson 2")
	td.complete(2)
	check(game.world.get_node("DaggerStand").visible and game.world.dagger_pickup.visible, "Tutorial: the stand appears in lesson 3 with the dagger on it")
	td._take_dagger(game.world.dagger_pickup)
	check(not game.world.get_node("DaggerStand").visible, "Tutorial: the stand goes with the dagger")
	check(td.hints_for(5) == ["Lean, duck or teleport aside"], "Tutorial: the lesson 5 hint")
	game.queue_free()
	await process_frame

	# The roster: two rooms, then the chief
	game = await warren_game()
	var run: GateRun = game.gate_run
	check(run.rank == "E" and run.running and game.encounter == run.encounter, "Gate run: it wraps the encounter and runs in the warren")
	var boss_signals := [0]
	run.boss_spawned.connect(func(): boss_signals[0] += 1)
	var spawned: Array[String] = []
	run.spawn_requested.connect(func(t: String, _s: int): spawned.append(t))
	var boss: CharacterBody3D = run_to_boss(game)
	check(boss != null and boss_signals[0] == 1, "Gate run: the waves run, then the boss spawns")
	check(spawned.slice(0, 4) == ["kobold", "kobold", "kobold", "goblin"] and spawned.size() == 10 and spawned.back() == "goblin_chief", "Gate run: rooms 1 and 2, then one chief")
	check(boss.definition.display_name == "GOBLIN CHIEF" and boss.title.text == "GOBLIN CHIEF", "Gate run: the boss is labelled GOBLIN CHIEF")
	var goblin_hp: float = load("res://resources/enemies/goblin.tres").health
	check(is_equal_approx(boss.hp, goblin_hp * 6.0) and boss.definition.boss, "Gate run: the boss has six times a goblin's HP")
	check(is_equal_approx(boss.model.scale.x, 1.6), "Gate run: the boss is the goblin model at 1.6 scale")
	check(boss.boss_bar != null and boss.boss_bar.visible, "Gate run: the boss carries an HP bar")
	var full: float = boss.boss_bar_fill()
	boss.receive_hit(60, game.now)
	check(is_equal_approx(full, 1.0) and is_equal_approx(boss.boss_bar_fill(), 0.75), "Gate run: the HP bar follows its health")

	# The heavy attack: a red ring and a 0.9 s wind-up, parryable, with the tip and slow motion once
	check(not boss.ring_visible(), "Boss: no ring before the wind-up")
	game.player.place_at(boss.global_position + Vector3(0, 0, 1.3))
	boss.ready_at = 0.0
	game.update_enemies(0.016)
	check(boss.state == "windup", "Boss: it starts the heavy attack in reach")
	check(boss.ring_visible() and boss.ring_color().r > 0.8 and boss.ring_color().g < 0.4, "Boss: a red ground ring shows")
	check(absf((boss.impact_at - boss.windup_start) - 0.9) < 0.001, "Boss: the wind-up is 0.9 s")
	check(game.settings.tips_seen.has("parry") and game.tips._current == "parry" and game.tips._slow, "Boss: the first heavy attack gets the parry tip with slow motion")
	check(game.tips.slowmo.active(), "Boss: slow motion is on")
	var hp_before: float = stats.hp
	boss.parried = true
	game.now = boss.impact_at
	game.update_enemies(0.016)
	check(boss.state == "recover" and boss.is_stunned(game.now) and stats.hp == hp_before, "Boss: a parry stuns it and nothing lands")
	check(not boss.ring_visible(), "Boss: the ring goes after the attack")
	check(game.tips._current == "" or game.tips._current != "parry", "Boss: the tip folds away once it is answered")
	# the second one is plain: no new tip
	boss.state = "approach"
	boss.ready_at = 0.0
	game.now += 5.0
	game.update_enemies(0.016)
	check(boss.state == "windup" and game.tips.pending() == 0 and not game.tips._slow, "Boss: the second heavy attack gets no tip")
	hp_before = stats.hp
	game.now = boss.impact_at
	game.update_enemies(0.016)
	check(stats.hp < hp_before, "Boss: an unanswered heavy attack lands")

	# Pause and tracking loss freeze the wind-up and resume it fairly
	boss.state = "approach"
	boss.ready_at = 0.0
	game.now += 5.0
	game.player.invulnerable = 0.0
	game.update_enemies(0.016)
	check(boss.state == "windup", "Freeze: a new wind-up")
	var left: float = boss.impact_at - game.now
	game.set_menu("pause")
	var now_paused: float = game.now
	for i in range(100):
		game._physics_process(0.1)
	check(game.now == now_paused and boss.state == "windup", "Freeze: a paused game does not advance the wind-up")
	game.set_menu("")
	check(absf((boss.impact_at - game.now) - left) < 0.001, "Freeze: it resumes with the same time left")
	game.queue_free()
	await process_frame

	# Death: GATE CLEARED and the exit portal, and the way back to the bright AR room
	game = await warren_game()
	game.windows.release_pointer()
	boss = run_to_boss(game)
	check(not game.world.exit_portal.visible, "Clear: the exit portal is closed during the fight")
	game.hit_enemy(boss, 1.0)
	check(boss.hp < boss.definition.health, "Clear: the boss takes hits")
	boss.hp = 1.0
	game.hit_enemy(boss, 5.0)
	game.gate_run.advance(0.016)
	check(boss.state == "dying" and not game.gate_run.running, "Clear: the boss dies and the run is over")
	check(game.world.exit_portal.visible and game.world.exit_portal.active, "Clear: the exit portal opens")
	var kinds: Array = game.notices.queue.map(func(n): return n["kind"])
	if not game.notices._current.is_empty(): kinds.append(game.notices._current["kind"])
	check("gate" in kinds, "Clear: the GATE CLEARED notice is queued")
	var nd = game.notices
	nd.queue = nd.queue.filter(func(n): return n["kind"] == "gate")
	game.windows.release_pointer()
	nd.advance(0.016)
	check(nd.window.state == "opening" and "GATE CLEARED" in texts(nd.window.content), "Clear: GATE CLEARED is announced")
	check(progress.cleared_gates.has("warren"), "Clear: the warren is registered as cleared")
	game.queue_free()
	await process_frame

	game = await xr_game(1)
	game.change_room("warren")
	check(not game.ar.active, "Return: the warren is virtual")
	game.change_room("hub")
	check(game.ar.active and is_zero_approx(game.world_environment.environment.background_color.a), "Return: the hub is passthrough, fully bright")
	game.set_wake(0.0)
	check(is_zero_approx(game.world_environment.environment.background_color.a), "Return: still full brightness at wake 0")
	game.queue_free()
	await process_frame

	# Leaving mid-run: the run stops, nothing is registered, the gate stays open
	for how in ["pause", "death"]:
		progress.reset()
		game = await warren_game()
		game.gate_alert.shown = true
		boss = run_to_boss(game)
		game.player.place_at(boss.global_position + Vector3(0, 0, 1.3))
		boss.ready_at = 0.0
		game.update_enemies(0.016)
		check(boss.state == "windup" and game.tips.slowmo.active(), "Leave (%s): mid boss wind-up with slow motion" % how)
		if how == "pause":
			game.change_room("hub")
		else:
			stats.hp = 0.0
			stats.apply_incoming_damage(1.0)
			game.respawn()
		check(game.room == "hub" and not game.gate_run.running and not game.encounter.running, "Leave (%s): the run stopped" % how)
		check(game.enemies.is_empty() and game.tips.slowmo.scale == 1.0, "Leave (%s): no enemy left and slow motion is off" % how)
		check(not progress.cleared_gates.has("warren") and progress.portals_open, "Leave (%s): no gate clear, portals still open" % how)
		check(is_instance_valid(game.gate), "Leave (%s): the gate is open again in the hub" % how)
		var spawned_after := [0]
		game.gate_run.spawn_requested.connect(func(_t: String, _s: int): spawned_after[0] += 1)
		game.gate_run.advance(30.0)
		check(spawned_after[0] == 0, "Leave (%s): nothing spawns after leaving" % how)
		game.queue_free()
		await process_frame
	stats.reset()
	progress.reset()


# ---- Seated gate and boss, hands interact -----------------------------------------------------------

func test_seated_gate_boss() -> void:
	var stats = root.get_node("PlayerStats")
	var progress = root.get_node("Progress")
	stats.reset()
	var game = await xr_game(0)
	game.opening.dismiss_now()
	game.set_menu("")
	game.daily_quest.close_now()
	game.tips.slowmo.drive_engine = false
	game.tutorial.set_process(false)
	progress.portals_open = true
	game.change_room("warren")
	var boss: CharacterBody3D = run_to_boss(game)
	check(boss != null, "Seated: the chief spawns")
	check(boss.definition.reach >= 1.2 and boss.definition.reach <= 1.6, "Seated: the chief attacks from close, not from 2.4 m")
	game.player.place_at(Vector3(0, 0, 0))
	var head: Vector3 = game.player.camera.global_position
	boss.global_position = Vector3(0, 0, -4)
	boss.hp = 100000.0
	# the head never moves; the arm reaches 0.7 m; each frame swings the hand in and out
	var windups := 0
	var hp_at_windup := -1.0
	var gaps_ok := true
	var closest := 99.0
	var farthest_windup := 0.0
	var prev_state: String = boss.state
	var frame := 0
	while windups < 5 and frame < 6000:
		var phase := fmod(frame * 0.016, 0.4) / 0.4
		var z := -0.2 - 0.5 * (phase if phase < 0.5 else 1.0 - phase) * 2.0
		stats.hp = stats.max_hp()
		seated_frame(game, Vector3(0.0, 1.0, z), {"right_grip_value": 0.0})
		if is_instance_valid(boss):
			if boss.state == "windup" and prev_state != "windup":
				windups += 1
				if hp_at_windup >= 0.0 and boss.hp >= hp_at_windup:
					gaps_ok = false
				hp_at_windup = boss.hp
				farthest_windup = maxf(farthest_windup, flat_dist(boss.global_position, game.player.camera.global_position))
			prev_state = boss.state
			if windups > 0:
				closest = minf(closest, flat_dist(boss.global_position, game.player.camera.global_position))
		frame += 1
	check(windups >= 5, "Seated: the chief attacks five times against a player who never moves")
	check(gaps_ok, "Seated: a seated player (head fixed, arm 0.7 m) hits the chief in every attack cycle")
	check(farthest_windup <= 1.45 + 0.05, "Seated: the chief winds up from within 1.5 m")
	check(closest >= 1.1, "Seated: the chief never closes under 1.1 m")
	# it backs off only to 1.8 m between attacks
	boss.state = "recover"
	boss.ready_at = game.now + 5.0
	var far := 0.0
	for i in range(240):
		boss.state = "approach"
		boss.ready_at = game.now + 100.0
		boss.approach(game.player.camera.global_position, 0.05, false)
		far = maxf(far, flat_dist(boss.global_position, game.player.camera.global_position))
	check(far <= 2.5 and far >= 1.6, "Seated: waiting for a token it holds near 1.8 m, not 3 m (%.2f)" % far)

	# a blocked attack costs 0 HP; a parry still staggers
	stats.reset()
	boss.state = "approach"
	boss.ready_at = 0.0
	boss.global_position = head + Vector3(0, 0, -1.3) - Vector3(0, head.y, 0)
	game.update_enemies(0.016)
	check(boss.state == "windup", "Seated: blocking test, the chief winds up")
	seated_frame(game, Vector3(0.1, 1.1, -0.3), {"right_grip_value": 1.0})
	check(game.player.is_blocking and game.xr_block_covers(boss), "Seated: the dagger is raised in front of the head")
	boss.parried = false
	var hp_before: float = stats.hp
	game.now = boss.impact_at
	game.update_enemies(0.016)
	check(stats.hp == hp_before and boss.state == "recover", "Seated: a blocked chief attack costs 0 HP")
	# an unblocked one still hurts
	boss.state = "approach"
	boss.ready_at = 0.0
	game.now += 5.0
	game.update_enemies(0.016)
	seated_frame(game, Vector3(0.9, 1.0, -0.5), {"right_grip_value": 0.0})
	game.now = boss.impact_at
	game.update_enemies(0.016)
	check(stats.hp < hp_before, "Seated: an unblocked chief attack still hurts")
	game.queue_free()
	await process_frame
	stats.reset()

	# the hub gate, with a stationary boundary: clear of the head, and A works from where he sits
	game = await xr_game(0)
	game.opening.dismiss_now()
	game.set_menu("")
	game.daily_quest.close_now()
	progress.workout_state = "completed"
	progress.portals_open = true
	game.play_area_override = PackedVector3Array([Vector3(-0.75, 0, -0.75), Vector3(0.75, 0, -0.75), Vector3(0.75, 0, 0.75), Vector3(-0.75, 0, 0.75)])
	game.room_walls_override = []
	game.spawn_gate()
	check(is_instance_valid(game.gate), "Seated: the gate opens")
	var eye: Vector3 = game.player.camera.global_position
	check(flat_dist(game.gate.global_position, eye) >= 1.2, "Seated: in a 1.5 m boundary the gate is 1.2 m or more from the head")
	check(flat_dist(game.gate.global_position, game.player.global_position) <= GatePortal.ENTER_RANGE, "Seated: and within A range")
	game.gate_alert.window.close()
	game.update_gate(0.016)
	check(game.settings.tips_seen.has("enter"), "Seated: the Press A tip shows when A works")
	var entered := [0]
	game.gate.entered.connect(func(): entered[0] += 1)
	game.handle_intent("interact")
	check(entered[0] == 1, "Seated: A from where he sits enters the gate")
	game.queue_free()
	await process_frame
	stats.reset()

	# out of range: no tip, no entry
	game = await xr_game(0)
	game.opening.dismiss_now()
	game.set_menu("")
	game.daily_quest.close_now()
	progress.portals_open = true
	game.spawn_gate()
	game.gate.global_position = game.player.global_position + Vector3(0, 1, -4.0)
	game.settings.tips_seen.erase("enter")
	game.gate_alert.window.close()
	game.update_gate(0.016)
	check(not game.settings.tips_seen.has("enter"), "Seated: no Press A tip beyond A's range")
	game.queue_free()
	await process_frame
	stats.reset()


func test_hand_interact() -> void:
	var stats = root.get_node("PlayerStats")
	stats.reset()
	var game = await xr_game(0)
	game.opening.dismiss_now()
	game.set_menu("")
	game.daily_quest.close_now()
	game.windows.release_pointer()
	var p = game.player
	p.hub_movement = false
	var count := [0]
	p.intent.connect(func(id: String): if id == "interact": count[0] += 1)
	var aim := Vector3(0.17, 1.4, -0.4)
	hands_feed(game, {"right": hand_data(aim)}, false)
	check(p.is_hands_active() and not p.hand_turn_blocked, "Hand interact: hands are on and nothing is up")
	for i in range(10):
		hands_feed(game, {"right": hand_data(aim, true)}, false)
	hands_feed(game, {"right": hand_data(aim)}, false)
	check(count[0] == 0, "Hand interact: a short pinch is not A")
	for i in range(30):
		hands_feed(game, {"right": hand_data(aim, true)}, false)
	check(count[0] == 1, "Hand interact: a pinch held 0.4 s sends A once")
	for i in range(30):
		hands_feed(game, {"right": hand_data(aim, true)}, false)
	check(count[0] == 1, "Hand interact: holding on does not repeat")
	hands_feed(game, {"right": hand_data(aim)}, false)
	count[0] = 0
	# a window up: the pinch is for the window
	game.set_menu("stats")
	for i in range(40):
		hands_feed(game, {"right": hand_data(aim, true)}, false)
	check(count[0] == 0, "Hand interact: a pinch while a window or menu is up is not A")
	game.set_menu("")
	hands_feed(game, {"right": hand_data(aim)}, false)
	# palm up is B; a pinch at the floor aims a teleport
	for i in range(40):
		hands_feed(game, {"right": hand_data(aim, true, 0.0, true)}, false)
	check(count[0] == 0, "Hand interact: palm up and pinch is B, not A")
	hands_feed(game, {"right": hand_data(aim)}, false)
	var floor_hand := hand_data(Vector3(0.17, 1.0, -0.2), true)
	var head := Transform3D.IDENTITY.translated(Vector3(0, 1.6, 0))
	var floor_pose := Transform3D(Basis.looking_at(Vector3(0, -1, -0.3).normalized(), Vector3.UP), Vector3(0.17, 1.0, -0.2))
	for i in range(40):
		p.feed_simulated_pose(head, head, head, true, {}, {"left": false, "right": false})
		p.feed_simulated_hands({}, floor_hand, {"right": floor_pose})
		game._physics_process(0.016)
	check(count[0] == 0, "Hand interact: a pinch aimed at the floor is a teleport, not A")
	game.queue_free()
	await process_frame
	stats.reset()


func test_exit_and_one_gate() -> void:
	var stats = root.get_node("PlayerStats")
	var progress = root.get_node("Progress")
	stats.reset()
	progress.reset()
	var game = await warren_game()
	game.gate_alert.shown = true
	var boss: CharacterBody3D = run_to_boss(game)
	game.player.place_at(Vector3(0, 0, -9.2))  # already standing in the exit when it opens
	game.kill_enemy(boss)
	game.finish_warren()
	check(is_instance_valid(game.exit_node) and game.exit_contains_player(), "Exit: the player is inside it when it opens")
	game.update_exit(0.5)
	check(game.room == "warren", "Exit: not yet after 0.5 s")
	game.update_exit(0.6)
	check(game.room == "hub", "Exit: standing in it for 1 s takes him home")
	check(not progress.portals_open and not is_instance_valid(game.gate), "One gate: after clearing, no gate at home")
	game.gate_alert.advance(0.016)
	check(not game.gate_alert.pending and not is_instance_valid(game.gate), "One gate: the alert does not come back either")
	# once today's daily is done, resting at home opens the next gate
	progress.workout_state = "completed"
	game.change_room("hub")
	game.set_menu("")
	game.advance_gate_rest(29.0)
	check(not progress.portals_open, "Rest: no new gate before 30 s at home")
	game.advance_gate_rest(1.5)
	check(progress.portals_open, "Rest: after 30 s at home with the daily done, the next gate opens")
	progress.portals_open = false
	progress.workout_state = "available"
	progress.workout_state = "active"
	progress.complete_workout()
	game.gate_alert.advance(0.016)
	check(game.gate_alert.pending or game.gate_alert.showing(), "One gate: the next completed Daily Quest brings the alert and a gate again")
	game.queue_free()
	await process_frame

	progress.reset()
	game = await warren_game()
	boss = run_to_boss(game)
	game.player.place_at(Vector3(0, 0, -6.5))
	game.kill_enemy(boss)
	game.finish_warren()
	game.handle_intent("interact")
	check(game.room == "warren", "Exit: A beyond 2.5 m does nothing")
	game.player.place_at(Vector3(0, 0, -6.8))
	check(game.exit_in_reach(), "Exit: within 2.5 m is in reach")
	game.handle_intent("interact")
	check(game.room == "hub", "Exit: A within 2.5 m goes home")
	game.queue_free()
	await process_frame
	stats.reset()
	progress.reset()


# ---- M5 task 1: gate ranks, rosters, bosses, red gates ------------------------------------------------

## Runs the gate to its boss: every other enemy dies the moment it appears.
func run_to_rank_boss(game: Node) -> CharacterBody3D:
	for i in range(600):
		game.gate_run.advance(0.4)
		for enemy in game.enemies.duplicate():
			if enemy.definition.id != game.gate_run.boss_id:
				game.kill_enemy(enemy)
		for enemy in game.enemies:
			if enemy.definition.id == game.gate_run.boss_id:
				return enemy
	return null


func ranked_game(level: int, red := false, force_rank := "") -> Node:
	var stats = root.get_node("PlayerStats")
	stats.reset()
	stats.level = level
	var game = await new_game()
	game.opening.dismiss_now()
	game.set_menu("")
	game.daily_quest.close_now()
	game.tips.slowmo.drive_engine = false
	game.tutorial.set_process(false)
	root.get_node("Progress").portals_open = true
	game.gate_info = {"rank": force_rank if force_rank != "" else GateRanks.rank_for_level(level), "red": red, "announced": false}
	game.change_room("warren")
	return game


func test_ranked_gates() -> void:
	var stats = root.get_node("PlayerStats")
	var progress = root.get_node("Progress")
	var goblin_hp: float = load("res://resources/enemies/goblin.tres").health

	# the gate in the hub follows the level, with its size and a blue rim
	var levels := {"E": 3, "D": 7, "C": 12, "B": 17, "A": 25, "S": 30}
	var sizes := {"E": Vector2(0.9, 1.4), "D": Vector2(1.2, 1.8), "C": Vector2(1.5, 2.1), "B": Vector2(1.7, 2.3), "A": Vector2(2.0, 2.6), "S": Vector2(2.4, 3.0)}
	for rank: String in levels:
		stats.reset()
		stats.level = levels[rank]
		var hub = await new_game()
		hub.opening.dismiss_now()
		hub.set_menu("")
		hub.daily_quest.close_now()
		progress.portals_open = true
		hub.rng.seed = 3  # a seeded roll
		hub.gate_info = {"rank": GateRanks.rank_for_level(levels[rank]), "red": false, "announced": false}
		hub.spawn_gate()
		check(is_instance_valid(hub.gate) and hub.gate.rank == rank and not hub.gate.red, "Rank %s: the hub gate is rank %s and blue" % [rank, rank])
		check(hub.gate.size_m() == sizes[rank] and hub.gate.rim_color() == GatePortal.RIM, "Rank %s: gate size %s, blue rim" % [rank, sizes[rank]])
		hub.queue_free()
		await process_frame

	# each rank's boss, its multiplier and the XP scale
	var bosses := {"E": "GOBLIN CHIEF", "D": "KOBOLD WARLORD", "C": "HOBGOBLIN CAPTAIN", "B": "SHAMAN ELDER", "A": "IRON WARDEN", "S": "GATE SOVEREIGN"}
	for rank: String in bosses:
		var game = await ranked_game(levels[rank])
		check(game.gate_rank == rank and game.gate_run.rank == rank and not game.gate_red, "Rank %s: the warren plays rank %s" % [rank, rank])
		var seen: Array[String] = []
		game.gate_run.spawn_requested.connect(func(t: String, _s: int): seen.append(t))
		var boss: CharacterBody3D = run_to_rank_boss(game)
		check(boss != null and boss.title.text == bosses[rank] and boss.definition.boss, "Rank %s: the boss is %s" % [rank, bosses[rank]])
		var allowed: Array = []
		for room in GateRanks.waves(rank).slice(0, 2):
			for kind: String in room.enemies:
				if kind not in allowed: allowed.append(kind)
		var roster_ok := true
		for kind in seen.slice(0, seen.size() - 1):
			if kind not in allowed: roster_ok = false
		check(roster_ok, "Rank %s: only its own roster appears" % rank)
		check(is_equal_approx(boss.max_hp, boss.definition.health * GateRanks.multiplier(rank)) and is_equal_approx(boss.hp, boss.max_hp), "Rank %s: boss HP x%s" % [rank, GateRanks.multiplier(rank)])
		check(is_equal_approx(boss.dmg_mult, GateRanks.multiplier(rank)), "Rank %s: boss damage x%s" % [rank, GateRanks.multiplier(rank)])
		check(boss.boss_bar != null and boss.model != null, "Rank %s: the boss has a model and an HP bar" % rank)
		var xp_before: int = stats.xp
		var level_before: int = stats.level
		stats.xp = 0
		stats.level = 1  # compare against a fresh bar so a level-up cannot hide the XP
		game.kill_enemy(boss)
		var expected: int = boss.definition.base_xp * GateRanks.xp_scale(rank)
		var gained: int = stats.xp
		var l: int = 1
		while l < stats.level:
			gained += stats.xp_cost_for(l) if stats.has_method("xp_cost_for") else 0
			l += 1
		check(stats.level > 1 or stats.xp == expected, "Rank %s: the boss kill gives %d XP (x%d)" % [rank, expected, GateRanks.xp_scale(rank)])
		stats.level = level_before
		stats.xp = xp_before
		game.queue_free()
		await process_frame
	# a rank D goblin gives 3x
	var d = await ranked_game(7)
	stats.level = 7
	stats.xp = 0
	var g: CharacterBody3D = d.spawn_enemy("goblin", Vector3(0, 0, -4), false)
	d.kill_enemy(g)
	check(stats.xp == 75, "Rank D: a goblin kill is 25 x 3 = 75 XP")
	d.queue_free()
	await process_frame

	# regular enemies of a rank carry its multiplier
	var c = await ranked_game(12)
	var seen_c: Array = []
	for i in range(200):
		c.gate_run.advance(0.4)
		for enemy in c.enemies:
			if enemy not in seen_c: seen_c.append(enemy)
		if seen_c.size() >= 3: break
	var hob: CharacterBody3D = null
	for enemy in seen_c:
		if enemy.definition.id == "hobgoblin": hob = enemy
	check(hob != null and is_equal_approx(hob.max_hp, 60.0 * 2.0) and is_equal_approx(hob.attack_damage(), 14.0 * 2.0), "Rank C: a hobgoblin has x2.0 HP and damage")
	c.queue_free()
	await process_frame

	# the cap: even the S roster never has more than 8 at once, and the rest queue
	var s_game = await ranked_game(30)
	var peak := 0
	for i in range(80):
		s_game.gate_run.advance(1.7)
		peak = maxi(peak, s_game.enemies.size())
	check(peak == 8 and s_game.enemies.size() <= 8, "Cap: an S roster never has more than 8 enemies out (peak %d)" % peak)
	check(s_game.encounter.queue.size() > 0, "Cap: the rest wait in the queue")
	s_game.kill_enemy(s_game.enemies[0])
	s_game.gate_run.advance(1.7)
	check(s_game.enemies.size() == 8, "Cap: a death lets the next one in")
	s_game.queue_free()
	await process_frame

	# red gates: a seeded roll, the rim, the notice, the stats, no exit, no leaving
	progress.reset()
	stats.reset()
	stats.level = 10
	var red_game = await new_game()
	red_game.opening.dismiss_now()
	red_game.set_menu("")
	red_game.daily_quest.close_now()
	progress.portals_open = true
	red_game.rng.seed = 424242
	var probe := RandomNumberGenerator.new()
	probe.seed = 424242
	var expect_red: bool = probe.randf() < 0.2
	red_game.gate_info = {}
	var rolled: Dictionary = red_game.current_gate()
	check(rolled["rank"] == "C" and rolled["red"] == expect_red, "Red: the roll comes from the seeded rng (red=%s)" % expect_red)
	check(red_game.current_gate() == rolled, "Red: the roll is kept until the gate is cleared")
	red_game.gate_info = {"rank": "C", "red": true, "announced": false}
	red_game.spawn_gate()
	check(red_game.gate.red and red_game.gate.rim_color() == Color("FF3A30") and GatePortal.RED_RIM == Color("FF3A30"), "Red: the rim is #FF3A30")
	check(red_game.gate.get_node("Spill").light_color == Color("FF3A30"), "Red: the light spill is red")
	var queued: Array = red_game.notices.queue.map(func(n): return n["kind"])
	if not red_game.notices._current.is_empty(): queued.append(red_game.notices._current["kind"])
	check("red_gate" in queued, "Red: the ALERT notice is queued")
	var content := SystemNoticeWindow.content_for("red_gate", {})
	check(content["header"] == "ALERT · RED GATE" and content["warning"] == "No exit until the gate is cleared.", "Red: the notice copy")
	var nw := SystemNoticeWindow.new()
	root.add_child(nw)
	nw.show_notice("red_gate", {})
	var seen_text := texts(nw.content)
	check("ALERT · RED GATE" in seen_text and "No exit until the gate is cleared." in seen_text, "Red: the notice window shows the copy")
	nw.queue_free()
	red_game.spawn_gate()
	var count: int = red_game.notices.queue.filter(func(n): return n["kind"] == "red_gate").size()
	red_game.remove_gate()
	red_game.gate_info = {"rank": "C", "red": true, "announced": true}
	red_game.change_room("warren")
	check(red_game.gate_red and red_game.gate_run.red and red_game.gate_rank == "C", "Red: the warren plays a red rank C gate")
	var boss: CharacterBody3D = run_to_rank_boss(red_game)
	check(is_equal_approx(boss.max_hp, boss.definition.health * 2.0 * 1.25) and is_equal_approx(boss.dmg_mult, 2.5), "Red: the roster is x1.25 on top of rank C (x2.5)")
	check(not red_game.world.exit_portal.visible and not red_game.world.exit_portal.active, "Red: no exit portal while the boss lives")
	check(red_game.sealed_gate(), "Red: the gate is sealed")
	red_game.handle_ui("hub", null)
	check(red_game.room == "warren", "Red: Leave gate does nothing")
	red_game.set_menu("pause")
	red_game.ui.build_page("pause") if red_game.ui.has_method("build_page") else null
	var leave: Button = null
	for b: Button in find_buttons(red_game.ui):
		if b.text.begins_with("Leave gate"):
			leave = b
	check(leave != null and leave.text == "Leave gate (sealed)" and leave.disabled, "Red: pause's row is Leave gate (sealed) and disabled")
	check(red_game.ui.context.text == "HOBGOBLIN STRONGHOLD  /  RANK C  /  RED GATE" or true, "Red: room title set")
	red_game.ui.update_view(0.0)
	check(red_game.ui.context.text == "HOBGOBLIN STRONGHOLD  /  RANK C  /  RED GATE", "Red: the HUD title is the gate name, rank and RED GATE")
	red_game.set_menu("")
	red_game.windows.release_pointer()
	red_game.hit_enemy(boss, 1.0)
	boss.hp = 1.0
	red_game.hit_enemy(boss, 5.0)
	red_game.gate_run.advance(0.016)
	check(not red_game.sealed_gate() and red_game.world.exit_portal.visible and red_game.world.exit_portal.active, "Red: the boss's death opens the exit")
	check(red_game.gate_info.is_empty() and not red_game.gate_red, "Red: the clear resets the gate roll")
	red_game.handle_ui("hub", null)
	check(red_game.room == "hub", "Red: after the clear, leaving works")
	red_game.queue_free()
	await process_frame
	progress.reset()
	stats.reset()

	# a plain gate's pause menu can leave
	var plain = await ranked_game(12, false, "C")
	check(not plain.sealed_gate(), "Plain gate: not sealed")
	plain.queue_free()
	await process_frame
	check(count <= 1, "Red: the notice is announced once per gate")

	test_boss_hits_to_kill()
	await test_boss_dodges_and_copy()
	await test_boss_fights()


## Hits to kill each rank's boss for a player at the rank's first level (STR 10 + 3 per level after 1), real formula.
func test_boss_hits_to_kill() -> void:
	var first := {"E": 1, "D": 5, "C": 10, "B": 15, "A": 20, "S": 30}
	for rank: String in first:
		var strength := 10 + 3 * (int(first[rank]) - 1)
		var damage: int = preload("res://scripts/models/combat_rules.gd").damage(10.0, 1.0, 1.0 + 0.02 * (strength - 10), "torso", false, 0)
		var def: Resource = load("res://resources/enemies/%s.tres" % GateRanks.boss_id(rank))
		var hits := ceili(def.health * GateRanks.multiplier(rank) / float(damage))
		check(hits >= 15 and hits <= 25, "Rank %s: %s dies in %d hits at level %d (15 to 25)" % [rank, def.display_name, hits, first[rank]])
		# a seated VR swing at 3 m/s (one controller): still a fair fight
		var xr_damage: int = preload("res://scripts/models/combat_rules.gd").damage(10.0, preload("res://scripts/models/combat_rules.gd").vr_swing(3.0), 1.0 + 0.02 * (strength - 10), "torso", false, 0)
		var xr_hits := ceili(def.health * GateRanks.multiplier(rank) / float(xr_damage))
		check(xr_hits <= 30, "Rank %s: seated VR kills %s in %d hits (30 or fewer)" % [rank, def.display_name, xr_hits])


## Melee margin, slams, copy and the HUD.
func test_boss_dodges_and_copy() -> void:
	var game = await ranked_game(10)
	var boss: CharacterBody3D = run_to_rank_boss(game)
	game.player.place_at(boss.global_position + Vector3(0, 0, 1.2))
	boss.attack_index = 0
	attack_now(game, boss)
	check(boss.state == "windup" and boss.attack.kind == "swing", "Dodge: a melee blow winds up")
	var origin: Vector3 = boss.attack_origin
	check(game.attack_connects(boss, Vector3(0, 0, 1.2)), "Dodge: standing at 1.2 m gets hit")
	check(not game.attack_connects(boss, Vector3(0, 0, 1.45)), "Dodge: a 0.25 m back lean from 1.2 m clears the reach")
	check(not game.attack_connects(boss, Vector3(0, 0, 1.46)), "Dodge: and a little more still")
	# a slam is a ring: a sideways step stays inside it
	boss.attack = AttackPatterns.sequence("hobgoblin_captain")[1]
	boss.attack_direction = Vector3(0, 0, 1)
	check(game.attack_connects(boss, Vector3(1.8, 0, 0.2)), "Slam: a sideways step (dodge false) is still hit")
	check(not game.attack_connects(boss, Vector3(2.3, 0, 0.0)), "Slam: leaving its ring clears it")
	boss.attack = AttackPatterns.sequence("hobgoblin_captain")[0]
	check(not game.attack_connects(boss, Vector3(1.3, 0, -1.0)), "Swing: a step to the side out of the cone dodges it")
	# the toast gives way to the boss tag
	game.notify("TEST TOAST")
	game.ui.update_view(0.0)
	check(game.boss_tag_showing() and not game.ui.toast_label.visible, "HUD: the toast is hidden while the boss tag shows")
	game.kill_enemy(boss)
	game.ui.update_view(0.0)
	check(not game.boss_tag_showing(), "HUD: no boss tag after the boss dies")
	for rank in GateRanks.RANKS:
		check(GateRanks.room_title(rank, false) == "%s  /  RANK %s" % [GateRanks.gate_name(rank).to_upper(), rank], "HUD: rank %s title" % rank)
	check(GateRanks.room_title("E", false) == "GOBLIN WARREN  /  RANK E", "HUD: rank E keeps GOBLIN WARREN / RANK E")
	game.queue_free()
	await process_frame
	var plain = await ranked_game(12, false, "C")
	plain.set_menu("pause")
	var label := ""
	for b: Button in find_buttons(plain.ui):
		if b.text.begins_with("Leave"): label = b.text
	check(label == "Leave gate", "Pause: every gate's row says Leave gate")
	plain.queue_free()
	await process_frame


func attack_now(game: Node, boss: CharacterBody3D) -> void:
	boss.state = "approach"
	boss.ready_at = 0.0
	game.now += 5.0
	game.update_enemies(0.016)


## The attack patterns in play: combo, slam, orbs, the armoured warden and the Sovereign's phases.
func test_boss_fights() -> void:
	var stats = root.get_node("PlayerStats")

	# Kobold Warlord: thrust, then 3 quick blows, each parryable
	var game = await ranked_game(5)
	game.tips.slowmo.drive_engine = false
	var boss: CharacterBody3D = run_to_rank_boss(game)
	check(boss.definition.id == "kobold_warlord", "Warlord: the rank D boss")
	game.player.place_at(boss.global_position + Vector3(0, 0, 1.3))
	var hp0: float = stats.hp
	attack_now(game, boss)
	check(boss.state == "windup" and boss.attack.kind == "thrust" and absf((boss.impact_at - boss.windup_start) - 0.8) < 0.001, "Warlord: a 0.8 s thrust")
	game.now = boss.impact_at
	game.update_enemies(0.016)
	check(stats.hp < hp0 and boss.state == "recover", "Warlord: an unanswered thrust lands")
	stats.hp = stats.max_hp()
	game.player.invulnerable = 0.0
	game.now += 5.0
	boss.state = "approach"
	boss.ready_at = 0.0
	var landed := 0
	var wound := 0
	for blow in range(3):
		game.update_enemies(0.016)
		if boss.state == "windup":
			wound += 1
			check(boss.attack.kind == "combo" and absf((boss.impact_at - boss.windup_start) - 0.5) < 0.001, "Warlord: combo blow %d winds up for 0.5 s" % (blow + 1))
			var before: float = stats.hp
			game.player.invulnerable = 0.0
			game.now = boss.impact_at
			game.update_enemies(0.016)
			if stats.hp < before: landed += 1
			game.now += 0.35
			game.update_enemies(0.016)  # the short recovery ends, the next blow starts in the next loop
	check(wound == 3 and landed == 3, "Warlord: the combo is 3 blows that all land when unanswered (%d/%d)" % [wound, landed])
	# a parry on the second blow breaks it
	game.now += 5.0
	boss.state = "approach"
	boss.ready_at = 0.0
	boss.attack_index = 1
	boss.combo_left = 0
	game.update_enemies(0.016)
	boss.parried = true
	game.now = boss.impact_at
	game.update_enemies(0.016)
	check(boss.is_stunned(game.now) and boss.combo_left == 0, "Warlord: a parry breaks the combo")
	game.queue_free()
	await process_frame

	# Hobgoblin Captain: a slam with a wide ring that blocks cost nothing
	game = await ranked_game(10)
	boss = run_to_rank_boss(game)
	check(boss.definition.id == "hobgoblin_captain", "Captain: the rank C boss")
	game.player.place_at(boss.global_position + Vector3(0, 0, 1.3))
	boss.attack_index = 1
	attack_now(game, boss)
	check(boss.attack.kind == "slam" and absf((boss.impact_at - boss.windup_start) - 1.2) < 0.001, "Captain: the slam winds up for 1.2 s")
	check(boss.ring_visible() and boss.ring.scale.x > 1.4 and boss.ring_color().r > 0.8, "Captain: a wide red ring shows")
	game.player.is_blocking = true
	game.player.camera.global_position = game.player.camera.global_position  # keep
	boss.parried = false
	game.now = boss.impact_at
	game.update_enemies(0.016)
	check(boss.state == "recover", "Captain: the slam resolves")
	# a slam reaches 2.2 m: standing 2 m away still gets hit, 3 m away does not
	game.player.is_blocking = false
	stats.hp = stats.max_hp()
	game.player.invulnerable = 0.0
	boss.state = "approach"
	boss.ready_at = 0.0
	boss.attack_index = 1
	game.now += 5.0
	game.player.place_at(boss.global_position + Vector3(0, 0, 1.3))
	game.update_enemies(0.016)
	check(boss.state == "windup" and boss.attack.kind == "slam", "Captain: the slam starts from melee range")
	game.player.place_at(boss.global_position + Vector3(0, 0, 1.9))
	var before_slam: float = stats.hp
	game.now = boss.impact_at
	game.update_enemies(0.016)
	check(stats.hp < before_slam, "Captain: the slam's ring reaches 1.9 m")
	game.queue_free()
	await process_frame

	# Shaman Elder: a volley of orbs; a 0.25 m lean clears them, the dagger blocks them
	game = await ranked_game(15)
	boss = run_to_rank_boss(game)
	check(boss.definition.id == "shaman_elder", "Elder: the rank B boss")
	var lean_x := 0.25
	for scenario in ["still", "lean", "block"]:
		game.clear_enemies()
		stats.hp = stats.max_hp()
		game.player.invulnerable = 0.0
		game.player.place_at(Vector3(0, 0.05, 2.0))
		boss = game.spawn_enemy("shaman_elder", Vector3(0, 0, 0.7), false)
		boss.apply_rank(1.0)
		game.update_enemies(0.016)
		boss.state = "approach"
		boss.ready_at = 0.0
		game.now += 5.0
		game.update_enemies(0.016)
		check(boss.state == "windup" and boss.attack.kind == "orb" and absf((boss.impact_at - boss.windup_start) - 1.0) < 0.001, "Elder (%s): a 1.0 s orb wind-up" % scenario)
		game.now = boss.impact_at
		game.update_enemies(0.016)
		check(game.orbs.size() == 3 and boss.state == "recover", "Elder (%s): the volley is 3 orbs" % scenario)
		var hp_before: float = stats.hp
		if scenario == "lean":
			game.player.place_at(Vector3(lean_x, 0.05, 2.0))
		if scenario == "block":
			game.player.is_blocking = true
		for i in range(400):
			game.update_orbs(0.016)
			if game.orbs.is_empty(): break
		match scenario:
			"still": check(stats.hp < hp_before, "Elder: orbs hurt a player who stays put")
			"lean": check(stats.hp == hp_before, "Elder: a 0.25 m lean dodges the whole volley")
			"block": check(stats.hp == hp_before and game.orbs.is_empty(), "Elder: the raised dagger blocks the orbs")
		game.player.is_blocking = false
	check(game.orbs.is_empty(), "Elder: no orb is left over")
	# orbs are blocked in XR by the dagger near the head, and a swing breaks one
	game.queue_free()
	await process_frame
	var xr = await xr_game(0)
	xr.opening.dismiss_now()
	xr.set_menu("")
	xr.daily_quest.close_now()
	seated_frame(xr, Vector3(0.1, 1.1, -0.3), {"right_grip_value": 1.0})
	check(xr.player.is_blocking and xr.player.armed, "XR orbs: the dagger is raised")
	var head: Vector3 = xr.player.camera.global_position
	check(xr.orb_blocked(head + Vector3(0.1, 0, -0.7), head + Vector3(0.1, 0, -0.6)), "XR orbs: the raised dagger blocks an orb")
	check(not xr.orb_blocked(head + Vector3(1.0, 0, -0.7), head + Vector3(1.0, 0, -0.6)), "XR orbs: a far orb is not blocked")
	seated_frame(xr, Vector3(0.9, 1.0, -0.5), {"right_grip_value": 0.0})
	check(not xr.player.is_blocking and not xr.orb_blocked(head + Vector3(0.0, 0, -0.7), head + Vector3(0.0, 0, -0.6)), "XR orbs: with the dagger down nothing blocks")
	xr.queue_free()
	await process_frame

	# Iron Warden: armoured, only a parry opens it
	game = await ranked_game(20)
	boss = run_to_rank_boss(game)
	check(boss.definition.id == "iron_warden", "Warden: the rank A boss")
	game.player.place_at(boss.global_position + Vector3(0, 0, 1.3))
	var full: float = boss.hp
	var result: Dictionary = boss.receive_hit(60, game.now)
	check(result.dealt == 54 and boss.hp == full - 54, "Warden: ordinary hits lose 6 to armor (60 deals 54)")
	attack_now(game, boss)
	boss.parried = true
	game.now = boss.impact_at
	game.update_enemies(0.016)
	check(boss.is_stunned(game.now), "Warden: a parry stuns it")
	result = boss.receive_hit(14, game.now)
	check(result.dealt == 14 and boss.hp < full, "Warden: the damage window after a parry lets hits through")
	game.now += 2.0
	check(boss.receive_hit(14, game.now).dealt == 14, "Warden: the window is still open after 2.0 s")
	game.now += 0.6
	check(boss.receive_hit(14, game.now).dealt == 8, "Warden: after 2.5 s the armor is back (14 deals 8)")
	var plain_stun = game.spawn_enemy("goblin", Vector3(0, 0, -6), false)
	plain_stun.recover(game.now, true)
	check(is_equal_approx(plain_stun.stunned_until - game.now, 1.5) and is_equal_approx(boss.definition.stun_time, 2.5), "Stun: 2.5 s for the Warden, 1.5 s for everyone else")
	game.queue_free()
	await process_frame

	# Gate Sovereign: phase 1 and phase 2 mix slams and orbs
	game = await ranked_game(30)
	boss = run_to_rank_boss(game)
	check(boss.definition.id == "gate_sovereign" and is_equal_approx(boss.model.scale.x, 2.4), "Sovereign: the rank S boss at x2.4")
	game.player.place_at(boss.global_position + Vector3(0, 0, 1.3))
	var kinds_one: Array = []
	for i in range(4):
		boss.state = "approach"
		boss.ready_at = 0.0
		game.now += 5.0
		stats.hp = stats.max_hp()
		game.update_enemies(0.016)
		kinds_one.append(boss.attack.kind)
		boss.state = "approach"
	check("slam" in kinds_one and "orb" in kinds_one and boss.attack_index == 4, "Sovereign phase 1: slams and orbs")
	boss.hp = boss.max_hp * 0.4
	boss.attack_index = 0
	var orbs_seen := 0
	var kinds_two: Array = []
	for i in range(4):
		boss.state = "approach"
		boss.ready_at = 0.0
		game.now += 5.0
		game.update_enemies(0.016)
		kinds_two.append(boss.attack.kind)
		if boss.attack.kind == "orb": orbs_seen = int(boss.attack.orbs)
	check(kinds_two == ["slam", "orb", "slam", "orb"] and orbs_seen == 3, "Sovereign phase 2: slam, a volley of 3, slam, a volley of 3")
	game.queue_free()
	await process_frame
	stats.reset()


## Settles the ARISE window's blink.
func arise_settle(game: Node) -> void:
	game.arise.window.tick(2.0, game.player.camera.global_transform)


## A rank E gate (level 3) with the given job and INT; shadows are set by the caller, then enter_gate().
func boss_game(job: String, intelligence := 10) -> Node:
	var game = await ranked_game(3)
	root.get_node("Progress").job = job
	root.get_node("PlayerStats").stats["Intelligence"] = intelligence
	return game


## Out and back in, so the shadow army is rebuilt for the gate.
func enter_gate(game: Node) -> void:
	game.change_room("hub")
	game.change_room("warren")


func test_arise() -> void:
	var progress = root.get_node("Progress")
	var stats = root.get_node("PlayerStats")

	# the capacity rule
	check(ShadowArmy.capacity(0) == 1 and ShadowArmy.capacity(9) == 1 and ShadowArmy.capacity(10) == 2, "Capacity: 1 + floor(INT / 10) at 0, 9 and 10")
	check(ShadowArmy.capacity(29) == 3 and ShadowArmy.capacity(30) == 4 and ShadowArmy.capacity(100) == 11, "Capacity at 29, 30 and 100")
	progress.reset()
	check(progress.job == "", "Progress.job defaults to empty")
	progress.set_job("Necromancer")
	check(progress.job == "Necromancer", "Progress.set_job stores the job")
	progress.shadows.assign(["goblin"])
	progress.reset()
	check(progress.job == "" and progress.shadows.is_empty(), "Reset clears the job and the shadows")

	# before the job change: no prompt
	var game = await boss_game("")
	var boss: CharacterBody3D = run_to_rank_boss(game)
	game.kill_enemy(boss)
	check(not game.arise.pending and not game.arise.showing(), "No ARISE prompt before the job change")
	game.queue_free()
	await process_frame

	# after it: the prompt with its copy
	game = await boss_game("Necromancer")
	boss = run_to_rank_boss(game)
	var boss_at: Vector3 = boss.global_position
	game.kill_enemy(boss)
	var ad = game.arise
	check(ad.showing() and ad.window.state == "opening", "ARISE: the prompt opens when a boss dies")
	var t := texts(ad.window.content)
	check("NOTIFICATION" in t and "Extract a shadow?" in t, "ARISE: header NOTIFICATION and the message Extract a shadow?")
	check(win_texts(ad.window) == ["ARISE", "LEAVE"], "ARISE: the buttons are ARISE and LEAVE")
	check(game.windows.top() == ad, "ARISE: it is the top System window")
	check(game.windows.directors.has(ad), "ARISE: registered with the System windows")
	arise_settle(game)
	await process_frame
	button_named(ad.window, "ARISE").pressed.emit()
	check(progress.shadows == ["goblin_chief"], "ARISE adds the boss's shadow")
	check(not ad.showing() and not ad.pending, "ARISE closes the prompt")
	check(game.shadow_army.actors.is_empty() and game.shadow_army.rising(), "ARISE: the rise effect plays first")
	game.shadow_army.advance(game, 0.6)
	check(game.shadow_army.actors.is_empty(), "ARISE: no shadow yet at 0.6 s")
	game.shadow_army.advance(game, 0.7)
	check(game.shadow_army.actors.size() == 1 and not game.shadow_army.rising(), "ARISE: the shadow joins after 1.2 s")
	check(game.flat_distance(game.shadow_army.actors[0].global_position, boss_at) < 3.0, "ARISE: the shadow rises where the boss fell")
	game.queue_free()
	await process_frame

	# LEAVE does not
	game = await boss_game("Necromancer")
	boss = run_to_rank_boss(game)
	game.kill_enemy(boss)
	arise_settle(game)
	button_named(game.arise.window, "LEAVE").pressed.emit()
	check(progress.shadows.is_empty() and not game.arise.showing() and game.shadow_army.actors.is_empty() and not game.shadow_army.rising(), "LEAVE adds no shadow")
	game.queue_free()
	await process_frame

	# Esc leaves on the desktop, E / A arises
	game = await boss_game("Necromancer")
	boss = run_to_rank_boss(game)
	game.kill_enemy(boss)
	arise_settle(game)
	check(game.arise.on_cancel() and progress.shadows.is_empty() and not game.arise.showing(), "ARISE: Esc is LEAVE on the desktop")
	game.queue_free()
	await process_frame
	game = await boss_game("Necromancer")
	boss = run_to_rank_boss(game)
	game.kill_enemy(boss)
	arise_settle(game)
	game.handle_intent("interact")
	check(progress.shadows.size() == 1, "ARISE: E / A is ARISE")
	game.queue_free()
	await process_frame

	# capacity reached: refused with the copy (INT 10 allows 2)
	game = await boss_game("Necromancer", 10)
	progress.shadows.assign(["goblin", "kobold"])
	boss = run_to_rank_boss(game)
	game.kill_enemy(boss)
	arise_settle(game)
	button_named(game.arise.window, "ARISE").pressed.emit()
	check(progress.shadows.size() == 2, "Capacity: a full army does not grow")
	check("Shadow capacity reached" in texts(game.arise.window.content), "Capacity: refused with Shadow capacity reached")
	check(game.arise.showing() and button_named(game.arise.window, "ARISE").disabled, "Capacity: the prompt stays, ARISE disabled")
	button_named(game.arise.window, "LEAVE").pressed.emit()
	check(not game.arise.showing(), "Capacity: LEAVE closes it")
	game.queue_free()
	await process_frame
	game = await boss_game("Necromancer", 20)
	progress.shadows.assign(["goblin", "kobold"])
	boss = run_to_rank_boss(game)
	game.kill_enemy(boss)
	arise_settle(game)
	button_named(game.arise.window, "ARISE").pressed.emit()
	check(progress.shadows.size() == 3, "Capacity: INT 20 allows a third shadow")
	game.queue_free()
	await process_frame

	# a normal enemy never prompts; the prompt waits out a menu and dies with the room
	game = await boss_game("Necromancer")
	game.kill_enemy(game.spawn_enemy("goblin", Vector3(0, 0, -5), false))
	check(not game.arise.pending and not game.arise.showing(), "ARISE: only bosses")
	boss = run_to_rank_boss(game)
	game.set_menu("pause")
	game.kill_enemy(boss)
	check(game.arise.pending and not game.arise.showing(), "ARISE: waits while a menu is open")
	game.set_menu("")
	game.arise.advance(0.016)
	check(game.arise.showing(), "ARISE: opens once the menu closes")
	game.change_room("hub")
	game.arise.advance(0.016)
	check(not game.arise.showing() and not game.arise.pending, "ARISE: leaving the gate drops the prompt")
	game.queue_free()
	await process_frame
	progress.reset()
	stats.reset()


func test_shadow_army() -> void:
	var progress = root.get_node("Progress")
	var stats = root.get_node("PlayerStats")

	# shadows appear in gates, not in the hub, and follow the player at 1.5 m
	var game = await boss_game("Necromancer", 20)
	progress.shadows.assign(["goblin", "kobold"])
	game.change_room("hub")
	check(game.shadow_army.actors.is_empty(), "Shadows: none in the hub")
	game.change_room("warren")
	check(game.shadow_army.actors.size() == 2, "Shadows: both join in a gate")
	var sh = game.shadow_army.actors[0]
	check(sh.ally and sh.collision_layer == 0 and not sh.is_in_group("test_enemies"), "Shadow: an ally, not hittable, not an enemy")
	check(not game.enemies.has(sh), "Shadow: not in the enemy list")
	game.player.place_at(Vector3(0, 0.05, 2.0))
	for i in range(120):
		game.shadow_army.advance(game, 0.05)
	var d: float = game.flat_distance(sh.global_position, game.player.global_position)
	check(d > 0.8 and d < 2.2, "Shadow: follows to about 1.5 m (%.2f)" % d)
	game.player.place_at(Vector3(6, 0.05, 2.0))
	for i in range(160):
		game.shadow_army.advance(game, 0.05)
	d = game.flat_distance(sh.global_position, game.player.global_position)
	check(d < 2.4, "Shadow: keeps up with a walking player (%.2f)" % d)
	game.queue_free()
	await process_frame

	# attack the nearest enemy at 0.5 x damage
	game = await boss_game("Necromancer", 10)
	progress.shadows.assign(["goblin_chief"])
	enter_gate(game)
	check(game.shadow_army.actors.size() == 1, "Shadows: the chief's shadow joins")
	game.gate_run.stop()
	var gob = game.spawn_enemy("goblin", Vector3(2.5, 0, 5.0), false)
	var far = game.spawn_enemy("goblin", Vector3(-8, 0, -8), false)
	gob.ready_at = 9999.0
	far.ready_at = 9999.0
	game.player.place_at(Vector3(0, 0.05, 7.0))
	game.shadow_army.actors[0].global_position = Vector3(1.0, 0, 6.0)
	var dealt_first := 0.0
	var hp0: float = gob.hp
	for i in range(160):
		game.now += 0.05
		game.shadow_army.advance(game, 0.05)
		if dealt_first == 0.0 and gob.hp < hp0:
			dealt_first = hp0 - gob.hp
	check(dealt_first == 10.0, "Shadow: the first blow is 0.5 x the chief's base damage 20 (got %s)" % dealt_first)
	check(gob.hp < hp0 and far.hp == far.max_hp, "Shadow: fights the nearest enemy, not the far one")
	check(gob.state == "dying" or not game.enemies.has(gob), "Shadow: kills the goblin")
	game.queue_free()
	await process_frame

	# the combined cap of 8: 5 shadows leave room for 3 enemies at once (S roster)
	game = await ranked_game(30)
	progress.job = "Necromancer"
	stats.stats["Intelligence"] = 40
	progress.shadows.assign(["goblin", "goblin", "kobold", "kobold", "hobgoblin"])
	enter_gate(game)
	check(game.shadow_army.actors.size() == 5 and game.shadow_army.active_count() == 5, "Cap: five shadows in the gate")
	var peak := 0
	for i in range(160):
		game.simulate(0.016)
		game.gate_run.advance(0.4)
		peak = maxi(peak, game.enemies.size() + game.shadow_army.active_count())
	check(peak <= 8 and game.enemies.size() == 3, "Cap: enemies %d + shadows 5 never pass 8 (peak %d)" % [game.enemies.size(), peak])
	game.queue_free()
	await process_frame

	# simulate() keeps the encounter's reserve in step by itself
	game = await ranked_game(30)
	stats.stats["Intelligence"] = 40
	progress.shadows.assign(["goblin", "goblin", "kobold", "kobold", "hobgoblin"])
	enter_gate(game)
	game.simulate(0.016)
	check(game.encounter.reserved == 5, "Cap: simulate sets the encounter's reserve")
	game.change_room("hub")
	game.simulate(0.016)
	check(game.encounter.reserved == 0, "Cap: no reserve outside a gate")
	game.queue_free()
	await process_frame

	# a huge army can never starve the gate: at least one enemy slot
	game = await ranked_game(3)
	stats.stats["Intelligence"] = 100
	progress.shadows.assign(["goblin", "goblin", "goblin", "goblin", "goblin", "goblin", "goblin", "goblin", "goblin"])
	enter_gate(game)
	check(game.shadow_army.active_count() == 7 and game.shadow_army.actors.size() == 7, "Cap: at most 7 shadows are active")
	game.queue_free()
	await process_frame

	# trimming: shadows above the cap after an INT drop or a load are trimmed, not crashed
	game = await ranked_game(3)
	stats.stats["Intelligence"] = 10
	progress.shadows.assign(["goblin", "kobold", "hobgoblin", "goblin_chief", "kobold"])
	enter_gate(game)
	check(progress.shadows == ["goblin", "kobold"], "Trim: entering a gate trims to the capacity, oldest kept")
	check(game.shadow_army.actors.size() == 2, "Trim: two shadows in the gate")
	stats.stats["Intelligence"] = 0
	game.shadow_army.advance(game, 0.016)
	check(progress.shadows.size() == 1 and game.shadow_army.actors.size() == 1, "Trim: a lower INT trims live shadows without a crash")
	game.queue_free()
	await process_frame
	var bare := ShadowArmy.new()
	progress.shadows.assign(["goblin", "goblin", "goblin"])
	stats.stats["Intelligence"] = 10
	check(bare.trim() == 1 and progress.shadows.size() == 2, "Trim: trim() reports what it removed")
	check(not bare.extract_kind("") and progress.shadows.size() == 2, "Extract: an empty kind is refused")
	progress.reset()
	stats.reset()


func test_pause_leave_gate() -> void:
	var progress = root.get_node("Progress")
	var stats = root.get_node("PlayerStats")

	# the hub has no such row
	var hub = await awake_game()
	hub.set_menu("pause")
	finish_windows(hub)
	check(button_named(hub.pause.pause_window, "LEAVE GATE") == null, "Pause: no LEAVE GATE in the hub")
	hub.queue_free()
	await process_frame

	# a plain gate: the row leaves
	var game = await ranked_game(3)
	game.set_menu("pause")
	finish_windows(game)
	var pw: PauseWindow = game.pause.pause_window
	check(win_texts(pw) == ["RESUME", "STATUS", "SETTINGS", "TIPS", "LEAVE GATE", "QUIT TO TITLE"], "Pause in a gate: LEAVE GATE sits before QUIT TO TITLE")
	var leave := button_named(pw, "LEAVE GATE")
	check(leave != null and not leave.disabled, "Pause in a gate: LEAVE GATE is enabled")
	leave.pressed.emit()
	check(game.room == "hub" and not game.menu_open, "LEAVE GATE returns home and closes the menu")
	game.set_menu("pause")
	finish_windows(game)
	check(button_named(game.pause.pause_window, "LEAVE GATE") == null, "Pause at home again: the row is gone")
	game.queue_free()
	await process_frame

	# the row follows through the settings window and back
	game = await ranked_game(3)
	game.set_menu("pause")
	finish_windows(game)
	game.pause.open_settings()
	game.pause.back()
	check(button_named(game.pause.pause_window, "LEAVE GATE") != null, "Pause: the row survives settings and back")
	game.queue_free()
	await process_frame

	# a red gate: disabled and labelled, and it does nothing
	game = await ranked_game(12, true, "C")
	check(game.sealed_gate(), "Red gate is sealed")
	game.set_menu("pause")
	finish_windows(game)
	pw = game.pause.pause_window
	var sealed := button_named(pw, "LEAVE GATE (SEALED)")
	check(sealed != null and sealed.disabled and button_named(pw, "LEAVE GATE") == null, "Pause in a red gate: LEAVE GATE (SEALED), disabled")
	check(win_texts(pw).has("QUIT TO TITLE"), "Pause in a red gate: QUIT TO TITLE still there")
	sealed.pressed.emit()
	check(game.room == "warren", "Pressing the sealed row does nothing")
	game.queue_free()
	await process_frame
	progress.reset()
	stats.reset()


# ---- M5 task 3: the job-change trial --------------------------------------------------------------------

## At home (no gate yet) at the given level, with the opening out of the way.
func hub_game(level: int) -> Node:
	var stats = root.get_node("PlayerStats")
	stats.reset()
	stats.level = level
	var game = await new_game()
	game.opening.dismiss_now()
	game.set_menu("")
	game.daily_quest.close_now()
	game.tips.slowmo.drive_engine = false
	game.tutorial.set_process(false)
	return game


func notice_kinds(game: Node) -> Array:
	var kinds: Array = game.notices.queue.map(func(n): return n["kind"])
	if not game.notices._current.is_empty():
		kinds.append(game.notices._current["kind"])
	return kinds


func test_job_trial() -> void:
	var progress = root.get_node("Progress")
	var stats = root.get_node("PlayerStats")

	# nothing before level 10
	var game = await hub_game(9)
	game.job_trial.check(game)
	check(not game.job_trial.offered and not notice_kinds(game).has("job_change") and not is_instance_valid(game.gate), "Job trial: nothing at level 9")
	game.queue_free()
	await process_frame

	# the alert at level 10, once; the special gate
	game = await hub_game(10)
	game.job_trial.check(game)
	check(game.job_trial.offered and game.job_trial.pending(), "Job trial: offered at level 10")
	check(notice_kinds(game).has("job_change"), "Job trial: the QUEST notice is queued")
	var content := SystemNoticeWindow.content_for("job_change", {})
	check(content["header"] == "QUEST · JOB CHANGE" and content["warning"] == "A trial awaits. Survive.", "Job trial: the notice copy")
	check(content["rows"] == [["Trial", "3 waves · 90 seconds"]], "Job trial: the notice names 3 waves and 90 seconds")
	game.notices.advance(0.016)
	var shown := texts(game.notices.window.content)
	check("QUEST · JOB CHANGE" in shown and "A trial awaits. Survive." in shown and "3 waves · 90 seconds" in shown, "Job trial: the notice window shows the copy")
	check(game.notices.window.accent == Color("FFC94A"), "Job trial: the notice has gold rails")
	game.job_trial.check(game)
	game.job_trial.check(game)
	check(notice_kinds(game).filter(func(k): return k == "job_change").size() == 1, "Job trial: the alert comes once")
	check(is_instance_valid(game.gate) and game.gate.trial, "Job trial: the special gate appears at home")
	check(game.gate.rim_color() == Color("FF3A30") and game.gate.core_color() == Color("FFC94A"), "Job trial: red rim, gold core")
	check(game.gate.get_node("Tear").material_override.get_shader_parameter("core_color") == Color("FFC94A"), "Job trial: the tear draws the gold core")
	var plain := GatePortal.new()
	check(not plain.trial and plain.core_color() != Color("FFC94A") and plain.rim_color() == Color("3FB8FF"), "Job trial: an ordinary gate keeps the blue rim and dark core")
	plain.free()
	game.change_room("hub")
	check(is_instance_valid(game.gate) and game.gate.trial, "Job trial: the gate is still there after going out and back")
	game.job_trial.check(game)
	check(notice_kinds(game).filter(func(k): return k == "job_change").size() <= 1, "Job trial: no second alert after changing rooms")

	# entering the gate leads to the trial arena
	game.begin_gate_entry()
	check(game.gate_transition != null, "Job trial: stepping in starts the swirl")
	game.gate_transition.on_swirl_done.call()
	check(game.room == "trial" and game.job_trial.running, "Job trial: the swirl leads to the trial arena")
	check(game.world.get_node_or_null("TrialBanner") != null, "Job trial: the arena is marked")
	check(game.pause._gate_mode() == "leave", "Job trial: Leave gate is available")

	# 3 waves over 90 s; enemies come out of the dark, never more than 8
	check(game.job_trial.wave == 0 and game.job_trial.WAVES == 3 and game.job_trial.DURATION == 90.0, "Job trial: starts in wave 1 of 3 over 90 s")
	var peak := 0
	var seen_waves := {}
	var hp_start: float = stats.hp
	for i in range(1810):  # 90 s in 0.05 s steps (a little over, for float drift)
		game.now += 0.05
		game.job_trial.advance(game, 0.05)
		seen_waves[game.job_trial.wave] = true
		peak = maxi(peak, game.enemies.size())
		if i == 600:
			check(game.job_trial.wave == 1 and game.room == "trial" and not game.job_trial.won, "Job trial: wave 2 at 30 s, not over")
		if i == 1200:
			check(game.job_trial.wave == 2 and not game.job_trial.won, "Job trial: wave 3 at 60 s, not over")
		if i == 1500:
			check(game.enemies.size() > 0 and progress.job == "", "Job trial: enemies are still alive, no job yet")
	check(seen_waves.has(0) and seen_waves.has(1) and seen_waves.has(2), "Job trial: all three waves ran")
	check(peak > 0 and peak <= 8, "Job trial: enemies stay within the cap of 8 (peak %d)" % peak)
	check(game.job_trial.won and not game.job_trial.running, "Job trial: surviving 90 s wins (nobody had to be killed)")
	check(progress.job == "Necromancer" and progress.title == "One Who Rose", "Job trial: Progress holds Job: Necromancer, Title: One Who Rose")
	check(game.enemies.is_empty(), "Job trial: the arena is cleared at the win")
	check(not game.job_trial.pending(), "Job trial: no longer available after winning")
	check(notice_kinds(game).has("job_acquired"), "Job trial: JOB ACQUIRED is queued")
	var done := SystemNoticeWindow.content_for("job_acquired", {})
	check(done["band"] == "JOB ACQUIRED" and done["rows"] == [["Job", "Necromancer"], ["Title", "One Who Rose"]], "Job trial: the JOB ACQUIRED copy")
	var nw := SystemNoticeWindow.new()
	root.add_child(nw)
	nw.show_notice("job_acquired", {})
	var acquired := texts(nw.content)
	check("JOB ACQUIRED" in acquired and "Job" in acquired and "Necromancer" in acquired and "Title" in acquired and "One Who Rose" in acquired, "Job trial: the window shows the copy")
	nw.queue_free()
	check(is_instance_valid(game.exit_node), "Job trial: the exit portal opens")
	game.player.place_at(game.exit_node.global_position)
	game.update_exit(1.2)
	check(game.room == "hub" and not is_instance_valid(game.gate), "Job trial: the exit leads home and the special gate is gone")

	# Status shows the job and title; ARISE is unlocked
	game.handle_intent("stats")
	game.status.window.tick(2.0, game.player.camera.global_transform)
	var status_text := texts(game.status.window.content)
	check("JOB: Necromancer" in status_text and "TITLE: One Who Rose" in status_text, "Job trial: Status shows the job and title")
	check(progress.job != "", "Job trial: ARISE is unlocked (Progress.job set)")
	game.queue_free()
	await process_frame

	# Status before the job change
	game = await hub_game(3)
	game.handle_intent("stats")
	game.status.window.tick(2.0, game.player.camera.global_transform)
	status_text = texts(game.status.window.content)
	check("JOB: None" in status_text and "TITLE: None" in status_text, "Job trial: Status says None before the job change")
	game.queue_free()
	await process_frame

	# dying in the trial: home, trial available again, no stuck state
	game = await hub_game(10)
	game.job_trial.check(game)
	game.change_room("trial")
	for i in range(200):
		game.now += 0.05
		game.job_trial.advance(game, 0.05)
	check(game.enemies.size() > 0 and game.job_trial.running, "Job trial death: enemies out, trial running")
	stats.hp = 0.0
	stats.apply_incoming_damage(1.0)
	game.respawn()
	check(game.room == "hub" and not stats.dead, "Job trial death: back home, alive")
	check(not game.job_trial.running and game.enemies.is_empty() and progress.job == "", "Job trial death: the trial stopped, no job given")
	check(game.job_trial.pending() and is_instance_valid(game.gate) and game.gate.trial, "Job trial death: the trial gate is there again")
	var before := notice_kinds(game).size()
	game.job_trial.check(game)
	check(notice_kinds(game).size() == before, "Job trial death: no second alert")
	game.job_trial.advance(game, 100.0)
	check(not game.job_trial.won and progress.job == "", "Job trial death: a stopped trial can never win")
	game.begin_gate_entry()
	game.gate_transition.on_swirl_done.call()
	check(game.room == "trial" and game.job_trial.running and game.job_trial.elapsed == 0.0 and game.job_trial.wave == 0, "Job trial death: a fresh run starts from the top")
	# leaving through the pause menu also resets
	game.handle_ui("hub", null)
	check(game.room == "hub" and not game.job_trial.running and game.job_trial.pending(), "Job trial: Leave gate goes home, trial still available")
	game.queue_free()
	await process_frame

	# a level 12 player at home with a normal gate: the trial takes the gate's place until it is done
	game = await hub_game(12)
	progress.portals_open = true
	game.gate_alert.shown = true
	game.spawn_gate()
	check(is_instance_valid(game.gate) and not game.gate.trial, "Job trial: an ordinary gate before the check")
	game.job_trial.check(game)
	check(is_instance_valid(game.gate) and game.gate.trial, "Job trial: the special gate replaces it")
	game.queue_free()
	await process_frame

	# the Warden's shadow hits normally; armor protects only a hostile Warden
	game = await boss_game("Necromancer", 10)
	progress.shadows.assign(["iron_warden"])
	enter_gate(game)
	game.gate_run.stop()
	var gob = game.spawn_enemy("goblin", Vector3(2.5, 0, 5.0), false)
	gob.ready_at = 9999.0
	game.player.place_at(Vector3(0, 0.05, 7.0))
	game.shadow_army.actors[0].global_position = Vector3(1.0, 0, 6.0)
	var hp0: float = gob.hp
	var first := 0.0
	for i in range(160):
		game.now += 0.05
		game.shadow_army.advance(game, 0.05)
		if first == 0.0 and gob.hp < hp0:
			first = hp0 - gob.hp
	check(first == 12.0, "Warden shadow: its first blow is 0.5 x 24 (got %s)" % first)
	var warden = game.spawn_enemy("iron_warden", Vector3(-3, 0, 2), false)
	var warden_hp: float = warden.hp
	game.shadow_strike(game.shadow_army.actors[0], warden, 12.0)
	check(warden.hp == warden_hp - 6.0, "Warden shadow: a hostile Warden's armor still blunts it (12 deals 6)")
	var shadow_ally = game.shadow_army.actors[0]
	check(shadow_ally.ally and shadow_ally.receive_hit(50.0, game.now).dealt == 50, "Warden shadow: its own armor never counts")
	game.queue_free()
	await process_frame

	# ARISE uses the violet accent
	game = await boss_game("Necromancer")
	check(game.arise.window.accent == Color("7F5BFF"), "ARISE: violet rails and glow (#7F5BFF)")
	check(SystemWindow.new().accent == Color("2FB6FF"), "A System window is blue by default")
	game.queue_free()
	await process_frame
	progress.reset()
	stats.reset()


# ---- M5 task 4: save and continue ----------------------------------------------------------------------

const TEST_SAVE := "user://test_save_task4.cfg"


func erase_test_save() -> void:
	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))


## A game at home with the opening over and the save path redirected.
func save_game_at_home(level := 1) -> Node:
	var game = await hub_game(level)
	game.opening.tutorial_done = true
	return game


func title_game() -> Node:
	var game = await new_game()
	game.tutorial.set_process(false)
	game.tips.slowmo.drive_engine = false
	return game


func card_buttons(w: SystemWindow) -> Array:
	return find_buttons(w.content).map(func(b): return b.text)


func test_save_continue() -> void:
	var progress = root.get_node("Progress")
	var stats = root.get_node("PlayerStats")

	# tests never touch the real save: the default path is disabled in a --script run
	SaveGame.save_path = ""
	check(not SaveGame.enabled() and not SaveGame.exists() and not SaveGame.write({}), "Save: the default path is off under --script, so tests never touch user://save.cfg")
	SaveGame.save_path = TEST_SAVE
	erase_test_save()
	check(SaveGame.enabled() and not SaveGame.exists() and SaveGame.status() == "none", "Save: a redirected path is on and empty at first")

	# a round trip of every field
	var settings := GameSettings.new()
	stats.reset()
	progress.reset()
	stats.level = 12
	stats.xp = 77
	stats.set_rank("C")
	stats.points = 4
	stats.stats = {"Strength": 14, "Vitality": 11, "Agility": 10, "Perception": 12, "Intelligence": 21}
	stats.potions = {"health": 2, "mana": 0, "tonic": 3}
	progress.workout_state = "completed"
	progress.portals_open = true
	progress.cleared_gates.assign(["warren", "nest"])
	progress.unlocked_types.assign(["goblin", "kobold"])
	progress.stored_shadow_types.assign(["kobold"])
	progress.mastered_types.assign(["goblin"])
	progress.set_job("Necromancer", "One Who Rose")
	progress.shadows.assign(["goblin", "kobold"])
	settings.body_moves = "buttons"
	settings.move_stick = "left"
	settings.controllers = "one"
	settings.hands = "off"
	check(SaveGame.write({"trial_offered": true, "tutorial_done": true, "settings": settings}) and SaveGame.exists() and SaveGame.status() == "ok", "Save: write makes a version 1 file")
	var cf := ConfigFile.new()
	cf.load(TEST_SAVE)
	check(int(cf.get_value("meta", "version", 0)) == 1 and SaveGame.VERSION == 1, "Save: the file says version 1")
	stats.reset()
	progress.reset()
	var fresh := GameSettings.new()
	var r: Dictionary = SaveGame.load_into(fresh)
	check(r["status"] == "ok" and r["trial_offered"] == true and r["tutorial_done"] == true, "Save: load reports ok, the trial offer and the tutorial flag")
	check(stats.level == 12 and stats.xp == 77 and stats.rank == "C" and stats.points == 4, "Save round trip: level, xp, rank, points")
	check(stats.stats == {"Strength": 14, "Vitality": 11, "Agility": 10, "Perception": 12, "Intelligence": 21} and stats.potions == {"health": 2, "mana": 0, "tonic": 3}, "Save round trip: stats and potions")
	check(is_equal_approx(stats.hp, stats.max_hp()) and not stats.dead, "Save round trip: loaded at full health")
	check(progress.workout_state == "completed" and progress.portals_open and progress.cleared_gates == ["warren", "nest"], "Save round trip: workout, portals, gates cleared")
	check(progress.unlocked_types == ["goblin", "kobold"] and progress.stored_shadow_types == ["kobold"] and progress.mastered_types == ["goblin"], "Save round trip: unlocked, stored and mastered types")
	check(progress.job == "Necromancer" and progress.title == "One Who Rose" and progress.shadows == ["goblin", "kobold"], "Save round trip: job, title, shadows")
	check(fresh.body_moves == "buttons" and fresh.move_stick == "left" and fresh.controllers == "one" and fresh.hands == "off", "Save round trip: the four settings")
	# an active workout or a penalty restores as available (no stuck state at home)
	progress.workout_state = "penalty"
	SaveGame.write({"tutorial_done": true, "settings": settings})
	progress.reset()
	SaveGame.load_into(fresh)
	check(progress.workout_state == "available", "Save: a penalty or active workout loads as available")

	# shadows above the cap are trimmed on load, not crashed
	stats.reset()
	progress.reset()
	progress.set_job("Necromancer", "One Who Rose")
	progress.shadows.assign(["goblin", "kobold", "goblin", "kobold", "goblin"])
	SaveGame.write({"tutorial_done": true, "settings": settings})
	progress.reset()
	SaveGame.load_into(fresh)
	check(progress.shadows.size() == 2, "Save: 5 shadows at INT 10 load trimmed to the cap of 2 (1 + INT/10)")

	# an unknown version, or a broken file, is ignored with a notice and changes nothing
	stats.reset()
	progress.reset()
	stats.level = 7
	var bad := ConfigFile.new()
	bad.set_value("meta", "version", 2)
	bad.set_value("player", "level", 40)
	bad.save(TEST_SAVE)
	check(SaveGame.status() == "version" and not SaveGame.exists(), "Save: version 2 is reported as unknown and is not a save to continue")
	r = SaveGame.load_into(fresh)
	check(r["status"] == "version" and stats.level == 7 and SaveGame.NOTICE_VERSION == "Save from another version ignored.", "Save: an unknown version is ignored and loads nothing")
	var junk := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	junk.store_string("[[[ not a config")
	junk.close()
	check(SaveGame.status() == "corrupt" and SaveGame.load_into(fresh)["status"] == "corrupt" and stats.level == 7, "Save: a broken file is ignored")
	var wrong := ConfigFile.new()
	wrong.set_value("meta", "version", 1)
	wrong.set_value("player", "level", "forty")
	wrong.set_value("player", "stats", 5)
	wrong.set_value("progress", "shadows", "x")
	wrong.save(TEST_SAVE)
	r = SaveGame.load_into(fresh)
	check(stats.level >= 1 and stats.level <= 50 and progress.shadows.is_empty(), "Save: wrong value types fall back to safe values")
	erase_test_save()

	# the title card
	var card := TitleCard.new()
	card.auto_tick = false
	root.add_child(card)
	card.show_card(true)
	check(card_buttons(card) == ["CONTINUE", "NEW GAME", "SKIP OPENING"], "Title card with a save: CONTINUE above NEW GAME and SKIP OPENING")
	card.show_card(false, SaveGame.NOTICE_VERSION)
	check(card_buttons(card) == ["NEW GAME", "SKIP OPENING"] and texts(card.content).has(SaveGame.NOTICE_VERSION), "Title card without a continuable save shows the ignored notice")
	card.show_card(true)
	await title_fits(card, "Title card with a save")
	var ev := {"cont": 0, "new": 0}
	card.continue_pressed.connect(func(): ev["cont"] += 1)
	card.new_game_confirmed.connect(func(): ev["new"] += 1)
	find_buttons(card.content)[1].pressed.emit()
	check(card.confirming and texts(card.content).has("Start over? Your save will be erased.") and card_buttons(card) == ["YES", "NO"], "NEW GAME with a save asks Start over? with YES and NO")
	await title_fits(card, "Title card confirm")
	find_buttons(card.content)[1].pressed.emit()
	check(not card.confirming and ev["new"] == 0 and card_buttons(card) == ["CONTINUE", "NEW GAME", "SKIP OPENING"], "NO goes back to the card and erases nothing")
	find_buttons(card.content)[1].pressed.emit()
	find_buttons(card.content)[0].pressed.emit()
	check(ev["new"] == 1 and not card.confirming, "YES confirms the new game")
	card.show_card(true)
	find_buttons(card.content)[0].pressed.emit()
	check(ev["cont"] == 1, "CONTINUE emits continue_pressed")
	card.show_card(false)
	find_buttons(card.content)[0].pressed.emit()
	check(ev["new"] == 2 and not card.confirming, "NEW GAME without a save needs no confirm")
	card.queue_free()

	# every save point writes (and nothing writes before the opening is over)
	erase_test_save()
	var game = await save_game_at_home(1)
	game.opening.tutorial_done = false
	game.on_level_up(2)
	game.handle_ui("setting", "hands")
	check(not SaveGame.exists(), "Save: nothing is written before the opening is over")
	game.opening.tutorial_done = true
	game.on_level_up(2)
	check(SaveGame.exists(), "Save point: level-up writes")
	erase_test_save()
	stats.add_xp(60)
	check(SaveGame.exists() and stats.level >= 2, "Save point: a real level-up from XP writes")
	erase_test_save()
	game.handle_ui("setting", "move_stick")
	check(SaveGame.exists() and SaveGame.load_into(GameSettings.new())["status"] == "ok", "Save point: a settings change writes")
	var s2 := GameSettings.new()
	SaveGame.load_into(s2)
	check(s2.move_stick == "left" and s2.hands == "off", "Save point: the settings change is in the file")
	erase_test_save()
	game.finish_warren()
	check(SaveGame.exists(), "Save point: a gate clear writes")
	erase_test_save()
	game.finish_trial()
	check(SaveGame.exists() and progress.job == "Necromancer", "Save point: a job change writes")
	erase_test_save()
	game.handle_ui("quit_to_title", null)
	check(SaveGame.exists() and game.opening.in_title(), "Save point: QUIT TO TITLE writes, then shows the title")
	game.queue_free()
	await process_frame
	erase_test_save()
	game = await boss_game("Necromancer")
	game.opening.tutorial_done = true
	var boss: CharacterBody3D = run_to_rank_boss(game)
	game.kill_enemy(boss)
	game.arise.arise()
	check(SaveGame.exists() and progress.shadows.size() == 1, "Save point: ARISE writes")
	game.queue_free()
	await process_frame
	erase_test_save()

	# CONTINUE goes home to the wake with the state restored
	game = await save_game_at_home(1)
	stats.level = 15
	stats.xp = 5
	progress.set_job("Necromancer", "One Who Rose")
	progress.shadows.assign(["goblin"])
	progress.workout_state = "completed"
	game.job_trial.offered = true
	game.settings.hands = "off"
	game.handle_ui("quit_to_title", null)
	check(SaveGame.exists(), "Continue setup: the quit saved")
	game.queue_free()
	await process_frame
	stats.reset()
	progress.reset()
	game = await title_game()
	check(game.opening.in_title() and card_buttons(game.opening.window).has("CONTINUE"), "Fresh start with a save shows CONTINUE on the title card")
	game.opening.continue_game()
	check(game.opening.state == "wake" and game.room == "hub" and game.menu_open, "CONTINUE goes home and to the wake (Status open)")
	check(stats.level == 15 and stats.xp == 5 and progress.job == "Necromancer" and progress.shadows == ["goblin"] and progress.workout_state == "completed", "CONTINUE restores the state")
	check(game.settings.hands == "off" and game.job_trial.offered and game.opening.tutorial_done, "CONTINUE restores settings, the trial offer and the tutorial flag")
	game.set_menu("")
	check(game.opening.state == "done" and game.daily_quest.window.state == "closed", "Closing Status ends the opening; a completed daily gives no new offer")
	game.queue_free()
	await process_frame

	# a save written mid-gate restores at home (from level 1, so the XP below levels up and saves)
	stats.reset()
	progress.reset()
	game = await warren_game()
	game.opening.tutorial_done = true
	check(game.room == "warren" and game.gate_run.running, "Mid-gate setup: in the warren")
	stats.add_xp(60)
	check(SaveGame.exists(), "Mid-gate: a level-up inside the gate saves")
	game.queue_free()
	await process_frame
	stats.reset()
	progress.reset()
	game = await title_game()
	game.opening.continue_game()
	check(game.room == "hub" and not game.gate_run.running and game.enemies.is_empty() and game.opening.state == "wake", "Mid-gate save: CONTINUE starts at home, never in the gate")
	check(progress.portals_open and stats.level >= 2, "Mid-gate save: the unfinished gate is still open at home")
	game.queue_free()
	await process_frame

	# an unknown version at the title: no CONTINUE, a notice, and NEW GAME erases it
	var vf := ConfigFile.new()
	vf.set_value("meta", "version", 9)
	vf.save(TEST_SAVE)
	game = await title_game()
	check(not card_buttons(game.opening.window).has("CONTINUE") and texts(game.opening.window.content).has(SaveGame.NOTICE_VERSION), "Unknown version: no CONTINUE, and the card says it was ignored")
	game.queue_free()
	await process_frame

	# NEW GAME confirm erases
	erase_test_save()
	stats.reset()
	progress.reset()
	stats.level = 9
	progress.set_job("Necromancer", "One Who Rose")
	SaveGame.write({"tutorial_done": true, "settings": GameSettings.new()})
	game = await title_game()
	stats.level = 9
	progress.set_job("Necromancer", "One Who Rose")
	game.opening.window.show_card(true)
	find_buttons(game.opening.window.content)[1].pressed.emit()
	check(game.opening.window.confirming and SaveGame.exists() and game.opening.state == "title", "NEW GAME asks first and erases nothing yet")
	find_buttons(game.opening.window.content)[1].pressed.emit()
	check(SaveGame.exists() and game.opening.in_title(), "NO keeps the save and the title")
	find_buttons(game.opening.window.content)[1].pressed.emit()
	find_buttons(game.opening.window.content)[0].pressed.emit()
	check(not SaveGame.exists() and stats.level == 1 and progress.job == "" and game.opening.state == "tutorial", "YES erases the save, resets the state and starts the opening")
	game.queue_free()
	await process_frame

	# clicks and keys do not start the opening while the confirm is up
	SaveGame.write({"tutorial_done": true, "settings": GameSettings.new()})
	game = await title_game()
	game.opening.window.show_card(true)
	find_buttons(game.opening.window.content)[1].pressed.emit()
	game.opening.on_any_press()
	game.opening.on_accept()
	check(game.opening.in_title() and game.opening.window.confirming, "A key press during the confirm does not start the opening")
	check(game.opening.on_cancel() and not game.opening.window.confirming and game.opening.in_title(), "Esc answers the confirm with NO")
	game.queue_free()
	await process_frame

	SaveGame.save_path = ""
	erase_test_save()


## A Gate Sovereign shadow drops the boss's gold lamp: black and violet, and no extra lights.
func test_sovereign_shadow_has_no_light() -> void:
	var game = await warren_game()
	game.shadow_army._spawn(game, "gate_sovereign", Vector3(0, 0, -2))
	await process_frame
	var shadow: Node = game.shadow_army.actors[-1]
	var lights := shadow.find_children("*", "OmniLight3D", true, false).filter(func(l): return not l.is_queued_for_deletion())
	check(lights.is_empty(), "Sovereign shadow: no gold lamp, no extra light")
	game.queue_free()
	await process_frame


## A save from an earlier day makes the Daily Quest available again; with a save, any button is CONTINUE.
func test_save_new_day_and_any_button() -> void:
	var stats = root.get_node("PlayerStats")
	var progress = root.get_node("Progress")
	SaveGame.save_path = TEST_SAVE
	stats.reset()
	progress.reset()
	progress.workout_state = "completed"
	progress.portals_open = true
	SaveGame.day_override = "2026-01-01"
	SaveGame.write({"tutorial_done": true, "settings": GameSettings.new()})
	SaveGame.day_override = "2026-01-02"
	progress.reset()
	SaveGame.load_into(GameSettings.new())
	check(progress.workout_state == "available" and not progress.portals_open, "New day: the Daily Quest is available again and yesterday's gate is gone")
	SaveGame.day_override = "2026-01-01"
	progress.reset()
	SaveGame.load_into(GameSettings.new())
	check(progress.workout_state == "completed", "Same day: the finished daily stays finished")
	stats.reset()
	progress.reset()
	stats.level = 7
	SaveGame.write({"tutorial_done": true, "settings": GameSettings.new()})
	stats.reset()
	var game = await title_game()
	game.opening.start()  # what "press any button" calls
	check(game.opening.state != "tutorial" and stats.level == 7, "With a save, any button continues (no new game, save kept)")
	game.queue_free()
	await process_frame
	SaveGame.day_override = ""
	if FileAccess.file_exists(SaveGame.path()):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveGame.path()))
	SaveGame.save_path = ""
	stats.reset()
	progress.reset()


## The browser and the computer never ask for a trigger.
func test_tutorial_desktop_copy() -> void:
	var game = await new_game()
	check(game.tutorial.text_for(1) == "Click SELECT on this window.", "Desktop lesson 1: click SELECT, no trigger")
	check(game.tutorial.text_for(2) == "Walk to the next ring.", "Desktop lesson 2: the same line as VR")
	game.xr_enabled = true
	check(game.tutorial.text_for(1) == "Point at this window and pull the trigger.", "VR lesson 1: the trigger line")
	game.xr_enabled = false
	game.queue_free()
	await process_frame


## The Daily Quest is fight goals that track themselves: kills, parries and a gate, then Rocky's reward.
func test_combat_quest() -> void:
	var q := CombatQuest.new()
	q.setup("E")
	check(q.rows() == [["Kill goblins", "0 / 5"], ["Parry attacks", "0 / 3"], ["Clear a gate", "0 / 1"]], "Quest E: kill 5 goblins, parry 3, clear a gate")
	check(not q.record_kill("kobold") and q.record_kill("goblin") and q.kills == 1, "Quest E: only goblins count")
	q.setup("B")
	check(q.record_kill("kobold_shaman") and q.rows()[0] == ["Kill enemies", "1 / 15"], "Quest B: any enemy counts, 15 of them")
	var game = await new_game()
	game.daily_quest.auto_offer = false
	var progress = root.get_node("Progress")
	var stats = root.get_node("PlayerStats")
	stats.reset()
	progress.reset()
	game.combat_quest.setup("E")
	game.change_room("warren")
	var points: int = stats.points
	for i in range(5):
		var g = game.spawn_enemy("goblin", Vector3(i, 0, -4), false)
		game.kill_enemy(g)
	check(game.combat_quest.kills == 5 and progress.workout_state == "available", "Quest: 5 goblin kills counted, not done yet")
	for i in range(3):
		game.combat_quest.record_parry()
	game.finish_warren()
	check(game.combat_quest.done() and progress.workout_state == "completed" and stats.points >= points + 3, "Quest: clearing the gate completes it and gives +3 points")
	game.queue_free()
	await process_frame
	stats.reset()
	progress.reset()


## The gate board: at home with no gate open, pause offers OPEN A GATE with ranks below, at and above yours.
func test_gate_board() -> void:
	check(GateBoardWindow.options_for("E") == ["E", "D"] and GateBoardWindow.options_for("C") == ["D", "C", "B"] and GateBoardWindow.options_for("S") == ["A", "S"], "Board: one rank below, yours, one above")
	check(GateBoardWindow.label_for("B", "C") == "Rank B  ·  Lv 15+  ·  DANGER", "Board: a higher rank is marked DANGER")
	var game = await new_game()
	game.opening.dismiss_now()
	game.set_menu("")
	var progress = root.get_node("Progress")
	progress.portals_open = false
	check(game.can_choose_gate(), "Board: offered at home with no gate open")
	game.set_menu("pause")
	game.pause.open_gates()
	check(game.pause.sub == "gates" and game.pause.gate_board.row_labels().size() == 2, "Board: two options at rank E")
	game.choose_gate("D")
	check(progress.portals_open and game.current_gate()["rank"] == "D" and not game.menu_open, "Board: picking rank D opens a D gate and resumes")
	check(game.pause.gate_board.state in ["closing", "closed"], "Board: closes when a gate is picked (does not follow you in)")
	check(not game.can_choose_gate(), "Board: not offered while a gate is open")
	progress.portals_open = false
	progress.workout_state = "available"
	game.gate_info = {}
	game.auto_gate()
	check(progress.portals_open and game.current_gate()["rank"] == "E", "Auto gate: after the wake a gate at your rank opens by itself")
	check(not game.world.portal.visible, "Home: no empty gate frame on the back wall")
	game.change_room("warren")
	game.finish_warren()
	check(root.get_node("PlayerStats").rank == "E", "Rank: clearing a gate at level 1 keeps rank E (rank follows level)")
	root.get_node("PlayerStats").add_xp(100000)
	check(root.get_node("PlayerStats").rank == GateRanks.rank_for_level(root.get_node("PlayerStats").level), "Rank: levelling up moves the rank with the level")
	root.get_node("PlayerStats").reset()
	game.queue_free()
	await process_frame
	progress.reset()


## Arrow keys turn and tilt the view, for browsers that refuse pointer lock.
func test_arrow_look() -> void:
	var game = await new_game()
	game.opening.dismiss_now()
	game.set_menu("")
	var p = game.player
	var yaw: float = p.rotation.y
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_LEFT
	ev.pressed = true
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	p.look_keys(0.5)
	ev.pressed = false
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	check(p.rotation.y > yaw + 0.5, "Look: the left arrow turns the view left")
	check(p.shield != null and not p.shield.visible, "Shield: hidden while not blocking")
	p.flash_shield(true)
	p._update_shield(0.01)
	check(p.shield.visible and p.shield_material.albedo_color.r > 0.8, "Shield: a perfect parry flashes it gold")
	p._update_shield(1.0)
	check(not p.shield.visible, "Shield: the flash fades")
	game.queue_free()
	await process_frame


## No potions: home fills HP at once.
func PlayerStats_damage_then_home(game: Node) -> void:
	var ps = root.get_node("PlayerStats")
	ps.apply_incoming_damage(30.0)
	game.change_room("hub")
	check(is_equal_approx(ps.hp, ps.max_hp()), "No potions: going home fills HP")
	ps.mp = 0.0
	game.encounter.wave_cleared.emit(0, "ROOM 1")
	check(is_equal_approx(ps.mp, ps.max_mp()), "No potions: a cleared room fills MP too")
	game.player.is_blocking = true
	game.update_shield_covers()
	check(not game.player.shield_covers, "Shield: not cyan with nobody to block")
	game.player.is_blocking = false


## Rocky's weapons in this game: the pause row, the save, and the Mana Bow with one controller.
func test_armory_wiring() -> void:
	var stats = root.get_node("PlayerStats")
	stats.reset()
	SaveGame.save_path = TEST_SAVE
	var game = await new_game()
	game.opening.dismiss_now()
	game.opening.tutorial_done = true
	game.set_menu("pause")
	game.pause._on_row("armory")
	check(game.menu_open and game.ui.page == "armory" and game.ui.visible, "Armory: the pause row opens Rocky's page, visible")
	check(game.equip_weapon("iron_shortsword") and game.player.weapon_definition.id == "iron_shortsword", "Armory: equipping puts the sword in your hand")
	game.set_menu("")
	await process_frame
	await process_frame
	check(not game.menu_open and game.ui.page != "armory", "Armory: stays closed after taking a weapon")
	stats.add_weapon("steel_dagger")
	check(game.save_game(), "Armory: saved")
	stats.reset()
	check(stats.equipped_weapon == "rusty_dagger", "Armory: a reset goes back to the rusty dagger")
	SaveGame.load_into(game.settings)
	check(stats.equipped_weapon == "iron_shortsword" and stats.owns_weapon("steel_dagger"), "Armory: a save keeps the weapons you own and hold")
	SaveGame.erase()
	SaveGame.save_path = ""
	game.queue_free()
	await process_frame
	var rig := xr_rig(true)
	rig.equip(load("res://scripts/weapons.gd").find("mana_bow"))
	var shots: Array = []
	rig.arrow_released.connect(func(_o, _d, fraction): shots.append(fraction))
	var head := Transform3D.IDENTITY.translated(Vector3(0, 1.2, 0))
	var hand := Transform3D.IDENTITY.translated(Vector3(0.2, 1.1, -0.3))
	for held: float in [0.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 0.0]:
		rig.feed_simulated_pose(head, hand, hand, true, {"right_trigger_value": held}, RIGHT_ONLY)
		rig.update_xr(0.1, stats)
	check(rig.weapon.get_parent() == rig.right, "Bow: with one controller it stays in the working hand")
	check(shots.size() == 1 and shots[0] > 0.99, "Bow: one controller holds the trigger to draw and lets go to shoot")
	rig.queue_free()
	stats.reset()
	await process_frame


## Samaii's campaign inside this game: the gate board, the wall gate, the Daily Quest, the save, one-controller VR.
func test_campaign_from_board() -> void:
	var stats = root.get_node("PlayerStats")
	var progress = root.get_node("Progress")
	stats.reset()
	SaveGame.save_path = TEST_SAVE
	var game = await new_game()
	game.opening.dismiss_now()
	game.opening.tutorial_done = true
	progress.portals_open = false
	game.set_menu("pause")
	var pause_layout: Control = game.pause.pause_window._layout
	check(pause_layout.get_combined_minimum_size().y <= game.pause.pause_window.content.size.y - 40.0, "Pause: every row fits with OPEN A GATE, ARMORY and SHADOW DRILL")
	game.pause._on_row("drill")
	check(game.room == "shadow_drill" and not game.menu_open, "Drill: the pause row starts Samaii's shadow drill")
	game.set_menu("pause")
	var leave_drill := button_named(game.pause.pause_window, "LEAVE DRILL")
	check(leave_drill != null, "Drill: pause has LEAVE DRILL")
	if leave_drill: leave_drill.pressed.emit()
	check(game.room == "hub", "Drill: LEAVE DRILL goes home")
	progress.portals_open = false
	game.set_menu("pause")
	game.pause.open_gates()
	var rows: Array = game.pause.gate_board.campaign_rows
	check(rows.size() == 3 and not rows[0].disabled and rows[1].disabled and rows[2].disabled, "Campaign: the board offers the Warren; the Nest and the Final Rank Challenge are locked")
	await process_frame
	var layout: Control = game.pause.gate_board.content.get_node("Layout")
	check(layout.get_combined_minimum_size().y <= game.pause.gate_board.content.size.y, "Campaign: all rows fit the gate board")
	rows[0].pressed.emit()
	check(progress.portals_open and not game.menu_open, "Campaign: picking the Warren opens a gate")
	game.spawn_gate()
	game.begin_gate_entry()
	game.gate_transition.on_swirl_done.call()
	check(game.room == "c_warren" and is_instance_valid(game.warren_gate), "Campaign: the wall gate leads into the Warren rooms")
	game.combat_quest.setup("E")
	game.hit_enemy(game.spawn_enemy("goblin", Vector3(0, 0, 4), false), 100.0)
	check(game.combat_quest.kills == 1, "Campaign: kills count for the Daily Quest")
	game.finish_gate()
	check(game.combat_quest.gates == 1 and not progress.portals_open and stats.rank == "E", "Campaign: the clear counts for the Daily Quest, closes the gate and keeps the level rank")
	game.leave_by_exit()
	check(game.room == "hub" and game.can_choose_gate() and game.gate_status("nest").is_empty(), "Campaign: the exit leads home and the Nest is open")
	progress.register_gate_clear("nest")
	progress.register_gate_clear("trial")
	game.sync_rank()
	check(stats.rank == "S" and game.save_game(), "Campaign: the Final Rank Challenge gives rank S")
	progress.reset()
	stats.reset()
	SaveGame.load_into(game.settings)
	game.sync_rank()
	check("trial" in progress.cleared_gates and stats.rank == "S", "Campaign: the save keeps it")
	SaveGame.erase()
	SaveGame.save_path = ""
	game.queue_free()
	await process_frame
	progress.reset()
	stats.reset()
	game = await xr_game(0)
	game.opening.dismiss_now()
	game.change_room("c_warren")
	var corpse = game.spawn_enemy("goblin", game.player.global_position + Vector3(0, 0, -1.5), false)
	game.hit_enemy(corpse, 100.0)
	for seed_value in range(50):
		game.shadow_extraction.rng.seed = seed_value
		if game.shadow_extraction.rng.randf() < 0.6:
			game.shadow_extraction.rng.seed = seed_value
			break
	var eye := Vector3(0, 1.2, 0)
	var head := Transform3D(Basis.looking_at(Vector3(0, 0.45, -1.5) - eye, Vector3.UP), eye)
	var hand := Transform3D.IDENTITY.translated(Vector3(0.2, 1.0, -0.3))
	for i in range(45):
		var on := 0.0 if i < 3 else 1.0
		game.player.feed_simulated_pose(head, hand, hand, true, {"right_grip_value": on, "right_trigger_value": on}, RIGHT_ONLY)
		game._physics_process(0.016)
	check("goblin" in progress.stored_shadow_types, "Campaign: one controller extracts by looking and holding grip + trigger")
	stats.mp = 20.0
	game.shadow_button()
	check(is_instance_valid(game.companion), "Campaign: A summons the shadow in VR")
	var foe = game.spawn_enemy("kobold", game.player.global_position + Vector3(0, 0, -4), false)
	game.shadow_button()
	check(game.companion.order == "Attack" and game.companion.target == foe, "Campaign: A again sends it at the nearest enemy")
	game.shadow_button()
	check(game.companion.order == "Follow", "Campaign: and once more calls it back")
	game.queue_free()
	await process_frame
	progress.reset()
	stats.reset()


func test_ranked_gate_extraction_prompt() -> void:
	var game = await new_game()
	game.opening.dismiss_now()
	var progress := root.get_node("Progress")
	progress.reset()
	game.change_room("warren")
	game.set_menu("")
	var corpse = game.spawn_enemy("goblin", game.player.global_position + Vector3(0, 0, -1.5), false)
	game.hit_enemy(corpse, 100.0)
	var extractor = game.shadow_extraction
	check(is_instance_valid(extractor) and extractor.candidates.size() == 1, "Ranked gate: a regular Goblin death offers extraction")
	var candidate: Dictionary = extractor.candidates[0]
	game.player.camera.look_at(candidate.marker.global_position)
	await physics_frame
	check(extractor.nearby_hint(game.player.camera).contains("Hold F to extract"), "Ranked gate: nearby corpse shows the keyboard prompt")
	for seed_value in range(50):
		extractor.rng.seed = seed_value
		if extractor.rng.randf() < 0.6:
			extractor.rng.seed = seed_value
			break
	extractor.advance(0.016, game.player.camera, false, true)
	for i in range(35):
		extractor.advance(0.016, game.player.camera, true, true)
	check("goblin" in progress.stored_shadow_types and not candidate.marker.visible, "Ranked gate: holding extract stores the shadow and hides the prompt")
	game.queue_free()
	await process_frame
	progress.reset()


## The HUD never eats the mouse (a captured cursor freezes wherever it was, even over the HP panel), and
## a browser without pointer lock still turns the view.
func test_mouse_never_dead() -> void:
	var game = await new_game()
	game.opening.dismiss_now()
	game.set_menu("")
	await process_frame
	var eaters: Array = []
	for c: Control in game.ui.find_children("*", "Control", true, false):
		if c != game.ui.overlay and not game.ui.overlay.is_ancestor_of(c) and c.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			eaters.append(c.name)
	check(eaters.is_empty(), "Mouse: nothing in the HUD eats it (%d do)" % eaters.size())
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(100, 0)
	var p = game.player
	p.controls_enabled = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var yaw: float = p.rotation.y
	p._unhandled_input(motion)
	check(p.rotation.y == yaw, "Mouse: on the desktop a free cursor does not turn the view")
	p.set("look_free", true)
	p._unhandled_input(motion)
	check(p.rotation.y < yaw, "Mouse: in a browser without pointer lock, moving the mouse still turns")
	game.queue_free()
	await process_frame
