class_name ShadowArmy
extends RefCounted
## The shadow army (M5): the shadows the player has extracted with ARISE. The list of source kinds
## lives in _node("Progress").shadows; this class owns the rules and the soldiers on the field. They exist
## only in gates, follow the player at 1.5 m and fight the nearest enemy for half the source's base
## damage (see test_enemy.gd ally_step). Samaii owns extraction long-term: main.gd and the ARISE
## director only call the methods below, so another implementation can replace this class.
##
##   ShadowArmy.capacity(int) / capacity_now()   how many shadows INT allows
##   count() / full() / active_count()           the army, and how many are on the field
##   extract(game, kind, position) -> bool       ARISE: add a shadow and play the rise effect
##   trim() -> int                               drop shadows above the capacity
##   enter(game)                                 a room was built: bring the army into a gate
##   advance(game, delta)                        every simulated frame
##   clear()

const Encounter = preload("res://scripts/models/encounter.gd")
const Enemy = preload("res://scripts/test_enemy.gd")
const RISE_TIME := 1.2
const FOLLOW := 1.5
const RISE_COLOR := Color("7F5BFF")

## The soldiers in the world (TestEnemy nodes in ally mode).
var actors: Array = []
## Shadows that are still rising: {kind, pos, t, fx}.
var _rises: Array = []


## 1 + floor(INT / 10).
static func capacity(intelligence: int) -> int:
	return 1 + int(floor(intelligence / 10.0))


func capacity_now() -> int:
	return capacity(int(_node("PlayerStats").stats.get("Intelligence", 10)))


## The autoloads, looked up by path so this class compiles in --script test runs.
func _node(autoload: String) -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node(autoload)


func count() -> int:
	return _node("Progress").shadows.size()


func full() -> bool:
	return count() >= capacity_now()


## Shadows on the field share the cap of 8 with the enemies, and one slot always stays for an enemy.
func active_count() -> int:
	return mini(count(), Encounter.MAX_ACTIVE - 1)


func rising() -> bool:
	return not _rises.is_empty()


## Adds a shadow to the list. False when the kind is empty or the army is full.
func extract_kind(kind: String) -> bool:
	if kind == "" or full():
		return false
	_node("Progress").shadows.append(kind)
	_node("Progress").changed.emit()
	return true


## ARISE: the shadow joins the list now and takes the field after the 1.2 s rise effect.
func extract(game: Node, kind: String, position: Vector3) -> bool:
	if not extract_kind(kind):
		return false
	var fx := _rise_effect(game, position)
	_rises.append({"kind": kind, "pos": position, "t": 0.0, "fx": fx})
	return true


## Drops the newest shadows above the capacity (after an INT reset or a load). Returns how many went.
func trim() -> int:
	var removed := 0
	while _node("Progress").shadows.size() > capacity_now():
		_node("Progress").shadows.pop_back()
		removed += 1
	if removed > 0:
		_node("Progress").changed.emit()
	return removed


func clear() -> void:
	for a in actors:
		if is_instance_valid(a):
			a.queue_free()
	actors.clear()
	for r in _rises:
		if is_instance_valid(r["fx"]):
			r["fx"].queue_free()
	_rises.clear()


## A room was just built: shadows appear in gates (not in the hub, the temple or the AR room).
func enter(game: Node) -> void:
	clear()
	if game.room != "warren":
		return
	trim()
	var base: Vector3 = game.player.global_position
	for i in range(active_count()):
		_spawn(game, _node("Progress").shadows[i], base + _slot_offset(game, i, active_count()))


func advance(game: Node, delta: float) -> void:
	if game.room != "warren":
		return
	actors = actors.filter(func(a): return is_instance_valid(a))
	trim()
	while actors.size() > active_count():
		actors.pop_back().queue_free()
	_advance_rises(game, delta)
	var n := actors.size()
	for i in range(n):
		var a = actors[i]
		var home: Vector3 = _flat(game.player.global_position) + _slot_offset(game, i, n)
		if a.ally_grace <= 0.0 and _flat_dist(a.global_position, game.player.global_position) > 10.0:
			a.global_position = home  # left far behind: catch up
		var result: Dictionary = a.ally_step(delta, game.now, home, _nearest_enemy(game, a))
		if not result.is_empty():
			game.shadow_strike(a, result["target"], float(result["damage"]))


func _advance_rises(game: Node, delta: float) -> void:
	for r in _rises.duplicate():
		r["t"] += delta
		var k := clampf(float(r["t"]) / RISE_TIME, 0.0, 1.0)
		var fx: Node3D = r["fx"]
		if is_instance_valid(fx):
			fx.scale = Vector3(1.0 + 0.4 * k, 0.15 + 0.85 * k, 1.0 + 0.4 * k)
			((fx.get_child(0) as MeshInstance3D).material_override as StandardMaterial3D).albedo_color.a = 0.6 * sin(k * PI)
		if k >= 1.0:
			_rises.erase(r)
			if is_instance_valid(fx):
				fx.queue_free()
			if actors.size() < active_count():
				_spawn(game, r["kind"], r["pos"])


func _spawn(game: Node, kind: String, position: Vector3) -> void:
	var shadow := Enemy.new()
	game.world.add_child(shadow)
	shadow.setup_ally(load("res://resources/enemies/%s.tres" % kind))
	shadow.global_position = Vector3(position.x, 0.0, position.z)
	actors.append(shadow)


## Where the i-th of n shadows stands: an arc behind the player, 1.5 m out.
func _slot_offset(game: Node, i: int, n: int) -> Vector3:
	var forward: Vector3 = -game.player.camera.global_basis.z
	forward.y = 0.0
	if forward.length() < 0.01:
		forward = Vector3(0, 0, -1)
	var angle := PI + (float(i) - float(n - 1) * 0.5) * 0.7
	return forward.normalized().rotated(Vector3.UP, angle) * FOLLOW


func _nearest_enemy(game: Node, from: Node3D) -> Node3D:
	var best: Node3D = null
	var best_d := INF
	for e in game.enemies:
		if not is_instance_valid(e) or e.state == "dying":
			continue
		var d := _flat_dist(e.global_position, from.global_position)
		if d < best_d:
			best_d = d
			best = e
	return best


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## A dark-purple column of light and a ground ring that grow and fade over RISE_TIME.
func _rise_effect(game: Node, position: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = "ShadowRise"
	var column := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.45
	cyl.bottom_radius = 0.7
	cyl.height = 2.4
	column.mesh = cyl
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(RISE_COLOR, 0.0)
	column.material_override = m
	column.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	column.position.y = 1.2
	root.add_child(column)
	game.world.add_child(root)
	root.global_position = Vector3(position.x, 0.0, position.z)
	root.scale = Vector3(1.0, 0.15, 1.0)
	return root
