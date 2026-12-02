class_name SaveGame
extends RefCounted
## Save and continue (M5): user://save.cfg, a ConfigFile with a version. It holds PlayerStats
## (level, xp, rank, points, stats, potions), Progress (workout state, portals, gates cleared, the
## unlocked, stored and mastered types, job, title, shadows), whether the job trial was offered,
## whether the opening is done, and the four settings. It never holds where the player was: a
## continue always starts at home (a save made mid-gate restores at home, the gate still open).
##
## PlayerStats and Progress are used through their public members only (they are Rocky's autoloads).
## main.gd writes at every save point; the title card offers CONTINUE when status() is "ok".
##
## Tests never touch the real file: while save_path is "" (the default) and the process runs a
## --script (the test suites and the scripted playtest), enabled() is false and write() does nothing.
## A test that wants to save sets save_path to its own user:// file first.
##
##   SaveGame.write(extra) -> bool            extra: {trial_offered, tutorial_done, settings: GameSettings}
##   SaveGame.status() -> String              "none", "ok", "version" (unknown version) or "corrupt"
##   SaveGame.load_into(settings) -> Dictionary   {status, trial_offered, tutorial_done}; applies only when ok
##   SaveGame.erase()

const VERSION := 1
const DEFAULT_PATH := "user://save.cfg"
const NOTICE_VERSION := "Save from another version ignored."
const NOTICE_CORRUPT := "Save could not be read and was ignored."
const STAT_NAMES := ["Strength", "Vitality", "Agility", "Perception", "Intelligence"]
const WORKOUT_STATES := ["available", "completed", "resolved"]

## Override for tests ("" = the real save).
static var save_path := ""


static func path() -> String:
	return save_path if save_path != "" else DEFAULT_PATH


static func enabled() -> bool:
	return save_path != "" or "--script" not in OS.get_cmdline_args()


static func exists() -> bool:
	return status() == "ok"


## "none" (no file, or saving is off), "ok", "version" or "corrupt".
static func status() -> String:
	if not enabled() or not FileAccess.file_exists(path()):
		return "none"
	var cf := ConfigFile.new()
	if cf.load(path()) != OK:
		return "corrupt"
	if typeof(cf.get_value("meta", "version", null)) != TYPE_INT:
		return "corrupt"
	return "ok" if int(cf.get_value("meta", "version")) == VERSION else "version"


## The notice for an ignored save, "" when there is nothing to say.
static func notice_for(state: String) -> String:
	return NOTICE_VERSION if state == "version" else (NOTICE_CORRUPT if state == "corrupt" else "")


## True when a file of any kind is there (NEW GAME asks before erasing it).
static func file_present() -> bool:
	return enabled() and FileAccess.file_exists(path())


static func erase() -> void:
	if enabled() and FileAccess.file_exists(path()):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path()))


## The autoloads, looked up by path so this class compiles in --script test runs.
static func _node(autoload: String) -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node(autoload)


static func write(extra: Dictionary) -> bool:
	if not enabled():
		return false
	var s := _node("PlayerStats")
	var p := _node("Progress")
	var cf := ConfigFile.new()
	cf.set_value("meta", "version", VERSION)
	cf.set_value("meta", "day", today())
	cf.set_value("player", "level", s.level)
	cf.set_value("player", "xp", s.xp)
	cf.set_value("player", "rank", s.rank)
	cf.set_value("player", "points", s.points)
	cf.set_value("player", "stats", s.stats.duplicate())
	cf.set_value("player", "potions", s.potions.duplicate())
	cf.set_value("player", "weapons", Array(s.owned_weapons))
	cf.set_value("player", "weapon", s.equipped_weapon)
	cf.set_value("progress", "workout_state", p.workout_state)
	cf.set_value("progress", "portals_open", p.portals_open)
	cf.set_value("progress", "cleared_gates", Array(p.cleared_gates))
	cf.set_value("progress", "unlocked_types", Array(p.unlocked_types))
	cf.set_value("progress", "stored_shadow_types", Array(p.stored_shadow_types))
	cf.set_value("progress", "mastered_types", Array(p.mastered_types))
	cf.set_value("progress", "job", p.job)
	cf.set_value("progress", "title", p.title)
	cf.set_value("progress", "shadows", Array(p.shadows))
	cf.set_value("progress", "trial_offered", bool(extra.get("trial_offered", false)))
	cf.set_value("progress", "tutorial_done", bool(extra.get("tutorial_done", false)))
	cf.set_value("progress", "quest", extra.get("quest", {}))
	var settings: GameSettings = extra.get("settings")
	if settings != null:
		cf.set_value("settings", "body_moves", settings.body_moves)
		cf.set_value("settings", "move_stick", settings.move_stick)
		cf.set_value("settings", "controllers", settings.controllers)
		cf.set_value("settings", "hands", settings.hands)
	return cf.save(path()) == OK


