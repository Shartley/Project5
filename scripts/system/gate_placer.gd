class_name GatePlacer
extends RefCounted
## Where the gate opens. Pure: the head pose, the room's walls and the play area come in as data.
## A wall is a Dictionary {"position": Vector3, "normal": Vector3, "half_width": float (optional)}:
## a point on the wall plane and its horizontal normal. The normal may point either way; it is
## turned toward the player. Without usable walls (or with the player standing at the wall) the
## gate opens 2 m ahead of the player, facing them.
## The result faces into the room: its +Z points off the wall, toward the player.

const OUT := 0.3
const HEIGHT := 1.0
const AHEAD := 2.0
const MIN_FROM_HEAD := 1.2
## A play area too small to hold the head clearance (a stationary boundary): the gate opens this far ahead, boundary or not.
const SMALL_AREA_AHEAD := 1.5
const FALLBACK_RADIUS := 2.5
const INSET := 0.3
const WALL_END_MARGIN := 0.5
static var _start := Vector3.ZERO
static var _free := false
const _TURNS := [0.0, 45.0, -45.0, 90.0, -90.0, 135.0, -135.0, 180.0]


## `start` is the start pose's position: with no play area the gate stays within 2.5 m of it.
static func place(head: Transform3D, walls: Array, play_area: PackedVector3Array, start := Vector3.ZERO) -> Transform3D:
	_start = _flat(start)
	var eye := _flat(head.origin)
	var forward := _flat(-head.basis.z)
	if forward.length() < 0.01:
		forward = _flat(head.basis.y)  # looking straight down: the top of the view points ahead
	forward = forward.normalized() if forward.length() > 0.01 else Vector3(0, 0, -1)
	# Head clearance beats the play-area clamp: a boundary too small for 1.2 m is a visual only.
	_free = play_area.size() >= 3 and not _area_holds_clearance(eye, forward, play_area)
	var ahead := SMALL_AREA_AHEAD if _free else AHEAD
	var target := eye + forward * ahead

	var usable := _usable_walls(walls, eye)
	# Walls in order of distance from the 2 m point: the first whose spot is clear of the head wins.
	usable.sort_custom(func(x, y): return absf((target - x["position"]).dot(x["normal"])) < absf((target - y["position"]).dot(y["normal"])))
	for wall: Dictionary in usable:
		var normal: Vector3 = wall["normal"]
		var spot: Vector3 = target - normal * (target - wall["position"]).dot(normal)
		if wall.has("half_width"):
			var along := normal.cross(Vector3.UP)
			var centre: Vector3 = wall["position"]
			var limit := maxf(float(wall["half_width"]) - WALL_END_MARGIN, 0.0)
			spot = centre + along * clampf((spot - centre).dot(along), -limit, limit)
		spot += normal * OUT
		spot = _clamp(spot, play_area)
		if _flat_distance(spot, eye) >= MIN_FROM_HEAD and _blocking(usable, eye, spot).is_empty():
			return _pose(spot, normal)

	# No wall fits: 2 m ahead, stopped short of any wall in the way.
	var best := Vector3.ZERO
	var best_distance := -1.0
	var best_forward := forward
	var best_walled := false
	for turn: float in _TURNS:
		var dir := forward.rotated(Vector3.UP, deg_to_rad(turn))
		var spot := eye + dir * ahead
		var walled := false
		var stop := _blocking(usable, eye, spot)
		if not stop.is_empty():
			spot = stop["point"] + stop["normal"] * OUT
			walled = true
		spot = _clamp(spot, play_area)
		var distance := _flat_distance(spot, eye)
		if distance >= MIN_FROM_HEAD:
			return _pose(spot, eye - spot)
		if distance > best_distance:
			best = spot
			best_distance = distance
			best_forward = dir
			best_walled = walled
	if best_walled:
		return _pose(best, eye - best)  # a wall is in the way in every direction: the room is that small
	var pushed := _clamp(eye + best_forward * MIN_FROM_HEAD, play_area)
	return _pose(pushed, eye - pushed)


## True when some direction from the head keeps the 2 m spot 1.2 m or more from the head inside the play area.
static func _area_holds_clearance(eye: Vector3, forward: Vector3, play_area: PackedVector3Array) -> bool:
	_free = false
	for turn: float in _TURNS:
		var spot := _clamp(eye + forward.rotated(Vector3.UP, deg_to_rad(turn)) * AHEAD, play_area)
		if _flat_distance(spot, eye) >= MIN_FROM_HEAD:
			return true
	return false


## The first wall plane between the eye and the spot: {"point", "normal"}, or {}.
static func _blocking(walls: Array, eye: Vector3, spot: Vector3) -> Dictionary:
	var best := {}
	var best_t := INF
	for w: Dictionary in walls:
		var n: Vector3 = w["normal"]
		var d0: float = (eye - w["position"]).dot(n)
		var d1: float = (spot - w["position"]).dot(n)
		if d0 > 0.0 and d1 < 0.0:
			var t: float = d0 / (d0 - d1)
			if t < best_t:
				best_t = t
				best = {"point": eye.lerp(spot, t), "normal": n}
	return best


static func _pose(spot: Vector3, toward: Vector3) -> Transform3D:
	var normal := _flat(toward)
	normal = normal.normalized() if normal.length() > 0.01 else Vector3(0, 0, 1)
	var basis := Basis.looking_at(-normal, Vector3.UP)
	return Transform3D(basis, Vector3(spot.x, HEIGHT, spot.z))


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Walls with a usable normal, turned toward the player.
static func _usable_walls(walls: Array, eye: Vector3) -> Array:
	var out: Array = []
	for w in walls:
		if not (w is Dictionary) or not w.has("position") or not w.has("normal"):
			continue
		var normal := _flat(w["normal"] as Vector3)
		if normal.length() < 0.01:
			continue
		normal = normal.normalized()
		var position: Vector3 = w["position"]
		if (eye - position).dot(normal) < 0.0:
			normal = -normal
		var wall := {"position": position, "normal": normal}
		if w.has("half_width"):
			wall["half_width"] = w["half_width"]
		out.append(wall)
	return out


## Keeps the point inside the play area polygon (XZ), or within 2.5 m of the start without one.
static func _clamp(spot: Vector3, play_area: PackedVector3Array) -> Vector3:
	if _free:
		return spot
	if play_area.size() < 3:
		var offset := _flat(spot) - _start
		if offset.length() > FALLBACK_RADIUS:
			offset = offset.normalized() * FALLBACK_RADIUS
		var flat := _start + offset
		return Vector3(flat.x, spot.y, flat.z)
	var poly := PackedVector2Array()
	var centre := Vector2.ZERO
	for p in play_area:
		poly.append(Vector2(p.x, p.z))
		centre += Vector2(p.x, p.z)
	centre /= poly.size()
	var point := Vector2(spot.x, spot.z)
	if Geometry2D.is_point_in_polygon(point, poly):
		return spot
	var nearest := point
	var best := INF
	for i in poly.size():
		var closest := Geometry2D.get_closest_point_to_segment(point, poly[i], poly[(i + 1) % poly.size()])
		if closest.distance_to(point) < best:
			best = closest.distance_to(point)
			nearest = closest
	var inward := (centre - nearest)
	if inward.length() > 0.001:
		nearest += inward.normalized() * minf(INSET, inward.length())
	return Vector3(nearest.x, spot.y, nearest.y)
