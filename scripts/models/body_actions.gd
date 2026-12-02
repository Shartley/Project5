class_name BodyActions
extends RefCounted
## Turns head and hand poses (mode "full") or button states (mode "buttons") into held
## actions: kneel, bow, praise and still. Pure model, no scene access.
## An action is held once its condition has stayed true for its hold time; any break resets it.

const MIN_STANDING := 1.2
const KNEEL_RATIO := 0.75
## Between KNEEL_RATIO and this the player is almost kneeling (the tablet's first line glows).
const ALMOST_RATIO := 0.85
const BOW_PITCH := -35.0
const PRAISE_MARGIN := 0.15
const STILL_SPEED := 0.08
const HOLD := {"kneel": 1.0, "bow": 1.0, "praise": 1.0, "still": 3.0}

var standing_height := 0.0
var _timers := {"kneel": 0.0, "bow": 0.0, "praise": 0.0, "still": 0.0}
const STILL_WINDOW := 0.25
const STILL_MIN_SPAN := 0.2

## Push-up and sit-up thresholds, as fractions of the standing head height.
const PUSHUP_DOWN := 0.35
const PUSHUP_UP := 0.45
const PUSHUP_PRONE := 0.6
const SITUP_LYING := 0.25
const SITUP_RISEN := 0.5

var _clock := 0.0
## "pushup", "situp" or "" (both): only that exercise reports reps. The two moves share heights.
var only := ""
var _pushup_down := false
var _situp_phase := 0  # 0 not lying, 1 lying, 2 risen
var _pressed := {"pushup": false, "situp": false}
## Recent pose samples: [time, head, left, right], about STILL_WINDOW seconds long.
var _samples: Array = []


## Measure standing head height. A head under 1.2 m (seated) is refused and nothing is stored,
## so a seated start can never count as kneeling.
func calibrate(head_height: float) -> bool:
	if head_height < MIN_STANDING:
		return false
	standing_height = head_height
	return true


## True while the head is between the kneel and the almost-kneel heights (Full body, calibrated).
func almost_kneel(head_y: float) -> bool:
	return standing_height > 0.0 and head_y >= KNEEL_RATIO * standing_height and head_y < ALMOST_RATIO * standing_height


## Forget the pose history. The director calls this on a recenter or teleport, so one big jump
## is not read as movement. The still timer is left as it is while the window refills.
func reset_tracking() -> void:
	_samples.clear()


## Heights and positions must be in floor-relative tracking space. A delta of 0 or less skips
## the update and leaves every timer unchanged. In "buttons" mode a press of kneel, bow or praise
## counts at once; still needs its button held for the full hold time.
func update(delta: float, head: Transform3D, left: Vector3, right: Vector3, buttons: Dictionary, mode: String) -> void:
	if delta <= 0.0:
		return
	_clock += delta
	var cond := {"kneel": false, "bow": false, "praise": false, "still": false}
	var still_known := false
	if mode == "buttons":
		for k in cond:
			cond[k] = bool(buttons.get(k, false))
		_samples.clear()
	else:
		var y := head.origin.y
		cond["kneel"] = standing_height > 0.0 and y < KNEEL_RATIO * standing_height
		var pitch := rad_to_deg(asin(clampf(-head.basis.z.normalized().y, -1.0, 1.0)))
		cond["bow"] = pitch < BOW_PITCH
		cond["praise"] = left.y > y + PRAISE_MARGIN and right.y > y + PRAISE_MARGIN
		_samples.append([_clock, head.origin, left, right])
		while _samples.size() > 2 and _samples[1][0] <= _clock - STILL_WINDOW:
			_samples.pop_front()
		var span: float = _clock - _samples[0][0]
		if span >= STILL_MIN_SPAN:
			still_known = true
			var o: Array = _samples[0]
			cond["still"] = (head.origin.distance_to(o[1]) / span < STILL_SPEED
				and left.distance_to(o[2]) / span < STILL_SPEED
				and right.distance_to(o[3]) / span < STILL_SPEED)
	for k in cond:
		if mode == "buttons" and k != "still":
			_timers[k] = HOLD[k] if cond[k] else 0.0
		elif k == "still" and mode != "buttons" and not still_known:
			pass  # no usable window yet (first frame, or just after reset_tracking)
		else:
			_timers[k] = _timers[k] + delta if cond[k] else 0.0


func is_held(action: String) -> bool:
	# The small tolerance absorbs float error from summing many 0.1 s deltas.
	return HOLD.has(action) and _timers[action] >= float(HOLD[action]) - 0.0001


## Completed push-ups and sit-ups this frame ("pushup", "situp"). Full mode watches the head
## height against the calibrated standing height (uncalibrated counts nothing):
##   push-up: below 0.35 H, then above 0.45 H, never reaching 0.6 H in between (a kneel stays near 0.7 H);
##   sit-up: lying below 0.25 H, up past 0.5 H, back below 0.25 H.
## Buttons mode counts a rising edge of buttons["pushup"] / buttons["situp"] (A, or U and I on desktop).
func rep_events(delta: float, head: Transform3D, mode: String, buttons: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if delta <= 0.0:
		return out
	if mode == "buttons":
		_pushup_down = false
		_situp_phase = 0
		for k in _pressed:
			var now := bool(buttons.get(k, false))
			if now and not _pressed[k] and (only == "" or only == k):
				out.append(k)
			_pressed[k] = now
		return out
	for k in _pressed:
		_pressed[k] = false
	if standing_height <= 0.0:
		return out
	var r := head.origin.y / standing_height
	if r >= PUSHUP_PRONE:
		_pushup_down = false
	elif r < PUSHUP_DOWN:
		_pushup_down = true
	elif r > PUSHUP_UP and _pushup_down:
		_pushup_down = false
		if only == "" or only == "pushup":
			out.append("pushup")
	if r < SITUP_LYING:
		if _situp_phase == 2 and (only == "" or only == "situp"):
			out.append("situp")
		_situp_phase = 1
	elif r > SITUP_RISEN and _situp_phase == 1:
		_situp_phase = 2
	return out