## Reads the file and, when it is a version 1 save, replaces the PlayerStats, Progress and settings state with it.
## Any other result leaves everything as it was. Values of the wrong type fall back to safe ones.
static func load_into(settings: GameSettings) -> Dictionary:
	var state := status()
	var out := {"status": state, "trial_offered": false, "tutorial_done": false}
	if state != "ok":
		return out
	var cf := ConfigFile.new()
	cf.load(path())
	var s := _node("PlayerStats")
	var p := _node("Progress")
	s.reset()
	p.reset()
	s.level = clampi(_int(cf.get_value("player", "level", 1), 1), 1, 50)
	s.xp = maxi(0, _int(cf.get_value("player", "xp", 0), 0)) if s.level < 50 else 0
	s.points = maxi(0, _int(cf.get_value("player", "points", 0), 0))
	var saved_stats: Variant = cf.get_value("player", "stats", {})
	if typeof(saved_stats) == TYPE_DICTIONARY:
		for name: String in STAT_NAMES:
			s.stats[name] = maxi(10, _int(saved_stats.get(name, 10), 10))
	var saved_potions: Variant = cf.get_value("player", "potions", {})
	if typeof(saved_potions) == TYPE_DICTIONARY:
		for kind: String in s.POTION_CAPS:
			s.potions[kind] = clampi(_int(saved_potions.get(kind, s.potions[kind]), s.potions[kind]), 0, int(s.POTION_CAPS[kind]))
	for id: String in _strings(cf.get_value("player", "weapons", []), s.Weapons.IDS):
		s.add_weapon(id)  # on top of the starting ones
	var held := str(cf.get_value("player", "weapon", s.Weapons.DEFAULT))
	if s.equip_block_reason(held).is_empty():
		s.equipped_weapon = held
		s.weapon_changed.emit(held)
	var rank := str(cf.get_value("player", "rank", "E"))
	s.set_rank(rank if rank in ["E", "D", "C", "B", "A", "S"] else "E")
	s.full_heal()
	s.mp = s.max_mp()
	var workout := str(cf.get_value("progress", "workout_state", "available"))
	# A new calendar day: the Daily Quest is available again (and yesterday's gate is gone).
	var new_day := str(cf.get_value("meta", "day", "")) != today()
	# A run that was in progress is not restored: the day's quest is simply available again.
	p.workout_state = "available" if new_day else (workout if workout in WORKOUT_STATES else "available")
	p.portals_open = false if new_day else (cf.get_value("progress", "portals_open", false) == true)
	p.cleared_gates.assign(_strings(cf.get_value("progress", "cleared_gates", []), ["warren", "nest", "trial"]))
	p.unlocked_types.assign(_strings(cf.get_value("progress", "unlocked_types", []), []))
	if "goblin" not in p.unlocked_types:
		p.unlocked_types.append("goblin")
	p.stored_shadow_types.assign(_strings(cf.get_value("progress", "stored_shadow_types", []), []))
	p.mastered_types.assign(_strings(cf.get_value("progress", "mastered_types", []), []))
	p.set_job(str(cf.get_value("progress", "job", "")) if typeof(cf.get_value("progress", "job", "")) == TYPE_STRING else "", str(cf.get_value("progress", "title", "")) if typeof(cf.get_value("progress", "title", "")) == TYPE_STRING else "")
	p.shadows.assign(_strings(cf.get_value("progress", "shadows", []), []))
	ShadowArmy.new().trim()  # above the INT cap after a load: trimmed, not crashed
	out["trial_offered"] = cf.get_value("progress", "trial_offered", false) == true
	out["tutorial_done"] = cf.get_value("progress", "tutorial_done", false) == true
	# The Daily Quest: kept within the day; a new day starts fresh, and yesterday's unfinished quest
	# (never completed) sends the player to the Penalty Zone.
	var quest: Variant = cf.get_value("progress", "quest", {})
	out["quest"] = {} if new_day or typeof(quest) != TYPE_DICTIONARY else quest
	out["penalty_due"] = new_day and workout in ["available", "active"] and typeof(quest) == TYPE_DICTIONARY and not quest.is_empty()
	if settings != null:
		settings.body_moves = _choice(cf.get_value("settings", "body_moves", ""), ["full", "buttons"], settings.body_moves)
		settings.move_stick = _choice(cf.get_value("settings", "move_stick", ""), ["right", "left"], settings.move_stick)
		settings.controllers = _choice(cf.get_value("settings", "controllers", ""), ["both", "one"], settings.controllers)
		settings.hands = _choice(cf.get_value("settings", "hands", ""), ["on", "off"], settings.hands)
	p.changed.emit()
	s.changed.emit()
	return out


## The local calendar day, YYYY-MM-DD (tests override it with day_override).
static var day_override := ""


static func today() -> String:
	return day_override if day_override != "" else Time.get_date_string_from_system()


static func _int(v: Variant, fallback: int) -> int:
	return int(v) if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT else fallback


static func _choice(v: Variant, allowed: Array, fallback: String) -> String:
	return String(v) if typeof(v) == TYPE_STRING and v in allowed else fallback


## The strings of `v` that are in `allowed`, or (when `allowed` is empty) that name an enemy resource.
## An array of anything else gives [].
static func _strings(v: Variant, allowed: Array) -> Array[String]:
	var out: Array[String] = []
	if typeof(v) == TYPE_ARRAY:
		for item: Variant in v:
			if typeof(item) == TYPE_STRING and (item in allowed if not allowed.is_empty() else ResourceLoader.exists("res://resources/enemies/%s.tres" % item)):
				out.append(item)
	return out
