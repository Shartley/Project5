class_name DailyRoutine
extends RefCounted
## The strength part of the Daily Quest: push-ups, then sit-ups, then Rocky's workout.
## Pure model. Reps count for the current exercise only, so a sit-up never fills the push-up row.

const TARGET := 10
const ORDER := ["pushup", "situp"]

var counts := {"pushup": 0, "situp": 0}


## The exercise being done now, or "" once both rows are full.
func current() -> String:
	for k in ORDER:
		if int(counts[k]) < TARGET:
			return k
	return ""


## Counts one rep of `kind` when it is the current exercise.
func submit(kind: String) -> bool:
	if kind != current():
		return false
	counts[kind] = int(counts[kind]) + 1
	return true


func strength_done() -> bool:
	return current() == ""
