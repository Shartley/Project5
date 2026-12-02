class_name SlowMo
extends RefCounted
## First-time slow motion: Engine.time_scale eases to 0.25 over 0.3 s, holds until end() or 4 s,
## then eases back to 1.0 over 0.3 s. Every duration is real time: feed tick() real deltas.
## It scales the world only; XR head and hand tracking are not affected by Engine.time_scale.

const TARGET := 0.25
const EASE_TIME := 0.3
const HOLD_MAX := 4.0

var scale := 1.0
## False in tests that must not touch the real Engine.time_scale.
var drive_engine := true

var _state := "idle" # idle | in | hold | out
var _t := 0.0


func active() -> bool:
	return _state != "idle"


func begin() -> void:
	if _state == "in" or _state == "hold":
		return
	_state = "in"
	_t = (1.0 - scale) / (1.0 - TARGET) * EASE_TIME


func end() -> void:
	if _state == "in" or _state == "hold":
		_state = "out"
		_t = (scale - TARGET) / (1.0 - TARGET) * EASE_TIME


func tick(real_delta: float) -> void:
	match _state:
		"in":
			_t += real_delta
			scale = lerpf(1.0, TARGET, clampf(_t / EASE_TIME, 0.0, 1.0))
			if _t >= EASE_TIME:
				_state = "hold"
				_t = _t - EASE_TIME
		"hold":
			_t += real_delta
			if _t >= HOLD_MAX:
				end()
		"out":
			_t += real_delta
			scale = lerpf(TARGET, 1.0, clampf(_t / EASE_TIME, 0.0, 1.0))
			if _t >= EASE_TIME:
				force_normal()
				return
	_apply()


## Snaps back to full speed at once: a pause, lost tracking or a removed headset.
func force_normal() -> void:
	_state = "idle"
	_t = 0.0
	scale = 1.0
	_apply()


func _apply() -> void:
	if drive_engine:
		Engine.time_scale = scale
