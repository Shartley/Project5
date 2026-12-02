class_name Follow
extends RefCounted
## Placement and lazy-follow math for the System window. All static, no scene state.

const DISTANCE := 1.2
## Off XR the window sits closer so its text is readable on a flat screen.
const DESKTOP_DISTANCE := 0.8
const VIEW_LIMIT_DEG := 35.0
const FOLLOW_DELAY := 0.6
const GLIDE_TIME := 0.5
const WALK_AWAY := 2.5


## Where the window sits for a given head pose: `distance` ahead along the flattened
## gaze, yawed `left_deg` to the left, raised by distance * tan(up_deg). The basis
## faces the head about the vertical axis only (+Z points back at the head).
static func placement(head: Transform3D, distance := DISTANCE, up_deg := 0.0, left_deg := 0.0) -> Transform3D:
	var forward := -head.basis.z
	forward.y = 0.0
	if forward.length() < 0.001:
		# Looking straight up or down: fall back to the head's up axis as the heading.
		forward = head.basis.y if head.basis.z.y > 0.0 else -head.basis.y
		forward.y = 0.0
	if forward.length() < 0.001:
		forward = Vector3.FORWARD
	forward = forward.normalized().rotated(Vector3.UP, deg_to_rad(left_deg))
	var origin := head.origin + forward * distance
	origin.y += distance * tan(deg_to_rad(up_deg))
	var z := -forward
	var x := Vector3.UP.cross(z).normalized()
	return Transform3D(Basis(x, Vector3.UP, z), origin)


## True when `point` is more than `limit` degrees off the head's full 3D forward.
static func out_of_view(head: Transform3D, point: Vector3, limit_deg := VIEW_LIMIT_DEG) -> bool:
	var to_point := point - head.origin
	if to_point.length() < 0.0001:
		return false
	return rad_to_deg((-head.basis.z).angle_to(to_point)) > limit_deg


## Follow distance for the platform: DISTANCE in XR, DESKTOP_DISTANCE otherwise.
static func distance_for(xr: bool) -> float:
	return DISTANCE if xr else DESKTOP_DISTANCE


## True when `point` is more than `limit` degrees off where the window should sit for this head:
## the yaw-only forward turned by the offset. Gaze pitch and head height do not matter.
static func out_of_slot(head: Transform3D, point: Vector3, distance := DISTANCE, up_deg := 0.0, left_deg := 0.0, limit_deg := VIEW_LIMIT_DEG) -> bool:
	var to_point := point - head.origin
	var intended := placement(head, distance, up_deg, left_deg).origin - head.origin
	if to_point.length() < 0.0001 or intended.length() < 0.0001:
		return false
	return rad_to_deg(intended.angle_to(to_point)) > limit_deg


## True when `point` is farther than `limit` from the head, measured horizontally.
static func too_far(head: Transform3D, point: Vector3, limit := WALK_AWAY) -> bool:
	var d := point - head.origin
	d.y = 0.0
	return d.length() > limit


## Eased blend between two poses: smoothstep(t) on origin, slerp on rotation.
static func glide(from: Transform3D, to: Transform3D, t: float) -> Transform3D:
	var s := smoothstep(0.0, 1.0, clampf(t, 0.0, 1.0))
	var q := from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), s)
	return Transform3D(Basis(q), from.origin.lerp(to.origin, s))
