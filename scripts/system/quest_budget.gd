class_name QuestBudget
extends RefCounted
## Cheaper render settings for the Quest's frame budget: Android builds and any XR session.
## Tests set force to exercise the cheap path on a desktop.

const OMNI_RANGE_CAP := 8.0

static var xr := false
static var force := false


static func cheap() -> bool:
	return force or xr or OS.has_feature("android")


## Shortens a light range on the cheap path.
static func omni_range(metres: float) -> float:
	return minf(metres, OMNI_RANGE_CAP) if cheap() else metres
