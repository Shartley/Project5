class_name HandInput
extends RefCounted
## The pure gesture maths for hand tracking. It reads joint data and nothing else, so tests inject joints.
## A hand is {"pos": PackedVector3Array (26 OpenXR joints, origin space), "palm": Basis (the palm joint)}.
## The palm normal is the palm joint's -Y (OpenXR: +Y points out of the back of the hand).

const PINCH_M := 0.02
const PALM_UP_DEG := 35.0
const CLOSED_CURL := 0.7
## The aim ray starts at a shoulder this far to the hand's side, down and back from the head.
const SHOULDER := Vector3(0.17, -0.2, 0.05)
## A pinch aimed at the floor: the ray points at least this far below level.
const FLOOR_AIM_Y := -0.25

const PALM := 0
const THUMB_TIP := 5
const INDEX_TIP := 10
## The metacarpal joints of the index, middle, ring and little fingers; the tip is four joints on.
const FINGER_BASES := [6, 11, 16, 21]
const JOINT_COUNT := 26


static func pinch_distance(pos: PackedVector3Array) -> float:
	return pos[THUMB_TIP].distance_to(pos[INDEX_TIP])


static func is_pinch(pos: PackedVector3Array) -> bool:
	return pinch_distance(pos) < PINCH_M


static func pinch_point(pos: PackedVector3Array) -> Vector3:
	return (pos[THUMB_TIP] + pos[INDEX_TIP]) * 0.5


static func palm_normal(palm: Basis) -> Vector3:
	return -palm.y


static func is_palm_up(palm: Basis) -> bool:
	return rad_to_deg(palm_normal(palm).angle_to(Vector3.UP)) <= PALM_UP_DEG


## 0 for a flat hand, 1 for a fist: each finger's straightness (base to tip over the length of its bones),
## averaged over the four fingers. The thumb does not count.
static func curl(pos: PackedVector3Array) -> float:
	var total := 0.0
	for base: int in FINGER_BASES:
		var length := 0.0
		for k in range(4):
			length += pos[base + k].distance_to(pos[base + k + 1])
		var ratio := pos[base].distance_to(pos[base + 4]) / maxf(length, 0.0001)
		total += clampf((1.0 - ratio) / 0.7, 0.0, 1.0)
	return total / FINGER_BASES.size()


static func is_closed(pos: PackedVector3Array) -> bool:
	return curl(pos) > CLOSED_CURL


## Everything one frame of a hand says: pinch, palm_up, palm_pinch (the Status/pause gesture), closed, curl, point.
static func state(hand: Dictionary) -> Dictionary:
	if hand.is_empty():
		return {"tracked": false, "pinch": false, "palm_up": false, "palm_pinch": false, "closed": false, "curl": 0.0, "point": Vector3.ZERO}
	var pos: PackedVector3Array = hand["pos"]
	var pinching := is_pinch(pos)
	var up := is_palm_up(hand["palm"])
	var c := curl(pos)
	return {"tracked": true, "pinch": pinching, "palm_up": up, "palm_pinch": pinching and up, "closed": c > CLOSED_CURL, "curl": c, "point": pinch_point(pos)}


## The hand's aim ray: from the shoulder on its side through the pinch point. `head_yaw` is the head's
## yaw-only basis. Returns {"origin", "dir", "shoulder"}.
static func aim_ray(head: Vector3, head_yaw: Basis, point: Vector3, left: bool) -> Dictionary:
	var side := Vector3(-SHOULDER.x if left else SHOULDER.x, SHOULDER.y, SHOULDER.z)
	var shoulder := head + head_yaw * side
	var direction := point - shoulder
	direction = direction.normalized() if direction.length() > 0.0001 else -head_yaw.z
	return {"origin": point, "dir": direction, "shoulder": shoulder}


## A sideways flick while pinched: the aim yaw moved more than this from where the pinch began.
const FLICK_DEG := 30.0


## The yaw of a direction in radians: 0 straight ahead (-Z), negative to the right.
static func yaw_of(direction: Vector3) -> float:
	return atan2(-direction.x, -direction.z)


## +1 (flick right), -1 (flick left) or 0: the aim yaw against the yaw at the start of the pinch.
static func flick(start_yaw: float, yaw: float) -> int:
	var delta := rad_to_deg(angle_difference(start_yaw, yaw))
	if absf(delta) <= FLICK_DEG:
		return 0
	return 1 if delta < 0.0 else -1


## A pinch with the palm down, pointing at the floor, aims the teleport.
static func floor_aim(pinching: bool, palm_up: bool, direction: Vector3) -> bool:
	return pinching and not palm_up and direction.y < FLOOR_AIM_Y
