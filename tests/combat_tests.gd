extends SceneTree
## Rickey's combat and enemy checks (GDD 2.1 and 2.2). Run headless:
##   godot --headless --xr-mode off --script res://tests/combat_tests.gd
## Prints "COMBAT TESTS: N checks, M failures" and exits nonzero on failure.

const Rules = preload("res://scripts/models/combat_rules.gd")
const Encounter = preload("res://scripts/models/encounter.gd")
const Weapons = preload("res://scripts/weapons.gd")
const TICK := 1.0 / 72.0

var checks := 0
var failures: Array[String] = []


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
		print("FAIL: ", label)


func _initialize() -> void:
	test_damage()
	test_attacks()
	test_enemy_rules()
	test_encounter()
	test_goblin_chief()
	test_gate_ranks()
	test_boss_patterns()
	await test_rank_enemies()
	await test_scene()
	await test_warren_recap()
	await test_shadow_companion()
	await test_shadow_drill()
	await test_warren_rooms()
	await test_campaign()
	await test_forgiving_aim()
	test_weapons()
	await test_weapon_damage()
	await test_vr_swings()
	await test_vr_extraction()
	await test_vr_extraction("kobold")
	await test_vr_extraction("spitter")
	await test_enemy_weapon_follows_club()
	await test_weapon_points_along_aim()
	await test_vr_bow()
	await test_desktop_bow()
	print("COMBAT TESTS: %d checks, %d failures" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func test_damage() -> void:
	check(Rules.damage(10, 1.0, 1.0, "torso", false, 0) == 10, "Light torso hit with the Rusty Dagger is 10")
	check(Rules.damage(10, 1.2, 1.0, "torso", false, 0) == 12, "Heavy swing is x1.2")
	check(Rules.damage(10, 1.0, 1.0, "head", false, 0) == 20, "Head is x2")
	check(Rules.damage(10, 1.0, 1.0, "limb", false, 0) == 6, "Limb is x0.6")
	check(Rules.damage(10, 1.0, 1.0, "weak_point", false, 0) == 25, "Boss weak point is x2.5")
	check(Rules.damage(10, 1.0, 1.0, "torso", true, 0) == 15, "Crit is x1.5")
	check(Rules.damage(10, 1.0, 1.1, "torso", false, 0) == 11, "Strength 15 adds 10%")
	check(Rules.damage(10, 1.0, 1.0, "limb", false, 3) == 3, "Armor is subtracted after multipliers")
	check(Rules.damage(10, 0.2, 1.0, "limb", false, 3) == 0, "Damage never goes below 0")
	check(Rules.damage(14, 1.2, 1.0, "head", true, 0) == 50, "Steel Dagger heavy head crit: 14 x 1.2 x 2 x 1.5 = 50")


func test_attacks() -> void:
	check(is_equal_approx(Rules.attack_length(false), 0.45), "Light attack lasts 0.45 s")
	check(is_equal_approx(Rules.attack_length(true), 0.6), "Heavy attack lasts 0.6 s")
	check(not Rules.attack_active(false, 0.05), "Light attack is not active during its 0.1 s wind-up")
	check(Rules.attack_active(false, 0.2), "Light attack is active at 0.2 s")
	check(not Rules.attack_active(false, 0.3), "Light attack is no longer active at 0.3 s")
	check(Rules.attack_active(true, 0.28), "Heavy attack is still active at 0.28 s")
	check(is_equal_approx(Rules.vr_swing(1.5), 0.0), "VR swing is 0 at 1.5 m/s")
	check(is_equal_approx(Rules.vr_swing(5.0), 1.0), "VR swing is 1 at 5 m/s")
	check(is_equal_approx(Rules.vr_swing(20.0), 1.2), "VR swing caps at 1.2")
	check(Rules.zone_for_height(1.2, 1.3) == "head", "Top fifth of the body is the head")
	check(Rules.zone_for_height(0.8, 1.3) == "torso", "Middle of the body is the torso")
	check(Rules.zone_for_height(0.3, 1.3) == "limb", "Low hits are limbs")


func test_enemy_rules() -> void:
	check(Rules.staggers(10, 40, false), "A Goblin staggers at 10 damage (25% of 40)")
	check(not Rules.staggers(9, 40, false), "9 damage does not stagger a Goblin")
	check(not Rules.staggers(200, 300, true), "Bosses never stagger")
	check(is_equal_approx(Rules.windup_time(1.0, 300, 300, true), 1.0), "Chieftain winds up for 1.0 s at full HP")
	check(is_equal_approx(Rules.windup_time(1.0, 150, 300, true), 0.7), "Chieftain winds up for 0.7 s at half HP")
	check(is_equal_approx(Rules.windup_time(0.8, 10, 40, false), 0.8), "Regular enemies never speed up")
	check(Rules.kill_xp(25, "E") == 25, "A Goblin is worth 25 XP in a rank E gate")
	check(Rules.kill_xp(30, "D") == 90, "Rank D gates triple XP")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var health := 0
	var mana := 0
	for i in range(2000):
		for kind in Rules.roll_drops(rng, false):
			if kind == "health":
				health += 1
			else:
				mana += 1
	check(health > 330 and health < 470, "About 20%% of regular enemies drop a health potion (%d / 2000)" % health)
	check(mana > 140 and mana < 260, "About 10%% drop a mana potion (%d / 2000)" % mana)
	check(Rules.roll_drops(rng, true) == ["health", "health"], "Bosses drop 2 health potions")


func test_encounter() -> void:
	var e := Encounter.new()
	var spawned: Array[String] = []
	var cleared_waves: Array[int] = []
	var done := [false]
	e.spawn_requested.connect(func(t: String, _slot: int): spawned.append(t))
	e.wave_cleared.connect(func(i: int, _title: String): cleared_waves.append(i))
	e.cleared.connect(func(): done[0] = true)
	e.start(Encounter.WARREN)
	e.advance(Encounter.WAVE_PAUSE - 0.1)
	check(spawned.is_empty(), "Nothing spawns during the pause before a room")
	e.advance(0.2)
	check(spawned == ["kobold"], "Room 1 starts with its first Kobold")
	e.advance(Encounter.SPAWN_GAP * 0.5)
	check(spawned.size() == 1, "Enemies come one at a time")
	for i in range(6):
		e.advance(Encounter.SPAWN_GAP)
	check(spawned == ["kobold", "kobold", "kobold", "goblin"], "Room 1 is 3 Kobolds and 1 Goblin")
	for i in range(4):
		e.enemy_removed()
	e.advance(0.01)
	check(cleared_waves == [0], "Killing all of Room 1 clears it")
	for i in range(20):
		e.advance(Encounter.SPAWN_GAP + 0.01)
	check(spawned.size() == 9, "Room 2 sends its 5 enemies")
	check(spawned.slice(4) == ["goblin", "goblin", "goblin", "kobold", "kobold"], "Room 2 is 3 Goblins and 2 Kobolds")
	for i in range(5):
		e.enemy_removed()
	e.advance(0.01)
	for i in range(4):
		e.advance(Encounter.SPAWN_GAP)
	check(spawned.back() == "chieftain", "The boss room is the Goblin Chieftain")
	e.add_reinforcements(["kobold", "kobold"])
	e.advance(0.3)
	e.advance(Encounter.SPAWN_GAP)
	check(spawned.slice(-2) == ["kobold", "kobold"], "The Chieftain's 2 Kobolds join the fight")
	for i in range(3):
		e.enemy_removed()
	e.advance(0.01)
	check(done[0] and not e.running, "Killing the boss and its Kobolds clears the gate")
	var cap := Encounter.new()
	var count := [0]
	cap.spawn_requested.connect(func(_t: String, _s: int): count[0] += 1)
	cap.start([{"title": "BIG", "enemies": ["goblin", "goblin", "goblin", "goblin", "goblin", "goblin", "goblin", "goblin"]}])
	for i in range(40):
		cap.advance(Encounter.SPAWN_GAP)
	check(count[0] == Encounter.MAX_ACTIVE and Encounter.MAX_ACTIVE == 8, "Never more than 8 active enemies")
	var big := Encounter.new()
	var spawned_big: Array[String] = []
	big.spawn_requested.connect(func(t: String, _s: int): spawned_big.append(t))
	var twelve: Array = []
	for i in range(12):
		twelve.append("goblin")
	big.start([{"title": "BIG", "enemies": twelve}])
	for i in range(60):
		big.advance(Encounter.SPAWN_GAP)
		check(big.active <= 8, "The active-enemy cap holds every frame (8)")
	check(spawned_big.size() == 8 and big.queue.size() == 4, "Past the cap, spawns wait in the queue (8 out, 4 queued)")
	big.enemy_removed()
	big.advance(Encounter.SPAWN_GAP)
	check(spawned_big.size() == 9 and big.active == 8, "A death lets the next queued enemy in")


func test_goblin_chief() -> void:
	var chief: Resource = load("res://resources/enemies/goblin_chief.tres")
	var goblin: Resource = load("res://resources/enemies/goblin.tres")
	check(chief.display_name == "GOBLIN CHIEF" and chief.boss, "The Goblin Chief is a boss named GOBLIN CHIEF")
	check(is_equal_approx(chief.health, goblin.health * 6.0), "The Goblin Chief has six times a goblin's HP")
	check(is_equal_approx(chief.windup, 0.9), "The Goblin Chief's heavy attack winds up for 0.9 s")
	check(Rules.windup_time(chief.windup, chief.health, chief.health, true) == 0.9, "At full health the wind-up is 0.9 s")
	check(not Rules.staggers(chief.health * 0.5, chief.health, true), "The Goblin Chief does not stagger")
	var run := GateRun.new()
	var spawned: Array[String] = []
	var done := [false, 0]
	run.spawn_requested.connect(func(t: String, _s: int): spawned.append(t))
	run.boss_spawned.connect(func(): done[1] += 1)
	run.finished.connect(func(): done[0] = true)
	run.start()
	for i in range(400):
		run.advance(0.4)
		run.encounter.active = 0 if spawned.size() < 10 else run.encounter.active
	check(spawned.size() == 10 and spawned.back() == "goblin_chief" and done[1] == 1, "The run sends 9 enemies, then the chief once")
	check(not done[0], "The run is not over while the chief lives")
	run.encounter.enemy_removed()
	run.advance(0.01)
	check(done[0] and not run.running, "The chief's death finishes the run")
	var left := GateRun.new()
	var fin := [false]
	left.finished.connect(func(): fin[0] = true)
	left.start()
	left.stop()
	left.advance(60.0)
	check(not fin[0] and not left.running, "Stopping a run mid-way never finishes it")
	run.free()
	left.free()


func test_scene() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	game.set_menu("")
	root.get_node("Progress").portals_open = true
	game.change_room("warren")
	check(game.room == "warren" and game.encounter.running, "Entering the Warren starts its encounter")
	game.encounter.advance(Encounter.WAVE_PAUSE + 0.1)
	check(game.enemies.size() == 1, "The first enemy appears in the Warren")
	var enemy = game.enemies[0]
	var xp_before: int = root.get_node("PlayerStats").xp
	game.hit_enemy(enemy, 10.0, enemy.global_position + Vector3(0, enemy.body_height * 0.6, 0))
	check(enemy.state == "dying" and not game.enemies.has(enemy), "A killing blow starts the death and frees the slot")
	check(root.get_node("PlayerStats").xp == xp_before + 15 or root.get_node("PlayerStats").level > 1, "A Kobold kill gives 15 XP in a rank E gate")
	check(game.encounter.active == 0, "The encounter counts the kill")
	game.change_room("hub")
	check(not game.encounter.running, "Leaving the Warren stops its encounter")
	game.queue_free()
	await process_frame


func test_warren_recap() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	var progress = root.get_node("Progress")
	var stats = root.get_node("PlayerStats")
	progress.reset()
	stats.reset()
	game.change_room("c_warren")
	check(game.warren_recap.text == "Defeat the Goblin Chieftain", "Warren shows its objective on entry")
	game.finish_gate()
	check(game.warren_recap.text.contains("Hunter rank E") and game.warren_recap.text.contains("Exit portal open"), "Recap reports player rank and the open exit")
	check(game.warren_recap.text.contains("Steel Dagger") and game.warren_recap.text.contains("Knight's Longsword"), "First recap names both earned weapons")
	var first_rewards: Array[String] = stats.owned_weapons.duplicate()
	game.change_room("hub")
	check(not game.warren_recap.visible, "Hub hides the Warren recap")
	game.change_room("c_warren")
	game.finish_gate()
	check(stats.owned_weapons == first_rewards and progress.cleared_gates == ["warren"], "Replay keeps the first clear rewards without granting them again")
	check(not game.warren_recap.text.contains("Armory unlocked"), "Replay recap shows only newly earned rewards")
	game.queue_free()
	await process_frame


func test_shadow_companion() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	var progress = root.get_node("Progress")
	var stats = root.get_node("PlayerStats")
	progress.reset()
	stats.reset()
	game.change_room("c_warren")
	check(not game.summon_shadow() and stats.mp == 20, "Empty storage cannot charge MP")
	var extractor = game.shadow_extraction
	for type in ["goblin", "kobold", "kobold"]:
		var corpse = game.spawn_enemy(type, Vector3(0, 0, 5.5), false)
		game.hit_enemy(corpse, 10.0)
	var goblin: Dictionary = extractor.candidates[0]
	var kobold: Dictionary = extractor.candidates[1]
	var expired: Dictionary = extractor.candidates[2]
	expired.timer.time_left = 0.0
	extractor._prune_candidates()
	check(extractor.candidates.size() == 2 and not expired.marker.visible, "One corpse can expire independently")
	var probe := RandomNumberGenerator.new()
	for seed_value in range(100):
		probe.seed = seed_value
		if probe.randf() >= 0.60 and probe.randf() < 0.60 and probe.randf() < 0.60:
			extractor.rng.seed = seed_value
			break
	extractor._attempt(goblin)
	check(goblin.attempts == 1 and kobold.attempts == 0, "An attempt affects only its own corpse")
	extractor._attempt(goblin)
	extractor._prune_candidates()
	check(progress.stored_shadow_types == ["goblin"] and extractor.candidates == [kobold], "Storing Goblin leaves Kobold eligible")
	extractor._attempt(kobold)
	progress.register_stored_shadow_type("kobold")
	check(progress.stored_shadow_types == ["goblin", "kobold"], "Both types store once")
	game.handle_shadow_command("shadow_select")
	check(game.selected_shadow_type() == "kobold", "Cycling selects the stored Kobold")
	stats.mp = 9.0
	check(not game.summon_shadow() and stats.mp == 9.0, "Failed summon leaves MP alone")
	stats.mp = 20.0
	check(game.summon_shadow() and game.companion.enemy_type == "kobold" and stats.mp == 10.0, "Selected Kobold spawns for 10 MP")
	check(not game.summon_shadow() and stats.mp == 10.0, "Repeat summon cannot charge MP")
	game.handle_shadow_command("shadow_hold")
	game.player.camera.rotation.y = PI
	game.handle_shadow_command("shadow_attack")
	check(game.companion.order == "Hold", "A missed target preserves the previous order")
	var enemy = game.spawn_enemy("chieftain", Vector3(0, 0, 5.1), false)
	enemy.hp = 1
	game.encounter.active = 1
	await physics_frame
	stats.xp = 0
	var potions: int = stats.potions.health
	game.companion.set_order("Attack", enemy)
	check(is_instance_valid(game.companion.target_marker), "Attack marks the companion target")
	game.companion.advance(TICK, game.player)
	check(game.companion.target_marker == null and game.ui.shadow_notice.text.contains("Kobold Shadow defeated Goblin Chieftain"), "The kill clears the marker and attributes the strike")
	var kill_xp: int = stats.xp
	game.hit_enemy(enemy, 10.0)
	check(enemy.state == "dying" and kill_xp > 0 and stats.xp == kill_xp and game.encounter.active == 0, "Kobold hits from spear range and the kill counts once")
	check(stats.potions.health == potions, "No potions drop in this game")
	game.handle_shadow_command("shadow_regroup")
	check(game.companion.order == "Follow", "Regroup clears the attack order")
	var dismissed = game.companion
	game.change_room("hub")
	await process_frame
	check(not is_instance_valid(dismissed) and progress.stored_shadow_types.size() == 2, "Leaving dismisses the companion and keeps storage")
	game.change_room("c_warren")
	stats.mp = 20.0
	game.summon_shadow()
	game.on_death()
	await process_frame
	check(game.room == "hub" and not is_instance_valid(game.companion), "Death dismisses the active companion")
	game.queue_free()
	await process_frame


func test_shadow_drill() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	var stats = root.get_node("PlayerStats")
	var progress = root.get_node("Progress")
	stats.reset()
	progress.reset()
	progress.register_stored_shadow_type("spitter")
	stats.equip_weapon("mana_bow")
	stats.mp = 6.0
	var xp: int = stats.xp
	var points: int = stats.points
	var potions: Dictionary = stats.potions.duplicate()
	var types: Array[String] = progress.unlocked_types.duplicate()
	game.start_shadow_drill()
	check(game.room == "shadow_drill" and not game.player.weapon_is_bow, "Drill equips its own practice blade")
	game.hit_enemy(game.enemies[0], 99.0)
	game.shadow_extraction.candidates[0].timer.time_left = 0.0
	game.handle_intent("interact")
	check(game.enemies.size() == 1, "E respawns a practice target after expiration")
	game.hit_enemy(game.enemies[0], 99.0)
	var extractor = game.shadow_extraction
	extractor._attempt(extractor.candidates.back())
	game.simulate(TICK)
	game.handle_shadow_command("shadow_summon")
	check(not is_instance_valid(game.companion), "Drill requires selection before summon")
	game.handle_shadow_command("shadow_select")
	game.handle_shadow_command("shadow_summon")
	check(game.companion.enemy_type == "goblin" and game.shadow_drill.stats.mp == 10.0 and stats.mp == 6.0, "Drill charges only practice MP")
	var target = game.enemies[0]
	game.player.camera.look_at(target.global_position + Vector3.UP * 0.7)
	await physics_frame
	game.handle_shadow_command("shadow_attack")
	check(game.companion.target == target, "Drill uses the real attack command")
	game.companion.global_position = target.global_position + Vector3(0, 0, 1)
	game.simulate(TICK)
	game.handle_shadow_command("shadow_regroup")
	check(game.shadow_drill.step == game.ShadowDrill.Step.COMPLETE, "Drill requires a real hit and regroup")
	game.change_room("hub")
	check(game.player.weapon_is_bow and stats.mp == stats.max_mp() and stats.xp == xp and stats.points == points and stats.potions == potions and progress.stored_shadow_types == ["spitter"] and progress.unlocked_types == types, "Leaving drill preserves campaign equipment, MP, XP, loot and unlocks")
	game.queue_free()
	await process_frame


func test_warren_rooms() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	var stats = root.get_node("PlayerStats")
	var progress = root.get_node("Progress")
	progress.reset()
	stats.reset()
	game.change_room("c_warren")
	var gate = game.warren_gate
	game.simulate(TICK)
	check(gate.entered_wave == -1 and game.enemies.is_empty(), "Safe entrance does not start combat")
	check(is_instance_valid(gate.doors[1]) and is_instance_valid(gate.doors[2]) and is_instance_valid(gate.doors[3]), "Later doors are sealed")
	for wave in [0, 1]:
		game.player.place_at(Vector3(0, 0.05, 2.0 if wave == 0 else -8.0))
		game.simulate(TICK)
		check(gate.entered_wave == wave, "Crossing the doorway starts burrow %d" % (wave + 1))
		for i in range(8):
			if game.encounter.wave != wave: break
			game.encounter.advance(4.0)
			for enemy in game.enemies.duplicate():
				game.hit_enemy(enemy, 100.0)
		check(not is_instance_valid(gate.doors[wave + 1]), "Clearing the roster opens the next door")
	check(not gate.shortcut_open and is_instance_valid(gate.doors[3]), "Boss door and shortcut wait for antechamber entry")
	game.player.place_at(Vector3(0, 0.05, -18.0))
	game.simulate(TICK)
	check(gate.shortcut_open and gate.shortcuts[0].visible and not is_instance_valid(gate.doors[3]), "Antechamber unlocks both shortcut ends and the boss door")
	progress.register_stored_shadow_type("kobold")
	game.summon_shadow()
	game.handle_shadow_command("shadow_hold")
	game.player.place_at(gate.shortcuts[1].global_position + Vector3.UP * 0.05)
	for i in range(6):
		await physics_frame
		if game.player.global_position.z > 0.0: break
	check(game.player.global_position.z > 0.0 and game.companion.global_position.distance_to(game.player.global_position) < 1.0 and game.companion.order == "Follow", "Using the shortcut brings the companion and regroups it")
	game.change_room("hub")
	game.change_room("c_warren")
	check(game.warren_gate.entered_wave == -1 and not game.warren_gate.shortcut_open and is_instance_valid(game.warren_gate.doors[1]), "Re-entry resets doors, waves and shortcut")
	game.queue_free()
	await process_frame


func test_campaign() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	var progress = root.get_node("Progress")
	var stats = root.get_node("PlayerStats")
	progress.reset()
	stats.reset()
	game.set_menu("")
	var campaign = game.Campaign
	var extraction = game.ShadowExtraction
	var companion_rules = game.ShadowRules
	for gate_id: String in campaign.ORDER:
		for roster: Dictionary in campaign.GATES[gate_id].rosters:
			for type: String in roster.enemies:
				check(campaign.ELIGIBLE.has(type), "Campaign monster has explicit eligibility: " + type)
				if campaign.ELIGIBLE.get(type, false):
					check(extraction.PROFILES.has(type) and companion_rules.PROFILES.has(type) and type in companion_rules.TYPES, "Eligible monster has extraction and summon profiles: " + type)
				else:
					check(not extraction.PROFILES.has(type), "Excluded monster cannot be extracted: " + type)
	for type: String in campaign.ELIGIBLE:
		if campaign.ELIGIBLE[type]:
			check(extraction.PROFILES.has(type) and companion_rules.PROFILES.has(type), "Eligibility checklist is backed by both profiles: " + type)
	check(extraction.chance_for("spitter", "E") == 0.30 and extraction.chance_for("spitter", "D") == 0.60 and extraction.chance_for("spitter", "C") == 0.90, "Nest extraction odds follow relative rank")
	game.enter_gate("nest")
	check(game.room == "hub" and not game.gate_status("nest").is_empty(), "Fresh hub gates explain their locks")
	progress.start_workout()
	progress.complete_workout()
	check(game.gate_status("warren").is_empty() and not game.gate_status("trial").is_empty(), "Workout opens only the Warren")
	game.enter_gate("warren")
	progress.register_stored_shadow_type("kobold")
	game.finish_gate()
	var first_weapons: Array[String] = stats.owned_weapons.duplicate()
	game.leave_cleared_gate("warren")
	check(campaign.next_gate(progress) == "nest" and game.gate_status("nest").is_empty() and stats.rank == "E", "Warren clear unlocks the Nest; rank follows level")
	game.enter_gate("nest")
	check(game.selected_shadow_type() == "kobold" and game.encounter.waves[0].enemies.has("spitter"), "The stored Kobold carries to the new roster")
	stats.mp = 20
	check(game.summon_shadow(), "A Warren shadow can fight in the Nest")
	stats.apply_incoming_damage(9999)
	await process_frame
	check(game.room == "hub" and not is_instance_valid(game.companion) and "kobold" in progress.stored_shadow_types and stats.rank == "E", "Nest defeat resets the active run and keeps progress")
	game.enter_gate("nest")
	check(game.encounter.wave == 0 and not game.world.exit_portal.active, "Retry starts at the Nest entrance")
	progress.register_stored_shadow_type("spitter")
	game.handle_shadow_command("shadow_select")
	stats.mp = 20.0
	check(game.summon_shadow() and game.companion.enemy_type == "spitter", "A newly stored Nest monster can be summoned")
	var target = game.spawn_enemy("lizardman", Vector3(0, 0, 3.4), false)
	await physics_frame
	var original_hp: float = target.hp
	game.companion.set_order("Attack", target)
	game.companion.advance(TICK, game.player)
	check(target.hp < original_hp and game.companion.global_position.distance_to(target.global_position) > 3.5, "Spitter can strike beyond spear reach")
	game.finish_gate()
	game.leave_cleared_gate("nest")
	check(campaign.next_gate(progress) == "trial" and game.gate_status("trial").is_empty() and stats.rank == "E", "Kasaka clear unlocks the Final Rank Challenge")
	game.enter_gate("trial")
	game.finish_gate()
	check(stats.rank == "S" and game.world.exit_portal.active, "Trial clear awards S rank and opens an exit")
	game.leave_cleared_gate("trial")
	check(game.room == "hub" and game.ui.page == "victory", "Trial exit presents the victory screen")
	game.enter_gate("warren")
	game.finish_gate()
	check(stats.rank == "S" and stats.owned_weapons == first_weapons and progress.cleared_gates == ["warren", "nest", "trial"], "Replaying a gate preserves rank and first-clear rewards")
	game.queue_free()
	await process_frame


func test_forgiving_aim() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	game.set_menu("")
	game.change_room("c_warren")
	game.player.place_at(Vector3(0, 0.05, 2.0))
	var kobold = game.spawn_enemy("kobold", Vector3(0.2, 0, 0.9), false)
	await physics_frame
	await physics_frame
	var before: float = kobold.hp
	game.player.swing_heavy = false
	game.desktop_hit()
	check(kobold.hp < before, "A short Kobold right in front is hit while looking straight ahead")
	check(before - kobold.hp in [10.0, 15.0], "An assisted hit over its head counts as a torso hit (10, or 15 on a crit), not a head hit")
	var far = game.spawn_enemy("kobold", Vector3(2.5, 0, 0.0), false)
	var far_hp: float = far.hp
	game.desktop_hit()
	check(far.hp == far_hp, "An enemy well off the aim line is not hit")
	game.queue_free()
	await process_frame


func test_gate_ranks() -> void:
	var bands := {1: "E", 4: "E", 5: "D", 9: "D", 10: "C", 14: "C", 15: "B", 19: "B", 20: "A", 29: "A", 30: "S", 50: "S"}
	for level: int in bands:
		check(GateRanks.rank_for_level(level) == bands[level], "Level %d is a rank %s gate" % [level, bands[level]])
	var mult := {"E": 1.0, "D": 1.4, "C": 2.0, "B": 2.8, "A": 4.0, "S": 6.0}
	var xp := {"E": 1, "D": 3, "C": 6, "B": 10, "A": 16, "S": 25}
	var boss := {"E": "GOBLIN CHIEF", "D": "KOBOLD WARLORD", "C": "HOBGOBLIN CAPTAIN", "B": "SHAMAN ELDER", "A": "IRON WARDEN", "S": "GATE SOVEREIGN"}
	for rank: String in mult:
		check(is_equal_approx(GateRanks.multiplier(rank), mult[rank]), "Rank %s stats x%s" % [rank, mult[rank]])
		check(is_equal_approx(GateRanks.multiplier(rank, true), mult[rank] * 1.25), "A red rank %s gate adds x1.25" % rank)
		check(Rules.kill_xp(10, rank) == 10 * xp[rank] and GateRanks.xp_scale(rank) == xp[rank], "Rank %s kills give x%d XP" % [rank, xp[rank]])
		var waves := GateRanks.waves(rank)
		check(waves.size() == 3 and waves.back().enemies == [GateRanks.boss_id(rank)], "Rank %s: two rooms, then its boss" % rank)
		var def: Resource = load("res://resources/enemies/%s.tres" % GateRanks.boss_id(rank))
		check(def.display_name == boss[rank] and def.boss, "Rank %s boss is %s" % [rank, boss[rank]])
		for wave: Dictionary in waves:
			for kind: String in wave.enemies:
				check(ResourceLoader.exists("res://resources/enemies/%s.tres" % kind), "%s has an enemy resource" % kind)
	var kinds := func(rank: String) -> Array:
		var out: Array = []
		for room in GateRanks.waves(rank).slice(0, 2):
			for kind: String in room.enemies:
				if kind not in out: out.append(kind)
		out.sort()
		return out
	check(kinds.call("E") == ["goblin", "kobold"] and kinds.call("D") == ["goblin", "kobold"], "E and D: goblins and kobolds")
	check(kinds.call("C") == ["hobgoblin", "kobold"], "C: hobgoblins and kobolds")
	check(kinds.call("B") == ["hobgoblin", "kobold_shaman"], "B: hobgoblins and kobold shamans")
	check(kinds.call("A") == ["goblin", "hobgoblin", "kobold", "kobold_shaman"] and kinds.call("S") == kinds.call("A"), "A and S: all four kinds")
	check(GateRanks.waves("E")[0].enemies == ["kobold", "kobold", "kobold", "goblin"] and GateRanks.waves("E")[2].title == "BOSS / GOBLIN CHIEF", "Rank E keeps Rickey's rooms")
	check(GateRanks.waves("D")[2].title == "BOSS / KOBOLD WARLORD", "The boss room is titled after the boss")
	# Red gates: 20 % from rank C, never below
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var below := 0
	for i in range(200):
		if GateRanks.roll_red(rng, "E") or GateRanks.roll_red(rng, "D"): below += 1
	check(below == 0, "Ranks E and D are never red")
	rng.seed = 12345
	var reds := 0
	for i in range(1000):
		if GateRanks.roll_red(rng, "C"): reds += 1
	check(reds > 150 and reds < 250, "About 20 %% of rank C gates are red (%d of 1000)" % reds)
	rng.seed = 99
	var first := GateRanks.roll_red(rng, "S")
	rng.seed = 99
	check(first == (rng.randf() < 0.2), "The red roll is one randf against 0.2 (seeded)")
	check(GateRanks.RED_CHANCE == 0.2 and GateRanks.RED_NOTICE == "No exit until the gate is cleared.", "Red gate numbers and copy")
	check(is_equal_approx(GatePortal.SIZES["B"].x, 1.7) and is_equal_approx(GatePortal.SIZES["B"].y, 2.3), "Gate size B 1.7 x 2.3")
	check(is_equal_approx(GatePortal.SIZES["A"].x, 2.0) and is_equal_approx(GatePortal.SIZES["A"].y, 2.6), "Gate size A 2.0 x 2.6")
	check(is_equal_approx(GatePortal.SIZES["S"].x, 2.4) and is_equal_approx(GatePortal.SIZES["S"].y, 3.0), "Gate size S 2.4 x 3.0")
	check(GatePortal.RIM == Color("3FB8FF") and GatePortal.RED_RIM == Color("FF3A30"), "Rims: blue, and red #FF3A30")
	# a run per rank sends its roster and then its boss
	for rank: String in GateRanks.RANKS:
		var run := GateRun.new()
		run.rank = rank
		var out: Array[String] = []
		run.spawn_requested.connect(func(t: String, _s: int): out.append(t))
		run.start()
		var total := 0
		for wave: Dictionary in GateRanks.waves(rank):
			total += wave.enemies.size()
		for i in range(600):
			run.advance(0.4)
			run.encounter.active = 0 if out.size() < total else run.encounter.active
		check(out.size() == total and out.back() == GateRanks.boss_id(rank) and run.boss_id == GateRanks.boss_id(rank), "A rank %s run sends %d enemies, then its boss" % [rank, total - 1])
		run.free()


func test_boss_patterns() -> void:
	var one := func(id: String, phase := 1) -> Array: return AttackPatterns.sequence(id, phase)
	check(one.call("goblin_chief")[0].windup == 0.9, "Chief: one heavy swing, 0.9 s")
	var warlord: Array = one.call("kobold_warlord")
	check(warlord[0].kind == "thrust" and warlord[0].windup == 0.8, "Warlord: a spear thrust, 0.8 s")
	check(warlord[1].kind == "combo" and warlord[1].hits == 3 and warlord[1].windup == 0.5, "Warlord: then a 3-hit combo of 0.5 s wind-ups")
	var captain: Array = one.call("hobgoblin_captain")
	check(captain[1].kind == "slam" and captain[1].windup == 1.2 and captain[1].radius > 2.0, "Captain: a ground slam with a wide red ring, 1.2 s")
	var elder: Array = one.call("shaman_elder")
	check(elder[0].kind == "orb" and elder[0].orbs == 3 and elder[0].windup == 1.0 and elder[0].speed <= 2.5, "Elder: a volley of 3 slow orbs after 1.0 s")
	var warden: Array = one.call("iron_warden")
	check(warden[0].kind == "heavy" and warden[0].windup == 1.0, "Warden: a heavy swing, 1.0 s")
	check(load("res://resources/enemies/iron_warden.tres").armor == 6.0, "Warden: armoured (6 off every hit; a parry opens it fully)")
	var one_kinds: Array = one.call("gate_sovereign", 1).map(func(a): return a.kind)
	var two_kinds: Array = one.call("gate_sovereign", 2).map(func(a): return a.kind)
	check("slam" in one_kinds and "orb" in one_kinds and "slam" in two_kinds and "orb" in two_kinds, "Sovereign: both phases mix the slam and orbs")
	check(one.call("gate_sovereign", 2)[1].orbs == 3 and one.call("gate_sovereign", 1)[1].orbs == 1, "Sovereign: phase 2 fires orbs in threes")
	check(AttackPatterns.phase_for("gate_sovereign", 100, 200) == 2 and AttackPatterns.phase_for("gate_sovereign", 101, 200) == 1, "Sovereign: phase 2 below half HP")
	check(AttackPatterns.phase_for("iron_warden", 10, 200) == 1, "Only the Sovereign changes phase")
	for id in ["goblin_chief", "kobold_warlord", "hobgoblin_captain", "shaman_elder", "iron_warden", "kobold_shaman"]:
		for attack: Dictionary in one.call(id):
			check(attack.parry or attack.dodge, "%s %s can be parried or dodged" % [id, attack.kind])
	for phase in [1, 2]:
		for attack: Dictionary in one.call("gate_sovereign", phase):
			check(attack.parry or attack.dodge, "Sovereign %s can be parried or dodged" % attack.kind)
			if attack.kind == "orb":
				check(attack.dodge and attack.speed <= 2.6 and attack.windup >= 0.8, "Sovereign orbs are slow and telegraphed")
	check(is_equal_approx(AttackPatterns.ORB_HIT_RADIUS, 0.2) and AttackPatterns.ORB_HIT_RADIUS < 0.25, "An orb's hit radius is under the 0.25 m lean")
	for id in ["kobold_warlord", "hobgoblin_captain", "shaman_elder", "iron_warden", "gate_sovereign"]:
		var def: Resource = load("res://resources/enemies/%s.tres" % id)
		check(def.boss and def.reach >= 1.2 and def.reach <= 1.6, "%s closes to melee range before attacking (reach %.2f)" % [id, def.reach])


## The roster's kinds are real enemies with models, scaled and looked differently.
func test_rank_enemies() -> void:
	var Enemy = load("res://scripts/test_enemy.gd")
	var holder := Node3D.new()
	root.add_child(holder)
	await process_frame
	var goblin = Enemy.new()
	holder.add_child(goblin)
	goblin.setup(load("res://resources/enemies/goblin.tres"), false)
	var hob = Enemy.new()
	holder.add_child(hob)
	hob.setup(load("res://resources/enemies/hobgoblin.tres"), false)
	check(hob.model != null and is_equal_approx(hob.model.scale.x, goblin.model.scale.x * 1.3), "Hobgoblin: the goblin model at x1.3")
	var tint := _mesh_color(hob.model)
	var plain := _mesh_color(goblin.model)
	check(tint.r > tint.g and tint.r > tint.b and tint.r > plain.r * 0.4 and plain != tint, "Hobgoblin: dark red skin over the goblin's")
	var shaman = Enemy.new()
	holder.add_child(shaman)
	shaman.setup(load("res://resources/enemies/kobold_shaman.tres"), false)
	check(shaman.is_kobold_model() and _has_glow(shaman.model), "Kobold shaman: the kobold model with a blue glow")
	var warden = Enemy.new()
	holder.add_child(warden)
	warden.setup(load("res://resources/enemies/iron_warden.tres"), false)
	check(is_equal_approx(warden.model.scale.x, 2.0) and _any_metal(warden.model), "Iron Warden: goblin x2.0, grey metal")
	var sovereign = Enemy.new()
	holder.add_child(sovereign)
	sovereign.setup(load("res://resources/enemies/gate_sovereign.tres"), false)
	check(is_equal_approx(sovereign.model.scale.x, 2.4) and _has_glow(sovereign.model), "Gate Sovereign: goblin x2.4, black with gold")
	for pair in [["kobold_warlord", true], ["hobgoblin_captain", false], ["shaman_elder", true]]:
		var e = Enemy.new()
		holder.add_child(e)
		e.setup(load("res://resources/enemies/%s.tres" % pair[0]), false)
		check(e.is_kobold_model() == pair[1] and e.boss_bar != null, "%s: a model and an HP bar" % pair[0])
	# rank scaling touches this enemy only, not the shared resource
	var base_hp: float = load("res://resources/enemies/goblin.tres").health
	goblin.apply_rank(2.8)
	check(is_equal_approx(goblin.hp, base_hp * 2.8) and is_equal_approx(goblin.attack_damage(), 10.0 * 2.8), "Rank scaling: x2.8 HP and damage")
	check(is_equal_approx(load("res://resources/enemies/goblin.tres").health, base_hp), "Rank scaling leaves the resource alone")
	# a combo is three blows, a parry breaks it
	var lord = Enemy.new()
	holder.add_child(lord)
	lord.setup(load("res://resources/enemies/kobold_warlord.tres"), false)
	lord.begin_attack(0.0, 1.0, 1, Vector3(0, 0, 3))
	check(lord.attack.kind == "thrust" and absf(lord.impact_at - 0.8) < 0.001 and lord.combo_left == 0, "Warlord opens with the 0.8 s thrust")
	lord.recover(1.0)
	lord.begin_attack(2.0, 1.0, 2, Vector3(0, 0, 3))
	check(lord.attack.kind == "combo" and lord.combo_left == 2 and absf(lord.impact_at - 2.5) < 0.001, "Warlord's combo: 3 blows of 0.5 s")
	lord.recover(2.5)
	check(lord.combo_left == 2 and lord.ready_at < 2.5 + 0.5, "Between combo blows it recovers only briefly")
	lord.begin_attack(3.0, 1.0, 3, Vector3(0, 0, 3))
	check(lord.combo_left == 1 and lord.attack.kind == "combo", "The second blow of the combo")
	lord.recover(3.5, true)
	check(lord.combo_left == 0 and lord.is_stunned(3.5), "A parry breaks the combo and stuns")
	# the slam's ring is wider than a swing's
	var captain = Enemy.new()
	holder.add_child(captain)
	captain.setup(load("res://resources/enemies/hobgoblin_captain.tres"), false)
	captain.begin_attack(0.0, 1.0, 1, Vector3(0, 0, 3))
	var swing_scale: float = captain.ring.scale.x
	captain.recover(1.0)
	captain.begin_attack(2.0, 1.0, 2, Vector3(0, 0, 3))
	check(captain.attack.kind == "slam" and absf(captain.impact_at - 3.2) < 0.001 and captain.ring.scale.x > swing_scale * 1.4, "Captain's slam: 1.2 s wind-up and a wide red ring")
	check(captain.attack_reach() > 2.0, "The slam reaches 2.2 m")
	holder.queue_free()
	await process_frame


func _mesh_color(model: Node) -> Color:
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if String(mesh.name).ends_with("Eyes"): continue
		var m := mesh.get_active_material(0)
		if m is StandardMaterial3D: return (m as StandardMaterial3D).albedo_color
	return Color.BLACK


func _has_glow(model: Node) -> bool:
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var m := mesh.get_active_material(0)
		if m is StandardMaterial3D and (m as StandardMaterial3D).emission_enabled and not String(mesh.name).ends_with("Eyes"): return true
	return false


func _any_metal(model: Node) -> bool:
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var m := mesh.get_active_material(0)
		if m is StandardMaterial3D and (m as StandardMaterial3D).metallic > 0.5: return true
	return false
func test_weapons() -> void:
	var expected := {"rusty_dagger": 10.0, "iron_shortsword": 12.0, "steel_dagger": 14.0, "knight_longsword": 17.0, "mana_bow": 9.0}
	check(Weapons.IDS.size() == 5 and Weapons.all().size() == 5, "Five weapons in the Armory")
	for id: String in expected:
		var definition: Resource = Weapons.find(id)
		check(definition != null and definition.id == id and is_equal_approx(definition.base_damage, expected[id]), "Weapon resource %s has base %d" % [id, expected[id]])
		var model: Node3D = definition.scene.instantiate()
		var markers: Array = ["LimbTop", "LimbBottom", "StringRest", "ArrowRest"] if Weapons.is_bow(definition) else ["BladeBase", "Tip"]
		var has_all := true
		for marker: String in markers:
			has_all = has_all and model.get_node_or_null(marker) is Marker3D
		check(has_all, "%s scene has its %s markers" % [id, ", ".join(markers)])
		model.free()
	check(is_equal_approx(Weapons.find("steel_dagger").base_damage, Rules.STEEL_DAGGER) and is_equal_approx(Weapons.find("rusty_dagger").base_damage, Rules.RUSTY_DAGGER), "Dagger bases match the GDD numbers")
	check(Weapons.find("steel_dagger").strength_required == 12, "The Steel Dagger needs Strength 12")
	check(is_equal_approx(Weapons.find("rusty_dagger").desktop_reach, 2.2), "Daggers keep the GDD's 2.2 m keyboard ray")
	var dagger := Weapons.blade_length("rusty_dagger")
	var shortsword := Weapons.blade_length("iron_shortsword")
	var longsword := Weapons.blade_length("knight_longsword")
	check(dagger < shortsword and shortsword < longsword, "Blades get longer: dagger %.2f < shortsword %.2f < longsword %.2f m" % [dagger, shortsword, longsword])
	check(Weapons.find("nope") == null, "Unknown weapon ids are rejected")


func test_weapon_damage() -> void:
	var stats: Node = root.get_node("PlayerStats")
	stats.reset()
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	game.set_menu("")
	game.change_room("penalty")
	stats.add_weapon("knight_longsword")
	check(not stats.equip_weapon("knight_longsword") and stats.equipped_weapon == "rusty_dagger", "The longsword is refused below Strength 14")
	stats.stats.Strength = 14
	check(stats.equip_weapon("knight_longsword"), "Strength 14 equips the longsword")
	check(game.player.weapon_definition.id == "knight_longsword", "Equipping swaps the model in the player's hand")
	var goblin = game.spawn_enemy("goblin", Vector3(0, 0, -5), false)
	game.hit_enemy(goblin, 1.0, goblin.global_position + Vector3(0, goblin.body_height * 0.6, 0))
	# 17 x 1.08 (Strength 14) = 18.4 -> 18, or 28 on a crit.
	check(40.0 - goblin.hp in [18.0, 28.0], "A torso hit uses the equipped weapon's base (dealt %d)" % (40.0 - goblin.hp))
	stats.reset()
	check(game.player.weapon_definition.id == "rusty_dagger", "A session reset puts the Rusty Dagger back in hand")
	game.queue_free()
	await process_frame


## A main scene whose player is a simulated XR rig (no headset), in the Penalty Zone with no spawns.
func make_xr_game() -> Node:
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	game.set_menu("")
	game.remove_child(game.player)
	game.player.queue_free()
	var rig = load("res://scripts/player_rig.gd").new()
	rig.xr = true
	rig.simulated = true
	game.player = rig
	game.add_child(rig)
	rig.equip(root.get_node("PlayerStats").weapon())
	rig.arrow_released.connect(game.fire_arrow)
	game.ui.get_parent().remove_child(game.ui)
	game.xr_enabled = true
	game.setup_xr_ui()
	game.change_room("penalty")
	game.set_menu("")
	return game


## One 72 Hz tick with the right hand (grip pose, pointing forward) at `hand` in tracking space.
func swing_tick(game: Node, hand: Vector3, grip: float = 1.0) -> void:
	var head := Transform3D(Basis.IDENTITY, Vector3(0, 1.7, 0))
	var left := Transform3D(Basis.IDENTITY, Vector3(-0.3, 1.2, -0.2))
	game.player.feed_simulated_pose(head, left, Transform3D(Basis.IDENTITY, hand), true, {"right_grip_value": grip})
	game.now += TICK
	game.player.advance(TICK, root.get_node("PlayerStats"))
	game.update_xr_combat()


## Sweeps the hand sideways from x = start to x = end at `speed` m/s; returns how many hits landed.
func sweep(game: Node, enemy: Node, z: float, start: float, end: float, speed: float) -> int:
	var steps := ceili(absf(end - start) / (speed * TICK))
	var hits := 0
	var last: float = enemy.hp
	for i in range(steps + 1):
		swing_tick(game, Vector3(lerpf(start, end, float(i) / steps), 0.95, z))
		if enemy.hp < last:
			hits += 1
			last = enemy.hp
	return hits


func place_still(game: Node, enemy: Node, at: Vector3) -> void:
	enemy.global_position = at
	enemy.state = "recover"  # stands still and never attacks during the check
	enemy.ready_at = 1e9
	game.player.place_at(Vector3(0, 0.05, 0))


func test_vr_swings() -> void:
	var stats: Node = root.get_node("PlayerStats")
	stats.reset()
	var game = await make_xr_game()
	var rig = game.player
	check(stats.equip_weapon("iron_shortsword") and rig.weapon_definition.id == "iron_shortsword", "The shortsword goes into the VR right hand")
	var goblin = game.spawn_enemy("goblin", Vector3.ZERO, false)
	place_still(game, goblin, Vector3(0, 0, -0.9))
	await physics_frame
	# A fast sideways swing (6 m/s) through the Goblin: exactly one hit, at full swing strength.
	var hits := sweep(game, goblin, -0.35, 0.9, -0.9, 6.0)
	check(hits == 1, "One fast swing through a Goblin lands one hit (got %d)" % hits)
	# 12 x 1.2 (swing at 6 m/s) = 14.4 -> 14, or 22 on a crit.
	check(40.0 - goblin.hp in [14.0, 22.0], "A 6 m/s shortsword swing deals 14 (22 crit), dealt %d" % (40.0 - goblin.hp))
	check(not rig.haptic_log.is_empty() and rig.haptic_log[-1].hand == "right", "A hit buzzes the right controller")
	# Sawing back and forth inside the body: once per 0.25 s, not every frame.
	goblin.hp = 1000.0
	game.player.place_at(Vector3(0, 0.05, 0))
	var x := 0.3
	var direction := -1.0
	var count := 0
	var last: float = goblin.hp
	for i in range(30):
		x += direction * 6.0 * TICK
		if absf(x) >= 0.3:
			direction = -direction
		swing_tick(game, Vector3(x, 0.95, -0.35))
		if goblin.hp < last:
			count += 1
			last = goblin.hp
		if i == 13:
			check(count == 1, "Only one hit in the first 0.2 s of contact (got %d)" % count)
	check(count == 2, "A second hit lands once 0.25 s have passed (got %d in 0.42 s)" % count)
	# A slow sweep (1 m/s) never moves the blade 0.3 m in 0.25 s, so it does not count as a swing.
	game.player.place_at(Vector3(0, 0.05, 0))
	var before: float = goblin.hp
	sweep(game, goblin, -0.35, 0.9, -0.9, 1.0)
	check(goblin.hp == before, "A slow sweep through the body does not hit")
	# Walking (or a dash) carries a still blade through the body: no swing, no hit.
	game.player.place_at(Vector3(0.9, 0.05, 0))
	for i in range(30):
		game.player.global_position.x = 0.9 - i * 6.0 * TICK
		swing_tick(game, Vector3(0, 0.95, -0.35))
	check(goblin.hp == before and game.player.right_speed < 0.01, "Moving the body with a still hand does not swing the blade")
	# Reach: a Goblin 1.2 m ahead of the hand is out of a dagger's reach but inside a longsword's.
	place_still(game, goblin, Vector3(0, 0, -1.4))
	stats.equip_weapon("rusty_dagger")
	check(sweep(game, goblin, -0.2, 0.9, -0.9, 6.0) == 0, "The Rusty Dagger cannot reach a Goblin 1.2 m away")
	stats.add_weapon("knight_longsword")
	stats.stats.Strength = 14
	stats.equip_weapon("knight_longsword")
	game.player.place_at(Vector3(0, 0.05, 0))
	check(sweep(game, goblin, -0.2, 0.9, -0.9, 6.0) == 1, "The Knight's Longsword reaches the same Goblin")
	stats.reset()
	game.queue_free()
	await process_frame


func test_vr_extraction(type: String = "goblin") -> void:
	var progress = root.get_node("Progress")
	progress.reset()
	root.get_node("PlayerStats").reset()
	var game = await make_xr_game()
	game.change_room("c_warren")
	game.player.place_at(Vector3(0, 0.05, 0))
	var goblin = game.spawn_enemy(type, Vector3(-0.25, 0, -0.6), false)
	game.hit_enemy(goblin, 10.0)
	var extractor = game.shadow_extraction
	var probe := RandomNumberGenerator.new()
	for seed_value in range(20):
		probe.seed = seed_value
		if probe.randf() < extractor.chance_for(type, root.get_node("PlayerStats").rank):
			extractor.rng.seed = seed_value
			break
	var hand := Vector3(-0.25, 0.45, -0.6)
	extraction_tick(game, hand, 0.0, 0.0)
	extraction_tick(game, hand, 1.0, 0.0)
	extraction_tick(game, hand + Vector3.UP * 0.45, 1.0, 0.0)
	check(progress.stored_shadow_types.is_empty(), "Grip and lift alone do not extract a shadow")
	extraction_tick(game, hand, 1.0, 1.0)
	extraction_tick(game, hand + Vector3.UP * 0.2, 1.0, 1.0)
	check(progress.stored_shadow_types.is_empty(), "A short lift does not extract a shadow")
	extraction_tick(game, hand + Vector3.UP * 0.45, 1.0, 1.0)
	check(progress.stored_shadow_types == [type], "Left grip and trigger with a tracked lift store the " + type)
	game.queue_free()
	await process_frame


func extraction_tick(game: Node, hand: Vector3, grip: float, trigger: float) -> void:
	var head := Transform3D(Basis.IDENTITY, Vector3(0, 1.7, 0))
	var right := Transform3D(Basis.IDENTITY, Vector3(0.3, 1.2, -0.2))
	game.player.feed_simulated_pose(head, Transform3D(Basis.IDENTITY, hand), right, true, {"left_grip_value": grip, "left_trigger_value": trigger})
	game._physics_process(TICK)


func test_enemy_weapon_follows_club() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	game.set_menu("")
	game.change_room("training")
	for kind in ["goblin", "kobold", "chieftain"]:
		var enemy = game.spawn_enemy(kind, Vector3(0, 0, -2), true)
		await process_frame
		check(enemy.weapon_tip_marker != null, "%s weapon contact rides on its hand bone" % kind)
		var length: float = enemy.blade_base().distance_to(enemy.blade_tip())
		var expected: float = {"goblin": 0.62, "kobold": 1.36, "chieftain": 0.62 * 1.5}[kind]
		check(absf(length - expected) < 0.03, "%s weapon contact is as long as the model's weapon (%.2f m)" % [kind, length])
		var idle_tip: Vector3 = enemy.blade_tip()
		enemy.begin_attack(game.now, 1.0, 900, Vector3(0, 0, 0))
		enemy.model.find_child("AnimationPlayer", true, false).advance(0.6)
		await process_frame
		await process_frame
		check(enemy.blade_tip().distance_to(idle_tip) > 0.1, "%s weapon tip moves with the wind-up animation" % kind)
	game.queue_free()
	await process_frame


func test_weapon_points_along_aim() -> void:
	var stats: Node = root.get_node("PlayerStats")
	stats.reset()
	var game = await make_xr_game()
	var rig = game.player
	stats.equip_weapon("iron_shortsword")
	var head := Transform3D(Basis.IDENTITY, Vector3(0, 1.7, 0))
	var left := Transform3D(Basis.IDENTITY, Vector3(-0.3, 1.2, -0.2))
	# A real grip pose's -Z runs up through the fist (here 57 degrees above level); the aim pose
	# points along the controller, about level.
	var grip := Transform3D(Basis(Vector3.RIGHT, 1.0), Vector3(0.25, 1.1, -0.3))
	var aim := Basis(Vector3.RIGHT, 1.0) * Basis(Vector3.RIGHT, -1.05)
	for i in range(40):
		rig.feed_simulated_pose(head, left, grip, true, {})
		rig.right_aim.transform = Transform3D(aim, grip.origin + Vector3(0, 0.02, -0.06))
		rig.update_xr(TICK, stats)
	var blade: Vector3 = (rig.weapon.global_basis * Vector3.FORWARD).normalized()
	check(blade.dot((rig.right_aim.global_basis * Vector3.FORWARD).normalized()) > 0.999, "The sword points where the controller aims")
	check(blade.dot((rig.right.global_basis * Vector3.FORWARD).normalized()) < 0.9, "The sword no longer points up the grip pose's axis")
	check(absf(blade.y) < 0.1, "With the controller held level, the blade is level (y = %.2f)" % blade.y)
	check(rig.weapon.global_position.distance_to(rig.right.global_position) < 0.001, "The hilt stays in the palm (the grip position)")
	stats.reset()
	game.queue_free()
	await process_frame


## One 72 Hz tick with the bow in the left hand and the right hand at `draw_hand`.
func bow_tick(game: Node, bow_hand: Transform3D, draw_hand: Vector3, trigger: float) -> void:
	var head := Transform3D(Basis.IDENTITY, Vector3(0, 1.7, 0))
	game.player.feed_simulated_pose(head, bow_hand, Transform3D(Basis.IDENTITY, draw_hand), true, {"right_trigger_value": trigger})
	game.now += TICK
	game.player.advance(TICK, root.get_node("PlayerStats"))
	game.update_xr_combat()
	game.update_arrows(TICK)


## Takes hold of the string, pulls the right hand back `pull` metres over 0.3 s and lets go.
func draw_and_release(game: Node, bow_hand: Transform3D, pull: float) -> void:
	var string_rest: Vector3 = bow_hand * Vector3(0, 0.035, 0.2)
	bow_tick(game, bow_hand, string_rest, 0.0)
	bow_tick(game, bow_hand, string_rest, 1.0)
	for i in range(22):
		bow_tick(game, bow_hand, string_rest + Vector3(0, 0, pull * (i + 1) / 22.0), 1.0)
	bow_tick(game, bow_hand, string_rest + Vector3(0, 0, pull), 0.0)


func test_vr_bow() -> void:
	var stats: Node = root.get_node("PlayerStats")
	stats.reset()
	var game = await make_xr_game()
	var rig = game.player
	check(stats.equip_weapon("mana_bow") and rig.weapon_is_bow and rig.weapon.get_parent() == rig.left, "The Mana Bow goes into the VR left hand")
	check(rig.right_stub.visible, "The empty right hand is shown while it draws")
	var goblin = game.spawn_enemy("goblin", Vector3.ZERO, false)
	place_still(game, goblin, Vector3(0, 0, -4.0))
	var bow_hand := Transform3D(Basis.IDENTITY, Vector3(0.0, 0.95, -0.45))
	var string_rest: Vector3 = bow_hand * Vector3(0, 0.035, 0.2)
	bow_tick(game, bow_hand, string_rest, 0.0)
	bow_tick(game, bow_hand, string_rest, 1.0)
	check(rig.bow_nocked, "Squeezing the trigger at the string takes hold of it")
	for i in range(22):
		bow_tick(game, bow_hand, string_rest + Vector3(0, 0, 0.6 * (i + 1) / 22.0), 1.0)
	check(rig.bow_draw > 0.55 and game.arrows.is_empty(), "Pulling back 0.6 m draws the bow fully without shooting (draw %.2f m)" % rig.bow_draw)
	bow_tick(game, bow_hand, string_rest + Vector3(0, 0, 0.6), 0.0)
	check(game.arrows.size() == 1 and is_equal_approx(stats.mp, 18.0), "Letting go looses one mana arrow for 2 MP")
	for i in range(20):
		bow_tick(game, bow_hand, string_rest, 0.0)
	# 9 x 1.2 (full draw) = 10.8 -> 11, or 16 on a crit.
	check(40.0 - goblin.hp in [11.0, 16.0], "The arrow flies 4 m and hits the Goblin (dealt %d)" % (40.0 - goblin.hp))
	check(game.arrows.is_empty(), "The arrow is used up by the hit")
	var before: float = goblin.hp
	draw_and_release(game, bow_hand, 0.08)
	check(game.arrows.is_empty() and is_equal_approx(stats.mp, 18.0), "A short draw (under a quarter) shoots nothing and costs nothing")
	stats.mp = 1.0
	draw_and_release(game, bow_hand, 0.6)
	check(game.arrows.is_empty() and is_equal_approx(stats.mp, 1.0) and goblin.hp == before, "Without 2 MP the bow does not shoot")
	game.player.feed_simulated_pose(Transform3D(Basis.IDENTITY, Vector3(0, 1.7, 0)), bow_hand, Transform3D(Basis.IDENTITY, Vector3(0.3, 1.0, -0.2)), true, {"right_grip_value": 1.0})
	game.player.advance(TICK, stats)
	check(not rig.is_blocking, "The bow cannot block")
	stats.reset()
	check(rig.weapon.get_parent() == rig.right and not rig.right_stub.visible, "Swapping back to a dagger returns the weapon to the right hand")
	game.queue_free()
	await process_frame


func test_desktop_bow() -> void:
	var stats: Node = root.get_node("PlayerStats")
	stats.reset()
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	game.set_menu("")
	game.change_room("penalty")
	stats.equip_weapon("mana_bow")
	var goblin = game.spawn_enemy("goblin", Vector3.ZERO, false)
	place_still(game, goblin, Vector3(0, 0, -3.0))
	game.player.head.rotation.x = atan2(0.75 - 1.7, 3.0)  # aim at the Goblin's middle
	game.handle_intent("attack")
	game.player.charge = 1.0  # held for a second: a full draw
	game.handle_intent("attack_release")
	check(game.arrows.size() == 1 and is_equal_approx(stats.mp, 18.0), "Holding and releasing left click shoots a mana arrow for 2 MP")
	for i in range(20):
		game.update_arrows(TICK)
	check(40.0 - goblin.hp in [11.0, 16.0], "The keyboard arrow hits what the crosshair is on (dealt %d)" % (40.0 - goblin.hp))
	game.now += 1.0
	game.handle_intent("attack")
	game.player.charge = 0.1
	game.handle_intent("attack_release")
	check(game.arrows.is_empty() and is_equal_approx(stats.mp, 18.0), "A quick click does not draw the bow far enough to shoot")
	stats.reset()
	game.queue_free()
	await process_frame
